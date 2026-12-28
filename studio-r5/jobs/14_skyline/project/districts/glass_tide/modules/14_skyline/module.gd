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
const LEASE := preload("surface_lease.gd")
const SEA_COLOR := Color("#1b8f9a")
const SEA_DARK_COLOR := Color("#0b485c")
const AMBER_COLOR := Color("#ffb65e")
const PRESET_ORDER := ["dawn_fog", "clear_day", "sunset", "night_sailing", "local_shower"]

var _world_environment: WorldEnvironment
var _sun: DirectionalLight3D
var _air := AIR.new()
var _distant := DISTANT.new()
var _anchor_records: Array = []
var _lantern_count := 0
var _profiles: Dictionary
var _profile: Dictionary
var _base_fog: Color
var _base_density: float
var _base_proxy_density: float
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
var _lease := LEASE.new()
var _surface_enabled := true
var _built := false
var _bound_environment_id := 0
var _has_world := false
var _host_changed := false
var _detached := false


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
	_built = true
	visibility_changed.connect(_refresh_surface)
	_refresh_surface()


func _enter_tree() -> void:
	if _built:
		_refresh_surface.call_deferred()


func _exit_tree() -> void:
	_lease.release()
	_distant.suspend()


func set_surface_active(active: bool) -> void:
	if _surface_enabled != active:
		_surface_enabled = active
		_refresh_surface()


func _active() -> bool:
	return _built and _surface_enabled and not _host_changed and is_inside_tree() and is_visible_in_tree()


func _host_matches() -> bool:
	if _detached:
		return false
	if not _has_world:
		return true
	if not is_instance_valid(_world_environment):
		return false
	var env := _world_environment.environment
	return (env.get_instance_id() if env else 0) == _bound_environment_id


func _refresh_surface() -> void:
	_host_changed = not _host_matches()
	_air.visible = _surface_enabled and not _host_changed
	_distant.visible = _surface_enabled and not _host_changed
	if not _active():
		_lease.release()
		_distant.suspend()
		return
	_apply_state()


func _process(delta: float) -> void:
	var changed := not _host_matches()
	if changed != _host_changed:
		_refresh_surface()
	if not _active():
		return
	_sample_clock += delta
	_drift += _wind_at(_focus)*delta
	_cloud_phase = fposmod(_drift.x / 1024.0, 1.0)
	_rain_film = move_toward(_rain_film, 0.88 if _current_preset == "local_shower" else 0.0, delta*0.012)
	if _sample_clock >= (0.2 if _low_detail else 0.08):
		_sample_clock = 0.0
		_distant.move_clouds(_drift, _effective_wetness)
		_modulate_sun()
	_align_light()
	_track_view()


