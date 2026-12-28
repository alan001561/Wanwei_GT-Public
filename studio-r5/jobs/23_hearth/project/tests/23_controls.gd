extends SceneTree

## 将真实按键、手柄、指触投给演示视口。隔离册名每轮唯一。
const Visit = preload("res://demo/23_visit.tscn")
const Slot = preload("res://demo/23_slot.gd")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
var visit
var r
var failures := PackedStringArray()
var checks := 0
var series_key := ""

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		printerr("23 拒绝启动，需无窗口与隔离档参数。")
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, where: String) -> bool:
	checks += 1
	if not ok:
		failures.append(where)
		if failures.size() < 18:
			print("23 失败　", where)
	return ok

func _key(code: int, down: bool, joy := false) -> void:
	if joy:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = down
		root.push_input(e, true)
	else:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)

func _tap(code: int, joy := false) -> void:
	_key(code, true, joy)
	_key(code, false, joy)

func _touch(index: int, position: Vector2, down := true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = position
	e.pressed = down
	root.push_input(e, true)

func _drag(index: int, position: Vector2, delta: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = position
	e.relative = delta
	root.push_input(e, true)

func _at(point: Vector3) -> void:
	visit.p = point
	visit._set_pose()
	visit._update_hint()

func _controls() -> void:
	var before: Vector3 = visit.p
	var yaw: float = visit.yaw
	var left := Vector2(126, 410)
	var right := Vector2(983, 417)
	_touch(3, left)
	_touch(5, left + Vector2.RIGHT * 60.0)
	_touch(9, right)
	_drag(3, left + Vector2.UP * 67, Vector2.UP * 67)
	_drag(9, right + Vector2.RIGHT * 20, Vector2.RIGHT * 20)
	visit._physics_process(.05)
	_check(visit.touch_walk == 3 and visit.touch_look == 9 and visit.p != before and visit.yaw != yaw, "三指中第一个移动，第二个左指不抢右指视角")
	_touch(5, left, false)
	_check(visit.touch_walk == 3 and visit.touch_look == 9, "额外触点离开不应解除有效指针")
	_key(KEY_W, true)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	root.push_input(mouse, true)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(7, 4)
	yaw = visit.yaw
	root.push_input(motion, true)
	_check(visit.yaw != yaw and visit.keys.has(KEY_W) and visit.mouse_drag, "按键及鼠标拖拽")
	before = visit.p
	yaw = visit.yaw
	visit.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_drag(9, right, Vector2.LEFT * 14)
	_tap(KEY_H)
	visit._physics_process(.1)
	_check(visit.p == before and visit.yaw == yaw and not visit.active and not r.audio.focused and visit.overlay == "", "失焦后仍有输入或演示声音")
	visit.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	visit._physics_process(.05)
	_check(visit.p == before and visit.active and r.audio.focused and visit.keys.is_empty() and not visit.mouse_drag \
			and visit.touch_look == -1 and visit.touch_walk == -1 and visit.touch_stick == Vector2.ZERO and visit.pad_neutral, "复焦遗留旧输入")
	_at(visit.START)
	_tap(JOY_BUTTON_DPAD_LEFT, true)
	_tap(JOY_BUTTON_RIGHT_SHOULDER, true)
	_check(visit.story_page and visit.selection == 1, "手柄翻阅旧事")
	_tap(JOY_BUTTON_A, true)
	_check(visit.overlay == "" and visit.tracking == 1 and visit.route_to == "23_hearth_story_01", "手柄寻访")
	_tap(KEY_V)
	_tap(KEY_Q)
	_tap(KEY_ENTER)
	_check(visit.tracking == 0 and visit.route_to == "23_hearth_story_00", "键盘改选旧事")
	_at(Walk.vec(r.by_id[visit.route_to].position))
	_tap(KEY_E)
	_check(visit.reading == 0 and visit.tracking == -1 and r.snapshot().stories == 1, "进入案前近看")
	_tap(KEY_H)
	_tap(KEY_G)
	_check(r.snapshot().pantry == 0 and visit.overlay == "help", "手记内误取礼")
	_tap(KEY_ESCAPE)
	_tap(JOY_BUTTON_DPAD_RIGHT, true)
	_tap(KEY_G)
	_check(r.snapshot().pantry == 1 and visit.reading == -1 and not r.gallery.offers[0].visible, "手柄收礼及键盘连按")
	print("23 输入　键鼠、三指、失焦复焦、手柄选故事及领物　累计异常 ", failures.size())

func _navigation() -> void:
	var paths = visit.paths
	var broken := 0
	for pair in paths.paths:
		for direction in [0, 1]:
			var a: Vector3 = pair[direction]
			var b: Vector3 = pair[1 - direction]
			var point: Vector3 = r.walker.step(a, b-a, false)
			if point.distance_to(b) > .015 or r.blocked(point):
				_check(false, "导行不能直走 %s → %s 实到 %s" % [a, b, point])
				broken += 1
	var found := 0
	for site in r.atlas.sites:
		var path: PackedVector3Array = paths.route(visit.START, site.id, r.walker)
		if _check(path.size() > 0 and path[0] == visit.START and r.closest(path[-1]).get("id") == site.id, "出生点无法导航到 " + str(site.id)):
			found += 1
	_check(found == 59 and paths.hints.size() == 59, "可导航目标数")
	_check(paths.route(visit.START, "23_hearth_unknown", r.walker).is_empty(), "错误目标仍有路线")
	print("23 导行　%d 个节点　%d 条边双向查阻挡　不通 %d　出生点到实际交互 %d/59" % [paths.nodes.size(), paths.paths.size(), broken, found])
	for i in range(4):
		_at(visit.START)
		_tap(KEY_TAB)
		if not visit.map_far():
			_tap(KEY_Z)
		var port: Dictionary = r.atlas.ports[i]
		var id: String = "23_hearth_end_" + str(port.id)
		if i == 0:
			_tap(JOY_BUTTON_A, true)
		elif i == 1:
			_tap(KEY_F)
			_tap(KEY_ENTER)
		else:
			_tap(KEY_1 + i)
		var destination := Walk.vec(port.position) - Walk.vec(port.normal) * 10
		_check(visit.route_to == id and visit.overlay == "" and visit.destination == destination and visit.pointer != visit.p, "外口选路 " + id)
		var route: PackedVector3Array = paths.route(visit.p, id, r.walker)
		if not _check(not route.is_empty() and route[-1] == destination, "终点超出十米停车线 " + id):
			continue
		var knots := 0
		for j in range(0, route.size()-1, 9):
			var point: Vector3 = route[j]
			var next: Vector3 = paths.guide(point, id, r.walker)
			if not _check(next != point and r.walker.step(point, next-point, false).distance_to(next) < .032, "金线穿墙或原地调头 " + str(point)):
				break
			knots += 1
		_at(destination)
		_tap(KEY_E)
		_check(visit.route_to == "23_hearth_return" and visit.destination == visit.RETURN and visit.pointer != destination and r.walker.opened[port.id] == false, "闭闩返程引导 " + id)
		_tap(KEY_C)
		var facing: Vector3 = Basis(Vector3.UP, visit.yaw) * Vector3.FORWARD
		_check(facing.dot(Walk.vec(port.normal)) < -.99, "终点回头方向 " + id)
		print("23 山路　%s　导行抽样 %d　交互后指引　%s" % [port.id, knots, visit.route_to])
	_at(visit.START)
	_tap(KEY_T)
	_check(visit.trail_target == "", "取消返程指引")
	_tap(KEY_TAB)
	_tap(KEY_Z)
	_tap(KEY_TAB)

func _books() -> void:
	var slot = visit.slot
	_check(slot.folder == Slot.TEST and slot.read(r).is_empty() and slot.error == "尚无本地档", "缺档隔离")
	_at(Walk.vec(r.meal_at.position))
	_tap(KEY_E)
	r.advance(1.21)
	_tap(KEY_F5)
	var saved_heat: float = r.snapshot().heat
	_check(r.snapshot().phase == "simmer" and saved_heat == 1.21 and slot.serial == 0, "第一册火候")
	r.advance(1.64)
	_at(Walk.vec(r.atlas.seats[18].approach))
	_tap(KEY_E)
	r.advance(.16)
	_check(r.gallery.rise > 0 and visit.seat == 18, "入席出锅动画")
	var retained: Dictionary = r.snapshot()
	var plate := Walk.vec(r.atlas.seats[18].serving)
	var old: String = slot.slot
	_tap(KEY_H)
	_tap(KEY_J)
	_check(visit.overlay == "" and visit.p == visit.START and r.snapshot().pantry == 0 and r.snapshot().stories == 0 and visit.seat == -1 and visit.slot.slot != old, "新册从接引台出发")
	var second: String = visit.slot.slot
	var reader := Slot.new()
	reader.resume_series(true, series_key)
	_check(reader.slot == second and reader.read(r).hearth.pantry == 0, "重启读取另开旅笺")
	var at := Vector3(-32, -228, 111)
	_at(at)
	_tap(KEY_N)
	_tap(KEY_H)
	_tap(KEY_K)
	_check(visit.slot.slot == old and r.snapshot() == retained and visit.seat == 18 and r.gallery.serving.visible, "换回原席")
	_check(r.gallery.rise == 0 and r.gallery.serving.position == plate and r.gallery.serving.rotation == Vector3.ZERO, "读档应恢复定态菜，不应重放上一册入席")
	reader.resume_series(true, series_key)
	_check(reader.slot == old and reader.read(r).hearth.seat == 18, "续读指针换回第一册")
	_tap(KEY_K)
	_check(visit.slot.slot == second and visit.p == at and visit.seat == -1 and r.night == 0, "换册前末次脚点和明暗未保存")
	_tap(KEY_K)
	_tap(KEY_ESCAPE)
	_tap(KEY_R)
	_tap(KEY_R)
	_tap(KEY_F5)
	_check(visit.slot.slot == old and r.table.packed() == 1, "换回后连按打包")
	_check(not reader.save(r, visit.p, visit.yaw, visit.pitch), "滞后的旧读者覆盖了最新册")
	var reloaded := Slot.new()
	reloaded.resume_series(true, series_key)
	var latest := reloaded.read(r)
	if _check(not latest.is_empty(), "不能重新读取最新册"):
		_check(int(latest.hearth.made) == 1 and int(latest.n) == visit.slot.serial, "重读打包收据或版本有误")
		var legacy := Slot.new()
		legacy.configure(true,series_key+"_legacy")
		var v5 := latest.duplicate(true)
		v5.erase("mix")
		var plain := FileAccess.open(legacy.path(0),FileAccess.WRITE)
		plain.store_string(Slot.envelope(v5))
		plain.close()
		_check(legacy.read(r) == v5, "旧版缺少分路字段不应拒读")
		var tampered := latest.duplicate(true)
		tampered.n += 1
		tampered.mix = [0.5,2.0,0.2,false]
		plain = FileAccess.open(legacy.path(1),FileAccess.WRITE)
		plain.store_string(Slot.envelope(tampered))
		plain.close()
		_check(legacy.read(r) == v5 and " ".join(legacy.diagnostics).contains("23_visit.mix"), "分路越界未定位并回退旧册")
	_tap(KEY_H)
	var levels: Vector3 = r.audio.volumes
	var choice: int = r.snapshot().choice
	_tap(KEY_1)
	_check(r.audio.volumes.x != levels.x and r.audio.volumes.y == levels.y and r.audio.volumes.z == levels.z, "手记环境分路串音")
	_tap(JOY_BUTTON_DPAD_UP,true)
	_tap(KEY_3)
	_tap(KEY_M)
	var chosen: Vector3 = r.audio.volumes
	_check(chosen.y != levels.y and chosen.z != levels.z and choice == r.snapshot().choice and not r.audio.enabled, "手记动作、音乐分路影响选菜或静音")
	_tap(KEY_F5)
	_tap(KEY_M)
	_tap(KEY_1)
	_tap(KEY_F9)
	_check(chosen == r.audio.volumes and not r.audio.enabled and r.table.packed()==1, "音量静音或打包收据未恢复")
	_tap(KEY_M)
	_tap(KEY_ESCAPE)
	print("23 混音手记　三路独立调整、总静音和读档　旧册兼容及越界回退　累计异常 ",failures.size())
	var damaged := Slot.new()
	damaged.resume_series(true, series_key + "_fault")
	var pointer := damaged.folder + "/" + damaged.series + ".index23"
	var file := FileAccess.open(pointer, FileAccess.WRITE)
	file.store_string(second)
	file.close()
	damaged.resume_series(true, series_key + "_fault")
	_check(damaged.slot == damaged.series and damaged.read(r).is_empty(), "损坏指针跨册读取")
	for i in range(2):
		var f := FileAccess.open(damaged.path(i), FileAccess.WRITE)
		f.store_string("损坏副本" + str(i))
		f.close()
	_check(damaged.read(r).is_empty() and damaged.diagnostics.size() == 2 and not damaged.save(r, visit.p, visit.yaw, visit.pitch), "两册损坏仍自动写档")
	_check(FileAccess.get_file_as_string(damaged.path(0)) == "损坏副本0" and FileAccess.get_file_as_string(damaged.path(1)) == "损坏副本1", "改写了双坏档")
	_check(not visit.slot.save(r, Vector3(500, -120, 600), 0, 0), "无地坪处写档")
	print("23 旅笺　缺档、火中保存、另开、换册、续读、保席、防重、旧读者、串册指针、双坏档及非法脚点　累计异常 ", failures.size())

func _run() -> void:
	visit = Visit.instantiate()
	visit.get_node("H23_Wanzao").low = true
	root.add_child(visit)
	visit.set_physics_process(false)
	r = visit.region
	series_key = "controls_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	visit.slot.resume_series(true, series_key)
	await physics_frame
	await physics_frame
	if _check(visit.test_mode and r.initialized and r.low and visit.slot.folder == Slot.TEST, "隔离演示未就绪"):
		_controls()
		_navigation()
		_books()
	print("23 操作结果　检查 %d　异常 %d　模拟输入，不含实体设备" % [checks, failures.size()])
	visit.queue_free()
	await process_frame
	quit(0 if failures.is_empty() and checks > 100 else 1)
