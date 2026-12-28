extends Node3D

const BANK := preload("banks.gdshader")
const NAMES := ["Cirrus", "LeewardClouds", "TideMist"]
# 云场采样高度与用于裁剪的实际半径分离。更换远裁面不会放大云纹或移动日月。
const HEIGHTS := [2900.0, 1150.0, 340.0]
const LIMITS := [Vector2(0.025, 2.15), Vector2(0.0, 0.94), Vector2(-0.35, 0.51)]
var _layers: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _last_axis := Vector3.INF
var _last_disc := false


func _ready() -> void:
	var strip := _open_strip()
	for i in 3:
		var material := ShaderMaterial.new()
		material.shader = BANK
		# 两重云在海面之前，低雾在海面 (-8) 之后。所有层都接受场景深度测试。
		material.render_priority = -7 if i == 2 else -14 + i
		material.set_shader_parameter("layer", i)
		var layer := MeshInstance3D.new()
		layer.name = NAMES[i]
		layer.mesh = strip
		layer.material_override = material
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(layer)
		_layers.append(layer)
		_materials.append(material)


func _open_strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 65:
		var a := i*TAU/64.0
		for y in 2:
			st.set_uv(Vector2(i/64.0, y))
			st.add_vertex(Vector3(cos(a), y, sin(a)))
	return st.commit()


func align_light(light_dir: Vector3, disc: bool) -> void:
	if _last_axis == light_dir and _last_disc == disc:
		return
	_last_axis = light_dir
	_last_disc = disc
	for mat in _materials:
		mat.set_shader_parameter("light_dir", light_dir)
		mat.set_shader_parameter("allow_disc", disc)


func colorize(profile: Dictionary, low: bool, shower: float) -> void:
	_layers[0].visible = not low
	for i in 3:
		var mat := _materials[i]
		mat.set_shader_parameter("simple", low)
		mat.set_shader_parameter("coverage", profile.cloud_cover)
		mat.set_shader_parameter("shade", profile.cloud_color)
		mat.set_shader_parameter("lining", profile.edge_color)
		mat.set_shader_parameter("horizon", profile.sky_horizon_color)
		mat.set_shader_parameter("sea_air", profile.water_color)
		mat.set_shader_parameter("mist", profile.mist)
		mat.set_shader_parameter("moon", smoothstep(0.48, 0.98, profile.night))
		mat.set_shader_parameter("shower", shower)


func track(eye: Vector3, far_limit: float, drift: Vector2) -> void:
	position = eye
	for i in 3:
		var layer := _layers[i]
		if not layer.visible:
			continue
		var slopes: Vector2 = LIMITS[i]
		var r := far_limit * (0.39 if i == 0 else 0.65)
		if i == 2:
			# 水汽从十余米处淡入。承载雾的网格要在这之前，避免被浅海床截成弧线。
			r = minf(7.0 + maxf(eye.y, 0.0)*0.19, far_limit*0.28)
			slopes.x = -minf(1.8, 0.36 + maxf(eye.y, 0.0)*0.012)
			_materials[i].set_shader_parameter("altitude", maxf(eye.y, 0.1))
		layer.scale = Vector3(r, r*(slopes.y - slopes.x), r)
		layer.position.y = r*slopes.x
		_materials[i].set_shader_parameter("slopes", slopes)
		var offset := (Vector2(eye.x, eye.z) - drift*(1.4 - 0.31*i))/float(HEIGHTS[i])
		_materials[i].set_shader_parameter("travel", offset)
