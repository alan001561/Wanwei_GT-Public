extends SceneTree

## godot --headless --fixed-fps 60 --path play --script res://voyage/journey.gd
## 去掉 --headless 可实机复测；可选 -- --journey-shots=<已有的截图目录>。
## 只从场景读取状态；所有动作都由键盘事件经过主场景分发。
const H01 := "04_rooms/H01/door"
const PORCH := Vector3(-16, 2.8, 45)
const DOOR := Vector3(-16, 2.8, 41.4)
const THRESHOLD := Vector3(-16, 2.8, 40)
const INSIDE := Vector3(-16, 2.8, 38.8)
const SAVE_SUFFIXES := ["", ".bak", ".new", ".bak.new"]
const ARCH_DOCK := Vector3(10183, 1.5, 446)
const MOTION := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]

var game
var save_path := ""
var shots := ""
var held := {}
var checks := 0
var failures := 0
var events := 0
var resumed := 0
var stage := "boot"

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		var detail := ""
		if is_instance_valid(game):
			detail = " pos=%s mode=%d phase=%d meals=%d site=%d toast=%s" % [
				game.pos, game.mode, game.phase, game.meals, game.site, game.chart.toast]
		push_error("JOURNEY %s frame=%d %s%s" % [stage, Engine.get_physics_frames(), label, detail])
	return ok

func send(code: int, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	events += 1
	if down:
		held[code] = true
	else:
		held.erase(code)

func motion(keys: Array) -> void:
	for code in MOTION:
		if held.has(code) != keys.has(code):
			send(code, keys.has(code))

# Windows 切换焦点可能清除 Godot 的按下状态。只重新发送脚本仍按住的
# 连续移动键；E、数字键和存读档键绝不补发。
func resume_motion() -> void:
	for code in MOTION:
		if held.has(code) and not Input.is_key_pressed(code):
			resumed += 1
			if resumed <= 6:
				print("RESUME ", OS.get_keycode_string(code), " frame=", Engine.get_physics_frames(),
					" focused=", root.has_focus())
			send(code, true)

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func tap(code: int, repeats := 0) -> void:
	send(code, true)
	await physics_frame
	for repeat in repeats:
		send(code, true, true)
		await physics_frame
	send(code, false)
	await physics_frame

func capture(label: String) -> void:
	if shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	expect(image != null and image.save_png(shots.path_join(label + ".png")) == OK, "截图 " + label)

func finish() -> void:
	for code in held.keys():
		send(code, false)
	if current_scene:
		unload_current_scene()
		await create_timer(.2).timeout
	if not save_path.is_empty():
		for suffix in SAVE_SUFFIXES:
			var file: String = save_path + suffix
			if FileAccess.file_exists(file):
				expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "清理本次测试档 " + suffix)
	print("JOURNEY ", "PASS" if failures == 0 else "FAIL", " failures=", failures,
		" checks=", checks, " events=", events, " physics=", Engine.get_physics_frames(), " resumed=", resumed)
	quit(0 if failures == 0 else 1)

func run() -> void:
	var main: String = ProjectSettings.get_setting("application/run/main_scene", "")
	# 旧主场景会在 _ready 读默认存档，必须在 change_scene 之前拒绝启动。
	if not expect(main == "res://voyage/harbor.tscn" and not OS.get_cmdline_user_args().has("--capture")
			and FileAccess.get_file_as_string("res://voyage/harbor.gd").contains("voyage_test_save"),
			"需要支持 voyage_test_save 的正常港口主场景"):
		await finish()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--journey-shots=") and DisplayServer.get_name() != "headless":
			shots = arg.trim_prefix("--journey-shots=")
	var path := "user://journey_test_%d_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	for suffix in SAVE_SUFFIXES:
		if not expect(not FileAccess.file_exists(path + suffix), "测试档名冲突"):
			await finish()
			return
	save_path = path
	set_meta("voyage_test_save", save_path)
	create_timer(300.0).timeout.connect(func():
		expect(false, "全程超时")
		finish())
	if not expect(change_scene_to_file(main) == OK, "加载启动场景"):
		await finish()
		return
	await scene_changed
	game = current_scene
	if not expect(game != null and game.scene_file_path == main and not game.automated
			and game.save_path == save_path and game.is_physics_processing(), "主场景或隔离存档未生效"):
		await finish()
		return
	await frames(3)
	physics_frame.connect(resume_motion)
	print("MAIN ", main, " automated=", game.automated, " display=", DisplayServer.get_name(),
		" save=", save_path, " pos=", game.pos)
	expect(game.pos == game.SPAWN and game.mode == game.WALK and game.phase == 0 and game.meals == 0
		and game.seen == 1 and game.weather == 0 and not FileAccess.file_exists(save_path), "新航程初态")
	await exercise()
	await finish()

