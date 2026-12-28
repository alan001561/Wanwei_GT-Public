extends Node3D
## 单机演示。模块本身不取输入、不建全局环境、不保存磁盘、不结束进程。
const Mode = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const R = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
const Walker = preload("22_walk.gd")
const Archive = preload("22_saves.gd")
const Guide = preload("22_guide.gd")
const HUD = preload("22_hud.gd")
const KEYS := {
	KEY_E:"act", KEY_R:"read", KEY_X:"unhook", KEY_Q:"mid", KEY_G:"guide", KEY_M:"mute",
	KEY_1:"floor0", KEY_2:"floor1", KEY_3:"floor2", KEY_4:"floor3", KEY_N:"night",
	KEY_L:"low", KEY_F5:"save", KEY_F9:"resume", KEY_F1:"menu", KEY_ESCAPE:"menu",
	KEY_TAB:"cursor", KEY_HOME:"face"
}
const BUTTONS := {
	JOY_BUTTON_A:"act",JOY_BUTTON_B:"unhook",JOY_BUTTON_X:"mid",JOY_BUTTON_Y:"guide",
	JOY_BUTTON_START:"menu",JOY_BUTTON_DPAD_DOWN:"floor0",JOY_BUTTON_DPAD_LEFT:"floor1",
	JOY_BUTTON_DPAD_RIGHT:"floor2",JOY_BUTTON_DPAD_UP:"floor3",
	JOY_BUTTON_LEFT_SHOULDER:"read",JOY_BUTTON_RIGHT_SHOULDER:"face"
}
@onready var world: Mode = get_node("22_bellarch")
@onready var sun: DirectionalLight3D = get_node("22_落光")
@onready var cam: Camera3D = get_node("22_肩后")
var sky := Environment.new()
var hud := HUD.new()
var pilot := Walker.new()
var guide: Guide
var save: Archive
var yaw := 0.0
var pitch := -.211
var radius := 5.26
var actual_len := 5.26
var pivot_height := -220.0
var held := false
var quitting := false
var saved_return := false
var active := true
var keydown := {}
var sticks := {}
var to_run := false
var move_finger := -1
var pan_finger := -1
var is_test := false
var dev_guest := false
var probe := PhysicsShapeQueryParameters3D.new()
var seen := 0
var first_pan := true
var last_cue := ""
var pressed: Array[String] = []
var focus_cooldown := 0.0
var chosen_slot := ""
var settling := false
var load_result := ""
var watching := false
var watch_blend := 0.0
var watch_side := 1.0
var watch_time := 0.0

func _ready() -> void:
	var argv := OS.get_cmdline_user_args()
	is_test = "--test-22" in argv or DisplayServer.get_name()=="headless"
	dev_guest = "--guest" in argv
	chosen_slot = "guest" if dev_guest else "solo"
	if is_test:
		chosen_slot = "test_main_%d_%d"%[Time.get_unix_time_from_system(),OS.get_process_id()]
	save = Archive.new(chosen_slot)
	add_child(pilot)
	pilot.setup(world)
	guide = Guide.new(world)
	get_node("22_随行层").add_child(hud)
	hud.demo = self
	world.feedback.connect(_say)
	world.at_return.connect(_finish_here)
	world.return_guidance.connect(_turn_back)
	world.seated.connect(_meal)
	var globe := SphereShape3D.new()
	globe.radius = .213
	probe.shape = globe
	probe.margin = .046
	probe.collision_mask = 3
	probe.exclude = [pilot.get_rid()]
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.tonemap_exposure = 1.02
	sky.tonemap_white = 4.2
	sky.fog_enabled = true
	sky.fog_sun_scatter = .061
	sky.fog_aerial_perspective = .35
	sky.fog_sky_affect = .82
	get_node("22_穹光").environment = sky
	_set_atmosphere()
	_signs()
	if dev_guest:
		_say("西岸栈街   ·   循桥灯走，或按 G 自由逛城")
	else:
		resume_game(false)
	guide.refresh()
	pivot_height = pilot.position.y+1.56
	_camera(0.0,true)
	if not is_test and not hud.touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_test:
		print("22_独立入口 ",world.name," 脚 ",pilot.position," 镜头 ",cam.name," 引导 ",guide.hint," 试档隔离 ",chosen_slot.begins_with("test_"))

