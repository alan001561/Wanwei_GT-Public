extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")

const District := preload("res://districts/glass_tide/modules/08_kiln/kiln_module.gd")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
var module: District
var camera: Camera3D
var focus := Ring.ORIGIN+Ring.AIM
var offset := Ring.EYE-Ring.AIM
var sun := DirectionalLight3D.new()
var sky := Environment.new()
var night := false
var low_detail := false
var hud: Label
var _headless_timer: SceneTreeTimer

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = sky
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#b7dadc")
	sky.fog_enabled = true
	sky.fog_density = 0.0019
	add_child(world)
	sun.rotation_degrees = Vector3(-42,-32,0)
	sun.shadow_enabled = true
	add_child(sun)
	module = MODULE_SCENE.instantiate() as District
	add_child(module)
	_daylight()
	_build_camera()
	_build_hud()
	_update_camera()
	_print_smoke_report()
	if OS.has_feature("headless") or DisplayServer.get_name().to_lower().contains("headless"):
		_headless_timer = get_tree().create_timer(1.4)
		_headless_timer.timeout.connect(_quit_headless_smoke)

func _daylight() -> void:
	module.set_night(float(night))
	sky.background_color = Color("#122438") if night else Color("#90c8c8")
	sky.fog_light_color = sky.background_color
	sky.ambient_light_energy = 0.28 if night else 0.81
	sun.light_color = Color("#668dad") if night else Color("#ffddba")
	sun.light_energy = 0.34 if night else 1.14

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo: return
	match event.keycode:
		KEY_N:
			night = not night
			_daylight()
		KEY_L:
			low_detail = not low_detail
			module.set_low_detail(low_detail)
		KEY_1, KEY_2, KEY_3:
			focus = Ring.ORIGIN+Ring.AIM
			offset = [Ring.EYE-Ring.AIM,Vector3(52,34,59),Vector3(160,285,320)][event.keycode-KEY_1]
			if event.keycode==KEY_3: focus = Ring.ORIGIN+Vector3.UP*16

func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction.length() > 0.0:
		focus.x += direction.x * delta * 12.0
		focus.z += direction.y * delta * 12.0
	if Input.is_key_pressed(KEY_Q):
		offset = offset.normalized()*maxf(4.0,offset.length()*(1.0-delta))
	if Input.is_key_pressed(KEY_E):
		offset = offset.normalized()*minf(890.0,offset.length()*(1.0+delta))
	_update_camera()
	if is_instance_valid(hud):
		hud.text = "赤釉环 / 火山窑城\n" \
			+ "焦点 %.0f, %.0f    日夜 %s    低配 %s\n" % [focus.x, focus.z, "夜" if night else "日", "开" if low_detail else "关"] \
			+ "方向键移动焦点   Q/E 缩放   N 日夜   L 低配\n" \
			+ "1 窑前   2 东坡   3 全城    青瓷外环安全通行，赭石采道可绕窑火"

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.current = true
	camera.fov = 53.0
	add_child(camera)

func _update_camera() -> void:
	camera.position = focus + offset
	module.set_focus(camera.position)
	camera.look_at(focus, Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(28.0, 24.0)
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_color", Color("#d9f6ea"))
	hud.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud)

func _print_smoke_report() -> void:
	var center_height := module.floor_height(Ring.ORIGIN)
	var missing_height := module.floor_height(Vector3(0.0, 0.0, 0.0))
	var blocked_cover := module.blocked(Vector3(10408.0, 31.0, -10638.0))
	var open_route := module.blocked(Vector3(10372.0, 31.0, -10636.0))
	print("08_kiln smoke: floor_center=%.2f floor_ocean=%s blocked_cover=%s open_route=%s anchors=%d" % [
		center_height,
		str(is_inf(missing_height)),
		str(blocked_cover),
		str(open_route),
		module.anchors().size()
	])

func _quit_headless_smoke() -> void:
	get_tree().quit(0)
