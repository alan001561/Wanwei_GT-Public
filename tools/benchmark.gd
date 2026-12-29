extends SceneTree
## 外置实时基准。直接运行也会新建证据目录，benchmark.py 另做隔离复制和独立复核。

const ROUNDS := 3
const PAIRS := 12
const CRUISE_US := 15000000
const CAPACITY := 65536
const STRIDE := 10
const WINDOW_POS := Vector2i(-1800, -1400)
var game
var folder: String
var data := {"phases": {}, "events": [], "images": []}
var samples := PackedInt64Array()
var count := 0
var action := 0
var previous := 0
var phase := ""
var failed := false
var csv: FileAccess

func _initialize() -> void:
	var base := ProjectSettings.globalize_path(get_script().resource_path).get_base_dir().get_base_dir()
	var runs := base.path_join("build/benchmark")
	if OS.has_environment("GT_BENCHMARK_ROOT"):
		runs=OS.get_environment("GT_BENCHMARK_ROOT").replace("\\","/")
	var id := OS.get_environment("GT_BENCHMARK_RUN")
	if id.is_empty():
		id = "direct-%d-%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	if not id.is_valid_filename() or not base.is_absolute_path():
		_fail("无效的工具路径或批次")
		return
	folder = runs.path_join(id).path_join("evidence")
	if DirAccess.make_dir_recursive_absolute(folder.get_base_dir()) != OK or DirAccess.make_dir_absolute(folder) != OK:
		_fail("无法新建独立证据目录 " + folder)
		return
	csv = FileAccess.open(folder.path_join("frames.csv"), FileAccess.WRITE)
	if not csv:
		_fail("不能记录逐帧数据")
		return
	csv.store_line("phase,action,draw,ticks_us,interval_us,static_bytes,draw_calls,site,traveling,primitives,simulation_us")
	var args := OS.get_cmdline_args()
	var adapter := RenderingServer.get_video_adapter_name()
	data.device = {
		"godot": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"gpu": adapter, "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "cpu": OS.get_processor_name(),
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
		"msaa_3d": root.msaa_3d, "os": OS.get_name() + " " + OS.get_version(),
	}
	if DisplayServer.get_name() == "headless" or args.has("--fixed-fps") or args.has("--write-movie") \
			or args.has("--disable-render-loop") or adapter.is_empty():
		_fail("需要 1280×720 真实实时渲染 " + str(data.device) + str(args))
		return
	for software in ["llvmpipe", "swiftshader", "basic render driver", "softpipe", "software rasterizer"]:
		if adapter.to_lower().contains(software):
			_fail("检测到软件渲染 " + adapter)
			return
	samples.resize(CAPACITY * STRIDE)
	data.pid = OS.get_process_id()
	var marker := FileAccess.open(folder.path_join("pid.txt"), FileAccess.WRITE)
	if not marker:
		_fail("不能记录渲染进程")
		return
	marker.store_line(str(data.pid))
	marker.close()
	data.run_id = id
	data.scene = ProjectSettings.get_setting("application/run/main_scene")
	data.rounds = ROUNDS
	data.pairs = PAIRS
	print("BENCHMARK ", folder, " ", data.device)
	_run.call_deferred()

func _fail(message: String) -> void:
	if failed:
		return
	failed = true
	push_error("BENCHMARK FAIL " + phase + " " + message)
	quit(1)

