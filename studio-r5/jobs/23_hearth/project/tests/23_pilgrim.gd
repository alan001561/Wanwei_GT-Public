extends SceneTree

## 一名初来客只按键，不依赖室内、宿主或邻区。位置、朝向、账本均由演示处理。
const Visit = preload("res://demo/23_visit.tscn")
const STEP := 1.0 / 60.0
var v
var r
var frames := 0
var meters := 0.0
var max_step := 0.0
var max_camera := 0.0
var rays := 0
var meals := 0
var camera := 0
var errors := 0
var crops := {}
var sampled := {}
var completed := 0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_run")

func _key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event,true)

func _tap(code: int) -> void:
	_key(code,true)
	_key(code,false)

func _fail(why: String) -> bool:
	print("23 来客中止　",why,"　帧 ",frames,"　脚点 ",v.p,"　下一点 ",v.pointer,"　目标 ",v.route_to,"　近处 ",v.context.get("id"),"　阶段 ",r.table.ledger.phase)
	errors += 1
	return false

func _tick(count := 1) -> bool:
	for i in range(count):
		var was: Vector3 = v.p
		var eye: Vector3 = v.cam.position
		v._physics_process(STEP)
		var walked := was.distance_to(v.p)
		var speed := eye.distance_to(v.cam.position)
		meters += walked
		max_step = maxf(max_step,walked)
		max_camera = maxf(max_camera,speed)
		frames += 1
		if v.cam.get_instance_id() != camera or not v.cam.current or not v.cam.position.is_finite():
			return _fail("相机丢失")
		var stride_limit := .206 if maxf(absf(was.x),absf(was.z)) > 183 else .156
		if walked > stride_limit or r.blocked(v.p) or absf(r.floor_height(v.p)-v.p.y) > .001:
			return _fail("脚点跳变、阻挡或悬空")
		if frames%6 == 0:
			rays += 1
			var query := PhysicsRayQueryParameters3D.create(v.aim,v.cam.position,1)
			var hit: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				return _fail("镜头穿过物理面 " + str(hit.position))
		if not g_ok():
			return _fail("资源载入错误")
	return true

func g_ok() -> bool:
	return r.gallery.bad_groups.is_empty() and v.slot.folder == "res://.h23_test"

func _follow(kind: String, budget := 4200) -> bool:
	if v.overlay != "" or not r.by_id.has(v.route_to) or r.by_id[v.route_to].kind != kind:
		return _fail("未获得 " + kind + " 的旅图指引")
	var near := false
	var idle := 0
	_key(KEY_W,true)
	var sprint := false
	for i in range(budget):
		var distance: float = v.p.distance_to(v.destination)
		var same: bool = v.context.get("id") == v.route_to
		if same and distance < .82:
			near = true
			break
		if sprint != (distance > 6.0):
			sprint = not sprint
			_key(KEY_SHIFT,sprint)
		if i%6 == 0:
			_tap(KEY_C)
		var old: Vector3 = v.p
		if not _tick():
			return false
		idle = idle + 1 if v.p.distance_to(old)<.008 else 0
		if idle >= 50:
			return _fail("沿指引无法前进")
	_key(KEY_W,false)
	_key(KEY_SHIFT,false)
	if not near:
		return _fail("超时未达 " + kind)
	if not _tick(16):
		return false
	if v.context.get("kind") != kind or v.context.get("id") != v.route_to:
		return _fail("松手后未命中指引中的交互点")
	return true

func _journey() -> bool:
	if not v.test_mode or v.p != v.START or not r.initialized or not v.slot.read(r).is_empty():
		return _fail("起步不在空白隔离册")
	for i in range(8):
		var start := meters
		_tap(KEY_1+i)
		var takes := 0
		while r.table.missing(i) != "" and takes < 3:
			if not _follow("harvest"):
				return false
			var id: String = v.context.id
			var ingredient: int = v.context.item
			_tap(KEY_E)
			if crops.has(id) or r.gallery.samples[ingredient].visible:
				return _fail("食材重复或未取走")
			crops[id] = true
			takes += 1
		if not _follow("stove"):
			return false
		_tap(KEY_E)
		if r.snapshot().phase != "simmer" or not _tick(65):
			return _fail("未能开始煨煮")
		if v.aim_weight < .99 or not r.gallery.cookware.broth.visible or v.cam.position.distance_to(r.gallery.cauldron)>2.8:
			return _fail("灶前未进入近看")
		if not _tick(151) or r.snapshot().phase != "ready":
			return _fail("未能出锅")
		if not _follow("seat"):
			return false
		_tap(KEY_E)
		if not _tick(49) or v.seat < 0 or r.snapshot().phase != "feast":
			return _fail("长席不能入座")
		var seat: int = v.seat
		_tap(KEY_R)
		_tap(KEY_R)
		if r.table.packed() != (1<<i) or v.seat >= 0:
			return _fail("打包数量错误")
		if not _follow("home_table"):
			return false
		_tap(KEY_E)
		_tap(KEY_E)
		if not _tick(52) or r.snapshot().shared != (1<<(i+1))-1 or r.table.packed() != 0 or not r.gallery.returns[i].visible:
			return _fail("接引台留菜失败")
		meals += 1
		sampled[i] = r.snapshot().stamp
		print("23 来客　%s　新采 %d　席 %02d　留灯 %d　走 %.3f 米" % [r.atlas.recipes[i].name,takes,seat,meals,meters-start])
	if crops.size() != 8 or r.snapshot().stories != 0 or r.snapshot().pantry != 255 or sampled.size() != 8:
		return _fail("八摊或自由采集未完成")
	if not _follow("return"):
		return false
	_tap(KEY_E)
	if v.overlay != "finished" or v.slot.active == "" or completed != 1:
		return _fail("按键存退失败")
	var saved: Dictionary = r.snapshot()
	var stop: Vector3 = v.p
	_tap(KEY_ENTER)
	_tap(KEY_F9)
	if r.snapshot() != saved or stop.distance_to(v.p) > .001 or v.overlay != "" or not r.gallery.gift.visible:
		return _fail("保存后按键重读不符")
	return true

func _run() -> void:
	v = Visit.instantiate()
	v.get_node("H23_Wanzao").low = true
	root.add_child(v)
	v.set_physics_process(false)
	r = v.region
	camera = v.cam.get_instance_id()
	r.journey_end.connect(func(): completed += 1)
	await physics_frame
	await physics_frame
	var ok := _journey()
	print("23 来客结果　按键采集 %d/8　开宴留菜 %d/8　存退 %d　异常 %d　%s" % [crops.size(),meals,completed,errors,"本脚本通过" if ok else "后续未跑"])
	print("23 物理步进　%d 次　%.3f 米（含重走，未计外路）　最大步长 %.4f 米　相邻镜位最大 %.4f 米　射线 %d　无窗口模拟非实际帧率" % [frames,meters,max_step,max_camera,rays])
	v.queue_free()
	await process_frame
	quit(0 if ok and errors == 0 and meals == 8 and completed == 1 else 1)
