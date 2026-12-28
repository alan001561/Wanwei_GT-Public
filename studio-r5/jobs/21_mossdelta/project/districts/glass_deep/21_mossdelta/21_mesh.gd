extends RefCounted
## 所有面按顺时针。一个批次一份顶点缓冲，碰撞仅从已画的三角面取得。

const PATH := "res://districts/glass_deep/21_mossdelta/"
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var faces := PackedInt32Array()

static func tone(hex:String,kind:int,shade:float=1.0) -> Color:
	var c := Color(hex)
	return Color(c.r*shade,c.g*shade,c.b*shade,kind/15.0)

func dot3(p:Vector3,n:Vector3,color:Color,t:Vector2=Vector2.ZERO) -> int:
	points.append(p)
	normals.append(n)
	colors.append(color)
	uv.append(t)
	return points.size()-1

func cell(a:int,b:int,c:int,d:int,invert:bool=false) -> void:
	faces.append(a)
	faces.append(c if invert else b)
	faces.append(b if invert else c)
	faces.append(a)
	faces.append(d if invert else c)
	faces.append(c if invert else d)

func panel(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone_c:Color,n:Vector3=Vector3.ZERO,unit:bool=false) -> void:
	var g := ((c-a).cross(b-a)+(d-a).cross(c-a)).normalized()
	if g.length_squared()<0.1: return
	var reverse := g.dot(n)<0
	if reverse: g=-g
	var l := 1.0 if unit else a.distance_to(b)
	var h := 1.0 if unit else a.distance_to(d)
	var start := dot3(a,g,tone_c)
	dot3(b,g,tone_c,Vector2(l,0))
	dot3(c,g,tone_c,Vector2(l,h))
	dot3(d,g,tone_c,Vector2(0,h))
	cell(start,start+1,start+2,start+3,reverse)

func beam(a:Vector3,b:Vector3,w:float,h:float,c:Color,bevel:float=0.08) -> void:
	var t := (b-a).normalized()
	var u := t.cross(Vector3.UP if absf(t.y)<0.98 else Vector3.BACK).normalized()
	var v := t.cross(u)
	var f := 1.0-bevel
	var off := PackedVector3Array()
	for p in [Vector2(1,f),Vector2(f,1),Vector2(-f,1),Vector2(-1,f),Vector2(-1,-f),Vector2(-f,-1),Vector2(f,-1),Vector2(1,-f)]:
		off.append((u*w*p.x+v*h*p.y)*0.5)
	for j in range(8):
		var x := off[j]
		var y := off[(j+1)%8]
		panel(a+x,b+x,b+y,a+y,c,x+y)
	for e in [0,1]:
		var end:Vector3 = a if e==0 else b
		var n := t*(-1.0 if e==0 else 1.0)
		var k := points.size()
		for o in off: dot3(end+o,n,c,Vector2(o.dot(u),o.dot(v)))
		for j in range(1,7):
			faces.append(k)
			faces.append(k+j+e)
			faces.append(k+j+1-e)

func cane(line:PackedVector3Array,rad:float,c:Color,sides:int=6,taper:float=1.0) -> void:
	var start := points.size()
	var s := Vector3.ZERO
	var length := 0.0
	for j in range(line.size()):
		var t := (line[mini(j+1,line.size()-1)]-line[maxi(j-1,0)]).normalized()
		if j==0: s=t.cross(Vector3.UP if absf(t.y)<.9 else Vector3.RIGHT).normalized()
		else: length+=line[j-1].distance_to(line[j])
		s=(s-t*s.dot(t)).normalized()
		var w := t.cross(s)
		for l in range(sides):
			var angle := TAU*l/sides
			var n := s*cos(angle)+w*sin(angle)
			dot3(line[j]+n*rad*lerpf(1.0,taper,float(j)/(line.size()-1)),n,c,Vector2(length,angle*rad))
			if j>0:
				var a := start+(j-1)*sides
				var b := a+sides
				var d := (l+1)%sides
				cell(a+l,b+l,b+d,a+d)

func arraymesh(mat:Material,title:String) -> ArrayMesh:
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=points
	ar[Mesh.ARRAY_NORMAL]=normals
	ar[Mesh.ARRAY_TEX_UV]=uv
	ar[Mesh.ARRAY_COLOR]=colors
	ar[Mesh.ARRAY_INDEX]=faces
	if uv2.size()>0: ar[Mesh.ARRAY_TEX_UV2]=uv2
	var mesh := ArrayMesh.new()
	mesh.resource_name=title
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	mesh.surface_set_material(0,mat)
	return mesh

func mount(parent:Node3D,title:String,mat:Material,solid:bool=false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name=title
	piece.mesh=arraymesh(mat,title)
	parent.add_child(piece)
	if solid:
		var body := StaticBody3D.new()
		body.name="21_实体"
		piece.add_child(body)
		var shape := CollisionShape3D.new()
		var hit := ConcavePolygonShape3D.new()
		hit.set_faces(piece.mesh.get_faces())
		hit.backface_collision=true
		shape.shape=hit
		shape.name="21_同面"
		body.add_child(shape)
	return piece

func unpack(key:String,mat:Material) -> ArrayMesh:
	var path := PATH+"craft/21_"+key+".m21"
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_buffer(4).get_string_from_ascii()!="Z21B":
		push_error("21 母件不可读 "+key)
		return null
	var n := f.get_32()
	var k := f.get_32()
	if n<=0 or k%3!=0 or f.get_length()!=12+48*n+4*k:
		push_error("21 母件长度不符 "+key)
		return null
	points=f.get_buffer(12*n).to_vector3_array()
	normals=f.get_buffer(12*n).to_vector3_array()
	uv=f.get_buffer(8*n).to_vector2_array()
	colors=f.get_buffer(16*n).to_color_array()
	faces=f.get_buffer(4*k).to_int32_array()
	f.close()
	return arraymesh(mat,"21_"+key)
