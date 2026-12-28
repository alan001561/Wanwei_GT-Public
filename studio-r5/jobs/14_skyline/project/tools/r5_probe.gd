extends SceneTree

## 同一探针跑接收版和改版；接收版记录缺陷，改版把相同缺陷视作失败。
const DEMO := preload("res://demo/demo.tscn")
const Skyline := preload("res://districts/glass_tide/modules/14_skyline/module.gd")
const DOCK := Vector3(-96, 1.25, 64)
const ARCH := Vector3(10240, 0, 512)
var host: Node3D
var service: Skyline
var env: Environment
var sun: DirectionalLight3D
var camera: Camera3D
var proxies: Node3D
var low := false
var baseline := false
var matched := false
var checks := 0
var findings: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _test(ok: bool, reason: String) -> void:
	checks += 1
	if not ok and not findings.has(reason):
		findings.append(reason)


func _record(key: String, data: Dictionary) -> void:
	print(key, " ", JSON.stringify(data))


func _memory(label: String) -> void:
	_record("R5_MEMORY", {"phase": label, "static": OS.get_static_memory_usage(),
		"static_peak": OS.get_static_memory_peak_usage(),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))})


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	baseline = args.has("baseline")
	low = args.has("low")
	matched = args.has("matched")
	print("R5_WORKER ", OS.get_process_id())
	# 给外部采样器足够时间附着到真正运行场景的引擎进程，而不是控制台启动器。
	await create_timer(0.18).timeout
	_memory("engine")
	host = DEMO.instantiate()
	service = host.get_node("SkylineModule")
	if low:
		service.set_low_detail(true)
	root.add_child(host)
	service.set_process(false)
	env = host.get_node("WorldEnvironment").environment
	sun = host.get_node("Sun")
	camera = host.get_node("Camera")
	proxies = service.get_node("DistantProxies")
	_memory("loaded")
	_budget("dock")
	_lighting()
	if matched:
		_cycle()
	_travel()
	_memory("travelled")
	var before := _budget("travelled")
	service.set_low_detail(true)
	await process_frame
	var after := _budget("low")
	_memory("low")
	_test(after.fine == 0, "低档残留精细网格")
	_test(before.fine <= 4, "全区巡航精细网格无界常驻")
	if not baseline and not matched:
		_prove_surface()
		_prove_landmarks()
	_detach()
	host.free()
	await process_frame
	_memory("released")
	await create_timer(0.12).timeout
	_record("R5_RESULT", {"complete": true, "baseline": baseline, "low": low,
		"checks": checks, "findings": findings})
	quit(0 if baseline or findings.is_empty() else 1)


func _cycle() -> void:
	# 每次进程执行同一段离线逻辑。相机转向由测试宿主驱动，不含 GPU 和呈现等待。
	var elapsed := PackedInt64Array()
	var poses: Array[Vector3] = []
	var peak_fine := 0
	var distances := [2120.0, 2240.0, 2410.0, 2610.0, 5200.0, 7199.0, 7230.0, 7450.0, 7510.0, 7201.0]
	for site in proxies.get("_sites"):
		poses.append(site.center)
	for loop in 3:
		for point in poses:
			service.set_preset(Skyline.PRESET_ORDER[elapsed.size()/30 % 5])
			var inward := -point.normalized() if point != Vector3.ZERO else Vector3.LEFT
			for step in 30:
				var xz: Vector3 = point + inward*distances[step % 10]
				camera.position = xz + Vector3.UP*3.0
				camera.rotation.y = PI if step % 4 < 2 else 0.0
				var started := Time.get_ticks_usec()
				service.set_focus(xz)
				service._process(1.0/60.0)
				elapsed.append(Time.get_ticks_usec() - started)
				var retained := 0
				for site in proxies.get("_sites"):
					if site.fine != null:
						retained += 1
				peak_fine = maxi(peak_fine, retained)
		_memory("lap_%d" % loop)
		_budget("lap_%d" % loop)
	elapsed.sort()
	_test(peak_fine <= (0 if low else 4), "航程中精细层超过预算")
	_record("R5_CPU", {"measured": "set_focus+_process CPU us; no frame presentation",
		"samples": elapsed.size(), "peak_fine": peak_fine, "median_us": elapsed[elapsed.size()/2],
		"p95_us": elapsed[ceili(elapsed.size()*0.95) - 1], "max_us": elapsed[-1]})


