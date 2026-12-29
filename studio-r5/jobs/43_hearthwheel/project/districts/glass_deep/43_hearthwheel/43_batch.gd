extends RefCounted

## 动态地坪使用与可编辑母件相同的米制展开、材质图集和磨耗通道。
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var texels := PackedVector2Array()
var tags := PackedVector2Array()
var indices := PackedInt32Array()
var base := Vector3.ZERO

func _init(p:=Vector3.ZERO) -> void:
	base = p

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,m: float,tone:=1.0,tiling:=1.0,offset:=Vector2.ZERO) -> void:
	var axis := b-a
	var across := d-a
	var n := axis.cross(c-a).normalized()
	if n.is_zero_approx():
		return
	var i := vertices.size()
	vertices.append_array(PackedVector3Array([a-base,b-base,c-base,d-base]))
	var t := Vector2(m,tone)
	for j in 4:
		normals.append(n)
		tags.append(t)
	var x := axis.length()/tiling
	var y := across.length()/tiling
	if tiling<0.0:
		x = 1.0
		y = 1.0
	texels.append_array(PackedVector2Array([offset,offset+Vector2(x,0),offset+Vector2(x,y),offset+Vector2(0,y)]))
	indices.append_array(PackedInt32Array([i,i+2,i+1]))
	if c!=d and a!=d and (d-a).cross(c-a).length_squared()>1.0e-19:
		indices.append_array(PackedInt32Array([i,i+3,i+2]))

func top(a: Vector3,b: Vector3,c: Vector3,d: Vector3,m: float,shade:=1.0,tile:=1.0,uv:=Vector2.ZERO) -> void:
	if (b-a).cross(c-a).y<0:
		quad(a,d,c,b,m,shade,tile,uv)
	else:
		quad(a,b,c,d,m,shade,tile,uv)

func prism(a: Vector3,b: Vector3,w: float,h: float,m: float,shade:=1.0) -> void:
	var v := (b-a).normalized()
	if v.length_squared()<0.5:
		return
	var x := (v.cross(Vector3.UP) if absf(v.y)<0.93 else v.cross(Vector3.BACK)).normalized()*w*.5
	var y := x.cross(v).normalized()*h*.5
	quad(a+x+y,b+x+y,b-x+y,a-x+y,m,shade)
	quad(a-x-y,b-x-y,b+x-y,a+x-y,m,shade*.82)
	quad(a-x+y,b-x+y,b-x-y,a-x-y,m,shade*.91)
	quad(a+x-y,b+x-y,b+x+y,a+x+y,m,shade*.91)
	quad(a+x+y,a-x+y,a-x-y,a+x-y,m,shade*.94)
	quad(b-x+y,b+x+y,b+x-y,b-x-y,m,shade*.94)

func rope(a: Vector3,b: Vector3,r: float,m: int,sides:=6) -> void:
	var v := (b-a).normalized()
	var x := (v.cross(Vector3.UP) if absf(v.y)<.98 else v.cross(Vector3.RIGHT)).normalized()*r
	for i in sides:
		var y := x.rotated(v,TAU/sides)
		quad(a+x,a+y,b+y,b+x,m,1.0,.22)
		x = y

func finish(material: Material, title: String) -> MeshInstance3D:
	var m := ArrayMesh.new()
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = vertices
	ar[Mesh.ARRAY_NORMAL] = normals
	ar[Mesh.ARRAY_TEX_UV] = texels
	ar[Mesh.ARRAY_TEX_UV2] = tags
	ar[Mesh.ARRAY_INDEX] = indices
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	m.surface_set_material(0,material)
	m.resource_name = title
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.name = title
	inst.position = base
	return inst
