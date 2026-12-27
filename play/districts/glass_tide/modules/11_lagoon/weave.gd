extends RefCounted

## 按材质合批。每片可独立着色，面法线按 Godot 顺时针绕序。
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var grain := PackedVector2Array()
var joint := PackedVector2Array()

# 木板用第一组坐标记录真实米数，第二组记录板边相对位置。其余木构为零，
# 使同一表面能画出湿桩、干瓦与横向纹理，不要求海床和植物额外分配 UV。
func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, base: Color, tip: Color) -> void:
	var i := vertices.size()
	face(a,b,c,d,base,tip)
	if grain.size()!=i:
		grain.resize(i)
		joint.resize(i)
	var w := a.distance_to(b)
	var h := a.distance_to(d)
	grain.append_array(PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)]))
	joint.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, base: Color, tip: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	var i := vertices.size()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for j in 3:
		normals.append(n)
	colors.append(base)
	colors.append(base)
	colors.append(tip)
	# 收尖的瓣、叶和端盖只送一个三角面。
	if c == d:
		indices.append_array(PackedInt32Array([i,i+1,i+2]))
		return
	vertices.append(d)
	normals.append(n)
	colors.append(tip)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func arc(p: Vector3, size: Vector2, start: float, sweep: float, width: float, tint: Color, steps: int) -> void:
	var prev := p
	var outer := p
	for k in range(steps+1):
		var u := float(k)/steps
		var angle := start+u*sweep
		var dir := Vector3(cos(angle),0,sin(angle))
		var a := p+dir*Vector3(size.x,0,size.y)
		var b := a+dir*(0.08+0.92*sin(PI*u))*width
		if k:
			face(prev,a,b,outer,tint,Color(tint,0.0))
		prev = a
		outer = b

func rod(a: Vector3, b: Vector3, r: float, end: float, base: Color, tip: Color, sides := 6) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.y) > 0.95 else Vector3.UP).normalized()
	var v := u.cross(axis)
	var last := u
	for k in range(1,sides+1):
		var angle := TAU*k/sides
		var next := u*cos(angle)+v*sin(angle)
		var shade := 0.06*(k%3)
		face(a+last*r,a+next*r,b+next*end,b+last*end,base.darkened(shade),tip.darkened(shade))
		last = next

func bowl(p: Vector3, profile: Array, tones: Array, sides := 12, stretch := Vector3.ONE, x_lip_scale := 1.0) -> void:
	for layer in range(1,profile.size()):
		var lo: Vector2 = profile[layer-1]
		var hi: Vector2 = profile[layer]
		rod_ring(p,lo,hi,tones[layer-1],tones[layer],sides,stretch,x_lip_scale)

func rod_ring(p: Vector3, lo: Vector2, hi: Vector2, base: Color, tip: Color, sides: int, stretch: Vector3, x_lip_scale := 1.0) -> void:
	var last := Vector3.RIGHT
	var a := p+Vector3.UP*lo.y*stretch.y
	var b := p+Vector3.UP*hi.y*stretch.y
	var bottom := stretch*lo.x
	var top := stretch*hi.x
	if x_lip_scale != 1.0:
		bottom.x -= stretch.x*maxf(0.0,lo.x-0.932)*(1.0-x_lip_scale)
		top.x -= stretch.x*maxf(0.0,hi.x-0.932)*(1.0-x_lip_scale)
	for k in range(1,sides+1):
		var t := TAU*k/sides
		var next := Vector3(cos(t),0,sin(t))
		face(a+last*bottom,a+next*bottom,b+next*top,b+last*top,base,tip)
		last = next

func commit(parent: Node3D, title: String, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if not grain.is_empty():
		grain.resize(vertices.size())
		joint.resize(vertices.size())
		arrays[Mesh.ARRAY_TEX_UV] = grain
		arrays[Mesh.ARRAY_TEX_UV2] = joint
		grain = PackedVector2Array()
		joint = PackedVector2Array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	parent.add_child(instance)
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	indices = PackedInt32Array()
	return instance