func _signs() -> void:
	for spec in world.city.signs:
		var text := Label3D.new()
		text.name = "22_匾额"+str(seen)
		seen += 1
		text.position = R.ZERO+spec[0]
		text.font = hud.caption
		text.font_size = 58
		text.pixel_size = .0101
		text.modulate = Color("ffdda3")
		text.outline_modulate = Color("2a221c")
		text.outline_size = 7
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.visibility_range_end = 47.0
		text.visibility_range_end_margin = 3.0
		text.text = spec[1]
		text.rotation.y = atan2(spec[2].x,spec[2].z)
		add_child(text)
	for id in R.PORTS:
		var marker := Label3D.new()
		marker.name = "22_返程牌_"+id
		marker.font = hud.face
		marker.font_size = 56
		marker.pixel_size = .013
		marker.text = R.PORTS[id][2]+"    ·    此处折返"
		marker.visibility_range_end = 72.0
		marker.modulate = Color("fce3b4")
		marker.outline_size = 8
		var inward: Vector3 = -R.PORTS[id][1]
		marker.position = inward*.32+Vector3.UP*3.88
		marker.rotation.y = atan2(inward.x,inward.z)
		world.tunnels.seals[id].add_child(marker)

func _set_atmosphere() -> void:
	var dusk := world.night
	sky.background_color = Color("759696").lerp(Color("172d3e"),dusk)
	sky.ambient_light_color = Color("cadedd").lerp(Color("85a8c8"),dusk)
	sky.ambient_light_energy = lerpf(.77,.44,dusk)
	sky.fog_light_color = Color("79a5a9").lerp(Color("194057"),dusk)
	sky.fog_light_energy = lerpf(.79,.59,dusk)
	sky.fog_density = lerpf(.0049,.0084,dusk)+(.002 if world.low else 0.0)
	sun.light_energy = lerpf(1.39,.42,dusk)
	sun.light_color = Color("ffddae").lerp(Color("add8ff"),dusk)
	sun.shadow_enabled = not world.low
	cam.far = 375 if world.low else 735

func _say(text: String) -> void:
	hud.say(text,5.4 if text.length()>26 else 3.05)

func _turn_back(_id: String) -> void:
	guide.visible = true
	guide.refresh()
	_face()
	_say("顺着铜签原路回城，边口仍可随时折返。")

func _meal() -> void:
	guide.last_code = ""
	if not save.commit(world.snapshot()):
		_say("已入席，记档失败  ·  "+save.problem)

func _finish_here() -> void:
	if saved_return:
		return
	if not save.commit(world.snapshot()):
		_say("未能存退  ·  "+save.problem)
		return
	saved_return = true
	_clear()
	_say("归铃已响。下次进城还在这里。")
	if is_test:
		print("22_归铃存退已提交 ",save.picked)
		return
	quitting = true
	get_tree().create_timer(.67).timeout.connect(_leave)

func _leave() -> void:
	get_tree().quit()

func resume_game(notify := true) -> bool:
	var data := save.recover()
	if data.is_empty():
		if notify:
			_say(save.problem+"，当前旅程保留")
		else:
			_say("第一次进城  ·  先听桥铃，再看桥下的早驳")
		return false
	if not world.restore(data):
		_say(world.last_error)
		return false
	_set_atmosphere()
	pilot.place(world.focus)
	# 原轿台的物理变换要到下次求解才离开。当前步不可拿旧台面推挤新脚点。
	settling = true
	_clear()
	guide.last_code = ""
	guide.refresh()
	_face()
	_camera(0,true)
	saved_return = false
	if world.last_error!="":
		load_result = world.last_error
	elif not save.rejected.is_empty():
		load_result = "新档受损，已回到上一份完整记录"
	else:
		load_result = "行脚簿已续上  ·  "+guide.place
	_say(load_result)
	return true

func _face() -> void:
	watching = false
	var delta := guide.target-pilot.position
	if Vector2(delta.x,delta.z).length()>.3:
		yaw = atan2(delta.z,delta.x)
	pitch = -.216

