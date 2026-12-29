extends RefCounted
## 岩层、桥洞和道路的绘制与碰撞共用顶点序列。
var pos := PackedVector3Array()
var normal := PackedVector3Array()
var pigment := PackedColorArray()
var tex := PackedVector2Array()
var fabric := PackedVector2Array()
var indices := PackedInt32Array()
var faces := PackedVector3Array()

func vertex(p: Vector3,n: Vector3,c: Color,surface: int,uv: Vector2,extra:=0.0) -> void:
	pos.append(p)
	normal.append(n)
	pigment.append(c)
	tex.append(uv)
	fabric.append(Vector2(surface,extra))

func triplet(a: int,b: int,c: int,physical: bool) -> void:
	indices.append(a)
	indices.append(c)
	indices.append(b)
	if physical:
		faces.append(pos[a])
		faces.append(pos[c])
		faces.append(pos[b])

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,sid: int,physical:=false,
		uv0:=Vector2.ZERO,uv1:=Vector2.ONE,norm:=Vector3.ZERO) -> void:
	var j := pos.size()
	var n := norm
	if n==Vector3.ZERO:
		n=(b-a).cross(d-a).normalized()
	vertex(a,n,tint,sid,uv0)
	vertex(b,n,tint,sid,Vector2(uv1.x,uv0.y))
	vertex(c,n,tint,sid,uv1)
	vertex(d,n,tint,sid,Vector2(uv0.x,uv1.y))
	triplet(j,j+1,j+2,physical)
	triplet(j,j+2,j+3,physical)

func triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color,sid: int,physical:=false) -> void:
	var j := pos.size()
	var n := (b-a).cross(c-a).normalized()
	vertex(a,n,tint,sid,Vector2(a.x,a.z))
	vertex(b,n,tint,sid,Vector2(b.x,b.z))
	vertex(c,n,tint,sid,Vector2(c.x,c.z))
	triplet(j,j+1,j+2,physical)

func tube(a: Vector3,b: Vector3,radius: float,tint: Color,sid: int,count:=5) -> void:
	var direction := (b-a).normalized()
	var u := direction.cross(Vector3.UP if absf(direction.y)<.98 else Vector3.FORWARD).normalized()
	var v := direction.cross(u)
	var j := pos.size()
	for i in count+1:
		var t := TAU*i/count
		var axis := u*cos(t)+v*sin(t)
		vertex(a+axis*radius,axis,tint,sid,Vector2(t*radius,0))
		vertex(b+axis*radius,axis,tint,sid,Vector2(t*radius,a.distance_to(b)))
		if i==0: continue
		triplet(j,j+2,j+3,false)
		triplet(j,j+3,j+1,false)
		j+=2

func realize(parent: Node3D,title: String,mat: Material,layer:=1,shadow:=true) -> MeshInstance3D:
	if pos.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_NORMAL]=normal
	arrays[Mesh.ARRAY_COLOR]=pigment
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_TEX_UV2]=fabric
	arrays[Mesh.ARRAY_INDEX]=indices
	var geom := ArrayMesh.new()
	geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	geom.surface_set_material(0,mat)
	var model := MeshInstance3D.new()
	model.name="34_"+title
	model.mesh=geom
	if not shadow: model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	if not faces.is_empty():
		var wall := StaticBody3D.new()
		wall.name="34_surface"
		wall.collision_layer=layer
		wall.collision_mask=0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(faces)
		var holder := CollisionShape3D.new()
		holder.shape=shape
		model.add_child(wall)
		wall.add_child(holder)
	return model
