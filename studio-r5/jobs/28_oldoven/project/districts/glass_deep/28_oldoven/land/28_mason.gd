extends RefCounted

# 以相同绕序同时写出可见表面、落脚三角形和物理三角形。
var positions:=PackedVector3Array()
var normals:=PackedVector3Array()
var texture:=PackedVector2Array()
var kinds:=PackedVector2Array()
var colors:=PackedColorArray()
var physical:=PackedVector3Array()
var contact
var origin:=Vector3.ZERO
var geom:ArrayMesh
var shape:ConcavePolygonShape3D

func _init(solver,at:=Vector3.ZERO) -> void:
	contact=solver
	origin=at

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color,kind:int,walk:="",collision:=false,up:=Vector3.UP) -> void:
	var normal:Vector3=(c-a).cross(b-a)
	if normal.length_squared()<.0000000001:return
	normal=normal.normalized()
	if normal.dot(up)<0:
		normal=-normal
		var temp:=c
		c=b
		b=temp
	if not walk.is_empty():contact.triangle(a,b,c,walk)
	var side:=absf(normal.y)<.55
	for p in [a,b,c]:
		var v:Vector3=p-origin
		positions.append(v)
		normals.append(normal)
		if side:
			texture.append(Vector2(p.z if absf(normal.x)>.67 else p.x,p.y))
		else:texture.append(Vector2(p.x,p.z))
		kinds.append(Vector2(kind,0))
		colors.append(color)
		if collision or not walk.is_empty():physical.append(v)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,kind:int,walk:="",collision:=false,up:=Vector3.UP) -> void:
	tri(a,b,c,color,kind,walk,collision,up)
	tri(a,c,d,color,kind,walk,collision,up)

func stream(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color,foam:Color,rim:float,u:float,v:float) -> void:
	# a、b 和 c、d 为前后两个横断面。白沫与清水各占一侧，沿同一条折线共边。
	var w0:=clampf(rim*(.86+.22*sin(u*1.327)+.133*cos(u*.51)),.023,.28)
	var w1:=clampf(rim*(.86+.22*sin(v*1.327)+.133*cos(v*.51)),.023,.28)
	var m:=a.lerp(b,w0)
	var n:=c.lerp(d,w1)
	var first:=positions.size()
	quad(a,m,n,c,foam,9)
	quad(m,b,d,n,ink,9)
	# 着色器的相位沿 V 递减方向行进。横向按距岸的米数采样，纵向按水道里程，
	# 上坡路段反转里程符号，使溪纹始终往低处去。
	var flow:=1. if c.y>a.y else -1.
	var bank_a:=a-origin
	var bank_c:=c-origin
	var middle:=m-origin
	var shore:=b-origin
	for i in range(first,positions.size()):
		var p:=positions[i]
		if p==bank_a or p==middle or p==shore:texture[i]=Vector2(p.distance_to(bank_a),u*flow)
		else:texture[i]=Vector2(p.distance_to(bank_c),v*flow)

func beam(p:Vector3,q:Vector3,width:float,depth:float,color:Color,kind:=0,collision:=false) -> void:
	var along:=(q-p).normalized()
	var axis:=Vector3.UP if absf(along.y)<.99 else Vector3.FORWARD
	var u:=along.cross(axis).normalized()*width*.5
	var v:=u.normalized().cross(along)*depth*.5
	quad(p-u-v,p+u-v,q+u-v,q-u-v,color.darkened(.18),kind,"",collision,-v)
	quad(p-u+v,p+u+v,q+u+v,q-u+v,color.lightened(.04),kind,"",collision,v)
	quad(p+u-v,q+u-v,q+u+v,p+u+v,color,kind,"",collision,u)
	quad(p-u-v,q-u-v,q-u+v,p-u+v,color,kind,"",collision,-u)
	quad(p-u-v,p+u-v,p+u+v,p-u+v,color.darkened(.08),kind,"",collision,-along)
	quad(q-u-v,q+u-v,q+u+v,q-u+v,color.darkened(.08),kind,"",collision,along)

func flour_bowl(parent:Node3D,material:Material,yaw:float) -> MeshInstance3D:
	# 接粉陶碗内沿约 24 厘米，剖面按散粉的堆积角逐层收拢。
	origin+=Vector3(0,.209,.594).rotated(Vector3.UP,yaw)
	var rings:=[]
	for j in 5:
		var ring:=[]
		var f:=j/5.
		for i in 24:
			var a:=TAU*i/24.
			var radius:float=.229*(1.-f)*(.983+.014*cos(7.*a)+.009*sin(5.*a))
			var h:float=.106*f+.005*sin(a*5.+f*2.3)
			ring.append(origin+Vector3(radius*cos(a)-.018*f,h,radius*sin(a)+.014*f))
		rings.append(ring)
	for i in 24:
		var next:=(i+1)%24
		for j in 4:
			var c:=Color("f5d99b").lerp(Color("fff3cb"),j*.286)
			quad(rings[j][i],rings[j][next],rings[j+1][next],rings[j+1][i],c,14)
		tri(rings[4][i],rings[4][next],origin+Vector3(-.018,.107,.014),Color("fff2d3"),14)
	var mesh:=commit(parent,material,"陶碗新粉",42.)
	mesh.visible=false
	return mesh

func commit(parent:Node3D,material:Material,label:String,limit:=0.) -> MeshInstance3D:
	assert(not positions.is_empty())
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=texture
	arrays[Mesh.ARRAY_TEX_UV2]=kinds
	arrays[Mesh.ARRAY_COLOR]=colors
	geom=ArrayMesh.new()
	geom.resource_name="28_"+label
	geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	geom.surface_set_material(0,material)
	var node:=MeshInstance3D.new()
	node.mesh=geom
	node.name="28_"+label
	node.position=origin
	node.visibility_range_end=limit
	parent.add_child(node)
	if not physical.is_empty():
		var body:=StaticBody3D.new()
		body.name="28_terrain"
		var col:=CollisionShape3D.new()
		shape=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(physical)
		col.shape=shape
		body.add_child(col)
		node.add_child(body)
	return node
