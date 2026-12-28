extends Node3D

const Slot = preload("res://demo/23_slot.gd")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Paths = preload("res://demo/23_paths.gd")
const Lens = preload("res://demo/23_lens.gd")
const START := Vector3(-32,-228,116)
const RETURN := Vector3(-32,-228,124)
const OPEN_PITCH := -.085
@onready var region = $H23_Wanzao
@onready var cam: Camera3D = $Camera3D
@onready var hud = $Paper/Journal
@onready var socket: Node3D = $VisitorSocket
var slot := Slot.new()
var p := START
var yaw := 0.0
var pitch := OPEN_PITCH
var zoom := 4.82
var distance := 4.82
var speed := Vector3.ZERO
var seat := -1
var step_distance := 0.0
var visitor: Node3D
var toast := ""
var ttl := 0.0
var overlay := ""
var touch := false
var touch_look := -1
var touch_walk := -1
var touch_start := Vector2.ZERO
var touch_stick := Vector2.ZERO
var mouse_drag := false
var active := true
var forced_stop := false
var keys := {}
var pad := -1
var pad_neutral := true
var test_mode := false
var sphere := SphereShape3D.new()
var lens := Lens.new()
var context := {}
var aim := Vector3.ZERO
var elapsed := 0.0
var hud_timer := 0.0
var initial := true
var trail_name := ""
var pointer := Vector3.ZERO
var target := ""
var zoom_map := false
var trail_pick := 0
var trail_target := ""
var title_timer := 4.8
var need_save := false
var advance_time := true
var paths := Paths.new()
var tracking := -1
var reading := -1
var reading_time := 0.0
var aim_weight := 0.0
var subject := Vector3.ZERO
var view_from := START
var frame_pitch := .38
var frame_distance := 2.65
var rig_yaw := 0.0
var rig_pitch := OPEN_PITCH
var next_stop := ""
var route_to := ""
var destination := START
var story_page := false
var selection := 0
var gallery_names := []

func _ready() -> void:
	if not region.initialized:
		push_error("23 演示无法装入本区")
		return
	test_mode = "--test-isolation" in OS.get_cmdline_user_args()
	touch = DisplayServer.is_touchscreen_available()
	if test_mode:
		slot.configure(true, "demo_check_" + str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec()))
	else:
		slot.resume_series(false, "guest")
	paths.setup(region.atlas)
	for house in region.atlas.buildings:
		if house.inside:
			gallery_names.append(house.name)
	region.event.connect(_event)
	region.revised.connect(func(): need_save = true)
	region.journey_end.connect(_complete)
	sphere.radius = .167
	hud.host = self
	region.replay_lock = true
	_lighting()
	if not test_mode and not "--new" in OS.get_cmdline_user_args():
		_load(false)
	elif "--new" in OS.get_cmdline_user_args():
		_fresh()
	_set_pose()
	_update_hint()
	_camera(.1,true)
	print("23 独立演示已就绪 | ", Engine.get_version_info().string, " | ", DisplayServer.get_name(), " | ", AudioServer.get_driver_name(), " | 起点 ",p)

func install_visitor(body: Node3D) -> bool:
	# 仅接收宿主已获准、未挂接的人体场景。坐姿原点为凳面，行走原点为足底。
	if not is_instance_valid(body) or body.get_parent() != null or is_instance_valid(visitor):
		return false
	visitor = body
	socket.add_child(visitor)
	_set_pose()
	return true

func remove_visitor() -> Node3D:
	var guest := visitor
	if is_instance_valid(guest):
		socket.remove_child(guest)
	visitor = null
	return guest

func _set_pose() -> void:
	seat = int(region.table.ledger.seat)
	if seat >= 0:
		var data: Dictionary = region.atlas.seats[seat]
		p = Walk.vec(data.approach)
		socket.position = Walk.vec(data.position)
		# 移动时外接模型以 -Z 为正脸。由真正的上菜点求朝向，席位两边都朝桌内。
		var to_plate := Walk.vec(data.serving) - socket.position
		socket.rotation.y = atan2(-to_plate.x, -to_plate.z)
		speed = Vector3.ZERO
	else:
		socket.position = p
	region.set_focus(p)
	_notify_body()

