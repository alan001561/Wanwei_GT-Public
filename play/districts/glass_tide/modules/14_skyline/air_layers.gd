extends Node3D

const BANK := preload("banks.gdshader")
const NAMES := ["Cirrus", "LeewardClouds", "TideMist"]
const DISTANCES := [7300.0, 3650.0, 790.0]
const FREQUENCIES := [4.1, 5.3, 3.8]
var _layers: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _shower := 0.0


func _ready() -> void:
	var strip := _open_strip()
	for i in 3:
		var material := ShaderMaterial.new()
		material.shader = BANK
		material.render_priority = -14 + i
		material.set_shader_parameter("frequency", FREQUENCIES[i])
		material.set_shader_parameter("mist", i == 2)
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


func colorize(profile: Dictionary, low: bool, shower: float) -> void:
	_shower = shower
	var top: Color = profile.sky_top_color
	var horizon: Color = profile.sky_horizon_color
	var fog: Color = profile.fog_color
	var sun: Color = profile.sun_color
	var cover: float = profile.cloud_cover
	var mist: float = profile.mist
	var tint := horizon.lerp(sun, 0.38).darkened(profile.night*0.35)
	var shadows := [top.lerp(horizon, 0.60), top.lerp(fog, 0.64), fog]
	var strengths := [0.23 + cover*0.22, 0.48 + cover*0.28, 0.09 + mist*0.38]
	_layers[0].visible = not low
	for i in 3:
		var mat := _materials[i]
		mat.set_shader_parameter("simple", low)
		mat.set_shader_parameter("coverage", cover)
		mat.set_shader_parameter("opacity", strengths[i])
		mat.set_shader_parameter("shade", shadows[i])
		mat.set_shader_parameter("lining", tint if i != 2 else horizon)
		mat.set_shader_parameter("shower", shower)


func track(eye: Vector3, far_limit: float, drift: Vector2) -> void:
	# 云随视点平移但按各自高度计算视差；雾底固定在局部海平面。
	position = eye
	for i in 3:
		var layer := _layers[i]
		if not layer.visible:
			continue
		var r := minf(DISTANCES[i], far_limit * (0.79 - 0.19*i))
		var height := r * (0.51 if i == 0 else 0.26)
		var bottom := r * (0.115 if i == 0 else 0.008)
		if i == 2:
			height = (96.0 + 164.0*_shower)*r/DISTANCES[i]
			bottom = (-26.0 - eye.y)*r/DISTANCES[i]
		layer.scale = Vector3(r, height, r)
		layer.position.y = bottom
		var offset: Vector2 = (Vector2(eye.x, eye.z) - drift*(1.4 - 0.31*i))/DISTANCES[i]
		_materials[i].set_shader_parameter("travel", offset*FREQUENCIES[i])
