extends Node3D

var camera: Camera3D
var status_label: Label
var glacier: Node3D
var night_enabled := false
var low_detail := false
var view_index := 0

var views := [
	{"camera": Vector3(0.0, 132.0, -10180.0), "target": Vector3(0.0, 34.0, -9728.0), "name": "晴天同机位总览"},
	{"camera": Vector3(-132.0, 42.0, -9970.0), "target": Vector3(-18.0, 20.0, -9810.0), "name": "雪雾峡湾"},
	{"camera": Vector3(-126.0, 22.0, -9724.0), "target": Vector3(-84.0, 8.0, -9760.0), "name": "乳酪村暖屋"},
	{"camera": Vector3(148.0, 76.0, -10020.0), "target": Vector3(82.0, 52.0, -9858.0), "name": "冰瀑栈道"},
	{"camera": Vector3(6.0, 18.0, -9672.0), "target": Vector3(6.0, 8.0, -9706.0), "name": "桥下返航"},
	{"camera": Vector3(138.0, 52.0, -9608.0), "target": Vector3(122.0, 24.0, -9688.0), "name": "冰坡失足恢复"}
]

func _ready() -> void:
	glacier = $GlacierModule
	camera = Camera3D.new()
	camera.name = "GlacierDemoCamera"
	camera.current = true
	camera.fov = 58.0
	add_child(camera)
	_build_hud()
	_set_view(0)
	_run_contract_smoke_tests()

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
			glacier.set_night(1.0 if night_enabled else 0.0)
			_update_status()
		KEY_L:
			low_detail = not low_detail
			glacier.set_low_detail(low_detail)
			_update_status()

func _set_view(index: int) -> void:
	view_index = clamp(index, 0, views.size() - 1)
	var view: Dictionary = views[view_index]
	camera.position = view["camera"]
	camera.look_at(view["target"], Vector3.UP)
	glacier.set_focus(view["target"])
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

func _run_contract_smoke_tests() -> void:
	var probe := Vector3(0.0, 20.0, -9728.0)
	var low: float = glacier.floor_height(probe)
	var outside: float = glacier.floor_height(Vector3(2000.0, 0.0, -9728.0))
	var anchors: Array = glacier.anchors()
	glacier.set_night(1.0)
	glacier.set_night(0.0)
	glacier.set_low_detail(true)
	glacier.set_low_detail(false)
	print("07_glacier smoke | floor_height(center)=%.2f" % low)
	print("07_glacier smoke | floor_height(outside)=%.2f" % outside)
	print("07_glacier smoke | blocked(wall)=%s" % glacier.blocked(Vector3(210.0, 130.0, -9728.0)))
	print("07_glacier smoke | anchors=%d views=%d" % [anchors.size(), views.size()])