# 键盘循线：根据当前镜头把水平偏差投影到 WASD。预留松键滑行距离，
# 碰墙时只能超时并报告实际位置，不以改坐标或重置场景脱困。
func drive(target: Vector3, stop_at_door := false) -> bool:
	var flying: bool = game.mode == game.VIEW
	var start: Vector3 = game.pos
	var line := (target - start) * Vector3(1, 0, 1)
	var axis := line.normalized()
	var coast := 1.0 / (60.0 * (exp((6.0 if flying else 14.0) / 60.0) - 1.0))
	var tolerance := .38 if flying else .08
	var limit := 150 + ceili(line.length() * (3 if flying else 12))
	for tick in limit:
		var predicted: Vector3 = game.pos + game.speed * coast
		var ahead := clampf((predicted - start).dot(axis) + 1.2, 0.0, line.length())
		var offset := (start + axis * ahead - predicted).rotated(Vector3.UP, -game.yaw)
		offset.y = 0
		var keys := []
		if offset.length() > tolerance:
			var direction := offset.normalized()
			if absf(direction.x) > .38:
				keys.append(KEY_D if direction.x > 0 else KEY_A)
			if absf(direction.z) > .38:
				keys.append(KEY_S if direction.z > 0 else KEY_W)
			if not flying and line.length() - ahead > 1.2:
				keys.append(KEY_SHIFT)
		motion(keys)
		if keys.is_empty() and game.speed.length() < .04:
			break
		if stop_at_door and tick == 40:
			break
		await physics_frame
	motion([])
	if stop_at_door:
		await frames(24)
		return expect(game.pos.z > 40.2 and game.pos.z < 40.45 and absf(game.pos.x + 16) < .4,
			"H01 关门应能靠近但不可穿过")
	var error: Vector3 = (game.pos - target) * Vector3(1, 0, 1)
	return expect(error.length() < tolerance + .05 and game.speed.length() < .06,
		"循线 %s -> %s 地高=%s 阻挡=%s" % [start, target, game.island.floor_height(game.pos), game.island.blocked(game.pos)])

func saved_fields() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	if ResourceLoader.exists("res://voyage/logbook.gd"):
		return load("res://voyage/logbook.gd").read(save_path)
	var config := ConfigFile.new()
	var data := {}
	if config.load(save_path) == OK and config.has_section("run"):
		for key in config.get_section_keys("run"):
			data[key] = config.get_value("run", key)
	return data

func check_task(phase: int, meals: int) -> void:
	expect(game.phase == phase and game.meals == meals and game.mode == game.WALK,
		"任务应为阶段 %d，已开席 %d" % [phase, meals])
	var data := saved_fields()
	expect(data.get("phase") == phase and data.get("meals") == meals, "交互自动保存")
	print("TASK ", stage, " phase=", game.phase, " meals=", game.meals, " pos=", game.pos, " ", game.chart.toast)

func door(open: bool) -> void:
	await tap(KEY_E, 2)
	var state: Dictionary = game.rooms.runtime_state[H01]
	await tap(KEY_E)
	await frames(10)
	expect(state.open == open and state.angle > 0 and state.angle < PI / 2, "门扇动画及长按去重")
	await frames(35)
	var angle := PI / 2 if open else 0.0
	expect(state.open == open and is_equal_approx(state.angle, angle)
		and is_equal_approx(game.rooms.door_nodes[H01].rotation.y, angle), "门扇终态与实体同步")
	expect(game.phase == 2 and game.island.blocked(THRESHOLD) != open, "门槛碰撞与任务分离")

