extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/11_lagoon/module.tscn")
var lagoon: Node3D
var actor: CharacterBody3D
var camera: Camera3D
var status_label: Label
var night_amount := 0.0
var low_detail := false
var tide_levels := [-0.35, 0.0, 0.45]
var tide_index := 1
var tide_names := ["落潮", "平潮", "涨潮"]

func _ready() -> void:
	_build_demo_environment()
	lagoon = MODULE_SCENE.instantiate()
	lagoon.name = "Lagoon11Runtime"
	add_child(lagoon)
	_build_test_actor()
	_build_camera()
	_build_hud()
	lagoon.set_focus(Vector3(-512.0, 0.0, 9984.0))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	).normalized()
	actor.velocity = Vector3(input.x * 8.0, 0.0, input.y * 8.0)
	actor.move_and_slide()
	var h := lagoon.floor_height(actor.position)
	if h > -INF:
		actor.position.y = maxf(actor.position.y, h + 1.3)
	camera.position = actor.position + Vector3(22.0, 24.0, 28.0)
	camera.look_at(actor.position + Vector3(0.0, 1.0, 0.0))
	var boat_depth := lagoon.boat_depth(Vector3(-425.0, 0.0, 9980.0), 0.8)
	var route_check: Dictionary = lagoon.route_diagnostic("11_lagoon_route_home_loop")
	status_label.text = "莲糖湾演示层\nWASD 行走　N 日夜　L 低档　T 潮位\n%s　坐标 %.1f, %.1f, %.1f\n地表 %.2f　阻挡 %s\n船底净水深 %.2fm　双人通行 %s" % [
		tide_names[tide_index], actor.position.x, actor.position.y, actor.position.z, h,
		"是" if lagoon.blocked(actor.position) else "否",
		boat_depth, "通过" if route_check["two_person_ok"] else "不足"
	]
		actor.position.x, actor.position.y, actor.position.z, h,
		"是" if lagoon.blocked(actor.position) else "否"
	]
	if Input.is_key_pressed(KEY_N):
		night_amount = 1.0 - night_amount
		lagoon.set_night(night_amount)
		await get_tree().create_timer(0.25).timeout
	if Input.is_key_pressed(KEY_L):
		low_detail = not low_detail
		lagoon.set_low_detail(low_detail)
		await get_tree().create_timer(0.25).timeout
	if Input.is_key_pressed(KEY_T):
		tide_index = (tide_index + 1) % tide_levels.size()
		lagoon.set_tide(tide_levels[tide_index])
		await get_tree().create_timer(0.25).timeout

func _build_demo_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#061f27")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6abdb8")
	env.ambient_light_energy = 0.35
	env_node.environment = env
	add_child(env_node)

func _build_test_actor() -> void:
	actor = CharacterBody3D.new()
	actor.name = "DemoTestCharacter"
	actor.position = Vector3(-438.0, 4.0, 9955.0)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.55
	mesh.height = 1.8
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#f0c36e")
	material.roughness = 0.72
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position.y = 1.0
	actor.add_child(mesh_instance)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 1.0
	actor.add_child(collider)
	add_child(actor)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.current = true
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	var panel := ColorRect.new()
	panel.position = Vector2(22.0, 20.0)
	panel.size = Vector2(360.0, 120.0)
	panel.color = Color(0.02, 0.12, 0.14, 0.78)
	layer.add_child(panel)
	status_label = Label.new()
	status_label.position = Vector2(38.0, 34.0)
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color("#d6fff5"))
	layer.add_child(status_label)
	add_child(layer)