func _clear() -> void:
	watching = false
	watch_blend = 0.0
	keydown.clear()
	sticks.clear()
	pressed.clear()
	pan_finger = -1
	move_finger = -1
	to_run = false
	hud.joystick = Vector2.ZERO
	hud.origin = Vector2.ZERO
	if is_instance_valid(pilot):
		pilot.velocity = Vector3.ZERO

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready():
			_clear()
			active = false
			if not is_test:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what==NOTIFICATION_WM_WINDOW_FOCUS_IN or what==NOTIFICATION_APPLICATION_FOCUS_IN:
		active = true
	elif what==NOTIFICATION_EXIT_TREE:
		if is_instance_valid(hud):
			_clear()

func command(key: String) -> bool:
	if quitting:
		return false
	if key=="menu":
		_clear()
		held = not held
		if not is_test:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if held or hud.touch else Input.MOUSE_MODE_CAPTURED
		return true
	if held:
		return false
	var p := pilot.position
	match key:
		"act":
			if watching:
				watching = false
				return true
			var action := world.action(p)
			if action=="" and guide.can_watch():
				watching = true
				watch_side = signf(world.city.hull.position.z)
				watch_time = 0.0
				return true
			if action in ["选层","临停下台",""]:
				_say("1 水脚    2 桥街    3 炊层    4 穹仓" if action!="" else guide.hint)
				return false
			var worked := world.act(action,p)
			if worked:
				guide.refresh()
			return worked
		"read":
			var message := world.read_story(p)
			_say(guide.hint if message=="" else message)
			return message!=""
		"unhook": return world.act("解开锁钩",p)
		"mid": return world.transfer(p)
		"floor0","floor1","floor2","floor3":
			var n := int(key.right(1))
			if world.call_stop(n,p):
				_say("铜铃响了  ·  "+R.TITLES[n])
				return true
			return false
		"guide":
			guide.visible = not guide.visible
			if guide.visible:
				guide.last_code = ""
				guide.refresh()
			_say("引路签已展开" if guide.visible else "收起引路签，随意走走")
		"face": _face()
		"low":
			world.set_low_detail(not world.low)
			_set_atmosphere()
			_say("已减去细件和局部灯影" if world.low else "已恢复细件和灯影")
		"night":
			world.set_night(.96 if world.night<.5 else .08)
			_set_atmosphere()
		"mute":
			world.audio.mute(not world.audio.muted)
			_say("已静音" if world.audio.muted else "铃声与水声已恢复")
		"save":
			if not save.commit(world.snapshot()):
				_say(save.problem)
				return false
			_say("记下了  ·  "+guide.place)
		"resume": return resume_game()
		"cursor":
			if not is_test:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE
		_: return false
	return true

func _turn(motion: Vector2) -> void:
	if not held:
		if motion.length_squared()>.00001:
			watching = false
		yaw = wrapf(yaw+motion.x,-PI,PI)
		pitch = clampf(pitch-motion.y,-1.03,.60)

func _input(event: InputEvent) -> void:
	if not is_node_ready() or quitting or not active:
		return
	if event is InputEventKey:
		if event.echo: return
		var code: Key = event.physical_keycode if event.physical_keycode!=0 else event.keycode
		hud.gamepad = false
		if event.pressed:
			if not keydown.has(code) and KEYS.has(code):
				pressed.append(KEYS[code])
			keydown[code] = true
		else:
			keydown.erase(code)
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		_turn(event.relative*.0032)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			radius = maxf(1.35,radius-.44)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			radius = minf(7.8,radius+.44)
		elif event.button_index==MOUSE_BUTTON_LEFT and not is_test:
			if held:
				pressed.append("menu")
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventJoypadButton:
		hud.gamepad = true
		if event.pressed and BUTTONS.has(event.button_index):
			pressed.append(BUTTONS[event.button_index])
		if event.button_index==JOY_BUTTON_LEFT_STICK:
			to_run = event.pressed
	elif event is InputEventJoypadMotion:
		var axis: float = event.axis_value
		sticks[event.axis] = signf(axis)*maxf(0.0,(absf(axis)-.19)/.81)
	elif event is InputEventScreenTouch:
		hud.touch = true
		var at: Vector2 = event.position
		if event.pressed:
			var tap := "menu" if held else hud.touched(at)
			if tap!="":
				pressed.append(tap)
			elif at.x<hud.size.x*.435 and move_finger<0:
				move_finger = event.index
				hud.origin = at
			elif pan_finger<0:
				pan_finger = event.index
		elif event.index==move_finger:
			move_finger = -1
			hud.origin = Vector2.ZERO
			hud.joystick = Vector2.ZERO
			to_run = false
		elif event.index==pan_finger:
			pan_finger = -1
	elif event is InputEventScreenDrag and not held:
		if event.index==pan_finger:
			_turn(event.relative*.0042)
		elif event.index==move_finger:
			hud.joystick = ((event.position-hud.origin)/69.0).limit_length(1.0)
			to_run = event.position.distance_to(hud.origin)>105

