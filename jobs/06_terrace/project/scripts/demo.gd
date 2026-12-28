extends Node3D

var _camera: Camera3D
var _status_label: Label
var _module: Node3D
var _night_enabled := false
var _low_detail := false
var _view_index := 0
var _sky := Environment.new()
var _sun := DirectionalLight3D.new()

var _views := [
	{"camera": Vector3(-9374,113,-10104), "target": Vector3(-9498,31,-10268), "name": "梯田远景总览"},
	{"camera": Vector3(-9663,42,-10341), "target": Vector3(-9637,40,-10322), "name": "笋渡竹径"},
	{"camera": Vector3(-9562,44,-10281), "target": Vector3(-9541,38,-10300), "name": "水碓过堰"},
	{"camera": Vector3(-9520,34,-10253), "target": Vector3(-9524,34,-10266), "name": "林下茶寮"},
	{"camera": Vector3(-9426,51,-10186), "target": Vector3(-9471,33,-10236), "name": "云隙古桥"},
	{"camera": Vector3(-9618,46,-10355), "target": Vector3(-9588,39,-10365), "name": "泉眼分水"}
]

func _ready() -> void:
	_module = $TerraceModule
	var world := WorldEnvironment.new()
	world.environment = _sky
	add_child(world)
	add_child(_sun)
	_sun.rotation_degrees = Vector3(-34,-48,0)
	_sun.shadow_enabled = true
	_sky.background_mode = Environment.BG_COLOR
	_sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_sky.fog_enabled = true
	_sky.fog_density = 0.0027
	_sky.fog_sky_affect = 0.35
	_light()
	_camera = Camera3D.new()
	_camera.name = "TerraceDemoCamera"
	_camera.current = true
	_camera.fov = 58.0
	add_child(_camera)
	_build_hud()
	_set_view(0)
	_run_contract_smoke_tests()

func _light() -> void:
	var f := 1.0 if _night_enabled else 0.0
	_sun.light_color = Color("#ffe2aa").lerp(Color("#93bded"),f)
	_sun.light_energy = lerpf(1.25,0.27,f)
	_sky.background_color = Color("#ace0e1").lerp(Color("#0b203b"),f)
	_sky.fog_light_color = Color("#b6dbd5").lerp(Color("#153049"),f)
	_sky.ambient_light_color = Color("#d0e9ef").lerp(Color("#7096bc"),f)
	_sky.ambient_light_energy = lerpf(0.67,0.30,f)
	_module.set_night(f)

func _process(_delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		_camera.position.x -= 12.0*_delta
	if Input.is_key_pressed(KEY_E):
		_camera.position.x += 12.0*_delta

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			_set_view(event.keycode - KEY_1)
		KEY_N:
			_night_enabled = not _night_enabled
			_light()
			_update_status()
		KEY_G:
			_module.set_gate(not _module.open)
			_update_status()
		KEY_L:
			_low_detail = not _low_detail
			_module.set_low_detail(_low_detail)
			_update_status()

func _set_view(index: int) -> void:
	_view_index = clampi(index, 0, _views.size() - 1)
	var view: Dictionary = _views[_view_index]
	_camera.position = view["camera"]
	_camera.look_at(view["target"], Vector3.UP)
	_module.set_focus(view["target"])
	_update_status()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)
	var panel := ColorRect.new()
	panel.position = Vector2(24, 22)
	panel.size = Vector2(560, 126)
	panel.color = Color(0.02, 0.08, 0.11, 0.8)
	layer.add_child(panel)
	_status_label = Label.new()
	_status_label.position = Vector2(42, 38)
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color("#d8f6ef"))
	layer.add_child(_status_label)
	var controls := Label.new()
	controls.position = Vector2(42, 176)
	controls.text = "1-6 观察点   N 日/夜   L 低配细节   G 分水闸   Q/E 横移"
	controls.add_theme_font_size_override("font_size", 14)
	controls.add_theme_color_override("font_color", Color("#b6d8dc"))
	layer.add_child(controls)

func _update_status() -> void:
	if not is_instance_valid(_status_label):
		return
	var view: Dictionary = _views[_view_index]
	_status_label.text = "06_terrace  //  %s\n夜色：%s    低配：%s\n泉眼、梯田、茶寮、古桥与双路线已加载" % [
		view["name"],
		"ON" if _night_enabled else "OFF",
		"ON" if _low_detail else "OFF"
	]

func _run_contract_smoke_tests() -> void:
	var center := Vector3(-9472.0, 20.0, -10240.0)
	var outside := Vector3(-9000.0, 0.0, -10240.0)
	var center_height: float = _module.floor_height(center)
	var outside_height: float = _module.floor_height(outside)
	var anchors: Array = _module.anchors()
	_module.set_night(1.0)
	_module.set_night(0.0)
	_module.set_low_detail(true)
	_module.set_low_detail(false)
	print("06_terrace smoke | floor_height(center)=%.2f" % center_height)
	print("06_terrace smoke | floor_height(outside)=%.2f" % outside_height)
	print("06_terrace smoke | blocked(outside)=%s" % _module.blocked(outside))
	print("06_terrace smoke | anchors=%d views=%d" % [anchors.size(), _views.size()])

