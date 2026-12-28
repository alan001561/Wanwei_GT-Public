extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/12_salt/module.tscn")
const Relief := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const Craft := preload("res://districts/glass_tide/modules/12_salt/craft.gd")
const START_FOCUS := Relief.LOOK
const VIEWS := [
	[Relief.VIEW-Relief.ORIGIN,Relief.LOOK-Relief.ORIGIN,46.0,"港湾"],
	[Vector3(-71,4.98,-7.2),Vector3(-70.2,3.53,-14),53.0,"堤上"],
	[Vector3(-71,4.35,-11.15),Vector3(-67.02,2.98,-14),44.0,"看卤"],
	[Vector3(-3,11.5,-2.6),Vector3(19.1,18.4,-13.9),62.0,"迎风"],
	[Vector3(16.65,8.46,-12.42),Vector3(17,7.76,-16),46.0,"磨眼"],
	[Vector3(139.57,25.86,3.9),Vector3(136.35,24.99,4.5),44.0,"分糕"]
]
var view_id := 0

var module: Node3D
var camera: Camera3D
var environment: WorldEnvironment
var hud: Label
var focus := START_FOCUS
var night_amount := 0.0
var low_detail := false
var sunlight: DirectionalLight3D

func _ready() -> void:
	module = MODULE_SCENE.instantiate()
	add_child(module)
	# 海面只在独立演示中补齐，总装共用总控海面。
	var bay := Craft.new()
	bay.face(Vector3(-600,0,-600),Vector3(600,0,-600),Vector3(600,0,600),
		Vector3(-600,0,600),Color("298d98"),Vector3.UP)
	var sea := bay.finish(self,"DemoSea",module.finishes.liquid)
	sea.position = Relief.ORIGIN
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_environment()
	_build_camera()
	_build_hud()
	_update_camera()

func _process(delta: float) -> void:
	if view_id!=0:
		return
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0
	if direction.length() > 0.01:
		focus.x += direction.x * 90.0 * delta
		focus.z += direction.y * 90.0 * delta
		focus.x = clampf(focus.x, -10490.0, -9990.0)
		focus.z = clampf(focus.z, 10246.0, 10746.0)
	_update_camera()
	_update_hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_N:
				night_amount = 0.52 if night_amount==0.0 else (1.0 if night_amount<1.0 else 0.0)
				module.set_night(night_amount)
				_light()
			KEY_L:
				low_detail = not low_detail
				module.set_low_detail(low_detail)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_R:
				view_id = 0 if event.keycode==KEY_R else event.keycode-KEY_1
				focus = Relief.ORIGIN+VIEWS[view_id][1]
				_update_camera()
		_update_hud()

func _build_environment() -> void:
	environment = WorldEnvironment.new()
	environment.name = "DemoEnvironment"
	var resource := Environment.new()
	resource.background_mode = Environment.BG_COLOR
	resource.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	resource.fog_enabled = true
	resource.fog_density = 0.00175
	environment.environment = resource
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-32,-57,0)
	add_child(sunlight)
	_light()

func _light() -> void:
	var sky := environment.environment
	sky.background_color = Color("ffd9b2").lerp(Color("394969"),night_amount)
	sky.fog_light_color = sky.background_color
	sky.ambient_light_color = Color("c5e2f2").lerp(Color("8398cb"),night_amount)
	sky.ambient_light_energy = lerpf(0.64,0.36,night_amount)
	sunlight.light_color = Color("ffdfae").lerp(Color("99b8ff"),night_amount)
	sunlight.light_energy = lerpf(1.16,0.34,night_amount)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "ValidationCamera"
	camera.current = true
	camera.fov = 46.0
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ValidationHUD"
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(28.0, 24.0)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_color", Color("#e8f4e7"))
	layer.add_child(hud)

func _update_camera() -> void:
	if not camera or not module:
		return
	module.set_focus(focus)
	camera.fov = VIEWS[view_id][2]
	camera.position = focus + (VIEWS[view_id][0]-VIEWS[view_id][1])
	camera.look_at(focus, Vector3.UP)

func _update_hud() -> void:
	if not hud:
		return
	var ground: float = module.floor_height(focus)
	var state := "日间" if night_amount==0.0 else ("暮色" if night_amount<1.0 else "蓝时刻")
	var detail := "低配" if low_detail else "完整细节"
	var blocked_state := "阻挡" if module.blocked(focus) else "可通行"
	hud.text = "桂蜜台 / %s    %s    %s\n注视点 %.0f, %.0f    地表 %.1fm    %s\n1–6 选景  WASD 移总览  N 日暮夜  L 低配  R 复位" % [VIEWS[view_id][3],state,detail,focus.x,focus.z,ground,blocked_state]
