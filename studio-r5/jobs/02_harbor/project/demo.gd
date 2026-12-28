extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/02_harbor/module.tscn")

var harbor: Node3D
var camera: Camera3D
var player_marker: MeshInstance3D
var hud: Label
var night := false
var low_detail := false
var view_mode := 1
var viewer_position := Vector3(-120.0, 48.0, 360.0)

var views := {
	1: {"camera": Vector3(-1180.0, 560.0, 1160.0), "look": Vector3(50.0, 12.0, -60.0), "label": "远景｜湾口—梯巷山城"},
	2: {"camera": Vector3(-390.0, 170.0, 420.0), "look": Vector3(-25.0, 10.0, 45.0), "label": "中景｜待船口—鱼市—茶楼"},
	3: {"camera": Vector3(-165.0, 48.0, 148.0), "look": Vector3(-16.0, 4.0, 40.0), "label": "近景｜Spawn—H01 可触水石阶"}
}

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#061421"))
	_build_environment()
	harbor = MODULE_SCENE.instantiate()
	harbor.name = "02_harbor"
	add_child(harbor)
	_build_player_marker()
	_build_hud()
	_set_view(view_mode)

func _process(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	_move_viewer(delta)
	if Input.is_key_pressed(KEY_1):
		_set_view(1)
	elif Input.is_key_pressed(KEY_2):
		_set_view(2)
	elif Input.is_key_pressed(KEY_3):
		_set_view(3)
	elif Input.is_key_pressed(KEY_N):
		if not night:
			night = true
			harbor.set_night(1.0)
			_set_environment_night(true)
	elif Input.is_key_pressed(KEY_L):
		if not low_detail:
			low_detail = true
			harbor.set_low_detail(true)
	_refresh_hud()

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "DemoEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0b2531")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#6aa8ad")
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_light_color = Color("#6b9ca0")
	environment.fog_light_energy = 0.18
	environment.fog_density = 0.00065
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "CoolMoonlight"
	moon.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	moon.light_color = Color("#9ed2dc")
	moon.light_energy = 1.35
	moon.shadow_enabled = true
	add_child(moon)
	var amber := OmniLight3D.new()
	amber.name = "AmberHarborLight"
	amber.position = Vector3(-112.0, 38.0, 74.0)
	amber.light_color = Color("#ffaf55")
	amber.light_energy = 7.0
	amber.omni_range = 180.0
	add_child(amber)

func _build_player_marker() -> void:
	player_marker = MeshInstance3D.new()
	player_marker.name = "DemoWalkMarker"
	var mesh := CapsuleMesh.new()
	mesh.height = 1.8
	mesh.radius = 0.36
	player_marker.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#f0c16a")
	material.emission_enabled = true
	material.emission = Color("#be6b2b")
	material.emission_energy_multiplier = 1.4
	player_marker.material_override = material
	player_marker.position = Vector3(-66.0, 2.4 + 0.9, 64.0)
	add_child(player_marker)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24.0, 20.0)
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_color", Color("#d8f6ee"))
	layer.add_child(hud)

func _set_view(mode: int) -> void:
	view_mode = mode
	var view: Dictionary = views[mode]
	if not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "DemoCamera"
		camera.current = true
		add_child(camera)
	camera.position = view["camera"]
	camera.look_at(view["look"], Vector3.UP)
	_refresh_hud()

func _move_viewer(delta: float) -> void:
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	if input.length() > 0.0:
		viewer_position.x += input.x * delta * 45.0
		viewer_position.z += input.y * delta * 45.0
		viewer_position.y = harbor.floor_height(viewer_position) + 1.8
		player_marker.position = viewer_position

func _set_environment_night(enabled: bool) -> void:
	var world := get_node_or_null("DemoEnvironment") as WorldEnvironment
	if world == null or world.environment == null:
		return
	world.environment.background_color = Color("#020b13") if enabled else Color("#0b2531")
	world.environment.ambient_light_energy = 0.36 if enabled else 0.72
	var moon := get_node_or_null("CoolMoonlight") as DirectionalLight3D
	if moon:
		moon.light_energy = 0.6 if enabled else 1.35

func _refresh_hud() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(harbor):
		return
	var spawn := Vector3(-66.0, harbor.floor_height(Vector3(-66.0, 0.0, 64.0)), 64.0)
	var dock := Vector3(-96.0, harbor.floor_height(Vector3(-96.0, 0.0, 64.0)), 64.0)
	hud.text = (
		"灯穗港｜02_harbor\n"
		+ "%s  |  日夜=%s  低细节=%s\n"
		+ "Spawn floor=%.2fm  Dock floor=%.2fm  Dock depth=%.2fm\n"
		+ "1/2/3 远中近景   N 日夜   L 低细节   WASD 行走"
	) % [
		views[view_mode]["label"],
		"夜" if night else "日",
		"开" if low_detail else "关",
		spawn.y,
		dock.y,
		max(0.0, -dock.y)
	]
