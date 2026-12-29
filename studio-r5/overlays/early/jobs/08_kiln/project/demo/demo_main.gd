extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")

var module: KilnModule08
var camera: Camera3D
var focus := Vector3(10496.0, 0.0, -10496.0)
var orbit := Vector2(-0.28, -0.38)
var distance := 760.0
var night := false
var low_detail := false
var hud: Label
var _headless_timer: SceneTreeTimer

func _ready() -> void:
	module = MODULE_SCENE.instantiate() as KilnModule08
	add_child(module)
	module.set_focus(focus)
	_build_camera()
	_build_hud()
	_update_camera()
	_print_smoke_report()
	if OS.has_feature("headless") or DisplayServer.get_name().to_lower().contains("headless"):
		_headless_timer = get_tree().create_timer(1.4)
		_headless_timer.timeout.connect(_quit_headless_smoke)

func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction.length() > 0.0:
		focus.x += direction.x * delta * 140.0
		focus.z += direction.y * delta * 140.0
		module.set_focus(focus)
	if Input.is_key_pressed(KEY_Q):
		distance = clampf(distance - delta * 220.0, 260.0, 1200.0)
	if Input.is_key_pressed(KEY_E):
		distance = clampf(distance + delta * 220.0, 260.0, 1200.0)
	if Input.is_key_pressed(KEY_N):
		night = not night
		module.set_night(1.0 if night else 0.0)
		await get_tree().process_frame
	if Input.is_key_pressed(KEY_L):
		low_detail = not low_detail
		module.set_low_detail(low_detail)
		await get_tree().process_frame
	_update_camera()
	if is_instance_valid(hud):
		hud.text = "赤釉环 / 火山窑城\n" \
			+ "焦点 %.0f, %.0f    日夜 %s    低配 %s\n" % [focus.x, focus.z, "夜" if night else "日", "开" if low_detail else "关"] \
			+ "方向键移动焦点   Q/E 缩放   N 日夜   L 低配\n" \
			+ "安全线：窑工客栈 → 蒸汽前兆 → 冷却台地   |   挑战线：岔口 → 窑火阵地 → 观焰台"

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.current = true
	camera.fov = 42.0
	add_child(camera)

func _update_camera() -> void:
	var offset := Vector3(
		sin(orbit.x) * cos(orbit.y) * distance,
		sin(orbit.y) * distance,
		cos(orbit.x) * cos(orbit.y) * distance
	)
	camera.position = focus + offset + Vector3.UP * 60.0
	camera.look_at(focus + Vector3.UP * 12.0, Vector3.UP)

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
	var center_height := module.floor_height(focus)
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