func _budget(label: String) -> Dictionary:
	var fine := 0
	var triangles := 0
	var stored := 0
	var draws := 0
	for site in proxies.get("_sites"):
		if site.fine != null:
			fine += 1
		for mesh: ArrayMesh in [site.coarse, site.fine]:
			if mesh != null:
				stored += mesh.surface_get_array_len(0)
		var node: MeshInstance3D = site.node
		if node.is_visible_in_tree():
			draws += node.mesh.get_surface_count()
			triangles += node.mesh.get_faces().size()/3
	var banks := 0
	for layer in service.get_node("WeatherBanks").get_children():
		if layer.is_visible_in_tree():
			banks += 1
			triangles += layer.mesh.surface_get_array_len(0) - 2
	var data := {"phase": label, "fine": fine, "triangles": triangles,
		"visible_surfaces_before_cull": draws + banks, "banks": banks, "stored_vertices": stored}
	_record("R5_BUDGET", data)
	return data


func _angle() -> float:
	var mat: ShaderMaterial = service.get_node("WeatherBanks/LeewardClouds").material_override
	var axis: Vector3 = mat.get_shader_parameter("light_dir")
	var actual := (service.global_basis.inverse()*sun.global_basis.z).normalized()
	return rad_to_deg(axis.angle_to(actual)) if not axis.is_zero_approx() else 180.0


func _lighting() -> void:
	var max_error := 0.0
	for preset in Skyline.PRESET_ORDER:
		service.set_preset(preset)
		for step in 21:
			service.set_night(step/20.0)
			max_error = maxf(max_error, _angle())
	_test(max_error < 0.01, "昼夜方向不一致")
	service.set_preset("sunset")
	sun.rotate_y(deg_to_rad(43))
	service._process(0.25)
	_record("R5_AXIS", {"preset_max_degrees": max_error, "host_rotation_error_deg": _angle()})
	_test(_angle() < 0.01, "主光旋转后云海光向过期")
	sun.visible = false
	service._process(0.25)
	_test(_angle() == 180.0, "主光隐藏后残留盘面")
	sun.visible = true
	service.set_preset("clear_day")


func _travel() -> void:
	var arch: MeshInstance3D = proxies.get_child(5)
	var switches := 0
	for d in [2200, 2201, 2380, 2560, 7199, 7201, 7198, 7401, 7459, 7461, 7201, 7199,
			18000, 20000, 21999, 22000, 21999, 18000, 2201, 2200]:
		var p: Vector3 = ARCH - Vector3.RIGHT*d
		camera.position = p + Vector3.UP*2
		camera.rotate_y(PI)
		var old := arch.mesh
		service.set_focus(p)
		service._process(0.016)
		if old != arch.mesh:
			switches += 1
		_test(arch.visible == (d > 2200 and d < 22000), "地标交接范围")
		if arch.visible:
			var mat: ShaderMaterial = arch.material_override
			_test(is_equal_approx(mat.get_shader_parameter("visibility"), smoothstep(2200, 2560, d)),
				"近端交接不连续")
	_record("R5_SWITCH", {"mesh_swaps": switches})
	_test(switches <= (0 if low else 5), "临界处反复换档")
	service.set_focus(DOCK)
	service.set_preset("local_shower")
	var film: float = arch.material_override.get_shader_parameter("rain_film")
	_record("R5_RAIN", {"dock": service.current_state().wetness, "arch": film,
		"expected_arch": service.lighting_sample(ARCH).wetness})
	_test(is_equal_approx(film, service.lighting_sample(ARCH).wetness), "远处晴岛套用了港内湿度")
	for site in proxies.get("_sites"):
		var eye: Vector3 = site.center + Vector3(0, 2, 3200)
		camera.position = eye
		camera.look_at(site.center)
		service.set_focus(eye)
		service._process(0.2)


func _detach() -> void:
	service.visible = false
	var key := sun.rotation
	var fog := env.fog_density
	service.set_preset("night_sailing")
	service._process(0.4)
	_test(key.is_equal_approx(sun.rotation) and is_equal_approx(env.fog_density, fog),
		"地表隐藏后仍写宿主环境")
	service.visible = true
	service.bind_environment(null, null)
	if not baseline:
		_test(not proxies.visible and not service.get_node("WeatherBanks").visible, "显式解绑后仍有地表画面")
	var energy := sun.light_energy
	service.set_preset("sunset")
	_test(is_equal_approx(energy, sun.light_energy), "解绑后仍调光")


