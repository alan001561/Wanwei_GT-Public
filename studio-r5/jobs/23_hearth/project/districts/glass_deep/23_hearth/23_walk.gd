extends RefCounted

## 同一份三角形用于 Godot 物理、道路投影和桌椅净空判定。
## 坐标总是相对模块根。此脚本不读父节点的世界位移。
const STEP := 16.0
const FOOT := 0.31
const EYE := 1.78
var surfaces := {}
var obstacles := {}
var gates := {}
var opened := {}
var barriers := {}
var triangles := 0
var bodies := 0
var occluders := 0
var floor_faces := PackedVector3Array()
var solid_faces := PackedVector3Array()

static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / STEP), floori(p.z / STEP))

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 16384.0) / 256.0), floori((p.z + 16384.0) / 256.0))

static func within(p: Vector3) -> bool:
	return p.is_finite() and p.x >= -2048.0 and p.x < 2048.0 and p.z >= -2048.0 and p.z < 2048.0 and p.y >= -680.0 and p.y < -96.0

func _index(db: Dictionary, lo: Vector3, hi: Vector3, entry: Array) -> void:
	var infimum := cell(lo)
	var limit := cell(hi)
	for i in range(infimum.x, limit.x + 1):
		for j in range(infimum.y, limit.y + 1):
			var code := Vector2i(i, j)
			if not db.has(code):
				db[code] = []
			db[code].append(entry)

func _triangle(a: Vector3, b: Vector3, c: Vector3, kind: String) -> void:
	var u := b - a
	var v := c - a
	var det := u.x * v.z - u.z * v.x
	if absf(det) < 0.000001:
		push_error("23 地坪投影退化 " + kind)
		return
	_index(surfaces, a.min(b).min(c) - Vector3(.001, 0, .001), a.max(b).max(c) + Vector3(.001, 0, .001), [a, u, v, 1.0 / det, kind])
	floor_faces.append(a)
	floor_faces.append(b if det > 0 else c)
	floor_faces.append(c if det > 0 else b)
	triangles += 1

func _bake_box(origin: Vector3, half: Vector3, yaw: float) -> void:
	var corners := PackedVector3Array()
	var basis := Basis(Vector3.UP, yaw)
	for j in range(8):
		corners.append(origin + basis * (Vector3(1 if j & 1 else -1, 1 if j & 2 else -1, 1 if j & 4 else -1) * half))
	for v in [0, 1, 3, 0, 3, 2, 4, 7, 5, 4, 6, 7, 0, 5, 1, 0, 4, 5, 2, 3, 7, 2, 7, 6, 0, 6, 4, 0, 2, 6, 1, 5, 7, 1, 7, 3]:
		solid_faces.append(corners[v])

func _physical(parent: Node3D, faces: PackedVector3Array, title: String) -> void:
	var body := StaticBody3D.new()
	body.name = title
	var collision := CollisionShape3D.new()
	var hull := ConcavePolygonShape3D.new()
	hull.backface_collision = true
	hull.set_faces(faces)
	collision.shape = hull
	body.add_child(collision)
	parent.add_child(body)
	bodies += 1

func setup(atlas: Dictionary, parent: Node3D) -> void:
	for f in atlas.floors:
		var a := vec(f[1])
		var c := vec(f[3])
		_triangle(a, vec(f[2]), c, f[0])
		_triangle(a, c, vec(f[4]), f[0])
	for block in atlas.blocks:
		var p := vec(block[0])
		var h := vec(block[1]) * .5
		var yaw: float = block[2]
		var cs := cos(yaw)
		var sn := sin(yaw)
		var ext := Vector3(absf(cs) * h.x + absf(sn) * h.z + .46, h.y, absf(sn) * h.x + absf(cs) * h.z + .46)
		_index(obstacles, p - ext, p + ext, [p, h, cs, sn, block[3]])
		_bake_box(p, h, yaw)
		if block[4] and h.x > .058 and h.z > .058:
			var occ := OccluderInstance3D.new()
			var shell := BoxOccluder3D.new()
			shell.size = h * 2.0 - Vector3.ONE * .066
			occ.occluder = shell
			occ.position = p
			occ.rotation.y = yaw
			parent.add_child(occ)
			occluders += 1
	_physical(parent, floor_faces, "H23_StoneBed")
	_physical(parent, solid_faces, "H23_TimberAndRock")
	for a in atlas.ports:
		gates[a.id] = [vec(a.position), vec(a.normal)]
		opened[a.id] = false
		var body := StaticBody3D.new()
		body.name = "H23_Latch_" + str(a.id)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.28, 7, 12) if absf(a.normal[0]) > .5 else Vector3(12, 7, .28)
		shape.shape = box
		body.position = vec(a.position) - vec(a.normal) * 9.19 + Vector3.UP * 3.5
		body.add_child(shape)
		barriers[a.id] = shape
		parent.add_child(body)
		bodies += 1

func gate(id: String, enabled: bool) -> void:
	if not opened.has(id):
		return
	opened[id] = enabled
	barriers[id].set_deferred("disabled", enabled)

func height(p: Vector3) -> float:
	if not within(p):
		return -INF
	var best := -INF
	var closest := INF
	for face in surfaces.get(cell(p), []):
		var origin: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var d: Vector3 = p - origin
		var a: float = (d.x * v.z - d.z * v.x) * face[3]
		if a < -.000015 or a > 1.000015:
			continue
		var b: float = (u.x * d.z - u.z * d.x) * face[3]
		if b < -.000015 or a + b > 1.000015:
			continue
		var y := origin.y + a * u.y + b * v.y
		var delta := p.y - y
		if delta >= -.72 and delta < 6.8 and absf(delta) < closest:
			best = y
			closest = absf(delta)
	return best

func obstruction(p: Vector3, radius: float = FOOT, head: float = EYE) -> String:
	for b in obstacles.get(cell(p), []):
		var half: Vector3 = b[1]
		var delta: Vector3 = p - b[0]
		if delta.y >= half.y - .002 or delta.y + head <= -half.y:
			continue
		var dx := maxf(0, absf(delta.x * b[2] - delta.z * b[3]) - half.x)
		var dz := maxf(0, absf(delta.z * b[2] + delta.x * b[3]) - half.z)
		if dx * dx + dz * dz < radius * radius:
			return b[4]
	if maxf(absf(p.x), absf(p.z)) > 2037.9:
		for code in gates:
			if opened[code]:
				continue
			var delta: Vector3 = p - gates[code][0]
			if delta.dot(gates[code][1]) > -9.33 - radius and delta.length_squared() < 200.0:
				return code
	return ""

func blocked(p: Vector3) -> bool:
	var y := height(p)
	if y == -INF:
		return true
	return obstruction(Vector3(p.x, y, p.z)) != ""

func step(p: Vector3, delta: Vector3, slide: bool = true) -> Vector3:
	delta.y = 0.0
	var count := maxi(1, ceili(delta.length() / .24))
	var d := delta / float(count)
	for i in range(count):
		var n := p + d
		var y := height(n)
		if absf(p.y - y) < .38:
			n.y = y
			if obstruction(n).is_empty():
				p = n
				continue
		if not slide:
			break
		for axis in [Vector3(d.x, 0, 0), Vector3(0, 0, d.z)]:
			n = p + axis
			y = height(n)
			if absf(p.y - y) < .38:
				n.y = y
				if obstruction(n).is_empty():
					p = n
					break
	return p
