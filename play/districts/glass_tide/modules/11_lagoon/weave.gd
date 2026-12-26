extends RefCounted

## 按材质合批。每片可独立着色，面法线按 Godot 顺时针绕序。
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, base: Color, tip: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	var i := vertices.size()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	for j in 4:
		normals.append(n)
	colors.append(base)
	colors.append(base)
	colors.append(tip)
	colors.append(tip)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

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

func bowl(p: Vector3, profile: Array, tones: Array, sides := 12, stretch := Vector3.ONE) -> void:
	for layer in range(1,profile.size()):
		var lo: Vector2 = profile[layer-1]
		var hi: Vector2 = profile[layer]
		rod_ring(p,lo,hi,tones[layer-1],tones[layer],sides,stretch)

func rod_ring(p: Vector3, lo: Vector2, hi: Vector2, base: Color, tip: Color, sides: int, stretch: Vector3) -> void:
	var last := Vector3.RIGHT*stretch
	var a := p+Vector3.UP*lo.y*stretch.y
	var b := p+Vector3.UP*hi.y*stretch.y
	for k in range(1,sides+1):
		var t := TAU*k/sides
		var next := Vector3(cos(t),0,sin(t))*stretch
		face(a+last*lo.x,a+next*lo.x,b+next*hi.x,b+last*hi.x,base,tip)
		last = next

func commit(parent: Node3D, title: String, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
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