func _run() -> void:
	# Windows 可能在窗口创建时将负坐标钳回主屏。只移动本进程的主窗口。
	data.device.initial_position = str(DisplayServer.window_get_position())
	if DisplayServer.window_get_position() != WINDOW_POS:
		DisplayServer.window_set_position(WINDOW_POS)
	var save := "user://journey_test_benchmark.cfg"
	var user_root:=folder.get_base_dir().path_join("isolated_user").simplify_path().replace("\\","/")+"/"
	var resolved:=ProjectSettings.globalize_path(save).simplify_path().replace("\\","/")
	if not resolved.to_lower().begins_with(user_root.to_lower()):
		_fail("存档目录未隔离 "+resolved)
		return
	if FileAccess.file_exists(save) or FileAccess.file_exists(save+".bak"):
		_fail("批次已有存档")
		return
	var memory := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var scene := load(data.scene) as PackedScene
	if not scene:
		_fail("主场景加载失败")
		return
	var loaded := Time.get_ticks_usec()
	game = scene.instantiate()
	game.save_path = save # 在 _ready 的自动读档之前设置。
	if change_scene_to_node(game) != OK:
		_fail("无法启动主场景")
		return
	await scene_changed
	var ready := Time.get_ticks_usec()
	if current_scene != game or game.automated or game.save_path != save or game.weather != 0 or game.low:
		_fail("主场景、存档或默认画质/天气不符")
		return
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec()
	var unix := Time.get_unix_time_from_system()
	data.device.resolution = str(root.size)
	data.device.position = str(DisplayServer.window_get_position())
	print("BENCHMARK DISPLAY ", data.device.position, " ", data.device.resolution)
	if root.get_camera_3d() != game.eye or _calls() <= 0 or root.size != Vector2i(1280, 720):
		_fail("首帧缺少 3D 相机、绘制调用或尺寸不符 %s calls=%d" % [root.size, _calls()])
		return
	data.first = {
		"unix_s": unix, "ticks_us": first, "load_us": loaded - start, "ready_us": ready - start,
		"scene_us": first - start, "draw": Engine.get_frames_drawn(), "draw_calls": _calls(),
		"before_bytes": memory, "static_bytes": OS.get_static_memory_usage(),
	}
	_begin("startup", first)
	for i in 240:
		await _frame()
	_end()
	if failed:
		return
	var world: Dictionary = game.island.module_state()
	data.world = {"modules": world.accepted.size(), "anchors": game.island.anchors().size(),
		"weather": game.SKIES[game.weather], "low": game.low}
	if world.accepted.size() != 13 or not world.invalid.is_empty() or not world.rejected_anchors.is_empty():
		_fail("世界模块或挂点校验失败")
		return
	_capture("harbor")
	if failed:
		return
	await _zones()
	if failed:
		return
	_capture("view")
	if failed:
		return
	await _saves()
	if failed:
		return
	await _cruise()
	if failed:
		return
	_capture("cruise")
	if failed:
		return
	data.device.end_position = str(DisplayServer.window_get_position())
	data.save_sha256 = FileAccess.get_sha256(save)
	csv.close()
	var result := FileAccess.open(folder.path_join("result.json"), FileAccess.WRITE)
	if not result:
		_fail("无法保存结果")
		return
	result.store_string(JSON.stringify(data, "\t", true, true))
	result.close()
	print("BENCHMARK PASS ", data.run_id)
	quit(0)

func _calls() -> int:
	return root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)

func _begin(label: String, anchor: int) -> void:
	phase = label
	count = 0
	action = 0
	previous = anchor
	data.phases[phase] = {"start_us": anchor, "start_bytes": OS.get_static_memory_usage()}

# 前一帧 post_draw 至本帧 post_draw，包括动作本身。采样期间不写盘、截图或排序。
func _frame() -> void:
	await RenderingServer.frame_post_draw
	var now := Time.get_ticks_usec()
	var calls := _calls()
	var primitives := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	if count >= CAPACITY or calls < 1 or primitives < 1 or root.get_camera_3d() != game.eye:
		_fail("帧缓冲区已满或未绘制场景")
		return
	var offset := count * STRIDE
	samples[offset] = action
	samples[offset + 1] = Engine.get_frames_drawn()
	samples[offset + 2] = now
	samples[offset + 3] = now - previous
	samples[offset + 4] = OS.get_static_memory_usage()
	samples[offset + 5] = calls
	samples[offset + 6] = game.site
	samples[offset + 7] = int(game.traveling)
	samples[offset + 8] = primitives
	samples[offset + 9] = roundi(game.get_process_delta_time() * 1000000)
	previous = now
	count += 1

func _end() -> void:
	if failed:
		return
	var stats: Dictionary = data.phases[phase]
	var times := PackedInt64Array()
	var peak: int = stats.start_bytes
	var varying := false
	for i in count:
		var k := i * STRIDE
		varying = varying or samples[k+9] != samples[9]
		times.append(samples[k + 3])
		peak = maxi(peak, samples[k + 4])
		csv.store_line("%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [phase, samples[k], samples[k+1],
			samples[k+2], samples[k+3], samples[k+4], samples[k+5], samples[k+6], samples[k+7],
			samples[k+8], samples[k+9]])
	csv.flush()
	if phase == "startup" and not varying:
		_fail("进场 240 帧模拟步长完全相同，无法确认为实时运行")
		return
	times.sort()
	stats.frames = count
	stats.end_us = previous
	stats.end_bytes = samples[(count - 1) * STRIDE + 4]
	stats.peak_bytes = peak
	stats.median_us = (times[(count - 1) >> 1] + times[count >> 1]) * 0.5
	for p in [95, 99, 100]:
		stats["p%d_us" % p] = times[ceili(p * count / 100.0) - 1]
	print("BENCHMARK PHASE ", phase, " ", stats)

