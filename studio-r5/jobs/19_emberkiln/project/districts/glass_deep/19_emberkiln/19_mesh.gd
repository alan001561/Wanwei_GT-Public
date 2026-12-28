extends RefCounted

# 采用右手系几何法线，提交索引时一次翻成 Godot 的正面绕序。
# 所有剖面保留定向 UV 和顶点着色，按工艺合并表面。
const M = preload("19_materials.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

class Surface:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()

	func vertex(v: Vector3, n: Vector3, c: Color, t: Vector2) -> void:
		vertices.append(v)
		normals.append(n)
		colors.append(c)
		uv.append(t)

	func face(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(c)
		indices.append(b)

	func arrays() -> Array:
		var result := []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = vertices
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_TEX_UV] = uv
		result[Mesh.ARRAY_COLOR] = colors
		result[Mesh.ARRAY_INDEX] = indices
		return result

var surfaces: Dictionary = {}
var xf := Transform3D.IDENTITY
var bank: RefCounted

func _init(materials: RefCounted) -> void:
	bank = materials

func surface(k: int) -> Surface:
	if not surfaces.has(k):
		surfaces[k] = Surface.new()
	return surfaces[k]

func build(id: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name = "19_" + id
	for k in surfaces:
		var sub: Surface = surfaces[k]
		if sub.indices.is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sub.arrays())
		var i := mesh.get_surface_count()-1
		mesh.surface_set_material(i,bank.table[k])
		mesh.surface_set_name(i,bank.table[k].resource_name)
	return mesh

func mount(parent: Node3D, id: String, origin := Vector3.ZERO, far := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = build(id)
	node.name = "19_" + id
	node.position = origin
	if far > 0.0:
		node.visibility_range_end = far
		node.visibility_range_end_margin = minf(8.0, far*0.12)
	parent.add_child(node)
	return node

func tri(k: int, tint: Color, a: Vector3, b: Vector3, c: Vector3) -> void:
	var s := surface(k)
	var i := s.vertices.size()
	var n := (xf.basis * (b-a).cross(c-a)).normalized()
	if n.is_zero_approx():
		return
	s.vertex(xf*a,n,tint,Vector2.ZERO)
	s.vertex(xf*b,n,tint,Vector2(a.distance_to(b),0))
	s.vertex(xf*c,n,tint,Vector2(0,a.distance_to(c)))
	s.face(i,i+1,i+2)

func quad(k: int, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, scale := Vector2.ONE) -> void:
	var s := surface(k)
	var i := s.vertices.size()
	var n := (xf.basis * (c-a).cross(d-b)).normalized()
	if n.is_zero_approx():
		return
	s.vertex(xf*a,n,tint,Vector2.ZERO)
	s.vertex(xf*b,n,tint,Vector2(scale.x,0))
	s.vertex(xf*c,n,tint,scale)
	s.vertex(xf*d,n,tint,Vector2(0,scale.y))
	s.face(i,i+1,i+2)
	s.face(i,i+2,i+3)

# 旋转母线按足、外壁、唇、内壁、内底的顺序走。基于真实厚度封合。
func spin(k: int, tint: Color, center: Vector3, profile: Array, sides := 24,
		petals := 0, wave := 0.0, accent: Color = Color.TRANSPARENT, lean := Vector2.ZERO) -> void:
	var s := surface(k)
	var start := s.vertices.size()
	var max_y := 0.0001
	var min_y := 0.0
	for point in profile:
		max_y = maxf(max_y,point[1])
		min_y = minf(min_y,point[1])
	for i in range(profile.size()):
		var prev: Array = profile[maxi(i-1,0)]
		var curr: Array = profile[i]
		var nex: Array = profile[mini(i+1,profile.size()-1)]
		var t := Vector2(nex[0]-prev[0],nex[1]-prev[1]).normalized()
		var h := (float(curr[1])-min_y)/(max_y-min_y)
		var row_color := tint
		if accent.a > 0.0:
			row_color = tint.lerp(accent, smoothstep(0.45,1.0,h))
		for j in range(sides+1):
			var u := float(j)/sides
			var angle := u*TAU
			var x := cos(angle)
			var z := sin(angle)
			var amp := wave*h*h
			var r := float(curr[0])*(1.0+amp*cos(angle*petals))
			var twist := amp*petals*sin(angle*petals)
			var p := center + Vector3(r*x+lean.x*h*h, curr[1]+amp*0.35*r*cos(angle*petals),r*z+lean.y*h*h)
			var norm := (xf.basis * Vector3((x-z*twist)*t.y,-t.x,(z+x*twist)*t.y)).normalized()
			s.vertex(xf*p,norm,row_color,Vector2(u,h))
		if i == 0:
			continue
		var row := start + (i-1)*(sides+1)
		for j in range(sides):
			var a := row+j
			var b := a+sides+1
			if curr[0] > 0.000001:
				s.face(a,b,b+1)
			if prev[0] > 0.000001:
				s.face(a,b+1,a+1)

func rod(k: int, tint: Color, a: Vector3, b: Vector3, radius: float, end_radius := -1.0, sides := 8) -> void:
	var len := a.distance_to(b)
	if len < 0.0001:
		return
	var end := end_radius if end_radius >= 0.0 else radius
	var axis := (b-a)/len
	var base := (X if absf(axis.x) < 0.92 else Z).cross(axis).normalized()
	var saved := xf
	xf = xf * Transform3D(Basis(base,axis,base.cross(axis)),a)
	spin(k,tint,Vector3.ZERO,[[0,0],[radius,0],[radius,len*0.025],[end,len*0.975],[end,len],[0,len]],sides)
	xf = saved

# 刨去四条棱的方木，可沿坡放置。端头有同材质截面。
func beam(k: int, tint: Color, a: Vector3, b: Vector3, width: float, height: float, cut := 0.13) -> void:
	var axis := b-a
	var length := axis.length()
	if length < 0.0001:
		return
	axis /= length
	var right := (Y if absf(axis.y)<0.98 else Z).cross(axis).normalized()
	var up := axis.cross(right).normalized()
	var e := minf(width,height)*cut
	var w := width*0.5
	var h := height*0.5
	var loop := [Vector2(-w+e,-h),Vector2(w-e,-h),Vector2(w,-h+e),Vector2(w,h-e),
		Vector2(w-e,h),Vector2(-w+e,h),Vector2(-w,h-e),Vector2(-w,-h+e)]
	for j in range(8):
		var p: Vector2 = loop[j]
		var q: Vector2 = loop[(j+1)%8]
		var r := right*p.x + up*p.y
		var s := right*q.x + up*q.y
		var face_color := tint.lightened(0.055) if j%2 else tint
		quad(k,face_color,a+r,a+s,b+s,b+r,Vector2(p.distance_to(q),length))
		tri(k,tint,a,a+s,a+r)
		tri(k,tint,b,b+r,b+s)

func band(k: int, tint: Color, center: Vector3, r: float, half: float, sides := 24) -> void:
	spin(k,tint,center,[[r-half,0],[r-half*0.64,-half],[r+half*0.62,-half],
		[r+half,0],[r+half*0.62,half],[r-half*0.64,half],[r-half,0]],sides)

func sheet(k: int, tint: Color, path: Array, width: float) -> void:
	for i in range(path.size()-1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i+1]
		var side := (b-a).cross(Y).normalized()*width*0.5
		quad(k,tint,a+side,a-side,b-side,b+side)
