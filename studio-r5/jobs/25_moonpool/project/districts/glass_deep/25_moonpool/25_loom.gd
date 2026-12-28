extends RefCounted
## 同一串针脚兼做可编辑母件和运行时网格。UV2.x 为材料号，其余颜色为各面染色。
const SLATE := 0
const SALT := 1
const WOOD := 2
const GLAZE := 3
const BRASS := 4
const SILK := 5
const FLAME := 6
const PEARL := 7
const LEAF := 8
const SHALE := 9
const SKIN := 10
const FOAM := 11
const LICHEN := 12
const SOUP := 13
const FADE := 14
const GUIDE := 15
var pos := PackedVector3Array()
var norm := PackedVector3Array()
var color := PackedColorArray()
var uv := PackedVector2Array()
var textile := PackedVector2Array()
var ix := PackedInt32Array()
var basis := Basis.IDENTITY
var origin := Vector3.ZERO
var name := "25_手作"

func place(at: Vector3, angle := 0.0) -> void:
	origin = at
	basis = Basis(Vector3.UP,angle)

func vertex(a: Vector3,n: Vector3,c: Color,m: int,t: Vector2) -> int:
	var i := pos.size()
	pos.append(origin + basis*a)
	norm.append((basis*n).normalized())
	color.append(c)
	uv.append(t)
	textile.append(Vector2(m,0))
	return i

func tri(a: Vector3,b: Vector3,c: Vector3,col: Color,m: int,face := Vector3.ZERO) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<1e-16:
		return
	n=n.normalized()
	var flip := n.dot(face)<0
	if flip: n=-n
	var i := vertex(a,n,col,m,Vector2.ZERO)
	vertex(b,n,col,m,Vector2(a.distance_to(b),0))
	vertex(c,n,col,m,Vector2(0,a.distance_to(c)))
	ix.append(i)
	ix.append(i+1 if flip else i+2)
	ix.append(i+2 if flip else i+1)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,m: int,face := Vector3.ZERO) -> void:
	var n := (b-a).cross(d-a)
	if n.length_squared()<1e-14:
		tri(a,c,d,col,m,face)
		return
	n=n.normalized()
	var flip := n.dot(face)<0
	if flip: n = -n
	var w := a.distance_to(b)
	var h := a.distance_to(d)
	var i := vertex(a,n,col,m,Vector2.ZERO)
	vertex(b,n,col,m,Vector2(w,0))
	vertex(c,n,col,m,Vector2(w,h))
	vertex(d,n,col,m,Vector2(0,h))
	stitch(i,i+1,i+2,i+3,flip)

func stitch(a: int,b: int,c: int,d: int,flip := false) -> void:
	ix.append(a)
	ix.append(b if flip else c)
	ix.append(c if flip else b)
	ix.append(a)
	ix.append(c if flip else d)
	ix.append(d if flip else c)

func turn(p: Vector3,profile: Array,col: Color,m: int,sides := 16,squish := Vector2.ONE,flute := 0.0) -> void:
	# 从器底外圈经器口到内底。剖面半径和高程均为米。
	var start := pos.size()
	for j in profile.size():
		var rp: Vector2 = profile[j]
		var d: Vector2 = (profile[mini(j+1,profile.size()-1)]-profile[maxi(0,j-1)]).normalized()
		for i in sides:
			var a := TAU*i/sides
			var x := cos(a)
			var z := sin(a)
			var r := maxf(rp.x,0.00015)*(1+flute*cos(8*a))
			var n := Vector3(x*d.y/squish.x,-d.x,z*d.y/squish.y)
			vertex(p+Vector3(x*r*squish.x,rp.y,z*r*squish.y),n,col,m,Vector2(a,rp.y))
			if j>0:
				var b := start+(j-1)*sides
				var k := (i+1)%sides
				stitch(b+i,b+sides+i,b+sides+k,b+k)

func pod(p: Vector3,r: Vector3,col: Color,m: int,sides := 12,rows := 6) -> void:
	var profile := []
	for i in rows+1:
		var a := PI*(float(i)/rows-0.5)
		profile.append(Vector2(r.x*cos(a),r.y*sin(a)))
	turn(p,profile,col,m,sides,Vector2(1,r.z/r.x))

