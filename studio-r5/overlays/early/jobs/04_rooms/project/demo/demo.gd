extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/04_rooms/module.tscn")

var module: Node3D
var camera: Camera3D
var room_index := 0
var focus_ids := ["H01", "H02", "H03", "H04", "H05", "H06", "H07", "H08", "H09", "H10", "H11", "H12", "H13", "H14", "H15", "H16", "H17", "H18", "H19", "H20"]
var focus_positions := {
	"H01": Vector3(-16.0, 2.35, 36.8),
	"H02": Vector3(44.0, 2.45, 22.8),
	"H03": Vector3(84.0, 2.55, 2.9),
	"H04": Vector3(136.0, 2.55, -40.5),
	"H05": Vector3(-32.0, 2.6, 109.8),
	"H06": Vector3(210.0, 2.8, -153.8),
	"H07": Vector3(-60.0, 2.3, 18.8),
	"H08": Vector3(-88.0, 2.35, -0.8),
	"H09": Vector3(-118.0, 2.45, -12.8),
	"H10": Vector3(-36.0, 2.35, -8.8),
	"H11": Vector3(12.0, 2.5, -16.8),
	"H12": Vector3(56.0, 2.6, -12.0),
	"H13": Vector3(92.0, 2.4, -19.0),
	"H14": Vector3(130.0, 2.55, -70.8),
	"H15": Vector3(172.0, 2.3, -82.5),
	"H16": Vector3(206.0, 2.4, -96.8),
	"H17": Vector3(-130.0, 2.5, 76.8),
	"H18": Vector3(-168.0, 2.35, 90.8),
	"H19": Vector3(246.0, 2.55, -127.8),
	"H20": Vector3(272.0, 2.7, -174.8)
}

func _ready() -> void:
	_build_environment()
	module = MODULE_SCENE.instantiate()
	module.name = "Rooms04"
	add_child(module)
	_build_camera()
	_set_room_focus("H01")

func _process(delta: float) -> void:
	if camera == null:
		return
	var motion := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	camera.position += Vector3(motion.x, 0.0, motion.y) * delta * 8.0
	if Input.is_action_just_pressed("ui_page_down"):
		_cycle_room(1)
	if Input.is_action_just_pressed("ui_page_up"):
		_cycle_room(-1)
	if Input.is_action_just_pressed("ui_accept"):
		var current_id: String = focus_ids[room_index]
		module.toggle_door("04_rooms/%s/door" % current_id)
	if Input.is_key_pressed(KEY_N):
		module.set_night(1.0)
	elif Input.is_key_pressed(KEY_D):
		module.set_low_detail(true)
	elif Input.is_key_pressed(KEY_L):
		module.set_low_detail(false)

func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#08232d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7ac3c0")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#1f5860")
	env.fog_density = 0.008
	environment.environment = env
	add_child(environment)

	var moon := DirectionalLight3D.new()
	moon.name = "MoonFill"
	moon.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	moon.light_color = Color("#93c4d3")
	moon.light_energy = 0.72
	moon.shadow_enabled = true
	add_child(moon)

	var tide_light := OmniLight3D.new()
	tide_light.position = Vector3(0.0, 4.0, 0.0)
	tide_light.light_color = Color("#4ad0c6")
	tide_light.light_energy = 2.0
	tide_light.omni_range = 24.0
	add_child(tide_light)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DebugCamera"
	camera.current = true
	camera.fov = 62.0
	add_child(camera)

func _cycle_room(step: int) -> void:
	room_index = posmod(room_index + step, focus_ids.size())
	_set_room_focus(focus_ids[room_index])

func _set_room_focus(room_id: String) -> void:
	if not focus_positions.has(room_id):
		return
	var focus := focus_positions[room_id] as Vector3
	camera.position = focus
	camera.look_at(focus + Vector3(0.0, 0.0, -3.0), Vector3.UP)
	if module != null:
		module.set_focus(focus)

