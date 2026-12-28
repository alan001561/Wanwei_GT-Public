extends RefCounted

const FLOOR := "res://districts/glass_deep/18_snowcell/18_art/18_floor.s18"
const PATCH := 8.0
const RADIUS := 0.32
const BODY_H := 1.76
var triangles := PackedVector3Array()
var backing := PackedVector3Array()
var cells := {}
var bounds := {}
var solids := []
var barriers := {}
var gate_open := {}
var gates := []
var error := ""

static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func inside(p: Vector3) -> bool:
	return p.x >= -2048.0 and p.x < 2048.0 and p.z >= -6144.0 and p.z < -2048.0 and p.y >= -680.0 and p.y < -96.0

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/PATCH),floori(p.z/PATCH))

func _index(dict: Dictionary, a: Vector3,b: Vector3, item: int) -> void:
	var lo := cell(a)
	var hi := cell(b)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var sector := Vector2i(x,z)
			if not dict.has(sector):
				dict[sector] = []
			dict[sector].append(item)

func _collision(body: StaticBody3D, key: String, faces: PackedVector3Array) -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "18_" + key
	node.shape = shape
	body.add_child(node)

func _box(body: StaticBody3D, key: String, p: Vector3, size: Vector3, angle: float) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var node := CollisionShape3D.new()
	node.name = "18_" + key
	node.position = p
	node.rotation.y = angle
	node.shape = box
	body.add_child(node)
	return node

func build(data: Dictionary, body: StaticBody3D) -> bool:
	var f := FileAccess.open(FLOOR,FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "S18F":
		error = "缺少分层地坪或文件头损坏"
		return false
	var nv := f.get_32()
	var nb := f.get_32()
	if nv % 3 != 0 or nb % 3 != 0 or f.get_length() != 12+(nv+nb)*12:
		error = "地坪顶点计数错误"
		return false
	triangles = f.get_buffer(nv*12).to_vector3_array()
	backing = f.get_buffer(nb*12).to_vector3_array()
	f.close()
	_collision(body,"walk",triangles)
	_collision(body,"vault",backing)
	var tol := Vector3(0.003,0.003,0.003)
	for i in range(0,nv,3):
		var a := triangles[i]
		var b := triangles[i+1]
		var c := triangles[i+2]
		_index(cells,a.min(b).min(c)-tol,a.max(b).max(c)+tol,i)
	for obj in data.solids:
		var p := vec(obj[0])
		var size := vec(obj[1])
		var angle := float(obj[2])
		var inverse := Basis(Vector3.UP,-angle)
		var reach := Vector3.ONE*(size.length()*0.5+1.25)
		_index(bounds,p-reach,p+reach,solids.size())
		solids.append([p,size*0.5,inverse,obj[3]])
		_box(body,"hard_%04d" % solids.size(),p,size,angle)
	gates = data.gates.duplicate(true)
	for g in gates:
		var dir := vec(g.out)
		var center := vec(g.p)-dir*9.91+Vector3.UP*3.5
		barriers[g.id] = _box(body,g.id,center,Vector3(12.,7.,0.18),atan2(dir.x,dir.z))
		gate_open[g.id] = false
	return true

func enable(id: String, opened: bool) -> void:
	if barriers.has(id):
		gate_open[id] = opened
		barriers[id].set_deferred("disabled",opened)

func height(p: Vector3) -> float:
	if not inside(p):
		return -INF
	var result := -INF
	var best := INF
	var key := cell(p)
	if not cells.has(key):
		return result
	for k in cells[key]:
		var a := triangles[k]
		var u := triangles[k+1]-a
		var v := triangles[k+2]-a
		var q := p-a
		var det := u.x*v.z-v.x*u.z
		if absf(det)<0.000001:
			continue
		var s := (q.x*v.z-q.z*v.x)/det
		var t := (u.x*q.z-u.z*q.x)/det
		if s < -0.000035 or t < -0.000035 or s+t > 1.000035:
			continue
		var y := a.y+s*u.y+t*v.y
		var delta := absf(y-p.y)
		if y <= p.y+1.15 and p.y-y <= 4.25 and delta < best:
			result = y
			best = delta
	return result

func solid_at(p: Vector3, radius: float=RADIUS, tall: float=BODY_H) -> String:
	for g in gates:
		if gate_open[g.id]:
			continue
		var delta := p-vec(g.p)
		if absf(delta.dot(vec(g.axis))) < 6.0+radius and delta.dot(vec(g.out)) >= -10.0-radius and absf(delta.y)<7.0:
			return g.id
	var key := cell(p)
	if bounds.has(key):
		for i in bounds[key]:
			var item: Array = solids[i]
			var loc: Vector3 = item[2]*(p-item[0])
			var ext: Vector3 = item[1]
			if loc.y >= ext.y-0.005 or loc.y+tall <= -ext.y:
				continue
			var dx := maxf(absf(loc.x)-ext.x,0.)
			var dz := maxf(absf(loc.z)-ext.z,0.)
			if dx*dx+dz*dz <= radius*radius:
				return item[3]
	return ""

func blocked(p: Vector3, r: float=RADIUS) -> bool:
	var y := height(p)
	if not is_finite(y) or absf(y-p.y)>1.15:
		return true
	var feet := Vector3(p.x,y,p.z)
	return not solid_at(feet,r).is_empty()

func walkable(p: Vector3, r: float=RADIUS) -> bool:
	if blocked(p,r):
		return false
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var h := height(p+direction*r)
		if not is_finite(h) or absf(h-p.y)>0.52:
			return false
	return true
