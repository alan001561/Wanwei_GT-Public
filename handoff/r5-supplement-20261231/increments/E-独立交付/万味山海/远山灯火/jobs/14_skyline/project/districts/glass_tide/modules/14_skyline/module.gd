extends Node3D
class_name SkylineModule

## 甲板至客栈让出近场视线，出港以山形和窗火辨向。青碧漫反射、琥珀灯芯、冷色暗部。
## 世界变换、海面、所有灯与背景均归宿主。公开坐标只用岛内米制。
signal weather_changed(preset_id: String, night_amount: float)
signal detail_changed(low_detail: bool)

const MODULE_ID := "14_skyline"
const DATA := "res://districts/glass_tide/modules/14_skyline/data/"
const AIR := preload("air_layers.gd")
const DISTANT := preload("distant.gd")
const SEA_COLOR := Color("#1b8f9a")
const SEA_DARK_COLOR := Color("#0b485c")
const AMBER_COLOR := Color("#ffb65e")
const PRESET_ORDER := ["dawn_fog", "clear_day", "sunset", "night_sailing", "local_shower"]

var _bay_materials:Array[ShaderMaterial]=[]
var _world_environment: WorldEnvironment
var _sun: DirectionalLight3D
var _air := AIR.new()
var _distant := DISTANT.new()
var _anchor_records: Array = []
var _lantern_count := 0
var _profiles: Dictionary
var _profile: Dictionary
var _focus := Vector3(-96.0, 1.25, 64.0)
var _current_preset := "clear_day"
var _night_amount := 0.0
var _low_detail := false
var _wetness_override := -1.0
var _rain_film := 0.0
var _rain_center := Vector2.ZERO
var _shower := 0.0
var _drift := Vector2.ZERO
var _cloud_phase := 0.0
var _sample_clock := 0.0
var _last_route := -1.0


func _init() -> void:
	_profiles = JSON.parse_string(FileAccess.get_file_as_string(DATA + "weather_profiles.json"))
	for id in PRESET_ORDER:
		var data: Dictionary = _profiles[id]
		for key: String in data:
			if key.ends_with("_color") or key == "ground":
				data[key] = Color(data[key])
	_profile = _profiles.clear_day.duplicate()
	_anchor_records = JSON.parse_string(FileAccess.get_file_as_string(DATA + "anchors.json"))
	for anchor in _anchor_records:
		var p: Array = anchor.position
		anchor.position = Vector3(p[0], p[1], p[2])
		if anchor.kind == "lantern":
			_lantern_count += 1
	_air.name = "WeatherBanks"
	_distant.name = "DistantProxies"
	add_child(_air)
	add_child(_distant)


func _ready() -> void:
	_distant.build(JSON.parse_string(FileAccess.get_file_as_string(DATA + "proxy_manifest.json")))
	_apply_state()


func _process(delta: float) -> void:
	_sample_clock += delta
	if _bay_materials.is_empty() and _sample_clock>=.079:_color_bay()
	_drift += _wind_at(_focus)*delta
	_cloud_phase = fposmod(_drift.x / 1024.0, 1.0)
	_rain_film = move_toward(_rain_film, 0.88 if _current_preset == "local_shower" else 0.0, delta*0.012)
	if _sample_clock >= (0.2 if _low_detail else 0.08):
		_sample_clock = 0.0
		_distant.move_clouds(_drift, _effective_wetness(_focus))
		_modulate_sun()
		for mat in _bay_materials:mat.set_shader_parameter("bay_drift",_drift)
	_track_view()


