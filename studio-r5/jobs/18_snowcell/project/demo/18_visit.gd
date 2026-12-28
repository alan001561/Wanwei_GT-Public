extends Node3D
## 独立本地访客。所有控制输入汇入 drive / use_near / save_now / load_now。

const Cell = preload("res://districts/glass_deep/18_snowcell/18_cell.gd")
const Book = preload("res://demo/18_book.gd")
const Ledger18 = preload("res://demo/18_hud.gd")
const Guide = preload("res://demo/18_way.gd")
const Sound = preload("res://demo/18_sound.gd")
@onready var place: Cell = get_node("18_snowcell")
@onready var look: Node3D = get_node("18_look")
@onready var boom: SpringArm3D = get_node("18_look/18_boom")
@onready var camera: Camera3D = get_node("18_look/18_boom/18_camera")
@onready var key_light: DirectionalLight3D = get_node("18_glacier_light")
@onready var air: Environment = get_node("18_atmosphere").environment
var book: Book
var way := Guide.new()
var overlay := Ledger18.new()
var sound := Sound.new()
var yaw := 0.
var pitch := -.185
var velocity := Vector3.ZERO
var test_slot := ""
var spectator: Node3D
var dragging := false
var focused := true
var ready_ok := false
var headless_smoke := false
var walking := 0.
var _move_touch := -1
var _look_touch := -1
var _touch_start := Vector2.ZERO
var _touch_vec := Vector2.ZERO
var _ignored := false
var _key_lock := {}
var _clock := 0.

func _ready() -> void:
	if not place.floor_valid:
		push_error("白绒冰坊主场景缺少可达地坪或实物")
		return
	var args := OS.get_cmdline_user_args()
	headless_smoke = args.has("--smoke")
	var slot := "guest" if args.has("--guest") else "local"
	if test_slot.begins_with("check_"):
		slot = test_slot
	book = Book.new(slot)
	way.setup(place)
	way.refresh(place,true)
	sound.name = "18_sound"
	add_child(sound)
	overlay.view = self
	get_node("18_canvas").add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.response.connect(_on_response)
	for arg in args:
		if arg.begins_with("--actor="):
			_mount_actor(arg.trim_prefix("--actor="))
	light(0.)
	_camera(0.,true)
	ready_ok = true
	overlay.notice("暖房门外有一架冰橇。靠近后按 E 握住推杆。")
	if headless_smoke:
		print("白绒冰坊主场景已装入 | 起点 ",place.focus," | 送乳实物 ",place.service.parts.size(),
			" | 路线 ",place.routes.size()," | 当前相机 ",camera.current," | 档槽 ",book.slot)

func _mount_actor(path: String) -> void:
	# 独立测试只接受演示层已获许可、已导入的现成人体。运行模块不拥有角色。
	if not path.begins_with("res://demo/18_guest/18_") or path.contains("..") or path.contains("\\") or not path.ends_with(".glb") or not ResourceLoader.exists(path):
		push_warning("未找到本组已获准的测试人体，沿用空挂点")
		return
	var source := load(path) as PackedScene
	if source==null:
		return
	var candidate := source.instantiate() as Node3D
	if candidate==null or candidate.find_children("*","Skeleton3D",true,false).is_empty():
		if candidate:
			candidate.free()
		return
	spectator = candidate
	place.get_node("18_actor_socket").add_child(candidate)

func light(n: float) -> void:
	place.set_night(n)
	air.ambient_light_energy = lerpf(.68,.39,n)
	air.background_color = Color("1e3856").lerp(Color("09162a"),n)
	air.fog_light_color = Color("527fa4").lerp(Color("132f54"),n)
	key_light.light_energy = lerpf(1.01,.32,n)

func _on_response(key: String, msg: String, ok: bool) -> void:
	if key!="return" or not ok:
		overlay.notice(msg,ok)
		sound.cue(key,ok)

func _clear() -> void:
	dragging = false
	_move_touch = -1
	_look_touch = -1
	_touch_vec = Vector2.ZERO
	velocity = Vector3.ZERO
	_key_lock.clear()
	_ignored = true

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused = false
		_clear()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focused = true

func _rotate_camera(v: Vector2) -> void:
	yaw = wrapf(yaw-v.x*.004,-PI,PI)
	pitch = clampf(pitch-v.y*.0032,-.97,.52)

