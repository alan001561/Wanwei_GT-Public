extends RefCounted
## 单批米制手作网格。颜色最后两位在顶点 alpha 中存 0..15 材质号。

const ELM := Color("a9693a00")
const WORN := Color("c7925700")
const DEEP := Color("67422e00")
const INK := Color("273e4401")
const CIN := Color("b9452a01")
const BRONZE := Color("ce904902")
const GOLD := Color("f8c27002")
const MOSS := Color("46887803")
const DARK := Color("27555203")
const ROCK := Color("586e7a04")
const SLATE := Color("50647204")
const CLOTH := Color("f0d39e05")
const RED := Color("cf563905")
const GLOW := Color("ffb25206")
const SPAR := Color("8caaa807")
const WHITE := Color("d0d4b607")
const MINT := Color("b5dec808")
const WATER := Color("0b354809")
const LEAF := Color("73965c0a")
const ROPE := Color("b38a5c0b")
const ORE := Color("5fccc30c")
const WET := Color("83acae0d")
const IRON := Color("3144480f")

var points := PackedVector3Array()
var normals := PackedVector3Array()
var dyes := PackedColorArray()
var tex := PackedVector2Array()

func _v(p: Vector3, n: Vector3, color: Color, st: Vector2) -> void:
	points.push_back(p)
	normals.push_back(n)
	dyes.push_back(color)
	tex.push_back(st)

func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, out := Vector3.ZERO) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n == Vector3.ZERO:
		return
	if n.dot(out) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	var u := (b-a).normalized()
	_v(a, n, color, Vector2.ZERO)
	_v(c, n, color, Vector2((c-a).dot(u), (c-a).dot(n.cross(u))))
	_v(b, n, color, Vector2(a.distance_to(b), 0.0))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out := Vector3.ZERO) -> void:
	var n := (b-a).cross(d-a).normalized()
	if n == Vector3.ZERO:
		tri(b, c, d, color, out)
		return
	var u := Vector2(a.distance_to(b),0.0)
	var v := Vector2(0.0,a.distance_to(d))
	var flip := n.dot(out) < 0.0
	n = -n if flip else n
	_v(a,n,color,Vector2.ZERO)
	_v(b if flip else c,n,color,u if flip else u+v)
	_v(c if flip else b,n,color,u+v if flip else u)
	_v(a,n,color,Vector2.ZERO)
	_v(c if flip else d,n,color,u+v if flip else v)
	_v(d if flip else c,n,color,v if flip else u+v)

func beam(a: Vector3, b: Vector3, wide: float, deep: float, color: Color, bevel := false, ref := Vector3.UP) -> void:
	var t := (b-a).normalized()
	if t == Vector3.ZERO:
		return
	if absf(t.dot(ref)) > 0.994:
		ref = Vector3.BACK
	var u := (t.cross(ref)).normalized()*wide*0.5
	var v := (u.cross(t)).normalized()*deep*0.5
	if not bevel:
		quad(a-u+v,b-u+v,b+u+v,a+u+v,color,v)
		quad(a-u-v,b-u-v,b+u-v,a+u-v,color,-v)
		quad(a+u-v,b+u-v,b+u+v,a+u+v,color,u)
		quad(a-u-v,b-u-v,b-u+v,a-u+v,color,-u)
		quad(a-u-v,a+u-v,a+u+v,a-u+v,color,-t)
		quad(b-u-v,b+u-v,b+u+v,b-u+v,color,t)
		return
	var q := minf(wide,deep)*0.103
	var uu := u-u.normalized()*q
	var vv := v-v.normalized()*q
	var section := PackedVector3Array([-uu-v,uu-v,u-vv,u+vv,uu+v,-uu+v,-u+vv,-u-vv])
	for i in 8:
		var p := section[i]
		var r := section[(i+1)%8]
		quad(a+p,b+p,b+r,a+r,color,p+r)
		tri(a,a+p,a+r,color,-t)
		tri(b,b+p,b+r,color,t)

func cable(a: Vector3, b: Vector3, radius: float, color: Color, steps := 7, cap := false, end_r := -1.0) -> void:
	var t := (b-a).normalized()
	if t == Vector3.ZERO:
		return
	var u := t.cross(Vector3.RIGHT if absf(t.y) > 0.982 else Vector3.UP).normalized()
	var v := t.cross(u)
	var r := radius if end_r < 0.0 else end_r
	var last := u
	for i in range(1, steps+1):
		var theta := TAU*i/steps
		var h := u*cos(theta)+v*sin(theta)
		quad(a+last*radius,b+last*r,b+h*r,a+h*radius,color,h+last)
		if cap:
			tri(a,a+last*radius,a+h*radius,color,-t)
			tri(b,b+last*r,b+h*r,color,t)
		last = h

func ring(c: Vector3, axis: Vector3, r: float, size: float, color: Color, divisions := 18) -> void:
	var u := axis.cross(Vector3.RIGHT if absf(axis.y) > .94 else Vector3.UP).normalized()
	var v := axis.cross(u).normalized()
	var prev := c+u*r
	for j in range(1,divisions+1):
		var q := c+r*(u*cos(TAU*j/divisions)+v*sin(TAU*j/divisions))
		cable(prev,q,size,color,5)
		prev = q

func assemble(mat: Material, title: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name = title
	if not points.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = tex
		arrays[Mesh.ARRAY_COLOR] = dyes
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0,mat)
	return mesh

func place(parent: Node3D, mat: Material, title: String, distance := 0.0, shadow := true) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = "22_"+title
	view.mesh = assemble(mat,view.name)
	if distance > 0.0:
		view.visibility_range_end = distance
		view.visibility_range_end_margin = minf(distance*.08,8.0)
	if not shadow:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view
