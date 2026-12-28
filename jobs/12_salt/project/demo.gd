extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/12_salt/module.tscn")
const Relief := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const Craft := preload("res://districts/glass_tide/modules/12_salt/craft.gd")
const START_FOCUS := Relief.LOOK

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
				night_amount = 1.0 - night_amount
				module.set_night(night_amount)
				_light()
			KEY_L:
				low_detail = not low_detail
				module.set_low_detail(low_detail)
			KEY_R:
				focus = START_FOCUS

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
	camera.position = focus + (Relief.VIEW - Relief.LOOK)
	camera.look_at(focus, Vector3.UP)

func _update_hud() -> void:
	if not hud:
		return
	var ground: float = module.floor_height(focus)
	var state := "蓝时刻" if night_amount > 0.5 else "落日"
	var detail := "低配" if low_detail else "完整细节"
	var blocked_state := "阻挡" if module.blocked(focus) else "可通行"
	hud.text = "桂蜜台 / 12_salt    %s    %s\n机位 %.0f, %.0f    地表 %.1fm    %s\nWASD移动  N日夜  L低配  R复位" % [state, detail, focus.x, focus.z, ground, blocked_state]