func _prove_surface() -> void:
	var world: WorldEnvironment = host.get_node("WorldEnvironment")
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var other := Environment.new()
	other.fog_enabled = false
	other.tonemap_exposure = 0.73
	service.call("set_surface_active", false)
	var initial := [env.fog_density, env.tonemap_exposure, sky.sky_top_color, sun.rotation, sun.light_energy]
	service.set_preset("night_sailing")
	service.set_focus(DOCK)
	service._process(1.0)
	_test(not proxies.visible and not service.get_node("WeatherBanks").visible, "停用后仍绘制")
	_test(initial == [env.fog_density, env.tonemap_exposure, sky.sky_top_color, sun.rotation, sun.light_energy],
		"停用期间写入主光或环境")
	service.call("set_surface_active", true)
	_test(proxies.visible and sky.sky_top_color != initial[2], "返回地表后天气未恢复")
	world.environment = other
	service.set_preset("dawn_fog")
	service._process(0.5)
	_test(not proxies.visible and not other.fog_enabled and is_equal_approx(other.tonemap_exposure, 0.73),
		"同一节点更换资源时污染其他环境")
	var errors := {"fog": absf(initial[0] - env.fog_density),
		"exposure": absf(initial[1] - env.tonemap_exposure), "color": initial[2] != sky.sky_top_color,
		"angle_radians": initial[3].distance_to(sun.rotation),
		"energy": absf(initial[4] - sun.light_energy)}
	_record("R5_RESTORE_ERRORS", errors)
	_test(errors.fog == 0 and errors.exposure == 0 and not errors.color, "换层时未归还原环境")
	_test(errors.angle_radians == 0 and errors.energy == 0, "换层时未归还光向能量")
	world.environment = env
	service._process(0.5)
	_test(proxies.visible and env.fog_density > 0.001, "返回原环境后未恢复")
	env.tonemap_exposure = 0.81
	service.bind_environment(null, null)
	_test(is_equal_approx(env.tonemap_exposure, 0.81), "解绑误覆盖宿主后改的曝光")
	service.bind_environment(world, sun)
	host.remove_child(service)
	_test(is_equal_approx(env.tonemap_exposure, 0.81), "移出场景未归还曝光")
	host.add_child(service)
	service.call("set_surface_active", true)
	_test(proxies.get_child_count() == 9 and service.anchors().size() == 19, "重挂重复地标")


func _prove_landmarks() -> void:
	service.set_low_detail(true)
	service.set_preset("night_sailing")
	service.set_focus(DOCK)
	var dir: Vector3 = service.lighting_sample(DOCK).direction_to_light
	_test(dir.is_equal_approx(sun.global_basis.z.normalized()), "采样方向与主光偏离")
	var fog := env.fog_density
	var tint := env.fog_light_color
	var arch: MeshInstance3D = proxies.get_child(5)
	var old_far := camera.far
	var old_veil: float = arch.material_override.get_shader_parameter("veil")
	var bearing := camera.position.direction_to(arch.position)
	camera.far = 1800
	service._process(0.1)
	_test(bearing.is_equal_approx(camera.position.direction_to(arch.position)), "短裁面方向漂移")
	_test(is_equal_approx(old_veil, arch.material_override.get_shader_parameter("veil")), "短裁面雾量漂移")
	camera.far = old_far
	for i in 12:
		service.set_focus(Vector3(-16384, 0, -1024))
		service.set_focus(Vector3(10496, 0, 4096))
		service.set_focus(DOCK)
	_test(env.fog_density == fog and env.fog_light_color == tint, "往返航线累积雾量")
	_test(service.performance_policy().fine_cache_limit == 0, "低档缓存预算")
	for node: MeshInstance3D in proxies.get_children():
		var mesh: ArrayMesh = node.mesh
		var mat := node.material_override as ShaderMaterial
		var axis: Vector2 = mat.get_shader_parameter("east")
		var east := node.basis.x.normalized()
		_test(axis.is_equal_approx(Vector2(east.x, east.z)), "岛屿旋转未计入云影")
		_test(mesh.surface_get_array_index_len(0) > 0, "索引网格缺失")
		var data := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		if node.get_index() in [0, 1, 4, 7, 8]:
			_test(uv.has(Vector2(-1, 0)) and uv.has(Vector2(-2, 1)), "低档窗棂缺失")
		if node.get_index() in [0, 5]:
			_test(uv.has(Vector2(1, 0)) and mat.get_shader_parameter("lamp_power") > 1.0, "低档塔灯缺失")
