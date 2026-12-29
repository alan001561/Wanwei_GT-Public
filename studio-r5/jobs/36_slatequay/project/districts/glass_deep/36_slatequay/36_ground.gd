extends RefCounted

## 与实物共用四边形的 0-2 对角线。这里只存入口相对米，模块负责岛内换算。
const DIR := "res://districts/glass_deep/36_slatequay/data/"
const BINS := 16.0
const NONE := -INF
var terrain := {}
var solids := {}
var surfaces: Array = []
var boxes: Array = []
var walls: Array = []
var boundary := {}
var opening := {"D36_37": false, "D36_41": false}
var ground_body: StaticBody3D
var walls_body: StaticBody3D

static func v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / BINS), floori(p.z / BINS))

func _index(index: Dictionary, lo: Vector3, hi: Vector3, value: int) -> void:
	var a := cell(lo - Vector3.ONE * 0.002)
	var b := cell(hi + Vector3.ONE * 0.002)
	for ix in range(a.x, b.x + 1):
		for iz in range(a.y, b.y + 1):
			var key := Vector2i(ix, iz)
			if not index.has(key):
				index[key] = []
			index[key].append(value)

func _shape(body: StaticBody3D, faces: PackedVector3Array) -> void:
	if faces.is_empty():
		return
	var node := CollisionShape3D.new()
	var mesh := ConcavePolygonShape3D.new()
	mesh.backface_collision = true
	mesh.set_faces(faces)
	node.shape = mesh
	body.add_child(node)

func _body(parent: Node3D, title: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	parent.add_child(body)
	return body

func _block(parent: StaticBody3D, p: Vector3, size: Vector3, angle: float) -> CollisionShape3D:
	var obj := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	obj.shape = shape
	obj.position = p
	obj.rotation.y = angle
	parent.add_child(obj)
	return obj

func bind(parent: Node3D, layout: Dictionary) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "36_collision.json"))
	ground_body = _body(parent, "36_分层地坪", 1)
	walls_body = _body(parent, "36_实墙与陈设", 2)
	var faces := PackedVector3Array()
	for row in data.surfaces:
		var verts := PackedVector3Array([v(row[2]),v(row[3]),v(row[4]),v(row[5])])
		var lo := verts[0].min(verts[1]).min(verts[2]).min(verts[3])
		var hi := verts[0].max(verts[1]).max(verts[2]).max(verts[3])
		_index(terrain, lo, hi, surfaces.size())
		surfaces.append([row[0], int(row[1]), verts, lo, hi])
		for k in [1, 2]:
			var a := verts[0]
			var b := verts[k]
			var c := verts[k + 1]
			var n := (b-a).cross(c-a)
			if absf(n.y) > 0.000001:
				faces.append_array(PackedVector3Array([a,b,c] if n.y < 0 else [a,c,b]))
	_shape(ground_body, faces)
	faces.clear()
	for row in data.walls:
		var a := v(row[0])
		var b := v(row[1])
		var c := v(row[2])
		var d := v(row[3])
		faces.append_array(PackedVector3Array([a,b,c,a,c,d]))
		walls.append([a,b,c,d])
	_shape(walls_body, faces)
	for row in data.boxes:
		var p := v(row)
		var size := Vector3(row[3], row[4], row[5])
		var angle: float = row[6]
		var e := Vector3.ONE * (maxf(size.x, size.z) * 0.71 + 0.55)
		_index(solids, p-e, p+e, boxes.size())
		boxes.append([p,size * 0.5,angle,row[7]])
		_block(walls_body,p,size,angle)
	for gate in layout.gates:
		var p := v(gate.center) - v(gate.out) * 10.0
		var sz := Vector3(0.17,7,12) if gate.id == "D36_37" else Vector3(12,7,0.17)
		boundary[gate.id] = _block(walls_body,p+Vector3.UP*3.5,sz,0)

func open(id: String, enabled: bool) -> void:
	if not opening.has(id):
		return
	opening[id] = enabled
	if boundary.has(id):
		boundary[id].set_deferred("disabled",enabled)

static func in_extent(p: Vector3) -> bool:
	return p.x >= -2048 and p.x < 2048 and p.z >= -2048 and p.z < 2048 and p.y >= -452 and p.y < 132

static func _height(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var e := b - a
	var f := c - a
	var d := p - a
	var den := e.x * f.z - f.x * e.z
	if absf(den) < 0.0000001:
		return NONE
	var t := (d.x * f.z - f.x * d.z) / den
	var u := (e.x * d.z - d.x * e.z) / den
	if t < -0.000018 or u < -0.000018 or t+u > 1.000018:
		return NONE
	return a.y + e.y*t + f.y*u

func sample(p: Vector3, metadata: Dictionary = {}) -> float:
	if not p.is_finite() or not in_extent(p):
		return NONE
	var nearest := NONE
	var closest := 2.21
	var index := -1
	for idx in terrain.get(cell(p),[]):
		var row: Array = surfaces[idx]
		var lo: Vector3 = row[3]
		var hi: Vector3 = row[4]
		if p.x < lo.x - 0.0008 or p.z < lo.z - 0.0008 or p.x > hi.x + 0.0008 or p.z > hi.z + 0.0008 or p.y > hi.y+2.21 or p.y < lo.y-2.21:
			continue
		var q: PackedVector3Array = row[2]
		var h := _height(p,q[0],q[1],q[2])
		if h == NONE:
			h = _height(p,q[0],q[2],q[3])
		var gap := absf(h-p.y)
		if gap < closest:
			index = idx
			closest = gap
			nearest = h
	if index >= 0 and metadata.has("ask"):
		metadata.kind = surfaces[index][0]
		metadata.mat = surfaces[index][1]
		metadata.index = index
	return nearest

func obstacle(p: Vector3, radius := 0.29, height := 1.74) -> String:
	if not in_extent(p):
		return "封岩"
	# 平面贯通至沿边 ±6 米。站立查询按实际胶囊半径给竖向岩墙留出余量。
	if p.x>=2032.0 and absf(p.z-736.)>6.-radius and absf(p.z-736.)<6.+radius:
		return "东口侧壁"
	if p.z>=2032.0 and absf(p.x-480.)>6.-radius and absf(p.x-480.)<6.+radius:
		return "南口侧壁"
	if not opening.D36_37 and p.x > 2038.0-0.085-radius and absf(p.z-736) <= 6.0+radius:
		return "D36_37"
	if not opening.D36_41 and p.z > 2038.0-0.085-radius and absf(p.x-480) <= 6.0+radius:
		return "D36_41"
	for idx in solids.get(cell(p), []):
		var box: Array = boxes[idx]
		var d := (p - (box[0] as Vector3)).rotated(Vector3.UP, -box[2])
		var half: Vector3 = box[1]
		if d.y+height <= -half.y or d.y+0.018 >= half.y:
			continue
		var dx := maxf(absf(d.x)-half.x,0)
		var dz := maxf(absf(d.z)-half.z,0)
		if dx*dx+dz*dz < radius*radius:
			return box[3]
	return ""

func blocked(p: Vector3) -> bool:
	var h := sample(p)
	return h == NONE or not obstacle(Vector3(p.x,h,p.z)).is_empty()
