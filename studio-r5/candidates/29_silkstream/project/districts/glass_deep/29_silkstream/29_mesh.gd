extends RefCounted
## 米制木作。面、槽口、截面和边线直接保留 UV 与顶点色。顺时针为 Godot 正面。

enum { WOOD, STONE, COPPER, TILE, LEAF, LAMP, PATH, WATER, FOAM, ROPE, PORCELAIN, ROCK, SHADE, SEAM, CASCADE, PAPER, LACQUER }
const CEDAR := Color("8e5038")
const RED := Color("ac3f2a")
const DARK := Color("4e302e")
const TEA := Color("c08450")
const GOLD := Color("e9b764")
const JADE := Color("408983")
const CELADON := Color("99c1a8")
const MILK := Color("ffe2ad")
const SLATE := Color("566872")
const BAMBOO := Color("9e994b")
const MOSS := Color("72915e")
const VIOLET := Color("745275")

class Part:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()

	func put(p: Vector3,n: Vector3,c: Color,t: Vector2) -> void:
		vs.append(p)
		ns.append(n)
		cs.append(c)
		uv.append(t)

	func face(i: int,j: int,k: int,flip: bool) -> void:
		ids.append(i)
		ids.append(j if flip else k)
		ids.append(k if flip else j)

	func to_arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vs
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_COLOR] = cs
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = ids
		return a

var parts := {}
var frame := Transform3D.IDENTITY

func section(m: int) -> Part:
	if not parts.has(m):
		parts[m] = Part.new()
	return parts[m]

func tri(a: Vector3,b: Vector3,c: Vector3,color: Color,m: int,hint: Vector3=Vector3.ZERO) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<0.000000000001:
		return
	var flip := n.dot(hint)<0.0
	n = frame.basis*(n.normalized()*(-1.0 if flip else 1.0))
	var out := section(m)
	var i := out.vs.size()
	out.put(frame*a,n,color,Vector2.ZERO)
	out.put(frame*b,n,color,Vector2(a.distance_to(b),0))
	out.put(frame*c,n,color,Vector2(0,a.distance_to(c)))
	out.face(i,i+1,i+2,flip)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,m: int,hint: Vector3=Vector3.ZERO, tex: Array=[]) -> void:
	var n := (b-a).cross(c-a) + (c-a).cross(d-a)
	if n.length_squared() < 0.000000000001:
		return
	var flip := n.dot(hint)<0
	n = frame.basis*(n.normalized()*(-1.0 if flip else 1.0))
	var out := section(m)
	var i := out.vs.size()
	if tex.is_empty():
		var x := a.distance_to(b)
		var y := a.distance_to(d)
		tex = [Vector2.ZERO,Vector2(x,0),Vector2(x,y),Vector2(0,y)]
	out.put(frame*a,n,color,tex[0])
	out.put(frame*b,n,color,tex[1])
	out.put(frame*c,n,color,tex[2])
	out.put(frame*d,n,color,tex[3])
	out.face(i,i+1,i+2,flip)
	out.face(i,i+2,i+3,flip)

static func axis(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var a := Vector3.FORWARD if absf(y.z)<0.93 else Vector3.RIGHT
	var x := a.cross(y).normalized()
	return Basis(x,y,x.cross(y))

func timber(c: Vector3,size: Vector3,color: Color,m: int=WOOD,rot: Basis=Basis.IDENTITY,cut: float=0.022) -> void:
	var x := size.x*0.5
	var z := size.z*0.5
	var h := rot.y * size.y*0.5
	var f := minf(cut,minf(x,z)*0.42)
	var pts := [Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z)]
	if f>0.0001:
		pts = [Vector2(-x+f,-z),Vector2(x-f,-z),Vector2(x,-z+f),Vector2(x,z-f),Vector2(x-f,z),Vector2(-x+f,z),Vector2(-x,z-f),Vector2(-x,-z+f)]
	for j in pts.size():
		var k := (j+1)%pts.size()
		var a: Vector3 = c + rot.x*pts[j].x + rot.z*pts[j].y
		var b: Vector3 = c + rot.x*pts[k].x + rot.z*pts[k].y
		var tint := color.lightened(0.066) if pts.size()==8 and j%2==1 else color
		quad(a-h,b-h,b+h,a+h,tint,m,(a+b)*0.5-c)
		tri(c+h,a+h,b+h,color.lightened(0.036),m,h)
		tri(c-h,b-h,a-h,color.darkened(0.065),m,-h)

func beam(a: Vector3,b: Vector3,w: float,d: float,color: Color,m: int=WOOD,cut: float=0.018) -> void:
	if a.distance_squared_to(b)<0.00000001:
		return
	timber((a+b)*0.5,Vector3(w,a.distance_to(b),d),color,m,axis(b-a),cut)

func spindle(a: Vector3,b: Vector3,r: float,color: Color,m: int=WOOD,n: int=10,tip: float=-1.0,caps: bool=true) -> void:
	if a.distance_squared_to(b)<0.00000001:
		return
	var base := axis(b-a)
	var u := base.x
	var h := a.distance_to(b)
	if tip < 0.0:
		tip = r
	for i in n:
		var th := TAU * (i+1) / n
		var v := base.x*cos(th) + base.z*sin(th)
		var tex := [Vector2(TAU*r*i/n,0),Vector2(TAU*r*(i+1)/n,0),Vector2(TAU*r*(i+1)/n,h),Vector2(TAU*r*i/n,h)]
		if tip > 0.00001:
			quad(a+r*u,a+r*v,b+tip*v,b+tip*u,color,m,v+u,tex)
		else:
			tri(a+r*u,a+r*v,b,color,m,u+v)
		if caps:
			tri(a,a+r*v,a+r*u,color,m,a-b)
			if tip>0:
				tri(b,b+tip*u,b+tip*v,color,m,b-a)
		u = v