func feast(round_id: int) -> bool:
	stage = "feast-%d" % round_id
	if not await drive(game.DOCK):
		return false
	await tap(KEY_E, 3)
	check_task(1, round_id - 1)
	await tap(KEY_E)
	expect(game.phase == 1 and game.meals == round_id - 1, "连续两次 E 不应在码头直接送餐")
	await frames(55)
	for p in [game.SPAWN, PORCH, DOOR]:
		if not await drive(p):
			return false
	var rooms = game.rooms
	if not expect(rooms.nearest_door(game.pos) == H01 and game.pos.distance_to(game.INN) < 4.2,
			"门扇与送餐提示应在此重叠"):
		return false
	if round_id == 1:
		await capture("01-task-door")
	await tap(KEY_E, 3)
	check_task(2, round_id - 1)
	expect(not rooms.runtime_state[H01].open, "交付优先，单次 E 不应同时开门")
	await frames(55)
	if round_id == 1:
		await capture("02-door")
	if not await drive(INSIDE, true) or not await drive(DOOR):
		return false
	await door(true)
	if not await drive(INSIDE):
		return false
	var inside: Vector3 = game.pos
	var ambience: Dictionary = rooms.ambience_at(inside)
	expect(inside.z < 39 and ambience.weight > .9 and ambience.step == "wood", "走进 H01 室内")
	if round_id == 1:
		if not await drive(THRESHOLD):
			return false
		await tap(KEY_F6)
		var saved := saved_fields()
		expect(saved.has("pos") and saved.pos.distance_to(THRESHOLD) < .12, "门开时在门槛 F6")
	if not await drive(DOOR):
		return false
	expect(rooms.ambience_at(game.pos).weight == 0 and game.pos.z > 41, "走出 H01")
	await door(false)
	print("H01 ", stage, " closed-stop/open/enter=", inside, " exit/close=", game.pos)
	if round_id == 1:
		await travel(KEY_F9)
		expect(on_floor() and game.pos.distance_to(THRESHOLD) < 1 and not rooms.runtime_state[H01].open,
			"关门后 F9 应脱离原门扇碰撞并就近落地")
		print("RESTORE H01 ", THRESHOLD, " -> ", game.pos, " ", game.chart.toast)
		if game.pos.z < THRESHOLD.z:
			# 门向内开。先步行退到门扇扫掠范围之外，再按 E 出门。
			if not await drive(Vector3(-14.45, 2.8, 37.8)):
				return false
			expect(rooms.nearest_door(game.pos) == H01, "室内侧身避开门扇后仍在交互范围")
			await door(true)
			if not await drive(INSIDE) or not await drive(DOOR):
				return false
			await door(false)
	for p in [PORCH, game.SPAWN, game.DOCK]:
		if not await drive(p):
			return false
	await tap(KEY_E, 3)
	check_task(3, round_id)
	await tap(KEY_E)
	await tap(KEY_E)
	check_task(3, round_id)
	await frames(55)
	if round_id == 1:
		await capture("03-feast")
	await tap(KEY_E, 3)
	check_task(0, round_id)
	await frames(55)
	return true

func exercise() -> void:
	for round_id in [1, 2]:
		if not await feast(round_id):
			return
	await skies()
	stage = "walk-save"
	motion([KEY_LEFT, KEY_UP])
	await frames(14)
	motion([])
	await frames(24)
	expect(absf(game.target_yaw - PI / 2) > .3 and game.target_pitch > .1, "方向键转头与抬头")
	await save_load()
	await boat()
	await tour()

func locked_keys() -> void:
	var before := snapshot()
	var digest := FileAccess.get_sha256(save_path)
	motion([KEY_W, KEY_RIGHT])
	for code in [KEY_E, KEY_F, KEY_N, KEY_9, KEY_R, KEY_F6, KEY_F9, KEY_TAB]:
		send(code, true)
		send(code, false)
	await frames(3)
	motion([])
	expect(game.traveling and snapshot() == before and not game.chart.help
		and FileAccess.get_sha256(save_path) == digest, "转场锁内发生移动、操作、套叠或覆盖存档")

