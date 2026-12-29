extends RefCounted

# 米制手工件。UV 是沿料长与截面展开的米数，UV2.x 选择表面，UV2.y 为料批。
const SLATE := 0
const WOOD := 1
const LACQUER := 2
const BRASS := 3
const LINEN := 4
const LAMP := 5
const ROPE := 6
const CLAY := 7
const FOAM := 8
const LEAF := 9
const ROCK := 10
const GLYPH := 11
const INK := Color("22262d")
const DARK := Color("3a2726")
const OAK := Color("9f5836")
const TUNG := Color("d49556")
const RED := Color("992627")
const CARMINE := Color("c23a27")
const CU := Color("d99a50")
const GILT := Color("f5cc78")
const SILK := Color("f5e0b4")
const TEAL := Color("237475")
const SHALE := Color("44565e")
const MOSS := Color("487266")
const JADE := Color("57cac1")
const HONEY := Color("ffae49")

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var tex := PackedVector2Array()
var ids := PackedVector2Array()
var pose := Transform3D.IDENTITY
var batch := 0.0
var degenerate := 0

func tri(a: Vector3,b: Vector3,c: Vector3,col: Color,k: int, u0 := Vector2.ZERO,u1 := Vector2.RIGHT,u2 := Vector2.ONE) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared() < 0.00000000000001:
		degenerate += 1
		return
	n = (pose.basis*n).normalized()
	vertices.append(pose*a)
	vertices.append(pose*b)
	vertices.append(pose*c)
	tex.append(u0)
	tex.append(u1)
	tex.append(u2)
	var mask := Vector2(float(k),batch)
	for i in 3:
		normals.append(n)
		colors.append(col)
		ids.append(mask)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,k: int, offset := Vector2.ZERO) -> void:
	var u := Vector2(a.distance_to(b),0)
	var v := Vector2(0,a.distance_to(d))
	tri(a,b,c,col,k,offset,offset+u,offset+u+v)
	tri(a,c,d,col,k,offset,offset+u+v,offset+v)

func strip(ring1: PackedVector3Array, ring2: PackedVector3Array, col: Color, k: int, closed := true, off := 0.0) -> void:
	var v := 0.0
	for i in (ring1.size() if closed else ring1.size()-1):
		var j := (i+1)%ring1.size()
		quad(ring1[i],ring2[i],ring2[j],ring1[j],col,k,Vector2(off,v))
		v += ring1[i].distance_to(ring1[j])

func cap(center: Vector3, ring: PackedVector3Array, col: Color,k: int, flip := false) -> void:
	for i in ring.size():
		var j := (i+1)%ring.size()
		if flip:
			tri(center,ring[j],ring[i],col,k)
		else:
			tri(center,ring[i],ring[j],col,k)

func lathe(p: Vector3, shape: Array,col: Color,k: int, sides := 12, fill := true, aspect := 1.0) -> void:
	var last := PackedVector3Array()
	for j in shape.size():
		var h: float = shape[j][0]
		var r: float = shape[j][1]
		var ring := PackedVector3Array()
		for i in sides:
			var t := TAU*i/sides
			ring.append(p+Vector3(cos(t)*r,h,sin(t)*r*aspect))
		if j>0:
			strip(last,ring,col,k,true,shape[j-1][0])
		elif fill:
			cap(p+Vector3.UP*h,ring,col,k,true)
		if j==shape.size()-1 and fill:
			cap(p+Vector3.UP*h,ring,col,k)
		last = ring

func frame(axis: Vector3, ref := Vector3.UP) -> Basis:
	if absf(axis.dot(ref))>0.994:
		ref = Vector3.FORWARD if absf(axis.z)<0.99 else Vector3.RIGHT
	var x := ref.cross(axis).normalized()
	return Basis(x,axis.cross(x),axis)

