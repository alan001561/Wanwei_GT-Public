extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/11_lagoon/module.tscn")
const Module := preload("res://districts/glass_tide/modules/11_lagoon/lagoon_module.gd")
const VIEWS := [
	[Vector3(-534,24,10073),Vector3(-482,3.5,10030)],
	[Vector3(-519,2.1,10029),Vector3(-511,1.9,10021)],
	[Vector3(-432,2.8,9962),Vector3(-425,1.4,9953)],
	[Vector3(-308,3,10095),Vector3(-298,1.3,10106)]
]
var view := 0
var yaw := 2.35619
var lagoon: Module
var env := Environment.new()
var sun := DirectionalLight3D.new()
var actor: CharacterBody3D
var camera: Camera3D
var status_label: Label
var night_amount := 0.0
var low_detail := false
var tide_levels := [-0.35, 0.0, 0.45]
var tide_index := 1
var tide_names := ["落潮", "平潮", "涨潮"]

func _ready() -> void:
	_build_demo_environment()
	lagoon = MODULE_SCENE.instantiate()
	lagoon.name = "Lagoon11Runtime"
	add_child(lagoon)
	_build_test_actor()
	_build_camera()
	_build_hud()
	_apply_sky()
	_position_camera()

func _position_camera() -> void:
	if view:
		camera.position = VIEWS[view-1][0]
		camera.look_at(VIEWS[view-1][1])
	else:
		camera.position = actor.position+Vector3.UP*1.6
		camera.rotation = Vector3(-0.13,yaw,0)
	lagoon.set_focus(camera.position)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	).normalized()
	if input != Vector2.ZERO:
		view = 0
	yaw += delta*1.65*(float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))
	var motion := Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)*6.0
	if lagoon.floor_height(actor.position+motion*delta)<0.6:
		motion = Vector3.ZERO
	actor.velocity = motion+Vector3.UP*(actor.velocity.y-delta*12.0)
	actor.move_and_slide()
	var h := lagoon.floor_height(actor.position)
	_position_camera()
	var boat_depth := lagoon.boat_depth(Vector3(-425.0, 0.0, 9980.0), 0.8)
	var route_check: Dictionary = lagoon.route_diagnostic("11_lagoon_route_home_loop")
	status_label.text = "莲糖湾　1–4 观景　0 回到栈桥　H 隐藏\nWASD 行走　← → 转向　N 昼夜　L 低档　T 潮位\n%s %+.2f m　桥面 %.2f m　潮沟离水 %.2f m\n会船区船底余量 %.2f m　双人净宽 %s" % [
		tide_names[tide_index],lagoon.tide_level(),h,lagoon.route_diagnostic("11_lagoon_route_root_tide").min_freeboard_m,
		boat_depth, "通过" if route_check["two_person_ok"] else "不足"
	]

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode>=KEY_0 and event.keycode<=KEY_4:
		view = event.keycode-KEY_0
		_position_camera()
	if event.keycode==KEY_H:
		status_label.get_parent().visible = not status_label.get_parent().visible
	if event.keycode==KEY_N:
		night_amount = 1.0 - night_amount
		_apply_sky()
	if event.keycode==KEY_L:
		low_detail = not low_detail
		lagoon.set_low_detail(low_detail)
	if event.keycode==KEY_T:
		tide_index = (tide_index + 1) % tide_levels.size()
		lagoon.set_tide(tide_levels[tide_index])

func _build_demo_environment() -> void:
	var env_node := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c0e7ed")
	env.fog_enabled = true
	env.fog_density = 0.0025
	env_node.environment = env
	add_child(env_node)
	sun.rotation_degrees = Vector3(-42,-28,0)
	sun.light_color = Color("fff1ce")
	add_child(sun)

func _apply_sky() -> void:
	env.background_color = Color("b2e1e6").lerp(Color("142b43"),night_amount)
	env.fog_light_color = env.background_color
	env.ambient_light_energy = lerpf(0.8,0.38,night_amount)
	sun.light_energy = lerpf(1.14,0.24,night_amount)
	lagoon.set_night(night_amount)

func _build_test_actor() -> void:
	actor = CharacterBody3D.new()
	actor.name = "DemoTestCharacter"
	actor.position = Vector3(-422.0, 1.71, 9954.0)
	actor.floor_snap_length = 0.25
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	actor.add_child(collider)
	add_child(actor)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.current = true
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	var panel := ColorRect.new()
	panel.position = Vector2(22.0, 20.0)
	panel.size = Vector2(455.0, 122.0)
	panel.color = Color(0.02, 0.12, 0.14, 0.78)
	layer.add_child(panel)
	status_label = Label.new()
	status_label.position = Vector2(38.0, 34.0)
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color("#d6fff5"))
	layer.add_child(status_label)
	add_child(layer)

