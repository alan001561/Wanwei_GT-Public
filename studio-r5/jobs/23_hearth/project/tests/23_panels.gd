extends SceneTree

## 测试真实手记控件的可点击矩形和翻页分发。只使用画布逻辑，不截屏。
const Demo = preload("res://demo/23_visit.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
var v
var hud
var failures := 0
var pages := 0
var buttons := 0
var presses := 0
var actions := []
var sizes := [Vector2(1440,810),Vector2(1920,810),Vector2(1440,1080)]

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_start")

func _check(value: bool, tag: String) -> bool:
	if not value:
		failures += 1
		if failures < 14:
			print("23 画布异常　",tag)
	return value

func _layout(page: String, keys: Array) -> bool:
	hud.queue_redraw()
	await process_frame
	await process_frame
	var valid := Rect2(Vector2.ZERO,hud.size)
	if not _check(hud.hits.size() > 0, page + " 没有收到画布重绘"):
		return false
	for id in keys:
		if not _check(hud.hits.has(id),page + " 缺控件 " + id):
			return false
	var seen := []
	for id in hud.hits:
		var rect: Rect2 = hud.hits[id]
		_check(valid.encloses(rect) and rect.size.x > 34 and rect.size.y > 34, page+" 按钮超出画布或过小 " + str(id) + str(rect))
		_check(hud.hit(rect.get_center()) == id, page + " 误点 " + str(id))
		for other in seen:
			_check(not rect.intersects(hud.hits[other]),page+" 控件交叠 "+str(id)+" 与 "+str(other))
		seen.append(id)
		buttons += 1
	pages += 1
	return true

func _press(id: String, touch := true) -> void:
	if not _check(hud.hits.has(id), "无法投递至 " + id):
		return
	var point: Vector2 = hud.hits[id].get_center()
	for down in [true,false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = point
			finger.index = 3
			finger.pressed = down
			root.push_input(finger, true)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.position = point
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = down
			root.push_input(mouse, true)
	presses += 1
	actions.append(id)

func _at(p: Vector3) -> void:
	v.p = p
	v._set_pose()
	v._update_hint()

func _trial(size: Vector2) -> bool:
	hud.size = size
	actions.clear()
	v.region.new_visit()
	_at(v.START)
	v.touch = true
	v._open("")
	v.zoom_map = false
	v.tracking = -1
	v.trail_target = ""
	v._update_hint()
	var start := pages
	if not await _layout("游览",["help","next","map"]):
		return false
	_press("help")
	if not await _layout("手记",["volume_0","volume_1","volume_2","night","detail","mute","save","load","fresh","switch","map","back"]):
		return false
	var before: Vector3 = v.region.audio.volumes
	_press("volume_0",false)
	_check(v.region.audio.volumes.x != before.x and v.region.audio.volumes.y == before.y,"鼠标分路调节")
	_press("map")
	if not await _layout("城内旅图",["recipe_0","recipe_7","home","stories","map","zoom"]):
		return false
	_press("recipe_7")
	_check(v.region.snapshot().choice == 7,"触屏选菜")
	_press("stories")
	if not await _layout("四坊旧事",["tale_0","tale_11","follow","stories","map"]):
		return false
	_press("tale_11",false)
	_press("follow")
	_check(v.tracking == 11 and v.route_to == "23_hearth_story_11" and v.overlay == "","触屏指引")
	if not await _layout("寻访",["map"]):
		return false
	_press("map")
	if not await _layout("切换前",["zoom"]):
		return false
	_press("zoom")
	if not await _layout("山腹旅图",["port_0","port_1","port_2","port_3","home","zoom"]):
		return false
	_press("port_3")
	_check(v.route_to == "23_hearth_end_D23_28" and v.overlay == "", "触屏山路")
	v.pick(0)
	_at(Walk.vec(v.region.by_id["23_hearth_story_00"].position))
	if not await _layout("桨案",["act"]):
		return false
	_press("act")
	if not await _layout("案上收礼",["act","gift"]):
		return false
	_press("gift")
	_check(v.region.snapshot().pantry == 1, "触屏未能收礼")
	_at(Walk.vec(v.region.meal_at.position))
	if not await _layout("开灶",["act"]):
		return false
	_press("act")
	v.region.advance(3.3)
	_at(Walk.vec(v.region.atlas.seats[15].approach))
	if not await _layout("入席",["act"]):
		return false
	_press("act")
	if not await _layout("打包",["pack","rise"]):
		return false
	_press("pack")
	_check(v.region.table.packed() == 1 and v.seat == -1,"触屏打包或离席")
	v._open("finished")
	if not await _layout("已存",["accept","back"]):
		return false
	_press("accept")
	_check(actions == ["help","volume_0","map","recipe_7","stories","tale_11","follow","map","zoom","port_3","act","gift","act","act","pack","accept"], "翻页或交互按钮顺序不完整")
	_check(v.overlay == "" and v.touch_walk == -1 and v.touch_look == -1 and v.touch_stick == Vector2.ZERO, "收页后触点未清")
	print("23 画布　",size,"　记录 ",pages-start," 个页面　累计异常 ",failures)
	return true

func _start() -> void:
	v = Demo.instantiate()
	v.get_node("H23_Wanzao").low = true
	root.add_child(v)
	v.set_physics_process(false)
	hud = v.hud
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	await process_frame
	for size in sizes:
		if not await _trial(size):
			break
	_check(v.test_mode and v.slot.serial == -1 and v.slot.active.is_empty(), "画布异常写档")
	_check(pages == 13*sizes.size() and buttons > 200 and presses == 16*sizes.size(), "操控覆盖不全")
	print("23 画布结果　页次 %d　控件 %d　投递 %d　异常 %d　未评像素、字体和手机实机" % [pages, buttons, presses, failures])
	v.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