func travel(code: int, stress := false) -> bool:
	await tap(code)
	if not expect(game.traveling, "转场未启动 " + OS.get_keycode_string(code)):
		return false
	if stress:
		await locked_keys()
	var peak := 0.0
	var falling := false
	for tick in 120:
		if not game.traveling:
			break
		if stress and not falling and game.chart.veil < peak:
			falling = true
			await locked_keys()
		peak = maxf(peak, game.chart.veil)
		await physics_frame
	if stress:
		expect(falling, "未覆盖转场后半程")
		print("LOCK ", OS.get_keycode_string(code), " veil_peak=", peak, " fade_out=", falling)
	return expect(not game.traveling and peak > .7 and is_zero_approx(game.chart.veil),
		"转场遮罩或解锁异常 " + OS.get_keycode_string(code))

func snapshot() -> Dictionary:
	var result := {}
	for key in ["pos", "target_pitch", "target_yaw", "mode", "site", "weather", "phase", "meals", "seen"]:
		result[key] = game.get(key)
	return result

func home() -> void:
	await travel(KEY_R)
	expect(game.mode == game.WALK and game.site == 0 and game.pos.distance_to(game.SPAWN) < .01,
		"R 应回到港口出生点")

func sky_matches(index: int) -> bool:
	var sky: Dictionary = game.sky.current_state()
	return game.weather == index and sky.preset == game.SKIES[index] and is_zero_approx(game.chart.mist) \
		and is_equal_approx(game.island.module_state().night_amount, game.LIGHT[index]) \
		and is_equal_approx(game.lamp.light_energy, .08 + game.LIGHT[index] * .55) \
		and is_equal_approx(game.second_lamp.light_energy, game.lamp.light_energy) \
		and is_equal_approx(game.stall_paper.emission_energy_multiplier, .08 + game.LIGHT[index] * .53)

func skies() -> void:
	stage = "weather"
	for index in [1, 2, 3, 4, 0]:
		await tap(KEY_N, 2)
		await frames(10)
		expect(game.chart.mist > 0 and game.weather == index, "天气键应生效一次")
		await frames(48)
		expect(sky_matches(index), "天气、昼夜、灯光和雾幕 " + game.SKIES[index])
		print("SKY ", game.sky.current_state().preset, " lamp=", game.lamp.light_energy)
	for i in 3:
		await tap(KEY_N)
	await frames(60)
	expect(sky_matches(3), "连续 N 后只应保留最后的天气")

func save_load() -> void:
	var expected := snapshot()
	await tap(KEY_F6)
	var data := saved_fields()
	if not expect(game.save_path == save_path and not data.is_empty(), "F6 写入本次独立存档"):
		return
	for key in expected:
		var value = data.get(key)
		if key == "pos":
			expect(value is Vector3 and value.distance_to(expected.pos) < .02, "F6 记录位置")
		elif key in ["target_yaw", "target_pitch"]:
			expect(value is float and is_equal_approx(value, expected[key]), "F6 记录朝向 " + key)
		else:
			expect(value == expected[key], "F6 记录 " + key)
	await tap(KEY_N)
	await travel(KEY_9, true)
	expect(game.site == 8 and game.mode == game.VIEW and game.pos.distance_to(expected.pos) > 100
		and game.weather != expected.weather, "F9 前必须确实离开存档位置并改变天气")
	await travel(KEY_F9, true)
	await frames(40)
	for key in ["mode", "site", "weather", "phase", "meals", "seen"]:
		expect(game.get(key) == expected[key], "F9 恢复 " + key)
	expect(game.pos.distance_to(expected.pos) < .02 and sky_matches(expected.weather), "F9 恢复位置与天气")
	var facing := Basis.from_euler(Vector3(expected.target_pitch, expected.target_yaw, 0))
	expect(is_equal_approx(game.target_pitch, expected.target_pitch)
		and is_equal_approx(game.target_yaw, expected.target_yaw)
		and game.eye.basis.z.distance_to(facing.z) < .001, "F9 恢复实际相机朝向")
	print("SAVE ", stage, " F6 -> N/9 -> F9 pos=", game.pos, " yaw=", game.yaw, " pitch=", game.pitch,
		" mode=", game.mode, " weather=", game.weather, " seen=", game.seen)

func boat() -> void:
	stage = "sail-save"
	await travel(KEY_F, true)
	if not expect(game.mode == game.SAIL and game.pos.distance_to(game.MOORING) < .01, "F 登船"):
		return
	motion([KEY_W])
	await frames(85)
	motion([])
	expect(game.pos.x < game.MOORING.x - 8, "W 驾船离岸")
	await save_load()
	var p: Vector3 = game.pos
	motion([KEY_S])
	await frames(55)
	motion([])
	expect(game.pos.x > p.x + 3 and game.pos.distance_to(game.MOORING) < 34, "读档后可倒船")
	await travel(KEY_F)
	expect(game.mode == game.WALK and game.pos.distance_to(game.DOCK) < .01, "F 系船上岸")

