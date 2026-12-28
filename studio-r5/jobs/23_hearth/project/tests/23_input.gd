extends SceneTree

## 只检查开宴时打包键的作用范围。通过视口投递成对的按下和抬起事件。
## 单个低配场景、无导入、无档案写入。详见 sources/research/23_R5_input_prompt.md。
const Visit = preload("res://demo/23_visit.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const CHAIR := 15
var visit
var region
var errors := PackedStringArray()
var revisions := 0
var pack_events := 0
var protected_cases := 0
var positive_cases := 0
var repeat_cases := 0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		printerr("23 拒绝运行，请用 --headless 并在 -- 后提供 --test-isolation。")
		quit(2)
		return
	call_deferred("_start")

func _check(ok: bool, note: String) -> bool:
	if not ok:
		errors.append(note)
		print("23 失败　", note)
	return ok

func _tap(key: int, joy := false) -> void:
	for down in [true, false]:
		if joy:
			var j := InputEventJoypadButton.new()
			j.device = 0
			j.button_index = key
			j.pressed = down
			root.push_input(j, true)
		else:
			var k := InputEventKey.new()
			k.physical_keycode = key
			k.pressed = down
			root.push_input(k, true)

func _position_at(point: Vector3, key: String) -> bool:
	if not _check(not region.blocked(point), key + " 没有安全地坪"):
		return false
	visit.p = point
	visit._set_pose()
	return _check(region.closest(visit.p).get("id") == key, key + " 未命中实际交互点")

func _arrange() -> bool:
	if not _check(visit.test_mode and region.initialized and region.low, "隔离低配场景未就绪"):
		return false
	if not _position_at(Walk.vec(region.by_id["23_hearth_crop_0"].position),"23_hearth_crop_0"):
		return false
	_tap(KEY_E)
	if not _check(region.snapshot().pantry == 1,"取藕按键没有到达演示层"):
		return false
	if not _position_at(Walk.vec(region.meal_at.position),"23_hearth_cook"):
		return false
	_tap(KEY_E)
	region.advance(region.table.FIRE_TIME + .01)
	if not _check(region.snapshot().phase == "ready","铜灶没有出锅"):
		return false
	if not _position_at(Walk.vec(region.atlas.seats[CHAIR].approach),"23_hearth_seat_%02d" % CHAIR):
		return false
	_tap(KEY_E)
	return _check(visit.seat == CHAIR and region.snapshot().phase == "feast" and region.table.packed() == 0 and region.gallery.serving.visible, "没有进入未打包的长席")

func _case(initial: Dictionary, menu: String, joy: bool) -> void:
	# 每列从同一份真实入席快照开始，前一列的误打包不会掩盖后续失败。
	region.restore(initial)
	visit._set_pose()
	var open_key := KEY_TAB if menu == "map" else KEY_H
	var pack_key: int = JOY_BUTTON_Y if joy else KEY_R
	var label := ("旅图" if menu == "map" else "手记") + (" / 手柄 Y" if joy else " / 键盘 R")
	_tap(open_key)
	if not _check(visit.overlay == menu and region.snapshot() == initial, label + " 打开界面异常"):
		return
	var before: Dictionary = region.snapshot()
	var pose: Transform3D = visit.socket.transform
	var dish: Transform3D = region.gallery.serving.transform
	var mesh: Mesh = region.gallery.serving.mesh
	var prior := revisions
	var audio := pack_events
	_tap(pack_key,joy)
	var after: Dictionary = region.snapshot()
	var intact: bool = (visit.overlay == menu and before == after and visit.seat == CHAIR
			and visit.socket.transform == pose and region.gallery.serving.visible
			and region.gallery.serving.mesh == mesh and region.gallery.serving.transform == dish
			and region.table.packed() == 0 and revisions == prior and pack_events == audio)
	var details := "%s　菜单中 phase=%s seat=%d packed=%d 修订=%d 打包事件=%d" % [
		label,after.phase,after.seat,region.table.packed(),revisions-prior,pack_events-audio]
	if _check(intact,details):
		protected_cases += 1
		print("23 保席　",details)
	# 允许原有的旅图换菜与手记静音，并复原。禁止用吞掉整页输入的办法通过。
	if menu == "map":
		_tap(KEY_F)
		_check(region.snapshot().choice == 1 and visit.overlay == menu, label + " 旅图选菜被禁用")
		_tap(KEY_Q)
	else:
		var old: bool = region.audio.enabled
		_tap(KEY_M)
		_check(region.audio.enabled != old and visit.overlay == menu, label + " 手记声音开关被禁用")
		_tap(KEY_M)
	_tap(open_key)
	if not _check(visit.overlay.is_empty(),label + " 菜单未关闭"):
		return
	if not intact:
		region.restore(initial)
		visit._set_pose()
	else:
		_check(region.snapshot() == initial,label + " 关页后账本变化")
	prior = revisions
	audio = pack_events
	_tap(pack_key,joy)
	var receipt: Dictionary = region.snapshot()
	var once: bool = (receipt.phase == "idle" and receipt.seat == -1 and visit.seat == -1
			and receipt.made == 1 and receipt.shared == 0 and region.table.packed() == 1
			and receipt.stamp == initial.stamp+1 and not region.gallery.serving.visible
			and revisions == prior+1 and pack_events == audio+1)
	if _check(once,label + " 关页后未正常打包一份"):
		positive_cases += 1
	for i in range(3):
		_tap(pack_key,joy)
	if _check(region.snapshot() == receipt and revisions == prior+1 and pack_events == audio+1,label + " 连按重复结算"):
		repeat_cases += 1

func _start() -> void:
	visit = Visit.instantiate()
	visit.get_node("H23_Wanzao").low = true
	root.add_child(visit)
	visit.set_physics_process(false)
	region = visit.region
	region.revised.connect(func(): revisions += 1)
	region.event.connect(func(_line, key):
		if key == "pack":
			pack_events += 1)
	await physics_frame
	if _arrange():
		var initial: Dictionary = region.snapshot()
		for menu in ["map","help"]:
			for joy in [false,true]:
				_case(initial,menu,joy)
	_check(visit.slot.serial == -1 and visit.slot.active.is_empty(), "输入回归意外存读档")
	print("23 回归　菜单保席 %d/4　关页打包 %d/4　连按防重 %d/4　失败 %d　Godot 静态内存峰值 %.1f MiB" % [
		protected_cases,positive_cases,repeat_cases,errors.size(),OS.get_static_memory_peak_usage()/1048576.0])
	visit.queue_free()
	await process_frame
	quit(0 if errors.is_empty() and protected_cases == 4 and positive_cases == 4 and repeat_cases == 4 else 1)
