extends RefCounted

# 传入的世界点先由区根扣除本区起点。所有网格均为局部米制。
const BIN := 12.0
const RADIUS := 0.31
const EYE := 1.52
var faces := PackedVector3Array()
var _tiles: Dictionary = {}
var _walls: Dictionary = {}
var _boxes: Array = []
var dynamic: Dictionary = {}
var body: StaticBody3D

static func vec(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

static func _index(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/BIN),floori(p.z/BIN))

static func _put(table: Dictionary, a: Vector3, b: Vector3, id: int) -> void:
	var lo := _index(a)
	var hi := _index(b)
	for ix in range(lo.x,hi.x+1):
		for iz in range(lo.y,hi.y+1):
			var k := Vector2i(ix,iz)
			if not table.has(k):
				table[k] = []
			table[k].append(id)

func attach(parent: Node3D, library) -> void:
	body = StaticBody3D.new()
	body.name = "44_地坪与接地碰撞"
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	faces = library.collision(0)
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		_put(_tiles,a.min(b).min(c)-Vector3.ONE*0.001,a.max(b).max(c)+Vector3.ONE*0.001,i)
	for polys in [faces,library.collision(1)]:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(polys)
		body.shape_owner_add_shape(body.create_shape_owner(body),shape)
	for row in library.terrain.boxes:
		var p := vec(row[0])
		var d := vec(row[1])
		var a := float(row[2])
		var box := _box(p,d,a)
		var rad := Vector3.ONE*(Vector2(d.x,d.z).length()*0.5+0.61)
		_put(_walls,p-rad,p+rad,_boxes.size())
		_boxes.append(box)

func _box(p: Vector3,d: Vector3,a: float) -> Dictionary:
	var o := body.create_shape_owner(body)
	var b := BoxShape3D.new()
	b.size = d
	body.shape_owner_add_shape(o,b)
	var t := Transform3D(Basis(Vector3.UP,a),p)
	body.shape_owner_set_transform(o,t)
	return {"o":o,"p":p,"half":d*0.5,"inv":t.basis.transposed(),"enabled":true}

func movable(key: String, p: Vector3, d: Vector3, a: float, active: bool = true) -> void:
	if not dynamic.has(key):
		dynamic[key] = _box(p,d,a)
	var b: Dictionary = dynamic[key]
	var t := Transform3D(Basis(Vector3.UP,a),p)
	b.p = p
	b.inv = t.basis.transposed()
	b.enabled = active
	body.shape_owner_set_transform(b.o,t)
	body.shape_owner_set_disabled(b.o,not active)

func floor_at(q: Vector3) -> float:
	if q.x < -2048.0 or q.x >= 2048.0 or q.z < -2048.0 or q.z >= 2048.0 or q.y < -452.0 or q.y >= 132.0:
		return -INF
	var best := -INF
	var dist := INF
	var key := _index(q)
	if not _tiles.has(key):
		return -INF
	for index in _tiles[key]:
		var a := faces[index]
		var b := faces[index+1]-a
		var c := faces[index+2]-a
		var p := q-a
		var det := b.x*c.z-b.z*c.x
		if absf(det)<0.0000001:
			continue
		var u := (p.x*c.z-p.z*c.x)/det
		var v := (p.z*b.x-p.x*b.z)/det
		if u < -0.000035 or v < -0.000035 or u+v > 1.000035:
			continue
		var h := a.y+u*b.y+v*c.y
		var separation := absf(q.y-h)
		if separation < dist and q.y >= h-1.2 and q.y <= h+7.5:
			dist = separation
			best = h
	return best

static func _touch(b: Dictionary, q: Vector3, r: float, height: float) -> bool:
	if not b.enabled:
		return false
	var half: Vector3 = b.half
	var delta: Vector3 = q-b.p
	if delta.y >= half.y-0.017 or delta.y+height <= -half.y:
		return false
	var p: Vector3 = b.inv*delta
	var x := maxf(0,absf(p.x)-half.x)
	var z := maxf(0,absf(p.z)-half.z)
	return x*x+z*z <= r*r

func fixed_obstacle(q:Vector3,r:float=RADIUS,height:float=1.68) -> bool:
	for i in _walls.get(_index(q),[]):
		if _touch(_boxes[i],q,r,height):
			return true
	return false

func occupied(q: Vector3, r: float = RADIUS, height: float = 1.68, skip: String = "") -> bool:
	if fixed_obstacle(q,r,height):return true
	for id in dynamic:
		if id == skip:
			continue
		var b: Dictionary = dynamic[id]
		if absf(q.x-b.p.x)<6.5 and absf(q.z-b.p.z)<6.5 and _touch(b,q,r,height):
			return true
	return false

func blocked_at(q: Vector3) -> bool:
	var y := floor_at(q)
	if not is_finite(y) or absf(q.y-y)>1.84:
		return true
	return occupied(Vector3(q.x,y,q.z))

func walkable(q: Vector3, radius: float = RADIUS) -> float:
	var y := floor_at(q)
	if not is_finite(y) or absf(q.y-y) > 0.39:
		return -INF
	q.y = y
	if occupied(q,radius):
		return -INF
	# 边缘收脚。地形落差不被当作可行走的台阶。
	for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
		var h := floor_at(q+dir*(radius*0.89))
		if not is_finite(h) or absf(y-h)>0.34:
			return -INF
	return y

func obstructed(a: Vector3,b: Vector3,ignore: String = "") -> bool:
	var n := ceili(a.distance_to(b)/0.11)
	for j in range(1,n):
		var t := j/float(n)
		if t>0.84:
			break
		if occupied(a.lerp(b,t),0.031,0.052,ignore):
			return true
	return false