func beam(a: Vector3,b: Vector3,w: float,h: float,col: Color,k := WOOD,bevel := 0.12,ref := Vector3.UP) -> void:
	var f := frame(a.direction_to(b),ref)
	var x := f.x*w*0.5
	var y := f.y*h*0.5
	var l := clampf(1.0-2.0*bevel,0.35,1.0)
	var cross_section := [x+y,-x+y,-x-y,x-y] if bevel<0.001 else [x+y*l,x*l+y,-x*l+y,-x+y*l,-x-y*l,-x*l-y,x*l-y,x-y*l]
	var start := PackedVector3Array()
	var end := PackedVector3Array()
	for v: Vector3 in cross_section:
		start.append(a+v)
		end.append(b+v)
	strip(start,end,col,k)
	cap(a,start,col.darkened(0.08),k)
	cap(b,end,col.darkened(0.08),k,true)

func plank(p: Vector3, size: Vector3, col: Color, k := WOOD, bevel := 0.1) -> void:
	if size.x>=size.z:
		beam(p-Vector3.RIGHT*size.x*0.5,p+Vector3.RIGHT*size.x*0.5,size.z,size.y,col,k,bevel)
	else:
		beam(p-Vector3.BACK*size.z*0.5,p+Vector3.BACK*size.z*0.5,size.x,size.y,col,k,bevel)

func pipe(a: Vector3,b: Vector3,r: float,col: Color,k: int,sides := 8,r2 := -1.0, fill := true) -> void:
	var f := frame(a.direction_to(b))
	if r2<0:
		r2=r
	var s := PackedVector3Array()
	var e := PackedVector3Array()
	for i in sides:
		var t := TAU*i/sides
		var u := f.x*cos(t)+f.y*sin(t)
		s.append(a+u*r)
		e.append(b+u*r2)
	strip(s,e,col,k)
	if fill:
		cap(a,s,col,k)
		cap(b,e,col,k,true)

func cord(points: PackedVector3Array, r: float, col: Color, k := ROPE, sides := 5, loop := false) -> void:
	if points.size()<2:
		return
	var saved := PackedVector3Array()
	var first := PackedVector3Array()
	var ref := Vector3.UP
	var u := 0.0
	for i in points.size():
		var a := points[(i-1+points.size())%points.size()] if loop else points[maxi(i-1,0)]
		var b := points[(i+1)%points.size()] if loop else points[mini(i+1,points.size()-1)]
		var axis := a.direction_to(b)
		if axis.length_squared()<0.99:
			continue
		var f := frame(axis,ref)
		ref = f.y
		var ring := PackedVector3Array()
		for j in sides:
			var t := TAU*j/sides
			ring.append(points[i]+(f.x*cos(t)+f.y*sin(t))*r)
		if saved.size()>0:
			strip(saved,ring,col,k,true,u)
			u+=points[i].distance_to(points[i-1])
		else:
			first=ring
		saved=ring
	if loop and not first.is_empty():
		strip(saved,first,col,k,true,u)

func line_sag(a: Vector3,b: Vector3,sag: float,r: float,col: Color,k := ROPE, steps := 10) -> void:
	var pts := PackedVector3Array()
	for i in steps+1:
		var t := float(i)/steps
		pts.append(a.lerp(b,t)-Vector3.UP*(4*t*(1-t)*sag))
	cord(pts,r,col,k)

func hoop(p: Vector3, axis: Vector3, radius: float, r: float, col: Color,k: int,sides := 16) -> void:
	var f := frame(axis.normalized())
	var pts := PackedVector3Array()
	for i in sides:
		var t := TAU*i/sides
		pts.append(p+(f.x*cos(t)+f.y*sin(t))*radius)
	cord(pts,r,col,k,5,true)

func as_mesh(mat: Material, tag: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=tex
	data[Mesh.ARRAY_TEX_UV2]=ids
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,mat)
	mesh.surface_set_name(0,tag)
	mesh.resource_name=tag
	return mesh

func place(parent: Node3D, tag: String, mat: Material, shadow := true) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name="32_"+tag
	item.mesh=as_mesh(mat,item.name)
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.set_meta("lacquer32_triangles",vertices.size()/3)
	parent.add_child(item)
	return item

static func solid(parent: Node3D,tag: String,faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name="32_"+tag
	body.collision_layer=layer
	body.collision_mask=0
	var cs := CollisionShape3D.new()
	cs.name="32_实面"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	cs.shape=shape
	body.add_child(cs)
	parent.add_child(body)
	return body