func _notify_body() -> void:
	if is_instance_valid(visitor) and visitor.has_method("sync_hearth_guest"):
		visitor.call("sync_hearth_guest", "seated" if seat >= 0 else "walk" if speed.length()>.17 else "idle", speed.length(), region.table.ledger.phase)

func _event(line: String, _voice: String) -> void:
	_say(line)

func _say(message: String, seconds := 3.75) -> void:
	toast = message
	ttl = seconds
	hud.queue_redraw()

func _complete() -> void:
	if save_visit(false):
		_open("finished")

func save_visit(announce := true) -> bool:
	var ok := slot.save(region,p,yaw,pitch)
	if not ok:
		_say(slot.error)
	elif announce:
		_say("旅笺已收好　·　" + district())
	if ok:
		need_save = false
	return ok

func _load(announce := true) -> void:
	var result := slot.read(region)
	if result.is_empty():
		if announce or not slot.diagnostics.is_empty():
			_say(slot.error)
		return
	region.restore(result.hearth)
	if not region.last_error.is_empty():
		_say(region.last_error)
		return
	p = Walk.vec(result.position)
	tracking = -1
	trail_target = ""
	reading = -1
	reading_time = 0
	aim_weight = 0
	step_distance = 0
	yaw = float(result.yaw)
	pitch = clampf(result.pitch, -.43,1.19)
	region.set_night(result.night)
	region.set_low_detail(result.low)
	if result.has("mix"):
		region.audio.set_levels(result.mix[0],result.mix[1],result.mix[2])
		region.audio.mute(not result.mix[3])
	_lighting()
	_clear_inputs()
	_set_pose()
	if seat == -1:
		socket.rotation.y = yaw
	_camera(.01,true)
	need_save = false
	_update_hint()
	_say("已回到上一次停步处。" if slot.diagnostics.is_empty() else "已恢复上一册　" + slot.diagnostics[0])

func _fresh() -> void:
	_clear_inputs()
	# 首次进入时尚未自动落盘。另开前先保留当前脚点、原席和火候。
	if (not slot.active.is_empty() or need_save or p != START) and not save_visit(false):
		return
	var prior := slot
	var new_book := Slot.new()
	new_book.configure(test_mode, prior.slot.trim_prefix("23_"))
	new_book.series = prior.series if not prior.series.is_empty() else prior.slot
	new_book.previous = prior.slot
	new_book.fresh_book()
	var before: Dictionary = region.snapshot()
	region.new_visit()
	if not new_book.save(region, START, 0.0, OPEN_PITCH):
		region.restore(before)
		_say(new_book.error)
		return
	slot = new_book
	p = START
	tracking = -1
	trail_target = ""
	reading = -1
	reading_time = 0
	aim_weight = 0
	step_distance = 0
	yaw = 0.0
	pitch = OPEN_PITCH
	socket.rotation.y = yaw
	need_save = false
	_set_pose()
	_open("")
	_camera(.01,true)
	_update_hint()
	_say("另起一册　手记中可换回原来的旅笺。")

func _lighting() -> void:
	var sky: Environment = $Air.environment
	var k: float = region.night
	sky.ambient_light_energy = lerpf(.82,.51,k)
	sky.ambient_light_color = Color("dee6fc").lerp(Color("91a6d6"),k)
	sky.fog_light_color = Color("506481").lerp(Color("101a3b"),k)
	sky.fog_density = lerpf(.0032,.00435,k)
	$Key.light_energy = lerpf(1.23,.69,k)
	$Key.shadow_enabled = not region.low
	cam.far = 484 if region.low else 738
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if region.low else Viewport.MSAA_2X

