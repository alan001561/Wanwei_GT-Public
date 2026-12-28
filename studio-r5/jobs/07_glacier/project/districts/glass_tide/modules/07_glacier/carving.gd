extends RefCounted

# 按材质合批。切面、木纹和积雪的色差随顶点存入，所有尺寸按米。
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()

func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, tip: Color = Color.TRANSPARENT) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n == Vector3.ZERO:
		return
	points.append(a)
	points.append(b)
	points.append(c)
	for i in 3:
		normals.append(n)
	colors.append(tint)
	colors.append(tint)
	colors.append(tint if tip.a == 0 else tip)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	tri(a,b,c,tint)
	tri(a,c,d,tint)

func spar(a: Vector3, b: Vector3, ra: float, rb: float, tint: Color, sides := 7) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in sides:
		var p := u.rotated(axis, TAU*i/sides)
		var q := u.rotated(axis, TAU*(i+1)/sides)
		var shade := tint.darkened(0.06*(i%3))
		quad(a+p*ra,b+p*rb,b+q*rb,a+q*ra,shade)
		# 凸端盖以轮廓首点为扇心，不另插圆心。每杆少四面，外沿与支点不变。
		if i>0 and i<sides-1:
			tri(b+u*rb,b+q*rb,b+p*rb,tint.lightened(0.09))
			tri(a+u*ra,a+p*ra,a+q*ra,shade)

func ribbon(a: Vector3,b: Vector3,across: Vector3,ra: float,rb: float,tint: Color) -> void:
	var u := across.normalized()
	quad(a-u*ra,b-u*rb,b+u*rb,a+u*ra,tint)

func plate(a: Vector3, b: Vector3, half: float, depth: float, tint: Color) -> void:
	var u := Vector3(a.z-b.z,0,b.x-a.x).normalized()*half
	var down := Vector3.DOWN*depth
	var rim := [a-u,b-u,b+u,a+u]
	quad(a-u,b-u,b+u,a+u,tint)
	quad(a+u+down,b+u+down,b-u+down,a-u+down,tint.darkened(0.27))
	for i in 4:
		var p: Vector3 = rim[i]
		var q: Vector3 = rim[(i+1)%4]
		quad(p,p+down,q+down,q,tint.darkened(0.16 + 0.04*i))

func mount(parent: Node3D, title: String, roughness: float, alpha := 1.0, glow := 0.0) -> MeshInstance3D:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = roughness
	if alpha < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = alpha
		mat.rim_enabled = true
		mat.rim = 0.52
	if glow > 0:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = glow
	mesh.surface_set_material(0,mat)
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	if alpha < 1 or glow > 0:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
