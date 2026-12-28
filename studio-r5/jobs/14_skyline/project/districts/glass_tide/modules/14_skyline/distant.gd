extends Node3D

const RELIEF := preload("relief.gd")
const SHORE := preload("shore.gdshader")
const NEAR := 2200.0
const MID := 7200.0
const FINE_LIMIT := 4
const FAR := 18000.0
const END := 22000.0

var feature_count := 0
var _sites: Array[Dictionary] = []
var _low := false
var _density := 0.0
var _last_focus := Vector3.INF
var _last_eye := Vector3.INF
var _last_clip := -1.0
var _stamp := 0


func build(records: Array) -> void:
	for record: Dictionary in records:
		var p: Array = record.position
		var s: Array = record.scale
		var center := Vector3(p[0], p[1], p[2])
		var span := Vector3(s[0], s[1], s[2])
		var mat := ShaderMaterial.new()
		mat.shader = SHORE
		mat.set_shader_parameter("island", Vector2(center.x, center.z))
		var node := MeshInstance3D.new()
		node.name = record.id
		node.position = center
		node.rotation.y = atan2(-center.x, -center.z) if center != Vector3.ZERO else -PI/2
		# 岛屿正面朝向各异。先固定未压缩的局部旋转，短裁面不能拖动山上的云影。
		mat.set_shader_parameter("east", Vector2(node.basis.x.x, node.basis.x.z))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.material_override = mat
		var coarse := RELIEF.new().build(record.biome, span, false)
		node.mesh = coarse
		add_child(node)
		feature_count += record.features.size()
		_sites.append({
			"node": node, "material": mat, "center": center, "extent": span.length()*0.65,
			"coarse": coarse, "fine": null, "biome": record.biome, "span": span, "stamp": 0
		})


func colorize(profile: Dictionary, low: bool, amber: Color) -> void:
	_low = low
	route_haze(profile)
	for site in _sites:
		var mat: ShaderMaterial = site.material
		mat.set_shader_parameter("horizon", profile.sky_horizon_color)
		mat.set_shader_parameter("lantern", amber)
		mat.set_shader_parameter("lamp_power", profile.lantern_boost*1.16)
		mat.set_shader_parameter("cloud_shadow", profile.cloud_shadow)


func route_haze(profile: Dictionary) -> void:
	_last_clip = -1.0
	_density = profile.proxy_density
	for site in _sites:
		site.material.set_shader_parameter("haze", profile.fog_color)


func move_clouds(drift: Vector2, sample_wetness: Callable) -> void:
	for site in _sites:
		var mat: ShaderMaterial = site.material
		mat.set_shader_parameter("drift", drift)
		mat.set_shader_parameter("rain_film", sample_wetness.call(site.center))


func _release_fine(site: Dictionary) -> void:
	if site.fine == null:
		return
	# 同时断开节点和缓存的引用。只换可见网格会留下整个航程的精细层。
	site.node.mesh = site.coarse
	site.fine = null


func suspend() -> void:
	for site in _sites:
		_release_fine(site)
	_last_clip = -1.0


func _trim_cache() -> void:
	# 同一路口涉及相邻几区；按最近实际显示顺序回收，不能逐岛按同一释放距离抖动。
	var count := 0
	var idle: Array[Dictionary] = []
	for site in _sites:
		if site.fine != null:
			count += 1
			if site.stamp != _stamp:
				idle.append(site)
	if count > FINE_LIMIT:
		idle.sort_custom(func(a, b): return a.stamp < b.stamp)
		for i in mini(count - FINE_LIMIT, idle.size()):
			_release_fine(idle[i])


func track(focus: Vector3, eye: Vector3, far_limit: float) -> void:
	if _last_focus == focus and _last_eye == eye and _last_clip == far_limit:
		return
	_last_eye = eye
	_last_focus = focus
	_last_clip = far_limit
	_stamp += 1
	var added_mesh := false
	for site in _sites:
		var node: MeshInstance3D = site.node
		var center: Vector3 = site.center
		var distance := Vector2(focus.x - center.x, focus.z - center.z).length()
		# 近处让位于实景。360m 交接区采用单一几何、像素退隐，不重叠绘制。
		node.visible = distance > NEAR and distance < END
		if not node.visible:
			if _low or distance >= END:
				_release_fine(site)
			continue
		var fine := not _low and distance < MID + (260.0 if node.mesh == site.fine else 0.0)
		if fine:
			site.stamp = _stamp
			if site.fine == null:
				site.fine = RELIEF.new().build(site.biome, site.span, true)
				added_mesh = true
		elif _low:
			_release_fine(site)
		var mesh: ArrayMesh = site.fine if fine else site.coarse
		if node.mesh != mesh:
			node.mesh = mesh
		# 只在相机远裁面不足时按眼点等比缩放，地标的方位、仰角和视尺寸不变。
		var scale_factor := minf(1.0, 0.94*far_limit / (eye.distance_to(center) + site.extent))
		node.position = eye.lerp(center, scale_factor)
		node.scale = Vector3.ONE*scale_factor
		var mat: ShaderMaterial = site.material
		var fade := smoothstep(NEAR, NEAR + 360.0, distance)
		var far_fade := smoothstep(FAR, END, distance)
		mat.set_shader_parameter("visibility", fade)
		mat.set_shader_parameter("veil", minf(1.0 - exp(-distance*_density), 0.78))
		mat.set_shader_parameter("retire", far_fade)
	if added_mesh:
		_trim_cache()
