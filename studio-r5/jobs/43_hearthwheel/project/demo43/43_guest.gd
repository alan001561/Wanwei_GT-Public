extends Node3D

const Store := preload("res://demo43/43_store.gd")
const Mill := preload("res://districts/glass_deep/43_hearthwheel/43_module.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Atlas := preload("res://demo43/43_atlas.gd")
const Guidance := preload("res://demo43/43_guide.gd")
const O := Road.ORIGIN
@onready var mill: Mill = $Mill
@onready var walker: CharacterBody3D = $Walker
@onready var camera: Camera3D = $Camera
@onready var dial := $Overlay/Dial
var store := Store.new()
var allow_save := false
var yaw := 0.0
var pitch := .192
var range_now := 3.69
var keys := {}
var sticks := {}
var dragging := false
var finished := false
var toast_time := 0.0
var guide := ""
var last_stop := ""
var last_result := {}
var first_ready := false
var atlas := Atlas.new()
var guidance := Guidance.new()
var boom_shape := SphereShape3D.new()
var boom_query := PhysicsShapeQueryParameters3D.new()
var chosen := ""
var fingers := {}
var touch_move := Vector2.ZERO
var touch_origin := Vector2.ZERO
var pinch_span := 0.0
var map_axis := Vector2.ZERO

func _ready() -> void:
	# 空载跟随器只持有无外观的物理胶囊。外部许可角色可挂在 ActorMount。
	if not mill.running:
		push_error("43 模块未实际装配，终止演示。")
		get_tree().quit(1)
		return
	allow_save = DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-save43")
	dial.face = mill.art.font
	atlas.name = "43_行旅图"
	$Overlay.add_child(atlas)
	atlas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atlas.bind(mill)
	guidance.bind(mill.road)
	boom_shape.radius = .173
	boom_query.shape = boom_shape
	boom_query.collision_mask = 3
	boom_query.margin = .012
	walker.position = $Mill/Spawn.position
	_message("水道在左，碓房在右。走近朱漆闸柄，或直接去脚碓米房。",6.8)
	if allow_save:
		load_local(false)
	_aim(.0,true)
	_update_hud()
	first_ready = true
	print("43 独立场景就绪  相机 %s  起点 %s  玩家档 %s" % [camera.current,walker.position,"启用" if allow_save else "隔离"])

func attach_actor(actor: Node3D) -> bool:
	if actor==null or actor.get_parent()!=null or $Walker/ActorMount.get_child_count()!=0:
		return false
	$Walker/ActorMount.add_child(actor)
	return true

func _message(text: String,duration:=3.2) -> void:
	dial.toast = text
	toast_time = duration
	dial.queue_redraw()

func save_local() -> bool:
	if not allow_save:
		_message("本次隔离试走，不写玩家档。")
		return false
	if not store.write(mill,walker.position,yaw,pitch,chosen,guide):
		_message("未保存  "+store.reason)
		return false
	_message("已记下行囊和每一处工位。")
	return true

func load_local(notify_missing:=true) -> bool:
	if not allow_save:
		return false
	var blob := store.read_best(mill)
	if blob.is_empty():
		if store.reason!="":
			_message("旧档不可用，保留当前进度。"+store.reason)
		elif notify_missing:
			_message("尚无本地行囊。")
		return false
	if not mill.restore(blob.mill):
		_message("工位记录无效  "+mill.restore_error)
		return false
	walker.position = Vector3(blob.feet[0],blob.feet[1],blob.feet[2])
	walker.velocity = Vector3.ZERO
	yaw = wrapf(float(blob.view[0]),-PI,PI)
	pitch = clampf(blob.view[1],-.34,.76)
	finished = false
	guide = ""
	chosen = ""
	if blob.has("outlook"):
		var env: Dictionary = blob.outlook
		guide = env.guide
		chosen = env.route
		mill.set_rain(env.wet)
		mill.set_night(env.dusk)
		mill.set_low_detail(env.low)
		_update_light()
	_clear()
	mill.set_focus(walker.position)
	_aim(.0,true)
	_message("上一代行囊已恢复，最近一份有误。"+store.reason if store.recovered else "炉火和行囊都还在。")
	return true

func _update_light() -> void:
	$KilnLight.shadow_enabled = not mill.low
	$KilnLight.light_energy = lerpf(1.12,.32,mill.darkness)*(1.0-.29*mill.rainfall)
	$KilnLight.light_color = Color("ffd9a6").lerp(Color("82a8ca"),mill.darkness)
	$Cave.environment.ambient_light_energy = lerpf(.72,.49,mill.darkness)
	$Cave.environment.fog_light_color = Color("577b80").lerp(Color("173649"),mill.darkness)
	$Cave.environment.fog_density = .0058+mill.rainfall*.0021

func _clear(hold_action:=false) -> void:
	dragging = false
	# 切进或切出结算时保留尚未抬起的确认键，避免同次长按跨过两个页面。
	if hold_action:
		for k in keys.keys():
			if k not in [KEY_M,KEY_E,KEY_SPACE,KEY_ENTER,200000000+JOY_BUTTON_A,200000000+JOY_BUTTON_B,200000000+JOY_BUTTON_BACK]:
				keys.erase(k)
	else:
		keys.clear()
	sticks.clear()
	map_axis = Vector2.ZERO
	touch_move = Vector2.ZERO
	fingers.clear()
	pinch_span = 0.0
	atlas.dragging = false
	atlas.touch_id = -1
	if is_instance_valid(dial):
		dial.vector = Vector2.ZERO
	if is_instance_valid(walker):
		walker.velocity = Vector3.ZERO

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear()
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if first_ready and allow_save and not finished:
			save_local()
		get_tree().quit()

func _map(select: bool=false) -> void:
	_clear(true)
	if atlas.visible:
		atlas.close_map()
		if select:
			chosen = Atlas.ORDER[atlas.cursor]
			guide = ""
			if chosen=="return" and not _outside().is_empty():
				guide = _outside()
			_message(Atlas.CHOICES[atlas.cursor]+"，按引导可随时换路。")
			_face_target()
	else:
		atlas.open_map(walker.position,yaw,mill.kitchen.state.stories,chosen,dial.pad)

func _map_pointer(p: Vector2) -> void:
	if p.y<93 and p.x>atlas.size.x-196:
		_map()
	elif p.y<94 and p.x>atlas.rect.end.x-231 and p.x<atlas.rect.end.x+26:
		atlas.zoom_by(-1 if p.x<atlas.rect.end.x-92 else 1)
	else:
		var row := atlas.row_at(p)
		if row>=0:
			atlas.cursor = row
			_map(true)

func _map_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var keycode: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if not event.pressed:
			keys.erase(keycode)
			return
		if event.echo or keys.has(keycode):
			return
		keys[keycode] = true
		atlas.pad = false
		match keycode:
			KEY_ESCAPE,KEY_M: _map()
			KEY_ENTER,KEY_E,KEY_SPACE: _map(true)
			KEY_UP,KEY_W: atlas.move_focus(-1)
			KEY_DOWN,KEY_S: atlas.move_focus(1)
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_RIGHT: atlas.zoom_by(1)
			KEY_MINUS,KEY_KP_SUBTRACT,KEY_LEFT: atlas.zoom_by(-1)
			KEY_R: atlas.zoom_by(0)
	elif event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			map_axis[int(event.axis)] = event.axis_value if absf(event.axis_value)>.19 else 0.0
	elif event is InputEventJoypadButton:
		var code := int(event.button_index)+200000000
		if not event.pressed:
			keys.erase(code)
			return
		if keys.has(code):
			return
		keys[code] = true
		atlas.pad = true
		match event.button_index:
			JOY_BUTTON_BACK,JOY_BUTTON_B: _map()
			JOY_BUTTON_A: _map(true)
			JOY_BUTTON_DPAD_UP: atlas.move_focus(-1)
			JOY_BUTTON_DPAD_DOWN: atlas.move_focus(1)
			JOY_BUTTON_RIGHT_SHOULDER: atlas.zoom_by(1)
			JOY_BUTTON_LEFT_SHOULDER: atlas.zoom_by(-1)
			JOY_BUTTON_X: atlas.zoom_by(0)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			atlas.dragging = event.pressed and atlas.rect.has_point(event.position)
			if event.pressed and not atlas.dragging:
				_map_pointer(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			atlas.zoom_by(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif event is InputEventMouseMotion and atlas.dragging:
		atlas.shift(event.relative)
	elif event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			fingers.erase(event.index)
			pinch_span = 0.0
		elif atlas.rect.has_point(event.position):
			fingers[event.index] = event.position
		else:
			_map_pointer(event.position)
	elif event is InputEventScreenDrag and fingers.has(event.index):
		fingers[event.index] = event.position
		if fingers.size()==1:
			atlas.shift(event.relative)
		elif fingers.size()==2:
			var pair := fingers.values()
			var span: float = pair[0].distance_to(pair[1])
			if pinch_span<1.0:
				pinch_span = span
			elif absf(span-pinch_span)>54.0:
				atlas.zoom_by(1 if span>pinch_span else -1)
				pinch_span = span

func _touch(event: InputEvent) -> void:
	dial.touch = true
	dial.pad = false
	var p: Vector2 = event.position
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if fingers.get(event.index,"")=="步":
				touch_move = Vector2.ZERO
				dial.vector = Vector2.ZERO
			fingers.erase(event.index)
			return
		if fingers.has(event.index):
			return
		fingers[event.index] = "按"
		if finished:
			if p.x<dial.size.x*.5:
				_resume()
			else:
				get_tree().quit()
		elif p.distance_to(dial.touch_point("act"))<61:
			_act()
		elif p.distance_to(dial.touch_point("aim"))<51:
			_face_target()
		elif p.distance_to(dial.touch_point("map"))<51:
			_map()
		elif p.distance_to(dial.touch_point("save"))<51:
			save_local()
		elif dial.cord in ["停水","复闸"] and p.distance_to(dial.touch_point("cord"))<51:
			_pull()
		elif p.x<dial.size.x*.45 and not ("步" in fingers.values()):
			fingers[event.index] = "步"
			touch_origin = p
			dial.origin = p
		elif not ("看" in fingers.values()):
			fingers[event.index] = "看"
	elif event is InputEventScreenDrag:
		match fingers.get(event.index,""):
			"步":
				touch_move = ((p-touch_origin)/89.0).limit_length()
				dial.vector = touch_move
			"看":
				yaw -= event.relative.x*.0042
				pitch = clampf(pitch+event.relative.y*.0031,-.34,.76)

func _input(event: InputEvent) -> void:
	if not first_ready:
		return
	if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if atlas.visible:
		_map_input(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch(event)
		return
	if event is InputEventKey:
		var k: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if not event.pressed:
			keys.erase(k)
			return
		if event.echo or keys.has(k):
			return
		keys[k] = true
		dial.pad = false
		dial.touch = false
		if finished:
			if k==KEY_Q:
				get_tree().quit()
			elif k in [KEY_ENTER,KEY_ESCAPE,KEY_E]:
				_resume()
			return
		match k:
			KEY_M: _map()
			KEY_E,KEY_SPACE: _act()
			KEY_F: _pull()
			KEY_R: _face_target()
			KEY_F5: save_local()
			KEY_F9: load_local()
			KEY_V:
				mill.sound.silence(not mill.sound.muted)
				_message("静音" if mill.sound.muted else "恢复声音")
			KEY_T:
				mill.set_rain(1.0-mill.rainfall)
				_update_light()
				_message("天井落雨" if mill.rainfall>.5 else "雨歇，檐水渐收")
			KEY_L:
				mill.set_low_detail(not mill.low)
				_update_light()
				_message("轻量细节" if mill.low else "近景细节")
			KEY_N:
				mill.set_night(1.0-mill.darkness)
				_update_light()
			KEY_ESCAPE: _clear()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		dragging = event.pressed
		dial.pad = false
	elif event is InputEventMouseMotion and dragging and not finished:
		# 独立窗口有画布缩放。使用未缩放的屏幕位移保持不同分辨率下旋转量相同。
		var motion: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
		yaw -= motion.x*.004
		pitch = clampf(pitch+motion.y*.003,-.34,.76)
	elif event is InputEventJoypadMotion:
		sticks[event.axis] = event.axis_value if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] or absf(event.axis_value)>.17 else 0.0
		if absf(event.axis_value)>.17:
			dial.pad = true
			dial.touch = false
	elif event is InputEventJoypadButton:
		var j := int(event.button_index)+200000000
		if not event.pressed:
			keys.erase(j)
			return
		if keys.has(j):
			return
		keys[j] = true
		dial.pad = true
		dial.touch = false
		if finished:
			if event.button_index==JOY_BUTTON_B:
				get_tree().quit()
			elif event.button_index==JOY_BUTTON_A:
				_resume()
		elif event.button_index==JOY_BUTTON_A:
			_act()
		elif event.button_index==JOY_BUTTON_LEFT_SHOULDER:
			_pull()
		elif event.button_index==JOY_BUTTON_X:
			_face_target()
		elif event.button_index==JOY_BUTTON_Y:
			save_local()
		elif event.button_index==JOY_BUTTON_BACK:
			_map()
		elif event.button_index==JOY_BUTTON_START:
			load_local()

func _resume() -> void:
	finished = false
	mill.kitchen.state.finished = false
	_clear(true)
	_message("还可以再去磨坊走一趟。")

func _pull() -> void:
	last_result = mill.pull_cord(walker.position,int(mill.kitchen.state.request)+1)
	_message(last_result.text,4.3)
	if last_result.ok:
		dial.response = 1.0
	_update_hud()

func _act() -> void:
	# 空地按键不会提交给工位。实际序号只由账本维护，读档后也不会跳号。
	last_result = mill.use_near(walker.position,int(mill.kitchen.state.request)+1)
	_message(last_result.text,4.8)
	if not last_result.ok:
		return
	if last_result.has("guide"):
		if last_result.has("route") and guide==last_result.route:
			guide = ""
			chosen = last_result.route
			_message("再去外廊看看。收缆处也能转身回栈。")
		else:
			guide = last_result.get("route",last_result.key)
			chosen = ""
		_face_target()
	elif last_result.key=="return":
		chosen = ""
		guide = ""
		if allow_save:
			if not save_local():
				return
			_message(last_result.text+"  已保存。",6.0)
		else:
			_message("本次试走已到栈口，未写玩家档。")
		finished = true
		_clear(true)
	dial.response = 1.0

func _outside() -> String:
	var q := walker.position-O
	if q.z< -116 and q.x>6.5 and q.z< -absf(q.x)-50:
		return "D38_43"
	if absf(q.x)>66 and q.z>=-absf(q.x)-50:
		return "D42_43" if q.x<0 else "D43_44"
	return ""

func _trail_target(p: Vector3,id: String,back: bool) -> Vector3:
	var trail: PackedVector3Array = mill.road.trails[id]
	var best := INF
	var nearest := 0
	for i in trail.size():
		var d := trail[i].distance_squared_to(p)
		if d<best:
			best = d
			nearest = i
	var next := clampi(nearest+(-1 if back else 1),0,trail.size()-1)
	var a := trail[nearest]
	var u := a.direction_to(trail[next])
	if p.distance_to(a)>1.35 and (p-a).dot(u)<.16:
		return a
	return trail[next]

func _goal() -> Dictionary:
	var p := walker.position
	var outside := _outside()
	if outside!="":
		var back := guide!="" or (chosen!="" and chosen!=outside)
		return {"name":"循灯回栈" if back else Atlas.LABELS[outside],"p":_trail_target(p,outside,back)}
	if guide!="":
		if p.distance_to(O)<.98 or p.distance_to($Mill/Return.position)<.98:
			guide = ""
			chosen = "return"
		else:
			return {"name":"循灯回栈","p":guidance.next(p,"return")}
	var key := mill.kitchen.suggestion() if chosen=="" else chosen
	var stop: Array = mill.road.stops[key]
	return {"name":Atlas.LABELS.get(key,stop[1]),"p":guidance.next(p,key)}

func _face_target() -> void:
	var v: Vector3 = _goal().p-walker.position
	if v.length_squared()>.04:
		yaw = atan2(-v.x,-v.z)

func _move(dt: float) -> void:
	var input := Vector2(float(keys.has(KEY_D) or keys.has(KEY_RIGHT))-float(keys.has(KEY_A) or keys.has(KEY_LEFT)),
		float(keys.has(KEY_S) or keys.has(KEY_DOWN))-float(keys.has(KEY_W) or keys.has(KEY_UP)))
	var move_axis := Vector2(sticks.get(JOY_AXIS_LEFT_X,0.0),sticks.get(JOY_AXIS_LEFT_Y,0.0))
	input += (move_axis if move_axis.length()>.17 else Vector2.ZERO)+touch_move
	input = input.limit_length()
	yaw = wrapf(yaw-float(sticks.get(JOY_AXIS_RIGHT_X,0.0))*dt*2.46,-PI,PI)
	pitch = clampf(pitch+float(sticks.get(JOY_AXIS_RIGHT_Y,0.0))*dt*1.62,-.34,.76)
	var speed := 7.35 if keys.has(KEY_SHIFT) or keys.has(200000000+JOY_BUTTON_RIGHT_SHOULDER) or touch_move.length()>.96 else 4.68
	var wish := Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)*speed
	var v := Vector3(walker.velocity.x,0,walker.velocity.z).move_toward(wish,(32.0 if input.is_zero_approx() else 21.0)*dt)
	var old := walker.position
	var trial := old+v*dt
	if mill.blocked(trial):
		if not mill.blocked(old+Vector3(v.x,0,0)*dt):
			v.z = 0
		elif not mill.blocked(old+Vector3(0,0,v.z)*dt):
			v.x = 0
		else:
			v = Vector3.ZERO
	walker.velocity = v
	walker.velocity.y = -.9 if walker.is_on_floor() else -2.4
	walker.move_and_slide()
	if mill.blocked(walker.position) or absf(mill.floor_height(walker.position)-walker.position.y)>.24:
		walker.position = old
		walker.velocity = Vector3.ZERO
	if v.length_squared()>.012:
		$Walker/ActorMount.rotation.y = lerp_angle($Walker/ActorMount.rotation.y,atan2(-v.x,-v.z),1.0-exp(-dt*11.0))
		var q := walker.position-O
		var decking := mill.road.in_roof(walker.position) or (absf(q.x)<3.67 and q.z< -50 and q.z> -96 and q.y>.03) or (absf(q.x)>13 and absf(q.x)<58 and absf(q.z+105)<3.71)
		mill.sound.stride(walker.position,walker.position.distance_to(old),decking)
	mill.set_focus(walker.position)

func _aim(dt: float,snap:=false) -> void:
	var pivot := walker.position+Vector3.UP*1.53
	var boom := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var length := 2.45 if mill.road.in_roof(walker.position) else 3.69
	# 扫过近裁面外接球，连读档第一帧也要避开门框和矮梁。收臂立即生效，放臂缓出。
	boom_query.transform = Transform3D(Basis.IDENTITY,pivot)
	boom_query.motion = boom*length
	var travel := get_world_3d().direct_space_state.cast_motion(boom_query)
	if travel.size()==2 and travel[0]<1.0:
		length = maxf(.08,length*travel[0]-.026)
	range_now = length if snap or length<range_now else lerpf(range_now,length,1.0-exp(-dt*7.5))
	camera.position = pivot+boom*range_now
	camera.rotation = Vector3(-pitch,yaw,0)

func _update_hud() -> void:
	var goal := _goal()
	var gap: Vector3 = goal.p-walker.position
	dial.direction = yaw-atan2(-gap.x,-gap.z)
	dial.target = "%s   %d 米" % [goal.name,roundi(gap.length())]
	dial.finished = finished
	var k := mill.nearby(walker.position)
	dial.action = ""
	dial.cord = ""
	if not k.is_empty():
		dial.action = mill.road.stops[k][1]
		if k=="sluice":
			dial.action = "落下水闸" if mill.kitchen.state.sluice else "抬起水闸"
		elif mill.can_pull(k,walker.position):
			dial.cord = "停水" if mill.kitchen.state.sluice else "复闸"
			dial.action = ""
		elif mill.kitchen.state.work==k and mill.works.lanyards.has(k):
			dial.action = ""
			dial.cord = "靠近朱环"
		if k!=last_stop:
			dial.response = 1
	last_stop = k
	dial.summary = mill.kitchen.status()
	var s := mill.kitchen.state
	dial.fraction = s.travel if s.line>=0 else (s.progress if s.work!="" else -1.0)
	dial.queue_redraw()

func _physics_process(dt: float) -> void:
	if not first_ready:
		return
	if atlas.visible:
		if not map_axis.is_zero_approx():
			atlas.shift(-map_axis*dt*422)
		return
	toast_time = maxf(0,toast_time-dt)
	if toast_time==0:
		dial.toast = ""
	dial.response = maxf(0,dial.response-4.0*dt)
	if not finished:
		_move(dt)
		_aim(dt)
	_update_hud()
