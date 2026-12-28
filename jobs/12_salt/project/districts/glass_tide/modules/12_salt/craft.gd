extends RefCounted

## 按材质合批。每组细件共用一个带顶点色的索引表面。
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
## 只有水面和窗纸需要独立的局部坐标；其余批次不分配 UV 通道。
var uv := PackedVector2Array()
var indices := PackedInt32Array()

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outside: Vector3) -> void:
	var offset := points.size()
	var n := (c - a).cross(b - a).normalized()
	if n.dot(outside) < 0.0:
		n = -n
		indices.append_array(PackedInt32Array([offset, offset + 2, offset + 1, offset, offset + 3, offset + 2]))
	else:
		indices.append_array(PackedInt32Array([offset, offset + 1, offset + 2, offset, offset + 2, offset + 3]))
	for p: Vector3 in [a,b,c,d]:
		points.append(p)
		normals.append(n)
		colors.append(col)

func beam(a: Vector3, b: Vector3, width: float, depth: float, col: Color) -> void:
	var axis := (b - a).normalized()
	var across := Vector3.UP if absf(axis.y) < 0.99 else Vector3.BACK
	var u := axis.cross(across).normalized() * (0.5 * width)
	var v := u.normalized().cross(axis) * (0.5 * depth)
	face(a-u+v,b-u+v,b+u+v,a+u+v,col,v)
	face(a-u-v,b-u-v,b+u-v,a+u-v,col.darkened(0.17),-v)
	face(a-u-v,b-u-v,b-u+v,a-u+v,col.darkened(0.1),-u)
	face(a+u-v,b+u-v,b+u+v,a+u+v,col.darkened(0.05),u)
	face(a-u-v,a+u-v,a+u+v,a-u+v,col.darkened(0.15),-axis)
	face(b-u-v,b+u-v,b+u+v,b-u+v,col,axis)

func spindle(a: Vector3, b: Vector3, foot: float, tip: float, col: Color, sides := 10,
		cap_foot := true, cap_tip := true) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.99 else Vector3.BACK).normalized()
	var v := u.cross(axis)
	var r := u
	for i in sides:
		var t := TAU * (i + 1) / sides
		var s := cos(t) * u + sin(t) * v
		face(a+r*foot,a+s*foot,b+s*tip,b+r*tip,col.darkened(0.035 * (i%3)),r+s)
		if i > 0 and i < sides-1:
			if cap_foot:
				triangle(a+u*foot,a+r*foot,a+s*foot,col.darkened(0.1),-axis)
			if cap_tip:
				triangle(b+u*tip,b+r*tip,b+s*tip,col,axis)
		r = s

func triangle(a: Vector3, b: Vector3, c: Vector3, col: Color, outside: Vector3) -> void:
	var start := points.size()
	var n := (c-a).cross(b-a).normalized()
	var flip := n.dot(outside) < 0.0
	for p: Vector3 in [a,b,c]:
		points.append(p)
		normals.append(-n if flip else n)
		colors.append(col)
	indices.append(start)
	indices.append(start + (2 if flip else 1))
	indices.append(start + (1 if flip else 2))

# 斜砌石块，切角与漂白的石缘。
func stone(a: Vector3, b: Vector3, width: float, height: float, col: Color) -> void:
	var along := Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var u := along.cross(Vector3.UP) * width * 0.5
	var v := along * minf(0.12, width * 0.2)
	var cap := [a-u+v,b-u-v,b-u*0.66,b+u*0.66,b+u-v,a+u+v,a+u*0.66,a-u*0.66]
	var mid := (a+b)*0.5
	var bevel := Vector3.DOWN * minf(0.08,height*0.32)
	for i in 8:
		var p: Vector3 = cap[i]
		var q: Vector3 = cap[(i+1)%8]
		var l := p + bevel + u * 0.08 * signf((p-mid).dot(u))
		var r := q + bevel + u * 0.08 * signf((q-mid).dot(u))
		triangle(mid,p,q,col,Vector3.UP)
		face(p,q,r,l,col.lightened(0.14),Vector3.UP)
		face(l,r,q-Vector3.UP*height,p-Vector3.UP*height,col.darkened(0.17),Vector3.UP.cross(q-p))

func finish(parent: Node3D, label: String, mat: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if not uv.is_empty():
		assert(uv.size() == points.size(), "Incomplete UV batch: " + label)
		arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = mat
	parent.add_child(item)
	points = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	uv = PackedVector2Array()
	indices = PackedInt32Array()
	return item
