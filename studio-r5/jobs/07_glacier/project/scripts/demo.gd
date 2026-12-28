extends Node3D

const Basin = preload("res://districts/glass_tide/modules/07_glacier/basin.gd")
var camera: Camera3D
var weather := Environment.new()
var sun := DirectionalLight3D.new()
var status_label: Label
var glacier: Node3D
var night_enabled := false
var low_detail := false
var view_index := 0

var views := [
	{"camera": Basin.VIEW, "target": Basin.LOOK, "name": "牧铃桥 · 晴峡"},
	{"camera": Basin.VIEW, "target": Basin.LOOK, "name": "牧铃桥 · 雪雾"},
	{"camera": Vector3(36, 10.2, -9734), "target": Vector3(54, 9.2, -9734), "name": "乳酪窖"},
	{"camera": Vector3(4, 9, -9808), "target": Vector3(30, 37, -9859), "name": "雪盆悬瀑"},
	{"camera": Vector3(6, 1.5, -9725), "target": Vector3(6, 2.1, -9680), "name": "桥下返航"},
	{"camera": Vector3(88, 45, -9770), "target": Vector3(31, 25, -9856), "name": "雪眼台"}
]

func _ready() -> void:
	glacier = $GlacierModule
	camera = Camera3D.new()
	camera.name = "GlacierDemoCamera"
	camera.current = true
	camera.fov = 58.0
	weather.background_mode = Environment.BG_COLOR
	weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	weather.fog_enabled = true
	camera.environment = weather
	sun.rotation_degrees = Vector3(-43,-48,0)
	add_child(sun)
	add_child(camera)
	_lighting()
	_build_hud()
	_set_view(0)

func _lighting() -> void:
	weather.background_color = Color("#10273e") if night_enabled else Color("#9fd5eb")
	weather.ambient_light_color = Color("#5780ad") if night_enabled else Color("#cae6f5")
	weather.ambient_light_energy = 0.48 if night_enabled else 0.78
	weather.fog_light_color = Color("#234260") if night_enabled else Color("#c5e4ed")
	sun.light_energy = 0.21 if night_enabled else 1.12
	glacier.set_night(1.0 if night_enabled else 0.0)

func _process(_delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		camera.position.x -= 0.8
	if Input.is_key_pressed(KEY_E):
		camera.position.x += 0.8

func _unhandled_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			_set_view(event.keycode - KEY_1)
		KEY_N:
			night_enabled = not night_enabled
			_lighting()
			_update_status()
		KEY_L:
			low_detail = not low_detail
			glacier.set_low_detail(low_detail)
			_update_status()

func _set_view(index: int) -> void:
	view_index = clamp(index, 0, views.size() - 1)
	weather.fog_density = 0.009 if view_index == 1 else 0.00165
	var view: Dictionary = views[view_index]
	camera.position = view["camera"]
	camera.look_at(view["target"], Vector3.UP)
	glacier.set_focus(camera.position)
	_update_status()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)
	var panel := ColorRect.new()
	panel.position = Vector2(24, 22)
	panel.size = Vector2(520, 126)
	panel.color = Color(0.02, 0.08, 0.12, 0.78)
	layer.add_child(panel)
	status_label = Label.new()
	status_label.position = Vector2(42, 38)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color("#d8f6f7"))
	layer.add_child(status_label)
	var controls := Label.new()
	controls.position = Vector2(42, 176)
	controls.text = "1-6 观察点   N 日/夜   L 低配细节   Q/E 轻微横移"
	controls.add_theme_font_size_override("font_size", 14)
	controls.add_theme_color_override("font_color", Color("#b6d8dc"))
	layer.add_child(controls)

func _update_status() -> void:
	if not is_instance_valid(status_label):
		return
	var view: Dictionary = views[view_index]
	status_label.text = "07_glacier  //  %s\n夜色：%s    低配：%s\n暖屋、冰瀑、牧铃桥与双路线已加载" % [
		view["name"],
		"ON" if night_enabled else "OFF",
		"ON" if low_detail else "OFF"
	]

