extends Node3D

@onready var module: Node3D = $CeladonModule
@onready var player: CharacterBody3D = $Player

var _night_amount := 0.0
var _low_detail := false
var _environment: Environment
var _sun: DirectionalLight3D
var _status_label: Label
var _hint_label: Label
var _interaction_lock := false
var _last_message := "西进港航线已标记：先看海鸟，再看陶焰。"

func _ready() -> void:
	_create_environment()
	_preview_water()
	_create_ui()
	module.set_focus(player.position)
	_snap_to_village()

func _process(_delta: float) -> void:
	module.set_focus(player.position)
	_update_lighting()
	_update_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_N:
			_night_amount = 1.0 if _night_amount < 0.5 else 0.0
			module.set_night(_night_amount)
		KEY_L:
			_low_detail = not _low_detail
			module.set_low_detail(_low_detail)
		KEY_1:
			_snap_to_village()
		KEY_2:
			_snap_to_boat()
		KEY_3:
			_snap_to_high_watch()
		KEY_E:
			_try_interact()

func _create_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#b7e0ed")
	_environment.fog_enabled = true
	_environment.fog_density = 0.0017
	_environment.fog_light_color = Color("#bddee7")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#8fc2bd")
	_environment.ambient_light_energy = 0.72
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.name = "CeladonDemoEnvironment"
	world.environment = _environment
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.name = "WarmWestSun"
	_sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	_sun.light_color = Color("#d9f4e8")
	_sun.light_energy = 1.35
	_sun.shadow_enabled = true
	add_child(_sun)

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CeladonHUD"
	add_child(layer)
	var panel := ColorRect.new()
	panel.position = Vector2(22.0, 20.0)
	panel.size = Vector2(610.0, 132.0)
	panel.color = Color(0.02, 0.12, 0.14, 0.82)
	layer.add_child(panel)
	_status_label = Label.new()
	_status_label.position = Vector2(40.0, 34.0)
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color("#e7e7d3"))
	layer.add_child(_status_label)
	_hint_label = Label.new()
	_hint_label.position = Vector2(40.0, 111.0)
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color("#a9d7c2"))
	layer.add_child(_hint_label)

func _update_ui() -> void:
	var nearest := _nearest_anchor(2.8)
	var focus_text := "靠岸步行｜果埠渔村"
	if player.position.distance_to(Vector3(-10246, 1.54, -124.5)) < 8.0:
		focus_text = "船面机位｜礁石避风坞"
	elif player.position.distance_to(Vector3(-10216, 25.4, 20)) < 16.0:
		focus_text = "高坡机位｜归航灯列"
	_status_label.text = "青瓷汀  ·  %s\n%s\n%s" % [
		focus_text,
		"夜间" if _night_amount > 0.5 else "日间",
		_last_message
	]
	if nearest.is_empty():
		_hint_label.text = "WASD 移动  |  右键拖动转向  |  1/2/3 机位  |  N 日夜  |  L 低细节"
	else:
		_hint_label.text = "E 交互  |  WASD 移动  |  右键拖动转向  |  1/2/3 机位  |  N 日夜  |  L 低细节"

func _nearest_anchor(max_distance: float) -> Dictionary:
	var nearest := {}
	var best := max_distance
	for record in module.anchors():
		var distance := player.position.distance_to(record.get("position", Vector3.ZERO))
		if distance < best:
			best = distance
			nearest = record
	return nearest

func _try_interact() -> void:
	if _interaction_lock:
		return
	var nearest := _nearest_anchor(2.8)
	if nearest.is_empty():
		_last_message = "沿树下小路向北，穿过瓷门就是码头。"
		return
	_interaction_lock = true
	_last_message = module.activate_anchor(String(nearest.get("id", "")))
	await get_tree().create_timer(0.45).timeout
	_interaction_lock = false

func _update_lighting() -> void:
	if _environment == null:
		return
	_environment.ambient_light_energy = lerpf(0.72, 0.28, _night_amount)
	_environment.background_color = Color("#b7e0ed").lerp(Color("#07161e"), _night_amount)
	_environment.fog_light_color = _environment.background_color
	_sun.light_energy = lerpf(1.35, 0.18, _night_amount)
	_sun.light_color = Color("#d9f4e8").lerp(Color("#526a83"), _night_amount)

func _snap_to_village() -> void:
	player.place(Vector3(-10240,0,-111),Vector3(-10240,5.7,-91))
	_last_message = "靠岸步行机位：树下小路通向渔舍、腌渍坊与井台。"

func _snap_to_boat() -> void:
	player.place(Vector3(-10246,0,-124.5),Vector3(-10239,5.5,-101))
	_last_message = "船面机位：观察陶焰、浅滩和海鸟群的节奏。"

func _snap_to_high_watch() -> void:
	player.place(Vector3(-10216,0,20),Vector3(-10240,4.5,-95))
	_last_message = "高坡机位：青碧海色、柑树边线和反向回航灯号可同时辨认。"

func _preview_water() -> void:
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12288,8192)
	ocean.mesh = plane
	ocean.position = Vector3(-10240,0,0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("preview_water.gdshader")
	ocean.material_override = mat
	add_child(ocean)
