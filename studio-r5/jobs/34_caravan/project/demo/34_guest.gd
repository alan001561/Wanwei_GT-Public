extends Node3D
## 独立入口只控制食车。镜头、环境、输入、存退都不随本区模块移植。
const Caravan=preload("res://districts/glass_deep/34_caravan/34_module.gd")
const Slot=preload("34_slot.gd")
const Steps=preload("res://districts/glass_deep/34_caravan/34_roads.gd")
@onready var district: Caravan=$"34_caravan"
@onready var cart: Node3D=$"34_handcart"
@onready var eye: Camera3D=$"34_camera"
@onready var sun: DirectionalLight3D=$"34_sky_light"
@onready var air: WorldEnvironment=$"34_air"
@onready var canvas: CanvasLayer=$"34_canvas"

var slot:=Slot.new()
var parcel_box: MeshInstance3D
var wheels: Array[MeshInstance3D]=[]
var velocity:=Vector3.ZERO
var heading:=0.
var pitch:=.32
var follow:=5.6
var camera_reach:=5.6
var _cam_probe:=PhysicsShapeQueryParameters3D.new()
var _note: Label
var _objective: Label
var _action: Label
var _controls: Label
var _hint_time:=0.
var _refresh:=0.
var _active:=true
var _drag:=false
var _pressed:={}
var _bounce: Tween
var _homeward:=false
var _help:=false
var _yaw_cart:=0.
var _spin:=0.

func _ready() -> void:
	var stage:=district.stage
	stage.mount(cart,"cart",Vector3.ZERO)
	for side in [-1,1]:
		wheels.append(stage.mount(cart,"wheel",Vector3(side*.61,.43,0)))
	parcel_box=stage.mount(cart,"chest",Vector3(0,.605,0))
	var sphere:=SphereShape3D.new()
	sphere.radius=.185
	_cam_probe.shape=sphere
	_cam_probe.collision_mask=3
	air.environment=air.environment.duplicate()
	_ui()
	_spawn()
	_sync()
	if district.blocked(cart.position) or not is_equal_approx(district.floor_height(cart.position),cart.position.y):
		push_error("34_caravan 出生坪不可达")
		return
	print("34_GUEST_READY | 回灯坪 ",cart.position," | 活动分区 ",stage.live.size()," | 食车与双轮已就位")

func _spawn() -> void:
	velocity=Vector3.ZERO
	_yaw_cart=0.
	heading=0.
	pitch=.32
	follow=5.6
	camera_reach=follow
	_homeward=false
	cart.transform=Transform3D(Basis.IDENTITY,district.get_node("Spawn").position)
	district.set_focus(cart.position)
	_position_camera(0.,false)
	_refresh=0.

