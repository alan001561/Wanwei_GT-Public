extends RefCounted

## 每个距离档按表面合批；颜色 A 存材质号，UV 存流向和局部坐标。
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var coords := PackedVector2Array()
var indices := PackedInt32Array()

func vertex(p: Vector3, n: Vector3, color: Color, uv: Vector2) -> void:
	vertices.append(p)
	normals.append(n)
	colors.append(color)
	coords.append(uv)

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,out: Vector3,
		uv0 := Vector2.ZERO,uv1 := Vector2.RIGHT,uv2 := Vector2.ONE,uv3 := Vector2.DOWN) -> void:
	var start := vertices.size()
	var n := (d-b).cross(c-a).normalized()
	var flip := n.dot(out) < 0.0
	if flip:
		n = -n
	vertex(a,n,color,uv0)
	vertex(b,n,color,uv1)
	vertex(c,n,color,uv2)
	vertex(d,n,color,uv3)
	_quad(start,start+1,start+2,start+3,flip)

func _quad(a: int,b: int,c: int,d: int,flip: bool) -> void:
	if flip:
		indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
	else:
		indices.append_array(PackedInt32Array([a,b,c,a,c,d]))

func fan(ring: PackedVector3Array,mid: Vector3,col: Color,out: Vector3) -> void:
	var start := vertices.size()
	vertex(mid,out,col,Vector2.ZERO)
	var flip := (ring[1]-mid).cross(ring[0]-mid).dot(out) < 0.0
	for j in ring.size():
		var a := start+1+j
		var b := start+1+(j+1)%ring.size()
		vertex(ring[j],out,col,Vector2(ring[j].x-mid.x,ring[j].z-mid.z))
		indices.append_array(PackedInt32Array([start,b,a] if flip else [start,a,b]))

## 连接两条同向闭合截面，允许悬垂、扭转和反卷。
func skin(a: PackedVector3Array,b: PackedVector3Array,ca: Vector3,cb: Vector3,
		col: Color,inward := false) -> void:
	var start := vertices.size()
	var sides := a.size()
	var flip := false
	for j in sides:
		var k := (j+1)%sides
		var prev := (j+sides-1)%sides
		var along := b[j]-a[j]
		var outward := (a[j]+b[j]-ca-cb)*(-1.0 if inward else 1.0)
		var na := along.cross(a[k]-a[prev]).normalized()
		var nb := along.cross(b[k]-b[prev]).normalized()
		if j == 0:
			flip = na.dot(outward) < 0
		if flip:
			na = -na
			nb = -nb
		vertex(a[j],na,col,Vector2(float(j)/sides,0))
		vertex(b[j],nb,col,Vector2(float(j)/sides,1))
		_quad(start+j*2,start+k*2,start+k*2+1,start+j*2+1,flip)

func loop(center: Vector3,radius: float,sides: int,axis := Vector3.RIGHT,other := Vector3.BACK) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in sides:
		var t := TAU*i/sides
		ring.append(center+radius*(axis*cos(t)+other*sin(t)))
	return ring

func rod(a: Vector3,b: Vector3,r: float,s: float,col: Color,sides := 8,caps := true) -> void:
	var axis := a.direction_to(b)
	var u := axis.cross(Vector3.UP if absf(axis.y)<0.98 else Vector3.BACK).normalized()
	var v := u.cross(axis)
	var bottom := loop(a,r,sides,u,v)
	var top := loop(b,s,sides,u,v)
	skin(bottom,top,a,b,col)
	if caps:
		fan(bottom,a,col.darkened(0.15),-axis)
		fan(top,b,col,axis)

func beam(a: Vector3,b: Vector3,w: float,d: float,col: Color) -> void:
	var f := a.direction_to(b)
	var u := f.cross(Vector3.UP if absf(f.y)<0.98 else Vector3.BACK).normalized()*w*0.5
	var v := u.cross(f).normalized()*d*0.5
	face(a-u+v,b-u+v,b+u+v,a+u+v,col,v)
	face(a-u-v,b-u-v,b+u-v,a+u-v,col.darkened(0.2),-v)
	face(a-u+v,b-u+v,b-u-v,a-u-v,col.darkened(0.06),-u)
	face(a+u+v,b+u+v,b+u-v,a+u-v,col.darkened(0.08),u)
	face(a-u-v,a-u+v,a+u+v,a+u-v,col,-f)
	face(b-u-v,b-u+v,b+u+v,b+u-v,col,f)

func bake() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