## 仅借用现有资源，传入 null 可解除绑定。
func bind_environment(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	if _world_environment != world_env or _sun != sun or not _host_matches():
		_lease.release()
	_world_environment = world_env
	_sun = sun
	_has_world = is_instance_valid(world_env)
	_detached = not _has_world and sun == null
	_bound_environment_id = world_env.environment.get_instance_id() if _has_world and world_env.environment else 0
	_refresh_surface()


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
	if not _host_matches() or absf(_rain_at(p) - _shower) > 0.002:
		_apply_state(false)
		return
	var route := _route(p)
	if _active() and absf(_last_route - route) > 0.002:
		# 同一团天气内，航线只影响雾和移动云影，不重设全部天空、日照和辉光。
		_mix_route(route)
		_distant.route_haze(_profile)
		if _has_world and _world_environment.environment:
			_lease.put(_world_environment.environment, &"fog_density", _profile.fog_density)
			_lease.put(_world_environment.environment, &"fog_light_color", _profile.fog_color)
		_modulate_sun()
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
	_apply_state(false)
	detail_changed.emit(enabled)


func set_wetness_override(amount: float) -> void:
	_wetness_override = clampf(amount, 0.0, 1.0)
	_distant.move_clouds(_drift, _effective_wetness)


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
		"coarse_meshes": _distant.get_child_count(), "fine_cache_limit": 0 if _low_detail else DISTANT.FINE_LIMIT,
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
	var sample := _profile if is_equal_approx(rain, _shower) else _weather(rain)
	var mist: float = sample.mist
	var shadow := _cloud_at(p, sample.cloud_shadow)
	var wind := _wind_at(p)
	var tint := SEA_COLOR.lerp(SEA_DARK_COLOR, _night_amount).lightened(route*0.055)
	var boost := smoothstep(0.32, 0.85, mist)*near
	return {
		"sea_tint": tint.darkened(shadow*0.18), "route_gradient": route, "near_focus": near,
		"sea_highlight": sample.sun_color, "ambient_fill": sample.ambient_color,
		"direction_to_light": _light_axis(),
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


func _weather(rain: float) -> Dictionary:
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
	return state


func _mix_route(route: float) -> void:
	# 从未混色的底值出发，往返航线不会反复乘雾密度。
	_last_route = route
	var k := lerpf(1.10, 0.90, route)
	_profile.fog_density = _base_density*k
	_profile.proxy_density = _base_proxy_density*k
	_profile.fog_color = _base_fog.lerp(SEA_COLOR.lerp(SEA_DARK_COLOR, _night_amount), 0.11*route)


func _track_view() -> void:
	if not _active():
		return
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera else _focus
	var clip := camera.far if camera else 36000.0
	_air.track(eye, clip, _drift)
	_distant.track(_focus, eye, clip)


func _modulate_sun() -> void:
	if _active() and is_instance_valid(_sun):
		var energy: float = _profile.sun_energy*(1.0 - _cloud_at(_focus, _profile.cloud_shadow)*0.45)
		_lease.put(_sun, &"light_energy", energy)


func _light_axis() -> Vector3:
	if not _active() or not is_instance_valid(_sun) or not _sun.is_inside_tree() \
			or not _sun.is_visible_in_tree() or _sun.light_energy <= 0.0:
		return Vector3.ZERO
	return (global_basis.inverse() * _sun.global_basis.z).normalized()


func _align_light() -> void:
	var env := _world_environment.environment if is_instance_valid(_world_environment) else null
	var disc := env != null and env.background_mode == Environment.BG_SKY and env.sky != null \
			and env.sky.sky_material is ProceduralSkyMaterial
	_air.align_light(_light_axis(), disc)


func _apply_state(aim: bool = true) -> void:
	_shower = _rain_at(_focus)
	_profile = _weather(_shower)
	_base_fog = _profile.fog_color
	_base_density = _profile.fog_density
	_base_proxy_density = _profile.proxy_density
	_mix_route(_route(_focus))
	if not _host_matches():
		_refresh_surface()
		return
	if not _active():
		return
	if is_instance_valid(_sun):
		if aim:
			# 气象表用度，宿主用弧度。只在读表时转换，交还时不做角度往返。
			_lease.put(_sun, &"rotation", Vector3(deg_to_rad(_profile.sun_pitch), deg_to_rad(_profile.sun_yaw), 0))
		_lease.configure(_sun, {
			"light_color": _profile.sun_color,
			"light_specular": lerpf(0.34, 0.14, smoothstep(0.0, 0.4, _night_amount)),
			"shadow_enabled": true,
			"directional_shadow_max_distance": 72.0 if _low_detail else 188.0,
		})
		_modulate_sun()
	if _air.is_node_ready():
		_align_light()
		_air.colorize(_profile, _low_detail, _shower)
		_distant.colorize(_profile, _low_detail, AMBER_COLOR)
		_distant.move_clouds(_drift, _effective_wetness)
		_track_view()
	if is_instance_valid(_world_environment) and _world_environment.environment:
		_tune_environment(_world_environment.environment)


func _tune_environment(env: Environment) -> void:
	# 不更换宿主背景模式、天空、反射源或自定义材质。无天空时仍支持纯背景环境。
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		_lease.configure(sky, {
			"sky_top_color": _profile.sky_top_color, "sky_horizon_color": _profile.sky_horizon_color,
			"ground_bottom_color": _profile.ground, "ground_horizon_color": _profile.sky_horizon_color,
			"sky_curve": _profile.sky_curve, "ground_curve": 0.55,
			"sun_angle_max": 12.0, "sun_curve": 0.13, "energy_multiplier": 1.03,
		})
	elif env.background_mode == Environment.BG_COLOR:
		_lease.put(env, &"background_color", _profile.sky_horizon_color)
	_lease.configure(env, {
		"ambient_light_source": Environment.AMBIENT_SOURCE_COLOR,
		"ambient_light_color": _profile.ambient_color, "ambient_light_energy": _profile.ambient_energy,
		"fog_enabled": true, "fog_light_color": _profile.fog_color,
		"fog_light_energy": lerpf(0.96, 0.85, _night_amount),
		"fog_density": _profile.fog_density, "fog_sky_affect": _profile.fog_sky_affect,
		"tonemap_mode": Environment.TONE_MAPPER_ACES,
		"tonemap_exposure": lerpf(0.93, 0.97, _night_amount), "tonemap_white": 6.0,
		"glow_enabled": not _low_detail, "glow_hdr_threshold": 1.52,
		"glow_intensity": lerpf(0.085, 0.15, _night_amount), "glow_bloom": 0.0,
	})