## 仅借用现有资源，传入 null 可解除绑定。
func bind_environment(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	_world_environment = world_env
	_sun = sun
	_apply_state()


func inject(world_environment: WorldEnvironment, sun: DirectionalLight3D) -> void:
	bind_environment(world_environment, sun)


func set_preset(preset_id: String) -> void:
	if not PRESET_ORDER.has(preset_id):
		push_warning("%s unknown preset: %s" % [MODULE_ID, preset_id])
		return
	_current_preset = preset_id
	_wetness_override = -1.0
	if preset_id == "local_shower":
		_rain_center = Vector2(_focus.x, _focus.z)
		_rain_film = 0.88
	_night_amount = _profiles[preset_id].night
	_apply_state()
	weather_changed.emit(_current_preset, _night_amount)


func set_focus(p: Vector3) -> void:
	if p == _focus:
		return
	_focus = p
	if absf(_rain_at(p) - _shower) > 0.002 or absf(_last_route - _route(p)) > 0.002:
		_apply_state()
	else:
		_track_view()


func set_night(amount: float) -> void:
	var n := clampf(amount, 0.0, 1.0)
	if is_equal_approx(n, _night_amount):
		return
	_night_amount = n
	_apply_state()
	weather_changed.emit(_current_preset, n)


func set_low_detail(enabled: bool) -> void:
	if enabled == _low_detail:
		return
	_low_detail = enabled
	_apply_state()
	detail_changed.emit(enabled)


func set_wetness_override(amount: float) -> void:
	_wetness_override = clampf(amount, 0.0, 1.0)
	_distant.move_clouds(_drift, _effective_wetness(_focus))


func floor_height(_p: Vector3) -> float:
	return -INF


func blocked(_p: Vector3) -> bool:
	return false


func anchors() -> Array:
	return _anchor_records.duplicate(true)


func current_state() -> Dictionary:
	return {
		"module": MODULE_ID, "preset": _current_preset, "night_amount": _night_amount,
		"low_detail": _low_detail, "focus": _focus, "wetness": _effective_wetness(_focus),
		"cloud_phase": _cloud_phase, "rain": _shower, "proxy_count": _distant.get_child_count(),
		"feature_count": _distant.feature_count, "lantern_count": _lantern_count
	}


func performance_policy() -> Dictionary:
	return {
		"near_distance_m": DISTANT.NEAR, "mid_distance_m": DISTANT.MID, "far_distance_m": DISTANT.FAR,
		"near_proxy_parts": 0, "mid_proxy_parts": 1, "far_proxy_parts": 1,
		"low_detail_feature_parts": 0, "fog_mode": "compatibility_depth_fog",
		"volumetric_fog": false, "outside_view_resident": false
	}


func _route(p: Vector3) -> float:
	return smoothstep(-16384.0, 16384.0, p.x + p.z*0.24)


func _rain_area(p: Vector3) -> float:
	return 1.0 - smoothstep(220.0, 1740.0, Vector2(p.x, p.z).distance_to(_rain_center))


func _rain_at(p: Vector3) -> float:
	return _rain_area(p) if _current_preset == "local_shower" else 0.0


func _effective_wetness(p: Vector3) -> float:
	if _wetness_override >= 0.0:
		return _wetness_override
	var base: float = _profiles.clear_day.wetness if _current_preset == "local_shower" else _profile.wetness
	return maxf(base, _rain_film*_rain_area(p))


func _wind_at(p: Vector3) -> Vector2:
	var direction := Vector2(1.0, -0.59 + _route(p)*0.72).normalized()
	var speed: float = _profile.wind
	if _current_preset == "local_shower":
		speed = lerpf(_profiles.clear_day.wind, _profiles.local_shower.wind, _rain_at(p))
	return direction * speed * (1.0 + 0.13*sin(p.z*0.007 + TAU*_cloud_phase))


func _cloud_at(p: Vector3, strength: float) -> float:
	var q := (Vector2(p.x, p.z) - _drift)*0.005
	var bank := sin(q.x + q.y*0.52) + 0.45*sin(q.y*2.4 - q.x)
	return smoothstep(-1.2, 1.1, bank)*strength


func lighting_sample(p: Vector3) -> Dictionary:
	var route := _route(p)
	var near := 1.0 - smoothstep(12.0, 155.0, p.distance_to(_focus))
	var rain := _rain_at(p)
	var sample := _profile if is_equal_approx(rain, _shower) else _weather(rain, route)
	var mist: float = sample.mist
	var shadow := _cloud_at(p, sample.cloud_shadow)
	var wind := _wind_at(p)
	var tint := SEA_COLOR.lerp(SEA_DARK_COLOR, _night_amount).lightened(route*0.055)
	var boost := smoothstep(0.32, 0.85, mist)*near
	return {
		"sea_tint": tint.darkened(shadow*0.18), "route_gradient": route, "near_focus": near,
		"sea_highlight": sample.sun_color, "ambient_fill": sample.ambient_color,
		"fog_factor": mist, "wetness": _effective_wetness(p), "rain": rain,
		"wind": Vector3(wind.x, 0.0, wind.y), "cloud_shadow": shadow,
		"lantern_color": AMBER_COLOR, "lantern_strength": sample.lantern_boost*(1.0 + boost*0.42),
		"mast_fog_boost": boost
	}


func _blend(a: Dictionary, b: Dictionary, weight: float) -> Dictionary:
	var result := {}
	for key in a:
		if a[key] is Color:
			result[key] = a[key].lerp(b[key], weight)
		else:
			result[key] = lerpf(a[key], b[key], weight)
	return result


func _weather(rain: float, route: float) -> Dictionary:
	var day: Dictionary = _profiles.clear_day
	var dusk: Dictionary = _profiles.sunset
	var moon: Dictionary = _profiles.night_sailing
	var n := _night_amount
	var state: Dictionary
	if n <= dusk.night:
		state = _blend(day, dusk, smoothstep(0.0, dusk.night, n))
	else:
		state = _blend(dusk, moon, smoothstep(dusk.night, 1.0, n))
	# 预设决定空气和湿度；时间决定灯色与光向。雨夜不能切回晴朗空气。
	if _current_preset in ["dawn_fog", "local_shower"]:
		var weather: Dictionary = _profiles[_current_preset]
		var weight := rain if _current_preset == "local_shower" else 1.0
		var cloudy := _blend(weather, moon, smoothstep(weather.night, 1.0, n))
		for key in ["wind", "wetness", "cloud_cover", "mist", "fog_density", "cloud_shadow"]:
			cloudy[key] = weather[key]
		state = _blend(state, cloudy, weight)
	state.night = n
	state.fog_density *= lerpf(1.10, 0.9, route)
	state.proxy_density *= lerpf(1.10, 0.9, route)
	state.fog_color = state.fog_color.lerp(SEA_COLOR.lerp(SEA_DARK_COLOR, n), 0.11*route)
	return state


func _track_view() -> void:
	if not is_node_ready():
		return
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera else _focus
	var clip := camera.far if camera else 36000.0
	_air.track(eye, clip, _drift)
	_distant.track(_focus, eye, clip)


func _modulate_sun() -> void:
	if is_instance_valid(_sun):
		_sun.light_energy = _profile.sun_energy*(1.0 - _cloud_at(_focus, _profile.cloud_shadow)*0.45)


func _apply_state() -> void:
	_last_route = _route(_focus)
	_shower = _rain_at(_focus)
	_profile = _weather(_shower, _last_route)
	_color_bay()
	if is_instance_valid(_sun):
		_sun.light_color = _profile.sun_color
		_sun.rotation_degrees = Vector3(_profile.sun_pitch, _profile.sun_yaw, 0)
		_sun.light_specular = lerpf(0.34, 0.14, smoothstep(0.0, 0.4, _night_amount))
		_sun.shadow_enabled = true
		_sun.directional_shadow_max_distance = 72.0 if _low_detail else 188.0
		_modulate_sun()
	if _air.is_node_ready():
		# 所有云边和水汽都认宿主主光的实际方位。解绑后不绘制日月。
		var direction := Vector3.ZERO
		var env := _world_environment.environment if is_instance_valid(_world_environment) else null
		if env and env.background_mode == Environment.BG_SKY and env.sky \
				and env.sky.sky_material is ProceduralSkyMaterial \
				and is_instance_valid(_sun) and _sun.is_inside_tree() and _sun.is_visible_in_tree():
			direction = global_basis.inverse() * _sun.global_basis.z.normalized()
		_air.colorize(_profile, _low_detail, _shower, direction.normalized())
		_distant.colorize(_profile, _low_detail, AMBER_COLOR)
		_distant.move_clouds(_drift, _effective_wetness(_focus))
		_track_view()
	if is_instance_valid(_world_environment) and _world_environment.environment:
		_tune_environment(_world_environment.environment)


func _tune_environment(env: Environment) -> void:
	# 不更换宿主背景模式、天空、反射源或自定义材质。无天空时仍支持纯背景环境。
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = _profile.sky_top_color
		sky.sky_horizon_color = _profile.sky_horizon_color
		sky.ground_bottom_color = _profile.ground
		sky.ground_horizon_color = _profile.sky_horizon_color
		sky.sky_curve = _profile.sky_curve
		sky.ground_curve = 0.55
		sky.sun_angle_max = 12.0
		sky.sun_curve = 0.13
		sky.energy_multiplier = 1.03
	elif env.background_mode == Environment.BG_COLOR:
		env.background_color = _profile.sky_horizon_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _profile.ambient_color
	env.ambient_light_energy = _profile.ambient_energy
	env.fog_enabled = true
	env.fog_light_color = _profile.fog_color
	env.fog_light_energy = lerpf(0.96, 0.85, _night_amount)
	env.fog_density = _profile.fog_density
	env.fog_sky_affect = _profile.fog_sky_affect
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = lerpf(0.81, 0.96, _night_amount)
	env.tonemap_white = 6.0
	env.glow_enabled = not _low_detail
	env.glow_hdr_threshold = 1.52
	env.glow_intensity = lerpf(0.085, 0.15, _night_amount)
	env.glow_bloom = 0.0

func _color_bay()->void:
	if not is_inside_tree():return
	if _bay_materials.is_empty() and get_parent().has_method("get_module_by_id"):
		var harbor=get_parent().get_module_by_id("02")
		if harbor and harbor.get("groves")!=null:
			_bay_materials.assign([harbor._terrain_material,harbor.groves.material,harbor.groves.hamlets.material])
	var tint:Color=_profile.fog_color.lerp(_profile.sky_top_color,.24)
	var dark:=smoothstep(.45,.95,_night_amount)
	tint=tint.lerp(Color("465781"),dark*.81)
	if _bay_materials.size()==3:
		var lamps:=clampf((float(_profile.lantern_boost)-.12)*.91,.0,1.16)
		_bay_materials[0].set_shader_parameter("porch_lights",lamps)
		_bay_materials[2].set_shader_parameter("lamp_energy",lamps)
		_bay_materials[2].set_shader_parameter("damp",_shower)
	for mat in _bay_materials:
		mat.set_shader_parameter("bay_air",Vector3(tint.r,tint.g,tint.b))
		mat.set_shader_parameter("bay_density",.83+.93*float(_profile.mist))