func ground_at_feet() -> Vector3:
	var p: Vector3 = game.pos
	p.y = game.island.floor_height(p)
	return p

func on_floor() -> bool:
	return game.mode == game.WALK and game.pos.is_finite() and game.pos.y >= .04 \
		and not game.island.blocked(game.pos) and ground_at_feet().distance_to(game.pos) < .04

func horizontal(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func blocked_view() -> void:
	stage = "blocked"
	await travel(KEY_1)
	if await drive(Vector3(-16, 30, 40)):
		var p := ground_at_feet()
		expect(p.is_finite() and p.y > .2 and game.island.blocked(p), "H01 闭门应有实体阻挡")
		var before: Vector3 = game.pos
		await tap(KEY_E)
		if game.mode == game.VIEW:
			expect(game.pos.distance_to(before) < .02 and game.chart.toast.contains("无可行走"), "闭门应拒绝落地")
		else:
			expect(on_floor() and horizontal(p, game.pos) < 5 and not game.rooms.runtime_state[H01].open,
				"不能落入闭门，必须就近安置到可走面")
		print("BLOCKED H01 ", before, " -> ", game.pos, " ", game.chart.toast)
	await home()

func tour() -> void:
	for i in 9:
		stage = "view-%d" % (i + 1)
		await tap(KEY_TAB, 2)
		expect(game.chart.help, "Tab 应打开舆图")
		await travel(KEY_1 + i)
		expect(game.mode == game.VIEW and not game.chart.help and game.site == i and game.pos == game.VIEWS[i]
			and game.seen == (1 << (i + 1)) - 1 and game.eye.position.distance_to(game.VIEWS[i]) < .01,
			"数字键观景、镜头及舆图")
		await land(i)
		await home()
	await blocked_view()
	stage = "view-save"
	await travel(KEY_8)
	await save_load()
	await home()
	expect(game.seen == 511 and game.meals == 2 and game.phase == 0, "九区返港后保留舆图与宴席")

func land(index: int) -> void:
	var camera: Vector3 = game.pos
	var point := ground_at_feet()
	var vertical: bool = point.is_finite() and point.y > .2 and not game.island.blocked(point)
	# 严格从默认镜头只按一次 E；不允许飞到别处或补按 E 掩盖失败。
	await tap(KEY_E)
	if not expect(game.mode == game.WALK, "%s 首次 E 未落地 view=%s surface=%s" % [
			game.PORTS[index], camera, point.y]):
		await frames(16)
		await capture("%02d-rejected" % (index + 1))
		return
	await frames(6)
	if index == 5:
		expect(game.pos.distance_to(ARCH_DOCK) < .3, "鲸鸣石门船坞保底落点")
	elif vertical:
		expect(game.pos.distance_to(point) < .03, "有效地面应原位落地")
	else:
		expect(horizontal(camera, game.pos) <= 54, "就近安置不能跨区")
	expect(on_floor() and game.site == index
		and absf(game.eye.position.y - game.pos.y - 1.66) < .04, "E 落地并恢复步行镜头")
	var start: Vector3 = game.pos
	motion([KEY_W])
	await frames(18 if index == 5 else 8)
	motion([])
	await frames(22)
	expect(on_floor() and horizontal(game.pos, start) > .25, "落地后实际迈步并贴地")
	print("LAND ", index + 1, " ", game.PORTS[index], " first_E=true landed=", start,
		" walk=", game.pos, " seen=", game.seen)
	if index == 5:
		var outward: Vector3 = game.pos
		motion([KEY_S])
		await frames(18)
		motion([])
		await frames(22)
		expect(on_floor() and horizontal(start, outward) > 1 and game.pos.distance_to(start) < .12,
			"鲸鸣石门船坞 W 走出、S 退回")
		print("ARCH ", start, " -> ", outward, " -> ", game.pos)
	if index in [5, 7]:
		await capture("%02d-land" % (index + 1))
