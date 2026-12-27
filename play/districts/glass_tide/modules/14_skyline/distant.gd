extends Node3D

const RELIEF := preload("relief.gd")
const SHORE := preload("shore.gdshader")
const NEAR := 2200.0
const MID := 7200.0
const FAR := 18000.0
const END := 22000.0

var feature_count := 0
var _sites: Array[Dictionary] = []
var _low := false
var _density := 0.0
var _last_focus := Vector3.INF
var _last_eye := Vector3.INF
var _last_clip := -1.0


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
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.material_override = mat
		var coarse := RELIEF.new().build(record.biome, span, false)
		node.mesh = coarse
		add_child(node)
		feature_count += record.features.size()
		_sites.append({
			"node": node, "material": mat, "center": center, "extent": span.length()*0.65,
			"coarse": coarse, "fine": null, "biome": record.biome, "span": span
		})


func colorize(profile: Dictionary, low: bool, amber: Color) -> void:
	_last_clip = -1.0
	_low = low
	# 远岛按真实航程单独着雾，不能套用近岸几百米范围的雾密度。
	_density = profile.proxy_density
	for site in _sites:
		var mat: ShaderMaterial = site.material
		mat.set_shader_parameter("haze", profile.fog_color)
		mat.set_shader_parameter("horizon", profile.sky_horizon_color)
		mat.set_shader_parameter("lantern", amber)
		mat.set_shader_parameter("lamp_power", profile.lantern_boost*1.16)
		mat.set_shader_parameter("cloud_shadow", profile.cloud_shadow)


func move_clouds(drift: Vector2, wetness: float) -> void:
	for site in _sites:
		var mat: ShaderMaterial = site.material
		mat.set_shader_parameter("drift", drift)
		mat.set_shader_parameter("rain_film", wetness)


func track(focus: Vector3, eye: Vector3, far_limit: float) -> void:
	if _last_focus == focus and _last_eye == eye and _last_clip == far_limit:
		return
	_last_eye = eye
	_last_focus = focus
	_last_clip = far_limit
	for site in _sites:
		var node: MeshInstance3D = site.node
		var center: Vector3 = site.center
		var distance := Vector2(focus.x - center.x, focus.z - center.z).length()
		# 近处让位于实景。360m 交接区采用单一几何、像素退隐，不重叠绘制。
		node.visible = distance > NEAR and distance < END
		if not node.visible:
			continue
		var fine := not _low and distance < MID + (260.0 if node.mesh == site.fine else 0.0)
		if fine and site.fine == null:
			site.fine = RELIEF.new().build(site.biome, site.span, true)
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
