extends Node3D

## 1/2/3 机位，N 日夜，L 低配，T 切潮。仅用于本组演示。
const L := preload("../districts/glass_tide/modules/10_abyss/reef_layout.gd")
var night := false
var low := false
var phase := 1
var sky := ProceduralSkyMaterial.new()
var env := Environment.new()


func _ready() -> void:
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_density = 0.0028
	$Sky.environment = env
	_light()
	_view(1)


func _view(index: int) -> void:
	var view: Array = L.VIEWS[index]
	$Camera.position = view[0]
	$Camera.look_at(view[1])
	$Camera.fov = [51.0, 56.0, 63.0][index]
	$Abyss.set_focus(view[0])


func _light() -> void:
	sky.sky_top_color = Color("10274e") if night else Color("4c97be")
	sky.sky_horizon_color = Color("285376") if night else Color("c9eee9")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("123653")
	env.fog_light_color = sky.sky_horizon_color
	env.ambient_light_color = Color("7eade3") if night else Color("b5dfea")
	env.ambient_light_energy = 0.37 if night else 0.72
	$Sun.light_energy = 0.22 if night else 1.14
	$Sun.light_color = Color("809ed4") if night else Color("fff0cf")
	$Abyss.set_night(float(night))


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3:
			_view(event.keycode - KEY_1)
		KEY_N:
			night = not night
			_light()
		KEY_L:
			low = not low
			$Sun.shadow_enabled = not low
			$Abyss.set_low_detail(low)
		KEY_T:
			phase = (phase + 1) % 3
			$Abyss.set_tide_minute([0, 64, 96][phase])
