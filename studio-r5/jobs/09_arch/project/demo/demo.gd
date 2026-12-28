extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/09_arch/module.tscn")
const ARCH_CENTER := Vector3(10240.0, 0.0, 512.0)

var module
var sun: DirectionalLight3D
var sky: Environment
var camera: Camera3D
var camera_rig: Node3D
var boat_forward: Node3D
var boat_reverse: Node3D
var hud: Label
var status: Label
var camera_mode := 0
var elapsed := 0.0
var night := false
var low_detail := false


func _ready() -> void:
	module = MODULE_SCENE.instantiate()
	add_child(module)
	module.set_focus(ARCH_CENTER)
	_build_demo_environment()
	_build_camera()
	_build_boats()
	_build_hud()
	_update_camera()


func _process(delta: float) -> void:
	elapsed += delta
	_animate_boats(delta)
	_update_hud()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_N:
		night = not night
		module.set_night(float(night))
		sun.light_energy = 0.17 if night else 1.28
		sun.light_color = Color("#94a9f4") if night else Color("#ffdbac")
		sky.background_color = Color("#102840") if night else Color("#afdde0")
		sky.ambient_light_energy = 0.27 if night else 0.66
	elif event.keycode == KEY_D:
		low_detail = not low_detail
		module.set_low_detail(low_detail)
	elif event.keycode >= KEY_F1 and event.keycode <= KEY_F4:
		camera_mode = event.keycode - KEY_F1
		_update_camera()


func _build_demo_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "DemoEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#afdde0")
	sky = environment
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8ac7c9")
	environment.ambient_light_energy = 0.64
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.78
	environment.glow_strength = 0.72
	world.environment = environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.name = "DemoSun"
	sun.rotation_degrees = Vector3(-26.0, 151.0, 0.0)
	sun.light_color = Color("#ffdbac")
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	add_child(sun)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(520, 520)
	sea.mesh = plane
	sea.position = ARCH_CENTER
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = """
shader_type spatial;
varying vec2 p;
void vertex(){p = VERTEX.xz;}
void fragment(){
	float wave = sin(p.y * 4.0 + TIME + sin(p.x * 0.85 + TIME)) + sin(p.y * 7.0 + p.x * 0.62 - TIME);
	ALBEDO = vec3(0.025, 0.29, 0.32) * (1.0 + 0.14 * wave);
	ROUGHNESS = 0.24 + wave * 0.065;
}
"""
	sea.material_override = glass
	add_child(sea)


func _build_camera() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "DemoCameraRig"
	add_child(camera_rig)
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.current = true
	camera.fov = 58.0
	camera_rig.add_child(camera)


func _build_boats() -> void:
	boat_forward = _create_boat("LargeBoat_Forward", Color("#d78e54"))
	boat_reverse = _create_boat("LargeBoat_Reverse", Color("#5bbbc0"))
	boat_forward.position = ARCH_CENTER + Vector3(-4.0, 3.0, -82.0)
	boat_reverse.position = ARCH_CENTER + Vector3(4.0, 3.0, 82.0)
	add_child(boat_forward)
	add_child(boat_reverse)


func _create_boat(node_name: String, hull_color: Color) -> Node3D:
	var boat := Node3D.new()
	boat.name = node_name
	var craft := preload("res://districts/glass_tide/modules/09_arch/carving.gd").new()
	var rail := Color("#603933")
	var keel := PackedVector3Array()
	var gunwale := PackedVector3Array()
	for i in 21:
		var t := i / 20.0
		var z := t * 18.0 - 9.0
		var width := 3.54 * pow(sin(PI * t) + 0.001, 0.68)
		gunwale.append(Vector3(width, 1.45 + 1.4 * pow(absf(z / 9), 3), z))
		keel.append(Vector3(width * 0.46, -1.4, z * 0.81))
	for side in [-1, 1]:
		var sign_vec := Vector3(side, 1, 1)
		for i in 20:
			var a := gunwale[i] * sign_vec
			var b := gunwale[i + 1] * sign_vec
			craft.quad(a, b, keel[i + 1] * sign_vec, keel[i] * sign_vec, hull_color)
			craft.rod(a, b, 0.095, rail)
			craft.quad(a, b, Vector3(0, b.y, b.z), Vector3(0, a.y, a.z), rail.lightened((i % 2) * 0.09))
		craft.cable(Vector3(side * 3.3, 1.52, 0), Vector3.UP * 13.8, 0.57, 0.055, rail)
	craft.rod(Vector3.UP, Vector3.UP * 15.2, 0.15, rail)
	for i in 8:
		var y := 4.0 + i * 1.3
		var a := Vector3(-4 + i * 0.24, y, sin(i * PI / 8) * 1.48)
		var b := Vector3(a.x + 0.24, y + 1.3, sin((i + 1) * PI / 8) * 1.48)
		var flip := Vector3(-1, 1, 1)
		craft.quad(a, b, b * flip, a * flip, Color("#f7e3bd") if i != 6 else hull_color)
		craft.rod(a, a * flip, 0.054, rail)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://districts/glass_tide/modules/09_arch/wharf.gdshader")
	craft.bake(boat, "Sloop", mat)
	return boat


func _animate_boats(_delta: float) -> void:
	var forward_z := fmod(elapsed * 12.0, 164.0) - 82.0
	var reverse_z := 82.0 - fmod(elapsed * 10.0, 164.0)
	boat_forward.position = ARCH_CENTER + Vector3(-6.0, 0.1 * sin(elapsed), forward_z)
	boat_reverse.position = ARCH_CENTER + Vector3(6.0, 0.1 * cos(elapsed), reverse_z)
	boat_reverse.rotation.y = PI


func _update_camera() -> void:
	var camera_position := ARCH_CENTER + Vector3(-32.0, 41.0, -196.0)
	var look_target := ARCH_CENTER + Vector3(0.0, 21.0, -10.0)
	match camera_mode:
		1:
			camera_position = ARCH_CENTER + module.VIEW
			look_target = ARCH_CENTER + module.TARGET
		2:
			camera_position = ARCH_CENTER + Vector3(15, 5, -58)
			look_target = ARCH_CENTER + Vector3(34, 14, -27)
		3:
			camera_position = ARCH_CENTER + Vector3(-34.5, 3.8, -76)
			look_target = ARCH_CENTER + Vector3(-43, 4.0, -53)
	camera_rig.position = camera_position
	camera.look_at(look_target)
	module.set_focus(camera_position)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24.0, 22.0)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color("#e7ffff"))
	layer.add_child(hud)
	status = Label.new()
	status.position = Vector2(24.0, 126.0)
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color("#b7e4df"))
	layer.add_child(status)


func _update_hud() -> void:
	if not is_instance_valid(hud):
		return
	var mode_names := ["远景洞口", "鲸鸣石门", "东崖飞瀑", "泊位与汤铺"]
	hud.text = "鲸鸣石门与瀑港  //  09_arch\n" + mode_names[camera_mode]
	status.text = "F1-F4 机位   N 夜景   D 低细节   自动演示：双向大船穿洞\n" + ("夜景已启用" if night else "夕照预览") + "  |  " + ("低细节已启用" if low_detail else "高细节")