func cable(path: PackedVector3Array,radius: float,col: Color,m: int,sides := 6,end := -1.0,cap := false) -> void:
	if path.size()<2: return
	var start := pos.size()
	var u := Vector3.ZERO
	var dist := 0.0
	for j in path.size():
		var p := path[j]
		var d := (path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		if d.length_squared()<0.5: d=Vector3.UP
		if j>0: dist+=p.distance_to(path[j-1])
		if u.length_squared()<0.1 or absf(u.dot(d))>0.991:
			u=Vector3.UP if absf(d.y)<0.92 else Vector3.RIGHT
		var v := d.cross(u).normalized()
		u=v.cross(d).normalized()
		var r := radius if end<0 else lerpf(radius,end,float(j)/(path.size()-1))
		for i in sides:
			var a := TAU*i/sides
			var n := u*cos(a)+v*sin(a)
			vertex(p+n*r,n,col,m,Vector2(a,dist))
			if j>0:
				var b := start+(j-1)*sides
				var k := (i+1)%sides
				stitch(b+i,b+k,b+k+sides,b+i+sides)
		if cap and (j==0 or j==path.size()-1):
			var b := start+j*sides
			for i in range(1,sides-1):
				ix.append(b)
				ix.append(b+i if j==0 else b+i+1)
				ix.append(b+i+1 if j==0 else b+i)

func beam(a: Vector3,b: Vector3,r: float,c: Color,m: int,sides := 7,r2 := -1.0) -> void:
	cable(PackedVector3Array([a,b]),r,c,m,sides,r2,true)

func hoop(p: Vector3,rx: float,rz: float,r: float,c: Color,m: int,sides := 18) -> void:
	var pts := PackedVector3Array()
	for i in sides+1:
		var a := TAU*i/sides
		pts.append(p+Vector3(rx*cos(a),0,rz*sin(a)))
	cable(pts,r,c,m,5)

func scroll(a: Vector3,b: Vector3,ctrl: Vector3,r: float,c: Color,m: int,n := 9) -> void:
	var pts := PackedVector3Array()
	for j in n+1:
		var t := float(j)/n
		pts.append(a.lerp(ctrl,t).lerp(ctrl.lerp(b,t),t))
	cable(pts,r,c,m)

func crag(at: Vector3,size: Vector3,seed25: float,tint: Color,m := SHALE,sides := 8) -> void:
	var prev := PackedVector3Array()
	var foot := PackedVector3Array()
	var skew := Vector3(sin(seed25*7.7),0,cos(seed25*4.1))*0.23
	for j in 4:
		var ring := PackedVector3Array()
		var rad: float=[0.86,1.04,0.89,0.52][j]
		for i in sides:
			var a := TAU*i/sides+0.43*seed25
			var f := rad*(1+0.13*sin(i*7.27+seed25)+0.06*cos(i*3.9+j*2.4+seed25))
			var y: float=[-0.85,-0.3,0.55,0.91][j]+0.09*sin(seed25+3.5*i+1.9*j)
			ring.append(at+(Vector3(f*cos(a),y,f*sin(a))+skew*y)*size)
		if j>0:
			for i in sides:
				var k: int=(i+1)%sides
				var col := tint.lightened(maxf(0,0.018*j+0.022*sin(seed25+i+j)))
				tri(prev[i],ring[i],ring[k],col,m,ring[i]-at)
				tri(prev[i],ring[k],prev[k],col.darkened(0.024),m,prev[k]-at)
		if j==0: foot=ring
		prev=ring
	for i in sides:
		tri(prev[i],at+Vector3.UP*size.y,prev[(i+1)%sides],tint.lightened(0.085),m,Vector3.UP)
		tri(at-Vector3.UP*size.y,foot[i],foot[(i+1)%sides],tint,m,Vector3.DOWN)

func make(mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if ix.is_empty():
		return mesh
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=pos
	a[Mesh.ARRAY_NORMAL]=norm
	a[Mesh.ARRAY_COLOR]=color
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_TEX_UV2]=textile
	a[Mesh.ARRAY_INDEX]=ix
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mat)
	mesh.surface_set_name(0,mat.resource_name)
	mesh.resource_name=name
	return mesh

func hang(parent: Node,mat: Material,title := "25_手作",limit := 0.0) -> MeshInstance3D:
	name=title
	var node := MeshInstance3D.new()
	node.name=title
	node.mesh=make(mat)
	if limit>1.0:
		node.visibility_range_end=limit
		node.visibility_range_end_margin=limit*0.08
	parent.add_child(node)
	return node
