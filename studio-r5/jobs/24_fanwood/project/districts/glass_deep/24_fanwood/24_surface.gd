extends RefCounted
## 有向三角形。Godot 正面顺时针，渲染、碰撞和脚底查询共享同一组三角点。
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var tex := PackedVector2Array()

func tri(a:Vector3,b:Vector3,d:Vector3,col:Color,up:=false) -> void:
	var h := (d-a).cross(b-a)
	if h.length_squared() < 0.00000001:
		return
	if up and h.y < 0.0:
		var t := b
		b = d
		d = t
		h = -h
	h = h.normalized()
	v.append(a)
	v.append(b)
	v.append(d)
	n.append(h)
	n.append(h)
	n.append(h)
	c.append(col)
	c.append(col)
	c.append(col)
	if absf(h.y)>0.62:
		tex.append(Vector2(a.x,a.z))
		tex.append(Vector2(b.x,b.z))
		tex.append(Vector2(d.x,d.z))
	elif absf(h.x)>absf(h.z):
		tex.append(Vector2(a.z,a.y))
		tex.append(Vector2(b.z,b.y))
		tex.append(Vector2(d.z,d.y))
	else:
		tex.append(Vector2(a.x,a.y))
		tex.append(Vector2(b.x,b.y))
		tex.append(Vector2(d.x,d.y))

func quad(a:Vector3,b:Vector3,d:Vector3,e:Vector3,col:Color,up:=false) -> void:
	tri(a,b,d,col,up)
	tri(a,d,e,col,up)

func mesh(material:Material) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v
	arr[Mesh.ARRAY_NORMAL]=n
	arr[Mesh.ARRAY_TEX_UV]=tex
	arr[Mesh.ARRAY_COLOR]=c
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		m.surface_set_material(0,material)
	return m

func mount(host:Node3D, label:String, material:Material, layer:=0, far:=0.0) -> MeshInstance3D:
	if v.is_empty():
		return null
	var part := MeshInstance3D.new()
	part.mesh=mesh(material)
	part.name=label
	if far>0:
		part.visibility_range_end=far
		part.visibility_range_end_margin=far*0.13
		part.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	host.add_child(part)
	if layer:
		collide(part, label+"_solid", v, layer)
	return part

static func collide(host:Node3D,label:String,faces:PackedVector3Array,layer:int) -> StaticBody3D:
	var body:=StaticBody3D.new()
	body.name=label
	body.collision_layer=layer
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	var raw:=ConcavePolygonShape3D.new()
	raw.backface_collision=true
	raw.set_faces(faces)
	shape.shape=raw
	body.add_child(shape)
	host.add_child(body)
	return body