func _unhandled_input(event: InputEvent) -> void:
	if not ready_ok or not focused:
		return
	# 隔离测试仅接受显式投递给演示窗口的测试键，不接收桌面上的异步输入。
	if not test_slot.is_empty() and (event.device!=18 or not event is InputEventKey):
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			boom.spring_length = clampf(boom.spring_length+(.38 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.38),2.,6.4)
	elif event is InputEventMouseMotion and dragging:
		_rotate_camera(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed and event.position.y>get_viewport().get_visible_rect().size.y*.75 and event.position.x>get_viewport().get_visible_rect().size.x*.39:
			use_near()
		elif event.pressed and event.position.x<get_viewport().get_visible_rect().size.x*.44:
			_move_touch = event.index
			_touch_start = event.position
		elif event.pressed:
			_look_touch = event.index
		elif event.index==_move_touch:
			_move_touch = -1
			_touch_vec = Vector2.ZERO
		elif event.index==_look_touch:
			_look_touch = -1
	elif event is InputEventScreenDrag:
		if event.index==_move_touch:
			_touch_vec = ((event.position-_touch_start)/77.).limit_length()
		elif event.index==_look_touch:
			_rotate_camera(event.relative)
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_A:
			use_near()
		elif event.button_index==JOY_BUTTON_B:
			toggle_sled()
	elif event is InputEventKey:
		if not event.pressed:
			_key_lock.erase(event.keycode)
			return
		if event.echo or _key_lock.has(event.keycode):
			return
		_key_lock[event.keycode] = true
		match event.keycode:
			KEY_E: use_near()
			KEY_Q: toggle_sled()
			KEY_F5: save_now()
			KEY_F9: load_now()
			KEY_N: light(1.-place.night)
			KEY_L:
				place.set_low_detail(not place.low)
				key_light.shadow_enabled = not place.low
				overlay.notice("低档 · 保留路标与器物" if place.low else "细节已恢复")
			KEY_G:
				place.guide_home = not place.guide_home
				way.refresh(place,true)
			KEY_H: overlay.show_keys = not overlay.show_keys
			KEY_M:
				sound.mute()
				overlay.notice("已静音" if sound.muted else "声音已恢复")
			KEY_ENTER,KEY_KP_ENTER:
				if place.ended:
					place.ended = false
					overlay.notice("归灯还在，随时可以再出发。")
			KEY_ESCAPE:
				_clear()
				if place.ended or save_now():
					get_tree().quit()

func toggle_sled() -> bool:
	var ok := place.park() if place.pushing else place.interact("sled")
	way.refresh(place,true)
	return ok

func use_near() -> bool:
	if place.ended:
		return false
	var key := place.nearby()
	if key=="":
		overlay.notice("再走近一些，灯下可动手。",false)
		return false
	var before := place.snapshot() if key=="return" else {}
	var ok := place.interact(key)
	if ok and key=="return":
		velocity = Vector3.ZERO
		if not book.save(place):
			place.restore(before)
			overlay.notice(book.note,false)
			ok = false
		else:
			sound.cue("return",true)
	way.refresh(place,true)
	return ok

func save_now() -> bool:
	var ok := book.save(place)
	overlay.notice(book.note,ok)
	return ok

func load_now() -> bool:
	var ok := book.load_trip(place)
	if ok:
		_clear()
		way.refresh(place,true)
		_camera(0.,true)
	overlay.notice(book.note,ok)
	return ok

func drive(direction: Vector3, dt: float, fast: bool=false) -> float:
	if not ready_ok or place.ended:
		return 0.
	dt = clampf(dt,0.,.125)
	direction.y = 0.
	var pace := (5.95 if place.pushing else 7.5) if fast else (3.68 if place.pushing else 4.3)
	var target := direction.limit_length()*pace
	velocity = velocity.move_toward(target,dt*(22. if target.length()>.05 else 31.))
	var walked := place.walk(velocity*dt,dt)
	if spectator and velocity.length()>.04:
		spectator.rotation.y = lerp_angle(spectator.rotation.y,atan2(velocity.x,velocity.z),minf(1.,dt*9.))
	place.advance(dt)
	sound.moved(walked,place.warmth)
	walking += walked
	way.refresh(place)
	_camera(dt,false)
	return walked

func _camera(dt: float, snap: bool) -> void:
	var pivot := place.focus+Vector3.UP*1.59
	if place.pushing:
		pivot += .32*place.heading
	look.position = pivot if snap else look.position.lerp(pivot,1.-exp(-dt*19.))
	look.rotation.y = yaw
	boom.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if not ready_ok or not test_slot.is_empty() or not focused or place.ended:
		return
	if headless_smoke:
		_clock += delta
		if _clock>=1. and _clock-delta<1.:
			print("无窗口试玩一秒 | 地坪 ",place.floor_height(place.focus)," | 引导 ",place.objective()," | 灶灯 ",place.lamps.size())
	var stick := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	stick += _touch_vec
	var turn := Vector2(Input.get_axis("ui_left","ui_right"),Input.get_axis("ui_up","ui_down"))
	var joy := Input.get_connected_joypads()
	if not joy.is_empty():
		var pad := Vector2(Input.get_joy_axis(joy[0],JOY_AXIS_LEFT_X),Input.get_joy_axis(joy[0],JOY_AXIS_LEFT_Y))
		var right := Vector2(Input.get_joy_axis(joy[0],JOY_AXIS_RIGHT_X),Input.get_joy_axis(joy[0],JOY_AXIS_RIGHT_Y))
		if pad.length()>.19:
			stick += pad
		if right.length()>.19:
			turn += right
	if _ignored:
		if stick.length()<.1 and turn.length()<.1:
			_ignored = false
		stick = Vector2.ZERO
		turn = Vector2.ZERO
	_rotate_camera(turn*delta*510.)
	var request := Vector3(stick.x,0.,stick.y).rotated(Vector3.UP,yaw)
	drive(request,delta,Input.is_key_pressed(KEY_SHIFT))