func _label(text: String,size: int,ink: Color,where: Vector2,extent: Vector2,anchor: Vector2) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_override("font",district.stage.font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",ink)
	l.add_theme_constant_override("outline_size",3)
	l.add_theme_color_override("font_outline_color",Color("1f1a23bd"))
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.anchor_left=anchor.x
	l.anchor_right=anchor.x
	l.anchor_top=anchor.y
	l.anchor_bottom=anchor.y
	l.offset_left=where.x
	l.offset_right=where.x+extent.x
	l.offset_top=where.y
	l.offset_bottom=where.y+extent.y
	canvas.add_child(l)
	return l

func _box(l: Label,tone: Color) -> void:
	var backing:=StyleBoxFlat.new()
	backing.bg_color=tone
	backing.set_corner_radius_all(8)
	backing.border_color=Color("cba46a96")
	backing.border_width_bottom=2
	backing.content_margin_left=16
	backing.content_margin_right=16
	l.add_theme_stylebox_override("normal",backing)

func _ui() -> void:
	_objective=_label("",20,Color("ffe3ac"),Vector2(26,26),Vector2(428,57),Vector2.ZERO)
	_box(_objective,Color("162231d9"))
	_controls=_label("H   操作",17,Color("ffedc4"),Vector2(-378,27),Vector2(350,44),Vector2(1,0))
	_controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_note=_label("",22,Color("fff2d6"),Vector2(-470,-211),Vector2(940,78),Vector2(.5,1))
	_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_box(_note,Color("202238e6"))
	_note.visible=false
	_action=_label("",20,Color("fff2d6"),Vector2(-318,-98),Vector2(636,54),Vector2(.5,1))
	_box(_action,Color("2b1f29db"))

func _sync() -> void:
	parcel_box.visible=district.parcel==Caravan.HELD
	$"34_relight".visible=district.parcel==Caravan.HOME
	var t:=district.night
	sun.light_energy=lerpf(1.8,.49,t)
	sun.light_color=Color("ffe0b7").lerp(Color("aec6ff"),t)
	sun.shadow_enabled=not district.low
	air.environment.ambient_light_energy=lerpf(.78,.41,t)
	air.environment.fog_light_color=Color("485d73").lerp(Color("1b2741"),t)
	air.environment.background_color=air.environment.fog_light_color
	air.environment.fog_density=.021 if district.low else .014
	eye.far=207. if district.low else 332.
	_refresh=0.
	_guide()

func _say(line: String) -> void:
	if line.is_empty(): return
	_note.text=line
	_note.visible=true
	_hint_time=4.8
	if _bounce and _bounce.is_valid(): _bounce.kill()
	_note.pivot_offset=_note.size*.5
	_note.scale=Vector2.ONE*.94
	_bounce=create_tween()
	_bounce.tween_property(_note,"scale",Vector2.ONE,.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _guide() -> void:
	var p:=cart.position
	var code:=district.nearby(p)
	var done:=district.parcel==Caravan.HOME
	var target: Vector3=district.sites.spots.fruit.position if district.parcel==Caravan.EMPTY else Steps.BACK
	var destination:="枣脯案" if district.parcel==Caravan.EMPTY else "回灯石"
	if _homeward:
		target=Steps.BACK
		destination="回灯石"
	var q:=target-p
	var meters:=q.length()
	if meters>46:
		var guide:=district.routes.guide(p,"yard")
		if not guide.is_empty() and guide.length-guide.s>25.:
			q=district.routes.along(guide,guide.s+19.)-p
			meters=guide.length-guide.s
			destination="回灯坪"
	var local:=Basis(Vector3.UP,-heading)*q
	var sector:=posmod(roundi(atan2(local.x,-local.z)*4./PI),8)
	var direction: String=["前方","右前","右侧","右后","身后","左后","左侧","左前"][sector]
	_objective.text="枣灯驿道    ·    %s      %s  %d 米"%[destination,direction,roundi(meters)]
	if done and code=="return": _objective.text="枣灯驿道    ·    双灯已明"
	var line:="WASD 推车    方向键或右键转身    H 查看操作"
	if code!="":
		var spot: Dictionary=district.sites.spots[code]
		match spot.verb:
			"fruit": line="E   包一份枣脯" if district.parcel==Caravan.EMPTY else "E   查看枣脯案"
			"return":
				line="E   交回枣脯，点亮回灯" if district.parcel==Caravan.HELD else "K   保存     X   保存并结束旅程"
			"border": line="E   "+spot.title+"  ·  循灯返程"
			_: line="E   "+spot.title
	_action.text=line
	_controls.text="H   收起操作\nWASD  推车     Shift  快走\n方向键 / 右键  转向     滚轮  远近\nE  查看     R  循路返程     L  读档\nN  明暗      F  画质      回灯石可存退" if _help else "H   操作"
	_controls.vertical_alignment=VERTICAL_ALIGNMENT_TOP

func interact() -> void:
	var code:=district.nearby(cart.position)
	if code.is_empty(): return
	var previous:=district.parcel
	var reply:=district.interact(cart.position)
	if code.begins_with("border_"): _homeward=true
	if previous!=district.parcel:
		_homeward=false
	_sync()
	_say(reply)

func save_at_return() -> bool:
	if district.nearby(cart.position)!="return":
		_say("请把食车推到回灯石的双灯下。")
		return false
	if district.parcel==Caravan.HELD:
		_say("按 E 交回枣脯后再保存。")
		return false
	var saved_here:=slot.save(district.snapshot())
	_say(slot.note)
	return saved_here

func resume_at_spawn() -> bool:
	var pack:=slot.recover()
	if pack.is_empty():
		_say(slot.note)
		return false
	_clear_input()
	district.restore(pack)
	if not district.last_problem.is_empty():
		_say(district.last_problem)
		return false
	_spawn()
	_sync()
	_say(slot.note if not slot.note.is_empty() else "回灯石的记录已读入。")
	return true

func _clear_input() -> void:
	_pressed.clear()
	_drag=false
	velocity=Vector3.ZERO

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_active=false
			_clear_input()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_active=true
		NOTIFICATION_EXIT_TREE:
			_clear_input()

func _unhandled_input(event: InputEvent) -> void:
	if not _active: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT: _drag=event.pressed
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP: follow=maxf(follow-.48,2.4)
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN: follow=minf(follow+.48,8.4)
	elif event is InputEventMouseMotion and _drag:
		heading-=event.relative.x*.0041
		pitch=clampf(pitch+event.relative.y*.003,.08,.85)
	elif event is InputEventKey and not event.echo:
		var key: int=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if not event.pressed:
			_pressed.erase(key)
			return
		_pressed[key]=true
		match key:
			KEY_E: interact()
			KEY_H,KEY_ESCAPE: _help=not _help
			KEY_R: _homeward=not _homeward
			KEY_K: save_at_return()
			KEY_X:
				if save_at_return(): get_tree().quit()
			KEY_L: resume_at_spawn()
			KEY_N:
				district.set_night(.97 if district.night<.5 else .17)
				_sync()
			KEY_F:
				district.set_low_detail(not district.low)
				_sync()
		_refresh=0.

func _axis(positive: Key,negative: Key) -> float:
	return float(_pressed.has(positive))-float(_pressed.has(negative))

func _physics_process(dt: float) -> void:
	if not _active: return
	heading+=_axis(KEY_LEFT,KEY_RIGHT)*dt*1.96
	pitch=clampf(pitch+_axis(KEY_DOWN,KEY_UP)*dt*.74,.08,.85)
	var steer:=Vector3(_axis(KEY_D,KEY_A),0,_axis(KEY_S,KEY_W))
	drive(Basis(Vector3.UP,heading)*steer,_pressed.has(KEY_SHIFT),dt)
	_position_camera(dt,true)
	_refresh-=dt
	if _refresh<=0.:
		_guide()
		_refresh=.115
	if _hint_time>0.:
		_hint_time-=dt
		if _hint_time<=0.: _note.visible=false

func _clear_cart(p: Vector3,b: Basis) -> bool:
	if not district.can_fit(p,.77): return false
	for probe in [b.z*1.17,b.z*1.44,-b.z*.42]:
		if not district.can_fit(p+probe,.51): return false
	for k in [-1,1]:
		if not is_finite(district.floor_height(p+b.x*.68*k)): return false
	return true

func drive(direction: Vector3,fast: bool,dt: float) -> void:
	var wish:=direction.limit_length(1.)*(6.1 if fast else 3.38)
	velocity=velocity.move_toward(wish,dt*(18. if wish.is_zero_approx() else 11.))
	if velocity.is_zero_approx(): return
	var pos:=cart.position
	var wanted:=atan2(-velocity.x,-velocity.z)
	var next_yaw:=rotate_toward(_yaw_cart,wanted,dt*6.8)
	var b:=Basis(Vector3.UP,next_yaw)
	var next:=pos+velocity*dt
	if not _clear_cart(next,b):
		b=Basis(Vector3.UP,_yaw_cart)
		next_yaw=_yaw_cart
		if not _clear_cart(next,b):
			velocity=Vector3.ZERO
			return
	_yaw_cart=next_yaw
	var y:=district.floor_height(next)
	var left:=district.floor_height(next-b.x*.61)
	var right:=district.floor_height(next+b.x*.61)
	var fore:=district.floor_height(next-b.z*.46)
	var aft:=district.floor_height(next+b.z*.46)
	if not (is_finite(left) and is_finite(right) and is_finite(fore) and is_finite(aft)):
		velocity=Vector3.ZERO
		return
	next.y=y
	var slope:=atan2(fore-aft,.92)
	var bank:=atan2(right-left,1.22)
	cart.transform=Transform3D(b*Basis(Vector3.RIGHT,slope)*Basis(Vector3.BACK,bank),next)
	_spin=fmod(_spin-(next-pos).dot(-b.z)/.43,TAU)
	for i in 2:
		var wheel:=wheels[i]
		wheel.rotation.x=_spin
		var contact:=left if i==0 else right
		wheel.position.y=(contact+.43-y-cart.basis.x.y*wheel.position.x)/cart.basis.y.y
	district.set_focus(next)

func _position_camera(dt: float,query: bool) -> void:
	var pivot:=cart.position+Vector3.UP*1.19
	var toward:=Basis(Vector3.UP,heading)*Vector3(0,sin(pitch),cos(pitch))
	var reach:=follow
	if query:
		_cam_probe.transform=Transform3D(Basis.IDENTITY,pivot)
		_cam_probe.motion=toward*follow
		var hit:=get_world_3d().direct_space_state.cast_motion(_cam_probe)
		if hit.size()==2 and hit[0]<1.: reach=maxf(.12,follow*hit[0]-.07)
	camera_reach=minf(reach,lerpf(camera_reach,reach,1.-exp(-dt*8.)))
	eye.position=pivot+toward*camera_reach
	eye.look_at(pivot,Vector3.UP)
