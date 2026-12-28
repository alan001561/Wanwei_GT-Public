extends Node3D

## 仅供演示工程使用：测试相机、环境、天气与第三人称视线，不进入运行模块。

var _environment: Environment
var _sun: DirectionalLight3D
var _camera: Camera3D
var _module: Node3D


func _ready() -> void:
	_module = get_node_or_null("StreetModule")
	_build_demo_environment()
	_build_demo_camera()
	if _module != null and _module.has_method("set_focus"):
		_module.call("set_focus", Vector3(-16.0, 2.8, 40.0))


func set_weather(mode: String) -> void:
	if _module != null and _module.has_method("set_night"):
		_module.call("set_night", 1.0 if mode == "night" else 0.0)
	if _environment == null or _sun == null:
		return
	match mode:
		"rain":
			_environment.background_color = Color("#24414c")
			_environment.ambient_light_color = Color("#7b9aa2")
			_environment.ambient_light_energy = 0.48
			_sun.light_color = Color("#a7c1c9")
			_sun.light_energy = 0.55
		"night":
			_environment.background_color = Color("#081726")
			_environment.ambient_light_color = Color("#3d5c85")
			_environment.ambient_light_energy = 0.28
			_sun.light_color = Color("#5f7fa6")
			_sun.light_energy = 0.16
		_:
			_environment.background_color = Color("#6c9ba0")
			_environment.ambient_light_color = Color("#c5d7c4")
			_environment.ambient_light_energy = 0.72
			_sun.light_color = Color("#fff0cf")
			_sun.light_energy = 1.05


func _build_demo_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#6c9ba0")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#c5d7c4")
	_environment.ambient_light_energy = 0.72
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.name = "DemoEnvironment"
	world.environment = _environment
	add_child(world)

	_sun = DirectionalLight3D.new()
	_sun.name = "DemoSun"
	_sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	_sun.light_color = Color("#fff0cf")
	_sun.light_energy = 1.05
	_sun.shadow_enabled = true
	add_child(_sun)


func _build_demo_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.position = Vector3(-24.0, 9.0, 58.0)
	add_child(_camera)
	_camera.look_at(Vector3(-10.0, 3.0, 42.0), Vector3.UP)
	_camera.current = true
