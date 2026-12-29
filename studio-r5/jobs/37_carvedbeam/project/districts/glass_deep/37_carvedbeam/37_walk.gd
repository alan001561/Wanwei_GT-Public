extends RefCounted
## 以 Spawn 为局部原点。几何查询、角色吸附、物理碰撞使用同一对角线与最终三角形。

const ROOT := "res://districts/glass_deep/37_carvedbeam/"
const CELL := 8.0
const RADIUS := 0.302
const STEP := 0.231
const CLEARANCE := 1.79
const FACES := [0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4,
	3, 7, 6, 3, 6, 2, 0, 4, 7, 0, 7, 3, 1, 2, 6, 1, 6, 5]
var ground := {}
var solids := {}
var moving := {}
var triangles: Array = []
var wall_count := 0
var cells := {}
var ground_faces := PackedVector3Array()
var solid_faces := PackedVector3Array()

static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func data(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROOT + "37_field/37_" + file + ".json"))

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

static func add_to_grid(grid: Dictionary, bounds: Rect2, item: Array) -> void:
	for i in range(floori(bounds.position.x / CELL), floori(bounds.end.x / CELL) + 1):
		for j in range(floori(bounds.position.y / CELL), floori(bounds.end.y / CELL) + 1):
			var key := Vector2i(i, j)
			if not grid.has(key):
				grid[key] = []
			grid[key].append(item)

static func box(p: Vector3, size: Vector3, angle: float) -> Array:
	return [p, size * 0.5, cos(angle), sin(angle)]

static func touches(b: Array, p: Vector3, r: float) -> bool:
	var d: Vector3 = p - b[0]
	var half: Vector3 = b[1]
	if d.y + CLEARANCE <= -half.y or d.y >= half.y - 0.012:
		return false
	var x := maxf(absf(d.x * b[2] - d.z * b[3]) - half.x, 0.0)
	var z := maxf(absf(d.z * b[2] + d.x * b[3]) - half.z, 0.0)
	return x*x + z*z <= r*r

func make(body_root: Node3D) -> void:
	var src := data("walk")
	for tri in src.triangles:
		var p := vec(tri[0])
		var q := vec(tri[1])
		var r := vec(tri[2])
		var a := q-p
		var b := r-p
		var det := a.x*b.z - a.z*b.x
		var entry := [p, a, b, 1.0 / det, tri[3]]
		triangles.append(entry)
		var bounds := Rect2(Vector2(p.x, p.z), Vector2.ZERO)
		bounds = bounds.expand(Vector2(q.x,q.z)).expand(Vector2(r.x,r.z)).grow(0.002)
		add_to_grid(ground, bounds, entry)
		ground_faces.append_array(PackedVector3Array([p,r,q]))
	for record in src.walls:
		var loc := vec(record[0])
		var half := vec(record[1]) * 0.5
		var xf := Transform3D(Basis(Vector3.UP,record[2]), loc)
		var corners := PackedVector3Array()
		var bounds := Rect2(Vector2(loc.x,loc.z), Vector2.ZERO)
		for z in [-1,1]:
			for xy in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var p: Vector3 = xf * (Vector3(xy.x,xy.y,z) * half)
				corners.append(p)
				bounds = bounds.expand(Vector2(p.x,p.z))
		for v in FACES:
			solid_faces.append(corners[v])
		add_to_grid(solids,bounds.grow(0.64),box(loc,2.0*half,record[2]))
		wall_count += 1
	_physics_shape(body_root, "37_StoneAndWood", ground_faces, 1)
	_physics_shape(body_root, "37_Walls", solid_faces, 2)
	var undersides:=PackedVector3Array()
	for face in src.overhead:
		for vertex in face:undersides.append(vec(vertex))
	_physics_shape(body_root, "37_CameraCeilings", undersides, 8)
	for k in ground:
		var point := Vector3(k.x * CELL, 0, k.y * CELL) + Vector3(-4096,0,-12288)
		var address:=Vector2i(floori((point.x+16384.0)/256.0), floori((point.z+16384.0)/256.0))
		if address.x>=40 and address.x<=55 and address.y>=8 and address.y<=23:
			cells[address]=true
	solid_faces.clear()

func _physics_shape(parent: Node3D, title: String, faces: PackedVector3Array, layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	var node := CollisionShape3D.new()
	var mesh := ConcavePolygonShape3D.new()
	mesh.backface_collision = true
	mesh.set_faces(faces)
	node.shape = mesh
	body.add_child(node)
	parent.add_child(body)

static func on_plane(t: Array, p: Vector3) -> float:
	var d: Vector3 = p-t[0]
	var a: Vector3 = t[1]
	var b: Vector3 = t[2]
	var s: float = (d.x*b.z-d.z*b.x)*t[3]
	if s < -0.000055 or s > 1.000055:
		return -INF
	var k: float = (a.x*d.z-a.z*d.x)*t[3]
	if k < -0.000055 or k+s > 1.000055:
		return -INF
	return t[0].y + a.y*s + b.y*k

func height(p: Vector3) -> float:
	var best := -INF
	for t in ground.get(cell(p), []):
		var h := on_plane(t,p)
		if h <= p.y+STEP and h >= p.y-3.1 and h > best:
			best = h
	return best

func material(p: Vector3) -> String:
	for t in ground.get(cell(p), []):
		if absf(on_plane(t,p)-p.y) < 0.045:
			return t[4]
	return ""

func solid(p: Vector3, radius := RADIUS, static_door_test:=false) -> bool:
	var key := cell(p)
	for b in solids.get(key, []):
		if touches(b,p,radius):
			return true
	for k in moving:
		if static_door_test and k.begins_with("37_carvedbeam_gate_"):continue
		var entry: Array = moving[k]
		if absf(entry[0].x-p.x)>10.0 or absf(entry[0].z-p.z)>10.0:
			continue
		for b in entry[1]:
			if touches(b,p,radius):
				return true
	for t in ground.get(key, []):
		var dy := on_plane(t,p)-p.y
		if dy>STEP and dy<CLEARANCE:
			return true
	return false

func step_to(p: Vector3) -> Vector3:
	var h := height(p)
	if is_inf(h) or absf(h-p.y)>STEP:
		return Vector3.INF
	p.y = h
	return Vector3.INF if solid(p) else p
