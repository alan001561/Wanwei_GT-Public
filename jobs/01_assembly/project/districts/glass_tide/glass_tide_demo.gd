extends Node3D
class_name GlassTideAssemblyDemo

var island: Node3D
var camera: Camera3D
var focus := Vector3(-10240.0, 0.0, 10496.0)
var night_amount := 0.18
var low_detail := false
var status_label: Label

func setup(owner: Node3D) -> void:
	island = owner
	focus = Vector3(-10240.0, 0.0, 10496.0)
	_build_environment()
	_build_camera()
	_build_coordinate_labels()
	_build_status()
	island.set_focus(focus)

func set_night(amount: float) -> void:
	night_amount = clampf(amount, 0.0, 1.0)
	var world := get_node_or_null("AssemblyEnvironment") as WorldEnvironment
	if world and world.environment:
		world.environment.ambient_light_energy = lerpf(0.76, 0.24, night_amount)
		world.environment.background_energy_multiplier = lerpf(0.9, 0.35, night_amount)
	var sun := get_node_or_null("AssemblySun") as DirectionalLight3D
	if sun:
		sun.light_energy = lerpf(1.2, 0.24, night_amount)
		sun.light_color = Color("#d9efff").lerp(Color("#7188c8"), night_amount)

func set_low_detail(enabled: bool) -> void:
	low_detail = enabled

func _process(delta: float) -> void:
	if not island or not camera:
		return
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_A):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move.x += 1.0
	if Input.is_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		move.z += 1.0
	if move.length() > 0.0:
		focus += move.normalized() * (900.0 if Input.is_key_pressed(KEY_SHIFT) else 360.0) * delta
		focus.x = clampf(focus.x, -16000.0, 16000.0)
		focus.z = clampf(focus.z, -16000.0, 16000.0)
		island.set_focus(focus)
	camera.position = camera.position.lerp(focus + Vector3(0.0, 620.0, 620.0), 1.0 - exp(-delta * 4.0))
	camera.look_at(focus, Vector3.UP)
	if status_label:
		status_label.text = _status_text()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_N:
			island.set_night(0.82 if night_amount < 0.5 else 0.18)
			night_amount = 0.82 if night_amount < 0.5 else 0.18
		elif event.keycode == KEY_L:
			low_detail = not low_detail
			island.set_low_detail(low_detail)

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "AssemblyEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#123b48")
	environment.background_energy_multiplier = 0.9
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#78b8bd")
	environment.ambient_light_energy = 0.76
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#4d8a91")
	environment.fog_density = 0.003
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "AssemblySun"
	sun.rotation_degrees = Vector3(-52.0, -30.0, 0.0)
	sun.light_color = Color("#d9efff")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "AssemblyCamera"
	camera.current = true
	camera.fov = 46.0
	camera.near = 0.5
	camera.far = 25000.0
	camera.position = focus + Vector3(0.0, 620.0, 620.0)
	add_child(camera)
	camera.look_at(focus, Vector3.UP)

func _build_coordinate_labels() -> void:
	for anchor in island.anchors():
		var label := Label3D.new()
		label.name = "AnchorLabel_%s" % str(anchor.get("id", "anchor"))
		label.text = "%s\n%s" % [anchor.get("id", "anchor"), anchor.get("display_name", anchor.get("kind", ""))]
		var position: Vector3 = anchor.get("local_position", anchor.get("position", Vector3.ZERO))
		label.position = position + Vector3(0.0, 18.0, 0.0)
		label.font_size = 22
		label.outline_size = 6
		label.modulate = Color("#d5ffff")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)
	for gate in island.gate_records():
		var label := Label3D.new()
		label.text = "%s\n通水口 128m" % gate["name"]
		label.position = Vector3(gate["position"].x, 12.0, gate["position"].y)
		label.font_size = 18
		label.outline_size = 5
		label.modulate = Color("#78e8dc")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)

func _build_status() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AssemblyHUD"
	add_child(layer)
	status_label = Label.new()
	status_label.position = Vector2(24.0, 22.0)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color("#e4fff7"))
	layer.add_child(status_label)
	var hint := Label.new()
	hint.position = Vector2(24.0, 124.0)
	hint.text = "WASD 移动焦点  Shift 加速  N 日夜  L 低配/高配\n当前仅签收 12_salt；未签收区保持海域预留，不生成假地形"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#ffd48a"))
	layer.add_child(hint)

func _status_text() -> String:
	var state: Dictionary = island.call("module_state")
	return "琉璃潮洲 // GT-1.1 总装\n焦点: (%d, %d)  夜景: %.2f  低配: %s\n已签收模块: %s\n13 海面: %s   14 环境: %s" % [
		roundi(focus.x),
		roundi(focus.z),
		night_amount,
		"ON" if low_detail else "OFF",
		str(state["accepted"]),
		str(state["ocean_surface"]),
		str(state["environment"])
	]