func _camera(dt: float, instant := false) -> void:
	var forward := Vector3(cos(yaw),0,sin(yaw))
	var right := forward.cross(Vector3.UP)
	var aim := (cos(pitch)*forward+Vector3.UP*sin(pitch)).normalized()
	var requested := pilot.position.y+1.56
	if instant or absf(requested-pivot_height)>2.0:
		pivot_height = requested
	else:
		pivot_height = lerpf(pivot_height,requested,1-exp(-22.0*dt))
	var neck := Vector3(pilot.position.x,pivot_height,pilot.position.z)
	var arm := -aim*radius+right*.38
	# 只借桥栏内侧的视线跟随船身。镜头、脚点和行进朝向彼此独立。
	var boat := world.city.hull
	if watching:
		watch_time += dt
		if watch_time>5.8 or boat.position.z*watch_side<3.2 or not guide.can_watch():
			watching = false
	watch_blend = move_toward(watch_blend,1.0 if watching else 0.0,dt*2.32)
	var portion := smoothstep(0.0,1.0,watch_blend)
	if portion>0:
		var rail := Vector3(pilot.position.x,pilot.position.y+3.78,R.ZERO.z+watch_side*3.47)
		arm = arm.lerp(rail-neck,portion)
	probe.transform = Transform3D(Basis.IDENTITY,neck)
	probe.motion = arm
	var space := get_world_3d().direct_space_state
	var hit := space.cast_motion(probe)
	var allowed := arm.length()
	if hit.size()>0 and hit[0]<1.0:
		allowed = maxf(.26,hit[0]*arm.length()-.104)
	if instant or allowed<actual_len or portion>0:
		actual_len = allowed
	else:
		actual_len = lerpf(actual_len,allowed,1-exp(-8.1*dt))
	cam.position = neck+arm.normalized()*actual_len
	cam.look_at(cam.position+aim*9.0,Vector3.UP)
	if portion>0:
		var tip := watch_side*clampf(8.2-absf(boat.position.z),0.0,4.85)
		var goal := boat.global_position+Vector3(0,2.33,tip)
		var look := Basis.looking_at(goal-cam.global_position,Vector3.UP)
		cam.global_basis = cam.global_basis.slerp(look,portion)

func _physics_process(delta: float) -> void:
	if quitting:
		return
	var commands := pressed.duplicate()
	pressed.clear()
	for code in commands:
		command(code)
	if quitting: return
	if settling:
		settling = false
		return
	var move := Vector2.ZERO
	if active and not held:
		var horizontal := int(keydown.has(KEY_D))-int(keydown.has(KEY_A))
		var vertical := int(keydown.has(KEY_S))-int(keydown.has(KEY_W))
		move = Vector2(horizontal,vertical)+hud.joystick+Vector2(sticks.get(JOY_AXIS_LEFT_X,0.0),sticks.get(JOY_AXIS_LEFT_Y,0.0))
		var turn := Vector2(sticks.get(JOY_AXIS_RIGHT_X,0.0),sticks.get(JOY_AXIS_RIGHT_Y,0.0))
		turn.x += float(int(keydown.has(KEY_RIGHT))-int(keydown.has(KEY_LEFT)))
		turn.y += float(int(keydown.has(KEY_DOWN))-int(keydown.has(KEY_UP)))
		_turn(turn*delta*2.38)
	var gaze := Vector3(cos(yaw),0,sin(yaw))
	if move.length_squared()>.002:
		watching = false
	pilot.step(gaze*-move.y+gaze.cross(Vector3.UP)*move.x,delta,to_run or keydown.has(KEY_SHIFT))
	guide.refresh()
	_camera(delta)
