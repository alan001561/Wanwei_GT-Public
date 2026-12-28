extends SceneTree

const DEMO := preload("res://demo/demo.tscn")
const Skyline := preload("res://districts/glass_tide/modules/14_skyline/module.gd")
const DOCK := Vector3(-96, 1.25, 64)
var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var scene := DEMO.instantiate()
	scene.position = Vector3(9300, 19, -5700)
	root.add_child(scene)
	var service: Skyline = scene.get_node("SkylineModule")
	var world: WorldEnvironment = scene.get_node("WorldEnvironment")
	var sun: DirectionalLight3D = scene.get_node("Sun")
	var camera: Camera3D = scene.get_node("Camera")
	_contract(service)
	_environment(service, world, sun)
	_weather(service, world.environment, sun)
	_geometry(service, camera)
	for station in 5:
		scene.set("_focus_index", station)
		scene.call("_update_camera")
		service.set_focus(camera.position - Vector3.UP*1.65)
		for low in [false, true]:
			service.set_low_detail(low)
			for preset in Skyline.PRESET_ORDER:
				service.set_preset(preset)
				_check(service.current_state().preset == preset and camera.transform.is_finite()
					and sun.light_energy > 0.0 and world.environment.fog_density > 0.0,
					"station %d / %s / low=%s" % [station, preset, low])
	_check(scene.find_children("*", "Light3D", true, false).size() == 1, "only host sun")
	_check(scene.find_children("*", "WorldEnvironment", true, false).size() == 1, "only host environment")
	_check(service.find_children("*", "Camera3D", true, false).is_empty(), "no runtime camera")
	scene.free()
	print("SKYLINE_SMOKE checks=%d failed=%d stations=5 presets=5 modes=2" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _contract(service: Skyline) -> void:
	var seen := {}
	var records := service.anchors()
	for a in records:
		_check(a.id.begins_with("14_skyline") and not seen.has(a.id) and a.position is Vector3
			and a.position.is_finite() and not a.kind.is_empty(), "anchor " + a.id)
		seen[a.id] = a.position
	_check(seen.size() == 19 and seen["14_skyline_anchor_dock"] == DOCK, "local dock")
	records[0].position = Vector3.ZERO
	_check(service.anchors()[0].position == DOCK, "anchor copy is isolated")
	_check(service.floor_height(DOCK) == -INF and not service.blocked(DOCK), "no surface")
	_check(service.find_children("*", "CollisionObject3D", true, false).is_empty(), "no collider")


func _environment(service: Skyline, world: WorldEnvironment, sun: DirectionalLight3D) -> void:
	var env := world.environment
	var background := env.sky
	var material := background.sky_material as ProceduralSkyMaterial
	service.set_preset("clear_day")
	var energy := sun.light_energy
	var color := material.sky_top_color
	var fog := env.fog_light_color
	service.set_night(2.0)
	_check(service.current_state().night_amount == 1 and sun.light_energy < energy, "night key")
	_check(env.fog_light_color != fog and material.sky_top_color != color, "night atmosphere")
	_check(env.sky == background and env.sky.sky_material == material, "sky identity preserved")
	_check(env.tonemap_mode == Environment.TONE_MAPPER_ACES and env.glow_hdr_threshold >= 1.4
		and env.glow_bloom == 0 and env.glow_intensity < 0.4, "ACES and glow limits")
	service.set_night(-1)
	_check(is_equal_approx(sun.light_energy, energy) and material.sky_top_color == color, "day restored")
	var custom := PanoramaSkyMaterial.new()
	background.sky_material = custom
	service.set_preset("sunset")
	_check(background.sky_material == custom, "custom sky untouched")
	env.sky = null
	env.background_mode = Environment.BG_COLOR
	service.inject(world, sun)
	_check(env.sky == null and env.background_mode == Environment.BG_COLOR, "no sky injected")
	world.environment = null
	service.bind_environment(world, sun)
	_check(world.environment == null, "no environment injected")
	service.bind_environment(null, null)
	energy = sun.light_energy
	service.set_night(0.92)
	_check(sun.light_energy == energy, "detached host unchanged")
	background.sky_material = material
	env.sky = background
	env.background_mode = Environment.BG_SKY
	world.environment = env
	service.bind_environment(world, sun)


func _weather(service: Skyline, env: Environment, sun: DirectionalLight3D) -> void:
	service.set_focus(DOCK)
	service.set_preset("clear_day")
	var day := service.lighting_sample(DOCK)
	var dry_density := env.fog_density
	service.set_preset("night_sailing")
	var night := service.lighting_sample(DOCK)
	_check(night.sea_tint != day.sea_tint and night.lantern_strength > day.lantern_strength, "night tones")
	service.set_preset("dawn_fog")
	var far_point := DOCK + Vector3.RIGHT*2400
	var fog := service.lighting_sample(DOCK)
	_check(env.fog_density > dry_density and day.mast_fog_boost == 0, "mist response")
	_check(fog.mast_fog_boost > 0 and service.lighting_sample(far_point).mast_fog_boost == 0,
		"mast light boost limited to near field")
	service.set_preset("local_shower")
	_check(service.lighting_sample(DOCK).rain == 1 and service.lighting_sample(far_point).rain == 0,
		"local shower radius")
	var center := service.lighting_sample(DOCK)
	var edge := service.lighting_sample(DOCK + Vector3.RIGHT*980.0)
	var outside := service.lighting_sample(far_point)
	_check(is_equal_approx(edge.rain, 0.5) and center.fog_factor > edge.fog_factor
		and edge.fog_factor > outside.fog_factor and center.sea_highlight != outside.sea_highlight,
		"cloud and light gradient across shower")
	var wet_density := env.fog_density
	service.set_focus(far_point)
	_check(env.fog_density < wet_density and service.current_state().wetness < 0.1, "leave squall")
	_check(service.lighting_sample(DOCK).sea_highlight == center.sea_highlight,
		"remote sampling does not follow camera")
	service.set_focus(DOCK)
	service.set_preset("clear_day")
	var wet := service.current_state()
	service._process(12)
	var drying := service.current_state()
	_check(drying.wetness > day.wetness and drying.wetness < wet.wetness, "drying memory")
	_check(drying.cloud_phase != wet.cloud_phase and service.lighting_sample(DOCK).wind.length() > 0,
		"cloud drift and wind")
	service._process(100)
	_check(is_equal_approx(service.current_state().wetness, day.wetness), "stone dries")
	service.set_wetness_override(1.5)
	_check(service.current_state().wetness == 1, "wetness clamp")
	var normal_distance := sun.directional_shadow_max_distance
	service.set_low_detail(true)
	_check(not env.glow_enabled and sun.directional_shadow_max_distance < normal_distance
		and not service.get_node("WeatherBanks/Cirrus").visible, "low detail")
	service.set_low_detail(false)
	_check(env.glow_enabled and service.get_node("WeatherBanks/Cirrus").visible, "restore detail")


func _geometry(service: Skyline, camera: Camera3D) -> void:
	var proxies := service.get_node("DistantProxies")
	var port := proxies.get_child(0) as MeshInstance3D
	var arch := proxies.get_child(5) as MeshInstance3D
	_check(proxies.get_child_count() == 9 and not port.visible and arch.visible, "translated local focus")
	for child in service.find_children("*", "MeshInstance3D", true, false):
		var node := child as MeshInstance3D
		_check(node.mesh is ArrayMesh and node.material_override is ShaderMaterial
			and node.mesh.get_surface_count() == 1, "batched and shaded: " + node.name)
		var material := node.material_override as ShaderMaterial
		_check(material.shader.get_shader_uniform_list().size() >= 8, "shader uniforms " + node.name)
	camera.far = 2000
	service.set_focus(DOCK + Vector3.RIGHT)
	var direction := (Vector3(10240, 0, 512) - camera.position).normalized()
	_check(direction.is_equal_approx((arch.position - camera.position).normalized())
		and camera.position.distance_to(arch.position) < camera.far, "short camera frustum")
	camera.far = 50000
	service.set_focus(Vector3(7180, 1.5, 359))
	var fine := arch.mesh.get_faces().size()
	for low in [true, false]:
		service.set_low_detail(low)
		var faces := arch.mesh.get_faces()
		_check((faces.size() < fine) == low, "LOD triangle budget")
		_check(not _hit(faces, 0, 95) and _hit(faces, 0, 338) and _hit(faces, 860, 95),
			"open arch and solid span/pier, low=%s" % low)
		_check(arch.mesh.get_aabb().end.y > 570, "tower tip")
	service.set_focus(Vector3(10240, 190, 512))
	_check(not arch.visible and port.visible, "retire proxy at destination")
	for low in [false, true]:
		service.set_low_detail(low)
		service.set_focus(Vector3(7700, 0, -7700))
		var volcano: MeshInstance3D = proxies.get_child(4)
		var rim := volcano.mesh.get_faces()
		_check(not _hit(rim, 0, 540) and _hit(rim, -500, 540) and _hit(rim, 490, 540)
			and _hit(rim, 0, 180), "volcanic notch low=%s" % low)
		service.set_focus(Vector3(-7200, 0, 7200))
		var salt: MeshInstance3D = proxies.get_child(8)
		var finish: PackedVector2Array = salt.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		_check(finish.has(Vector2(0, 1)) and finish.has(Vector2.ZERO), "salt vs rock low=%s" % low)


func _hit(faces: PackedVector3Array, x: float, y: float) -> bool:
	var start := Vector3(x, y, -2000)
	var end := Vector3(x, y, 2000)
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i+1], faces[i+2]) != null:
			return true
	return false