func _clear_inputs() -> void:
	touch_look = -1
	touch_walk = -1
	mouse_drag = false
	touch_stick = Vector2.ZERO
	keys.clear()
	speed = Vector3.ZERO
	pad_neutral = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		active = false
		_clear_inputs()
		if is_node_ready():
			region.audio.set_focus_active(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		active = true
		_clear_inputs()
		if is_node_ready():
			region.audio.set_focus_active(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and not test_mode:
		save_visit(false)

func _open(mode: String) -> void:
	overlay = mode
	story_page = false
	_clear_inputs()
	hud.hits.clear()
	hud.queue_redraw()

func _rotate(change: Vector2) -> void:
	if change.length_squared() > .000001:
		reading = -1
		reading_time = 0
	yaw = wrapf(yaw-change.x,-PI,PI)
	pitch = clampf(pitch+change.y,-.43,1.19)

func _observe(point: Vector3, seconds: float, down: float, lens: float) -> void:
	subject = point
	view_from = p
	reading_time = seconds
	frame_pitch = down
	frame_distance = lens

func _input(e: InputEvent) -> void:
	if not active or not is_node_ready() or forced_stop:
		return
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed:
			var control: String = hud.hit(e.position)
			if control != "":
				command(control)
			elif overlay == "":
				if e.position.x < hud.size.x * .42 and touch_walk < 0:
					touch_start = e.position
					touch_walk = e.index
				elif e.position.x >= hud.size.x * .42 and touch_look < 0:
					touch_look = e.index
		elif e.index == touch_look:
			touch_look = -1
		elif e.index == touch_walk:
			touch_walk = -1
			touch_stick = Vector2.ZERO
	elif e is InputEventScreenDrag:
		if e.index == touch_walk:
			touch_stick = ((e.position-touch_start)/66.0).limit_length(1)
		elif e.index == touch_look:
			_rotate(e.relative*.0042)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			mouse_drag = e.pressed and overlay.is_empty()
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			command(hud.hit(e.position))
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if overlay == "map" and not story_page:
				command("zoom")
			elif overlay.is_empty():
				zoom = clampf(zoom + (-.46 if e.button_index == MOUSE_BUTTON_WHEEL_UP else .46),2.16,7.35)
	elif e is InputEventMouseMotion and mouse_drag and overlay.is_empty():
		_rotate(e.relative*.00373)
	elif e is InputEventKey and not e.echo:
		var key: int = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed:
			keys[key] = true
			if key >= KEY_1 and key <= KEY_8:
				if overlay == "help" and key <= KEY_3:
					command("volume_" + str(key-KEY_1))
				elif overlay == "map" and map_far() and not story_page:
					if key <= KEY_4:
						_follow_port(key - KEY_1)
				elif not story_page:
					pick(key-KEY_1)
				return
			if key == KEY_T:
				command("home")
				return
			var bind := {KEY_E:"act",KEY_R:"pack",KEY_SPACE:"rise",KEY_Q:"prev",KEY_F:"next",KEY_F5:"save",KEY_F9:"load",KEY_ESCAPE:"back",KEY_TAB:"map",KEY_M:"mute",KEY_L:"detail",KEY_N:"night",KEY_H:"help",KEY_ENTER:"accept",KEY_Z:"zoom",KEY_J:"fresh",KEY_C:"face",KEY_V:"stories",KEY_G:"gift",KEY_K:"switch"}
			command(bind.get(key,""))
		else:
			keys.erase(key)
	elif e is InputEventJoypadButton:
		pad = e.device
		if e.pressed:
			if overlay == "help":
				var levels := {JOY_BUTTON_DPAD_LEFT:"volume_0", JOY_BUTTON_DPAD_UP:"volume_1", JOY_BUTTON_DPAD_RIGHT:"volume_2", JOY_BUTTON_DPAD_DOWN:"mute"}
				if levels.has(e.button_index):
					command(levels[e.button_index])
					return
			var joy := {JOY_BUTTON_A:"act",JOY_BUTTON_B:"rise",JOY_BUTTON_Y:"pack",JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_BACK:"map",JOY_BUTTON_START:"back",JOY_BUTTON_DPAD_UP:"face",JOY_BUTTON_DPAD_DOWN:"zoom",JOY_BUTTON_DPAD_LEFT:"stories",JOY_BUTTON_DPAD_RIGHT:"gift"}
			command(joy.get(e.button_index,""))
	elif e is InputEventJoypadMotion:
		pad = e.device

func pick(i: int) -> void:
	if overlay not in ["","map"]:
		return
	region.select_dish(i)
	tracking = -1
	trail_target = ""
	var n: int = region.table.ledger.choice
	var title: String = region.atlas.recipes[n].name
	var need: String = region.table.missing(n)
	_say(title+"　"+("食材齐备" if need.is_empty() else "还缺"+need),2.2)
	_update_hint()

func map_far() -> bool:
	return zoom_map or maxf(absf(p.x), absf(p.z)) >= 215

func _follow_port(index: int) -> void:
	if index < 0 or index >= region.atlas.ports.size():
		return
	trail_pick = index
	var id: String = "23_hearth_end_" + str(region.atlas.ports[index].id)
	trail_target = "" if trail_target == id else id
	tracking = -1
	_open("")
	_update_hint()
	_say("已收起山路指引。" if trail_target == "" else "循灯前往" + str(region.by_id[id].title) + "　到终点后可转身回城。")

func command(name_key: String) -> void:
	if name_key.is_empty():
		return
	if name_key == "back":
		if overlay == "finished":
			if not test_mode:
				get_tree().quit()
		else:
			_open("help" if overlay.is_empty() else "")
		return
	if name_key == "stories" and overlay in ["", "map"]:
		if overlay.is_empty():
			_open("map")
		story_page = not story_page
		hud.hits.clear()
		if story_page:
			selection = maxi(tracking, 0)
			if tracking < 0:
				for i in range(12):
					if not region.table.ledger.stories & (1 << i):
						selection = i
						break
		hud.queue_redraw()
		return
	if overlay == "map" and story_page:
		if name_key in ["prev", "next"]:
			selection = posmod(selection + (1 if name_key == "next" else -1), 12)
			hud.queue_redraw()
			return
		if name_key.begins_with("tale_"):
			selection = clampi(int(name_key.trim_prefix("tale_")), 0, 11)
			hud.queue_redraw()
			return
		if name_key in ["accept", "act", "follow"]:
			tracking = -1 if tracking == selection else selection
			trail_target = ""
			_open("")
			_update_hint()
			_say("已收起寻访指引" if tracking < 0 else "寻访　" + str(gallery_names[tracking]) + "　沿金线走到案前。")
			return
	if name_key == "home" and overlay in ["", "map"]:
		tracking = -1
		trail_target = "" if trail_target == "23_hearth_return" else "23_hearth_return"
		_open("")
		_update_hint()
		_say("已收起返程指引。" if trail_target.is_empty() else "沿金线回接引台。")
		return
	if overlay == "map" and not story_page and map_far():
		if name_key.begins_with("port_"):
			_follow_port(int(name_key.trim_prefix("port_")))
			return
		if name_key in ["prev", "next"]:
			trail_pick = posmod(trail_pick + (1 if name_key == "next" else -1), 4)
			hud.queue_redraw()
			return
		if name_key in ["accept", "act"]:
			_follow_port(trail_pick)
			return
	if overlay == "map" and name_key.begins_with("recipe_"):
		pick(clampi(int(name_key.trim_prefix("recipe_")), 0, 7))
		hud.queue_redraw()
		return
	if name_key in ["accept","act","rise"] and overlay != "":
		_open("")
		return
	if name_key in ["map","help"] and overlay != "finished":
		_open("" if overlay == name_key else name_key)
		return
	if overlay == "help" and name_key == "fresh":
		_fresh()
		return
	if overlay == "help" and name_key == "switch":
		if (not slot.active.is_empty() or need_save or p != START) and not save_visit(false):
			return
		if slot.other_book(region):
			_load()
		else:
			_say(slot.error)
		return
	if overlay == "help" and name_key in ["volume_0", "volume_1", "volume_2"]:
		var index := int(name_key.right(1))
		var levels: Vector3 = region.audio.volumes
		levels[index] = 0 if levels[index] >= .999 else (floorf(levels[index] * 4 + .001) + 1) * .25
		region.audio.set_levels(levels.x,levels.y,levels.z)
		_say("分路已调整　M 可解除静音" if not region.audio.enabled else "分路已调整　再次点按可逐级切换。")
		return
	if name_key == "zoom" and overlay == "map" and not story_page:
		if maxf(absf(p.x), absf(p.z)) < 215:
			zoom_map = not zoom_map
			hud.hits.clear()
			hud.queue_redraw()
		return
	if overlay == "finished":
		return
	match name_key:
		"act":
			var near: Dictionary = region.closest(p)
			var action: Dictionary = region.interact(p)
			_set_pose()
			if near.get("kind") == "story":
				reading = int(near.story)
				# 视线对准案具，避障起点放在近侧桌沿上方。不会从秤杆或砧心向外打射线。
				var edge: Vector3 = region.gallery.workshop.sites[reading] + Vector3(0,.789,.81)
				_observe(edge, 4.9, .49, 2.01)
				if tracking == reading:
					tracking = -1
				ttl = 6.0
			elif near.get("kind") == "stove" and region.table.ledger.phase == "simmer":
				_observe(region.gallery.cauldron + Vector3.UP*.09, 4.2, .61, 2.33)
			elif near.get("kind") == "home_table" and action.changed:
				_observe(region.gallery.home + Vector3.UP*.17, 2.15, .55, 2.31)
			elif near.get("kind") == "border":
				trail_target = "23_hearth_return"
				tracking = -1
			elif near.get("kind") == "return":
				trail_target = ""
			if seat >= 0:
				yaw = socket.rotation.y
				pitch = .36
				if region.table.ledger.phase == "feast":
					_observe(Walk.vec(region.atlas.seats[seat].serving) + Vector3.UP*.25, 2.75, .51, 2.26)
		"gift":
			if not overlay.is_empty() or region.offered_at(region.closest(p)).is_empty():
				return
			region.take_offering(p)
			reading = -1
			reading_time = 0
		"pack":
			# 只允许在长席界面打包，查旅图或手记时保留当前座次和菜品。
			if not overlay.is_empty():
				return
			region.pack_leftovers()
			reading_time = 0
			_set_pose()
		"rise":
			if seat >= 0:
				region.leave_seat()
				reading_time = 0
				_set_pose()
		"prev","next":
			pick(int(region.table.ledger.choice)+(-1 if name_key=="prev" else 1))
		"mute":
			region.audio.mute(region.audio.enabled)
			_say("三路声音已开启" if region.audio.enabled else "已静音")
		"save": save_visit()
		"load": _load()
		"detail":
			region.set_low_detail(not region.low)
			_lighting()
			_say("轻装　保留主建筑与交互" if region.low else "细节全开")
		"night":
			region.set_night(0 if region.night >= .5 else 1)
			_lighting()
			_say("天井微明" if region.night < .5 else "万灶燃灯")
		"face":
			reading_time = 0
			reading = -1
			var aim_at := pointer - p
			if Vector2(aim_at.x,aim_at.z).length() > .1:
				yaw = atan2(-aim_at.x,-aim_at.z)
				pitch = .095
	_update_hint()
	if need_save and not test_mode:
		save_visit(false)

func _physics_process(dt: float) -> void:
	if forced_stop or not active or not region.initialized or overlay != "":
		return
	elapsed += dt
	ttl = maxf(0,ttl-dt)
	title_timer = maxf(0,title_timer-dt)
	if advance_time:
		region.advance(dt)
	var axis := Vector2(float(keys.has(KEY_D))-float(keys.has(KEY_A)),float(keys.has(KEY_S))-float(keys.has(KEY_W)))
	var stick := Vector2(float(keys.has(KEY_RIGHT))-float(keys.has(KEY_LEFT)),float(keys.has(KEY_DOWN))-float(keys.has(KEY_UP)))
	var fast := keys.has(KEY_SHIFT) or touch_stick.length() > .94
	if pad >= 0 and pad in Input.get_connected_joypads():
		var a := Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		var b := Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		if a.length() < .16 and b.length() < .16:
			pad_neutral = false
		if not pad_neutral:
			axis += a if a.length()>.16 else Vector2.ZERO
			stick += b if b.length()>.16 else Vector2.ZERO
			fast = fast or Input.is_joy_button_pressed(pad,JOY_BUTTON_X)
	_rotate(stick * dt * 2.05)
	axis = (axis + touch_stick).limit_length(1)
	if axis.length_squared() > .001 or reading_time <= 0:
		reading = -1
		reading_time = 0.0
	reading_time = maxf(0, reading_time - dt)
	if reading_time > 0:
		var to_subject := subject - socket.position
		if Vector2(to_subject.x, to_subject.z).length_squared() > .001:
			yaw = lerp_angle(yaw, atan2(-to_subject.x, -to_subject.z), 1 - exp(-9.0 * dt))
		pitch = lerpf(pitch, frame_pitch, 1 - exp(-9.0 * dt))
	if seat == -1:
		var wish := Basis(Vector3.UP,yaw)*Vector3(axis.x,0,axis.y)
		var pace := (11.37 if maxf(absf(p.x),absf(p.z))>185 else 7.24) if fast else 4.19
		speed = speed.move_toward(wish*pace,dt*(23.4 if wish.length_squared()>.01 else 31.0))
		if speed.length_squared() > .001:
			var stepped: Vector3 = region.walk(p,speed*dt)
			var gain := p.distance_to(stepped)
			step_distance += gain
			if step_distance > (.94 if fast else .728):
				region.audio.play("step",1.02+.092*sin(elapsed*3.6))
				step_distance = 0.0
			p = stepped
			socket.position = p
			socket.rotation.y = lerp_angle(socket.rotation.y,atan2(-speed.x,-speed.z),1.0-exp(-14*dt))
			region.set_focus(p)
		_notify_body()
	_camera(dt)
	if need_save and not test_mode:
		save_visit(false)
	hud_timer -= dt
	if hud_timer <= 0:
		hud_timer = .05
		_update_hint()
		hud.queue_redraw()

func _camera(dt: float, snap := false) -> void:
	var center := socket.position + Vector3.UP * (1.02 if seat >= 0 else 1.62)
	if p.distance_squared_to(view_from) > .49:
		reading_time = 0
		reading = -1
	aim_weight = move_toward(aim_weight, 1.0 if reading_time > 0 else 0.0, dt * 2.85)
	if aim_weight > 0:
		center = center.lerp(subject, smoothstep(0, 1, aim_weight))
	var desired := lerpf(zoom, frame_distance, smoothstep(0, 1, aim_weight))
	# 前灶两侧有高出案面的筷筒和长勺，走近时先收至近景，再转身可避开侧向急缩。
	if seat < 0 and p.y > -200:
		var d := p.distance_to(region.gallery.cauldron)
		desired = minf(desired, lerpf(2.42, maxf(zoom,2.42), smoothstep(3.55, 8.5, d)))
	if snap or aim.distance_squared_to(center) > 4.0:
		aim = center
	else:
		aim = aim.lerp(center,1.0-exp(-18.0*dt))
	# 朝向快捷键和入席转身只改目标朝向。镜架走最短弧，避免半圈切换造成跳镜。
	rig_yaw = yaw if snap else rotate_toward(rig_yaw, yaw, 4.25*dt)
	rig_pitch = pitch if snap else move_toward(rig_pitch, pitch, 2.8*dt)
	var dir := Basis(Vector3.UP,rig_yaw)*Vector3(0,sin(rig_pitch),cos(rig_pitch))
	var ray := PhysicsShapeQueryParameters3D.new()
	ray.shape = sphere
	ray.collision_mask = 1
	ray.transform = Transform3D(Basis.IDENTITY,aim)
	ray.motion = dir*desired
	ray.margin = .024
	var query := get_world_3d().direct_space_state.cast_motion(ray)
	var safe := desired
	if query.size() >= 1:
		safe = clampf(query[0]*desired-.068,.22,desired)
	safe = lens.clip(region.gallery,aim,dir,safe)
	if snap or safe < distance:
		distance = safe
	else:
		distance = lerpf(distance,safe,1.0-exp(-6.4*dt))
	cam.position = aim + dir * distance
	cam.look_at(aim,Vector3.UP)
	if is_instance_valid(visitor):
		visitor.visible = distance > .81

func district() -> String:
	if maxf(absf(p.x),absf(p.z))>155:
		return trail_name if trail_name != "" else "山腹栈道"
	if p.y < -224.5:
		return "听潮水市" if p.z >= 79 and p.x<106 else "雨井驳货道"
	if p.y < -213:
		return "赤釜火巷"
	if p.y < -203:
		return "风茗屋脊"
	return "百家食堂"

func _update_hint() -> void:
	context = region.closest(p)
	route_to = ""
	next_stop = ""
	var s: Dictionary = region.table.ledger
	var near_trail := maxf(absf(p.x),absf(p.z))>155
	var best := INF
	if near_trail:
		for edge in region.atlas.links:
			if edge[1] != "port":
				continue
			for j in range(edge[2].size()):
				var waypoint := Walk.vec(edge[2][j])
				var d := p.distance_squared_to(waypoint)
				if d < best:
					best = d
					trail_name = region.by_id["23_hearth_end_"+str(edge[0])].title
	if s.seat >= 0:
		target = "打包剩菜" if s.phase == "feast" else "起身继续"
		pointer = p
		destination = p
		return
	elif tracking >= 0:
		route_to = "23_hearth_story_%02d" % tracking
		target = gallery_names[tracking]
	elif not trail_target.is_empty() or near_trail:
		route_to = trail_target if not trail_target.is_empty() else "23_hearth_return"
		target = "循灯回城" if route_to == "23_hearth_return" else region.by_id[route_to].title
	elif s.phase == "ready":
		for i in range(region.atlas.seats.size()):
			var place: Dictionary = region.atlas.seats[i]
			var where := Walk.vec(place.approach)
			if p.distance_squared_to(where) < best:
				route_to = "23_hearth_seat_%02d" % i
				best = p.distance_squared_to(where)
		target = "长席开宴"
	elif region.table.packed() != 0:
		route_to = "23_hearth_share"
		target = "返台留菜"
	elif s.made & (1 << int(s.choice)):
		route_to = "23_hearth_return"
		target = "接引台存退"
	else:
		route_to = region.meal_at.id
		target = "上行开灶" if s.phase == "idle" else "静候出锅"
		for i in region.atlas.recipes[s.choice].ingredients:
			if s.phase == "idle" and not s.pantry & (1 << int(i)):
				var a: Dictionary = region.by_id["23_hearth_crop_"+str(int(i))]
				route_to = a.id
				target = "取"+str(a.title)
				break
	destination = paths.graph.get_point_position(paths.hints[route_to])
	pointer = paths.guide(p, route_to, region.walker)
	if pointer.distance_squared_to(p) < .01 and destination.distance_squared_to(p) > 3.0:
		next_stop = "先回街心"