func rim(c: Vector3,dir: Vector3,r: float,band: float,depth: float,color: Color,m: int=COPPER,n: int=24,start: float=0.0,end: float=TAU) -> void:
	var rot := axis(dir)
	var h := rot.y*depth*0.5
	var v := rot.x*cos(start)+rot.z*sin(start)
	var inner := maxf(0.002,r-band)
	for j in n:
		var theta := lerpf(start,end,float(j+1)/n)
		var u := rot.x*cos(theta)+rot.z*sin(theta)
		var a := c+v*r
		var b := c+u*r
		var d := c+v*inner
		var e := c+u*inner
		quad(a-h,b-h,b+h,a+h,color,m,u+v)
		quad(d-h,e-h,e+h,d+h,color.darkened(0.08),m,-u-v)
		quad(a+h,b+h,e+h,d+h,color,m,h)
		quad(a-h,b-h,e-h,d-h,color,m,-h)
		if end-start < TAU-0.0001:
			if j==0:
				quad(a+h,d+h,d-h,a-h,color,m,a-b)
			if j==n-1:
				quad(b+h,e+h,e-h,b-h,color,m,b-a)
		v = u

func turn(c: Vector3,profile: Array,color: Color,m: int=PORCELAIN,n: int=14,up: Vector3=Vector3.UP) -> void:
	var rot := axis(up)
	for j in range(1,profile.size()):
		var lo := Vector2(profile[j-1][0],profile[j-1][1])
		var hi := Vector2(profile[j][0],profile[j][1])
		var a := c+rot.y*lo.y
		var b := c+rot.y*hi.y
		var u := rot.x
		for i in n:
			var phi := TAU * (i+1)/n
			var v := rot.x*cos(phi)+rot.z*sin(phi)
			var hint := (u+v)*(hi.y-lo.y)*0.5-rot.y*(hi.x-lo.x)
			if hi.x<0.00001:
				tri(a+u*lo.x,a+v*lo.x,b,color,m,hint)
			elif lo.x<0.00001:
				tri(a,b+v*hi.x,b+u*hi.x,color,m,hint)
			else:
				quad(a+lo.x*u,a+lo.x*v,b+hi.x*v,b+hi.x*u,color,m,hint)
			u = v

func cord(knots: Array,r: float,color: Color,m: int=ROPE,n: int=6) -> void:
	for k in range(1,knots.size()):
		spindle(knots[k-1],knots[k],r,color,m,n,-1.0,false)

func leaf(a: Vector3,b: Vector3,w: float,lift: Vector3,color: Color) -> void:
	var side := (b-a).cross(lift).normalized()*w
	if side.length_squared()<0.0000001:
		side = axis(b-a).x*w
	var mid := a.lerp(b,0.42)+lift
	var ridge := mid+lift.normalized()*w*0.25
	tri(a,mid+side,ridge,color,LEAF,lift)
	tri(a,ridge,mid-side,color.lightened(0.1),LEAF,lift)
	tri(ridge,mid+side,b,color.lightened(0.09),LEAF,lift)
	tri(ridge,b,mid-side,color,LEAF,lift)

func crag(at: Vector3,size: Vector3,seed_value: int,color: Color,n: int=8,levels: int=4) -> void:
	var prev := []
	var roll := float(seed_value%77)*0.413
	for l in range(levels+1):
		var ring := []
		var f := float(l)/levels
		for j in n:
			var angle := TAU*j/n+0.12*sin(roll+j*13.0)+0.09*f
			var tap := (0.89+0.13*sin(roll*3.7+j*6.74+l*0.72))*(1.0-pow(f,4.0)*0.48)
			var p := Vector3(cos(angle)*tap+0.18*f*sin(roll),f+sin(roll*5.7+j*4.4+l*1.6)*0.056,sin(angle)*tap)
			ring.append(at + p*size)
		if l>0:
			for j in n:
				var k := (j+1)%n
				var tint := color.lightened(0.054*(0.5+0.5*sin(j+roll+l*3.1)))
				var hint: Vector3 = (prev[j]+prev[k])*0.5-at
				hint.y = 0
				quad(prev[j],prev[k],ring[k],ring[j],tint,ROCK,hint)
				if l==levels:
					tri(ring[j],ring[k],at+Vector3.UP*size.y*1.035,tint.lightened(0.07),ROCK,Vector3.UP)
		prev = ring

func create(parent: Node3D,label: String,finishes: Dictionary,pos: Vector3=Vector3.ZERO) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.resource_name = "29_"+label
	for m in parts:
		var part: Part = parts[m]
		if part.ids.is_empty():
			continue
		var i := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.to_arrays())
		mesh.surface_set_material(i,finishes[m])
		mesh.surface_set_name(i,finishes[m].resource_name)
	var node := MeshInstance3D.new()
	node.name = "29_"+label
	node.position = pos
	node.mesh = mesh
	parent.add_child(node)
	return node

static func group(parent: Node3D,label: String,loc: Vector3=Vector3.ZERO,angle: float=0) -> Node3D:
	var node := Node3D.new()
	node.name = "29_"+label
	node.position = loc
	node.rotation.y = angle
	parent.add_child(node)
	return node

static func hull(parent: Node3D,label: String,faces: PackedVector3Array,layer: int=1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "29_"+label
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.name = "29_同剖面"
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body

static func face4(arr: PackedVector3Array,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	if (b-a).cross(c-a).y > 0:
		arr.append_array(PackedVector3Array([a,c,b,a,d,c]))
	else:
		arr.append_array(PackedVector3Array([a,b,c,a,c,d]))