func _capture(label: String) -> void:
	var image := root.get_texture().get_image()
	if image == null or image.get_size() != Vector2i(1280, 720):
		_fail("视口读回失败 " + label)
		return
	var colors := {}
	for y in range(160, 560, 20):
		for x in range(240, 1040, 20):
			colors[image.get_pixel(x, y).to_rgba32()] = true
	if colors.size() < 32 or image.save_png(folder.path_join(label + ".png")) != OK:
		_fail("画面无有效色差或保存失败 " + label)
		return
	data.images.append({"name": label, "draw": Engine.get_frames_drawn(), "colors": colors.size(),
		"camera": str(game.eye.global_position), "rotation": str(game.eye.rotation)})

func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: int) -> void:
	_key(code, true)
	_key(code, false)

func _check_helm() -> bool:
	if Input.is_key_pressed(KEY_W) and game.mode==game.SAIL:
		return true
	_fail("持续前进输入中断 W=%s mode=%s window_focus=%s pos=%s speed=%s draw=%d" % [
		Input.is_key_pressed(KEY_W),game.mode,root.has_focus(),game.pos,game.cruise,Engine.get_frames_drawn()])
	return false

func _settle() -> void:
	for i in 8:
		await RenderingServer.frame_post_draw

func _transition(code: int) -> void:
	var started := previous
	_tap(code)
	if not game.traveling:
		_fail("转场按键未生效 %d" % code)
		return
	while game.traveling:
		await _frame()
		if previous - started > 10000000:
			_fail("转场超时")
			return
	for i in 4:
		await _frame()

func _zones() -> void:
	await _settle()
	_begin("zones", Time.get_ticks_usec())
	for i in ROUNDS * 9:
		action = i + 1
		var site := action % 9
		var start := previous
		await _transition(KEY_1 + site)
		if failed or game.site != site or game.mode != game.VIEW or game.eye.position.distance_to(game.VIEWS[site]) > 0.02:
			_fail("观景点未到达 " + str(site))
			return
		data.events.append({"phase": phase, "action": action, "name": game.PORTS[site],
			"site": site, "elapsed_us": previous - start, "end_draw": Engine.get_frames_drawn()})
	if game.seen != 511:
		_fail("未覆盖九区")
		return
	_end()

func _saves() -> void:
	await _settle()
	_begin("save_load", Time.get_ticks_usec())
	for i in PAIRS:
		action = i + 1
		var start := previous
		_key(KEY_W, true)
		while previous - start < 100000:
			await _frame()
		var saved: Vector3 = game.pos
		var began := Time.get_ticks_usec()
		_tap(KEY_F6)
		var cost := Time.get_ticks_usec() - began
		await _frame()
		var draw := Engine.get_frames_drawn()
		if not FileAccess.file_exists(game.save_path):
			_fail("F6 写档失败")
			return
		while game.pos.distance_to(saved) < 1.0:
			await _frame()
			if previous - start > 3000000:
				_fail("存档后没有移动")
				return
		_key(KEY_W, false)
		var distance: float = game.pos.distance_to(saved)
		var restore := previous
		await _transition(KEY_F9)
		if failed or game.mode != game.VIEW or game.pos.distance_to(saved) > 0.01 or game.seen != 511:
			_fail("F9 还原失败")
			return
		data.events.append({"phase": phase, "action": action, "pos": str(saved), "moved_m": distance,
			"save_draw": draw, "save_key_us": cost, "restore_us": previous - restore,
			"elapsed_us": previous - start, "end_draw": Engine.get_frames_drawn()})
	_end()

func _cruise() -> void:
	# 准备段不计入稳定巡航。回港、走向码头、登船、起步都交给主场景的物理处理。
	var start := Time.get_ticks_usec()
	_tap(KEY_R)
	while game.traveling:
		await RenderingServer.frame_post_draw
	_key(KEY_W, true)
	while game.pos.distance_to(game.DOCK) > 7.0:
		await RenderingServer.frame_post_draw
		if Time.get_ticks_usec() - start > 15000000:
			_fail("从出生点步行到码头超时")
			return
	_key(KEY_W, false)
	_tap(KEY_F)
	while game.traveling:
		await RenderingServer.frame_post_draw
	if game.mode != game.SAIL:
		_fail("未登船")
		return
	_key(KEY_W, true)
	start = Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 3500000:
		await RenderingServer.frame_post_draw
		if not _check_helm():
			return
	var origin: Vector3 = game.pos
	var speed: float = game.cruise
	start = Time.get_ticks_usec()
	_begin("cruise", start)
	while previous - start < CRUISE_US:
		await _frame()
		if not _check_helm():
			return
		speed = minf(speed, game.cruise)
	_key(KEY_W, false)
	data.cruise = {"from": str(origin), "to": str(game.pos), "distance_m": origin.distance_to(game.pos),
		"min_speed": speed, "total_physics_frames": Engine.get_physics_frames()}
	if game.mode != game.SAIL or speed < 13.0 or data.cruise.distance_m < 180.0:
		_fail("巡航未保持前进 " + str(data.cruise))
		return
	_end()
