extends RefCounted
## 动态路面与建筑共用的贴面器。正面法线与 Godot 顺时针绕序分别求取。

var sections: Dictionary = {}
var origin := Vector3.ZERO
var lookup: Callable
var face_count := 0

func _init(resolver: Callable, anchor := Vector3.ZERO) -> void:
	lookup = resolver
	origin = anchor

func _channel(mat: String) -> Array:
	if not sections.has(mat):
		sections[mat]=[PackedVector3Array(),PackedVector3Array(),PackedVector2Array(),PackedInt32Array(),PackedColorArray()]
	return sections[mat]

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,mat: String,front:=Vector3.UP,unit:=1.0,tint:=Color.WHITE,uvs:=PackedVector2Array()) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<0.00000000001: return
	n = n.normalized()
	var rev := n.dot(front)<0.
	if rev: n = -n
	var s := _channel(mat)
	var start: int = s[0].size()
	s[0].append_array(PackedVector3Array([a-origin,b-origin,c-origin,d-origin]))
	if uvs.is_empty():
		if absf(n.y)>.69:
			for p: Vector3 in [a,b,c,d]: s[2].append(Vector2(p.x,p.z)/unit)
		elif absf(n.x)>absf(n.z):
			for p: Vector3 in [a,b,c,d]: s[2].append(Vector2(p.z,-p.y)/unit)
		else:
			for p: Vector3 in [a,b,c,d]: s[2].append(Vector2(p.x,-p.y)/unit)
	else:
		s[2].append_array(uvs)
	for i in 4:
		s[1].append(n)
		s[4].append(tint)
	if rev: s[3].append_array(PackedInt32Array([start,start+1,start+2,start,start+2,start+3]))
	else: s[3].append_array(PackedInt32Array([start,start+2,start+1,start,start+3,start+2]))
	face_count+=2

func tri(a: Vector3,b: Vector3,c: Vector3,mat: String,front:=Vector3.UP,unit:=1.0,tint:=Color.WHITE) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<0.00000000001: return
	n=n.normalized()
	var rev := n.dot(front)<0.
	if rev: n=-n
	var s := _channel(mat)
	var start: int = s[0].size()
	for p:Vector3 in [a,b,c]:
		s[0].append(p-origin)
		s[1].append(n)
		s[2].append((Vector2(p.x,p.z) if absf(n.y)>.7 else Vector2(p.z if absf(n.x)>.7 else p.x,-p.y))/unit)
		s[4].append(tint)
	s[3].append_array(PackedInt32Array([start,start+1,start+2] if rev else [start,start+2,start+1]))
	face_count+=1

func beam(a: Vector3,b: Vector3,w: float,h: float,mat: String,tint:=Color.WHITE,roll:=0.) -> void:
	var t := (b-a).normalized()
	if t.length_squared()<.5: return
	var side := t.cross(Vector3.UP if absf(t.y)<.999 else Vector3.FORWARD).normalized().rotated(t,roll)
	var u := side.cross(t)
	var dx := side*w*.5
	var dy := u*h*.5
	quad(a-dx-dy,b-dx-dy,b-dx+dy,a-dx+dy,mat,-side,1.4,tint)
	quad(a+dx-dy,b+dx-dy,b+dx+dy,a+dx+dy,mat,side,1.4,tint)
	quad(a+dx+dy,b+dx+dy,b-dx+dy,a-dx+dy,mat,u,1.4,tint)
	quad(a+dx-dy,b+dx-dy,b-dx-dy,a-dx-dy,mat,-u,1.4,tint)
	quad(a-dx-dy,a+dx-dy,a+dx+dy,a-dx+dy,mat,-t,1.4,tint)
	quad(b-dx-dy,b+dx-dy,b+dx+dy,b-dx+dy,mat,t,1.4,tint)

func spindle(a: Vector3,b: Vector3,r1: float,r2: float,mat: String,sides:=8,tint:=Color.WHITE) -> void:
	var t := (b-a).normalized()
	var n := t.cross(Vector3.UP if absf(t.y)<.999 else Vector3.FORWARD).normalized()
	for i in sides:
		var n0 := n.rotated(t,TAU*i/sides)
		var n1 := n.rotated(t,TAU*(i+1)/sides)
		quad(a+n0*r1,a+n1*r1,b+n1*r2,b+n0*r2,mat,n0+n1,1.,tint)
		if r2>0.0: tri(b,b+n0*r2,b+n1*r2,mat,t,1.,tint)
		if r1>0.0: tri(a,a+n0*r1,a+n1*r1,mat,-t,1.,tint)

func cord(points: PackedVector3Array,radius: float,mat: String,sides:=5) -> void:
	for i in range(1,points.size()):
		spindle(points[i-1],points[i],radius,radius,mat,sides)

func make_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in sections:
		var s: Array = sections[key]
		if s[0].size()<3: continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=s[0]
		arrays[Mesh.ARRAY_NORMAL]=s[1]
		arrays[Mesh.ARRAY_TEX_UV]=s[2]
		arrays[Mesh.ARRAY_INDEX]=s[3]
		arrays[Mesh.ARRAY_COLOR]=s[4]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i,key)
		mesh.surface_set_material(i,lookup.call(key))
	return mesh

func emit(parent:Node3D,label:String,limit:=0.,margin:=4.) -> MeshInstance3D:
	if sections.is_empty(): return null
	var inst := MeshInstance3D.new()
	inst.name="40_"+label
	inst.position=origin
	inst.mesh=make_mesh()
	if limit>0:
		inst.visibility_range_end=limit
		inst.visibility_range_end_margin=margin
		inst.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	parent.add_child(inst)
	sections.clear()
	return inst
