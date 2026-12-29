# 以同一组剖分构建可达面和物理面，索引只负责缩小候选集。
extends RefCounted

const CELL := 24.0
const RADIUS := 0.36
const STEP := 0.301
const HEIGHT := 1.78
var surfaces := {}
var blocks := {}
var portals := {}
var gate_physics := {}
var gate_state := {}
var _faces := {}
var face_count := 0

static func vec(row: Array, start: int = 0) -> Vector3:
	return Vector3(row[start], row[start+1], row[start+2])

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL), floori(p.z/CELL))

static func inside(p: Vector3) -> bool:
	return p.is_finite() and p.x >= -2048.0 and p.z >= -2048.0 and p.x < 2048.0 and p.z < 2048.0 and p.y >= -452.0 and p.y < 132.0

func _index(table: Dictionary, a: Vector3, b: Vector3, item: Array) -> void:
	var lo := cell(a - Vector3.ONE*0.54)
	var hi := cell(b + Vector3.ONE*0.54)
	for x in range(lo.x, hi.x+1):
		for z in range(lo.y, hi.y+1):
			var key := Vector2i(x,z)
			if not table.has(key): table[key] = []
			table[key].append(item)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var key := Vector2i(floori(a.x/96.0), floori(a.z/96.0))
	if not _faces.has(key): _faces[key] = PackedVector3Array()
	_faces[key].append_array(PackedVector3Array([a,c,b, a,d,c]))
	face_count += 2

func _triangle(a: Vector3, b: Vector3, c: Vector3, tag: String) -> void:
	var u := b-a
	var v := c-a
	var det := u.x*v.z-u.z*v.x
	if absf(det) < 0.0000001: return
	_index(surfaces, a.min(b).min(c), a.max(b).max(c), [a, u, v, 1.0/det, tag])

func _wall(row: Array) -> void:
	var p := vec(row,1)
	var r := vec(row,4)*0.5
	var basis := Basis(Vector3.UP, row[7])
	var bound := (basis.x*r.x).abs() + (basis.z*r.z).abs()+Vector3.UP*r.y
	_index(blocks,p-bound,p+bound,[p,r,basis.transposed(),row[0]])
	var points := []
	for j in range(8):
		points.append(p+basis*Vector3(r.x if j&1 else -r.x,r.y if j&2 else -r.y,r.z if j&4 else -r.z))
	for f in [[0,2,3,1],[4,5,7,6],[0,4,6,2],[1,3,7,5],[2,6,7,3],[0,1,5,4]]:
		_quad(points[f[0]],points[f[1]],points[f[2]],points[f[3]])

func create(data: Dictionary, root: Node3D) -> void:
	for row in data.pads:
		var a := vec(row[1])
		var b := vec(row[2])
		var c := vec(row[3])
		var d := vec(row[4])
		_triangle(a,b,c,row[0])
		_triangle(a,c,d,row[0])
		_quad(a,b,c,d)
	for row in data.boxes: _wall(row)
	_wall(["归客盘与短托",2.52,.815,7.26,.82,.612,.653,0])
	_wall(["侧门钟与牵绳",-55.141,1.315,-41.968,.614,1.96,.59,0])
	for key in data.gates:
		var gate: Dictionary = data.gates[key]
		var center := vec(gate.center)
		var t := vec(gate.tangent)
		var n := vec(gate.normal)
		portals[key] = [center,t,n]
		gate_state[key] = false
		for j in range(gate.profile.size()-1):
			var a: Vector3 = center+t*float(gate.profile[j][0])+Vector3.UP*float(gate.profile[j][1])
			var b: Vector3 = center+t*float(gate.profile[j+1][0])+Vector3.UP*float(gate.profile[j+1][1])
			_quad(a,b,b-n*16.0,a-n*16.0)
		var body := StaticBody3D.new()
		body.name = "41_" + key
		body.position = vec(gate.cord)+Vector3.UP*3.52
		body.rotation.y = gate.yaw
		var box := BoxShape3D.new()
		box.size = Vector3(12.06,7.04,0.25)
		var shape := CollisionShape3D.new()
		shape.shape = box
		body.add_child(shape)
		root.add_child(body)
		gate_physics[key] = shape
	var shell := StaticBody3D.new()
	shell.name = "41_Streets"
	for key in _faces:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(_faces[key])
		var node := CollisionShape3D.new()
		node.name = "41_C_%s_%s" % [key.x, key.y]
		node.shape = shape
		shell.add_child(node)
	root.add_child(shell)
	_faces.clear()

func set_gate_open(id: String, enabled: bool) -> void:
	if gate_physics.has(id):
		gate_state[id] = enabled
		gate_physics[id].disabled = enabled

func floor_at(p: Vector3) -> float:
	if not inside(p): return -INF
	var key := cell(p)
	if not surfaces.has(key): return -INF
	var top := -INF
	for row in surfaces[key]:
		var a: Vector3 = row[0]
		var u: Vector3 = row[1]
		var v: Vector3 = row[2]
		var x := p.x-a.x
		var z := p.z-a.z
		var s: float = (x*v.z-z*v.x)*row[3]
		if s < -0.000005 or s > 1.000005: continue
		var t: float = (z*u.x-x*u.z)*row[3]
		if t < -0.000005 or s+t>1.000005: continue
		var y := a.y+s*u.y+t*v.y
		if y <= p.y+STEP and y > top and p.y-y < 9.0: top = y
	return top

func reason(p: Vector3, height: float) -> String:
	if not is_finite(height): return "无可达面"
	for id in portals:
		if gate_state[id]: continue
		var g: Array = portals[id]
		var v: Vector3 = p-g[0]
		if v.dot(g[2]) > -9.825 and absf(v.dot(g[1])) < 6.36: return id
	var key := cell(p)
	if not blocks.has(key): return ""
	for row in blocks[key]:
		var center: Vector3 = row[0]
		var half: Vector3 = row[1]
		if center.y + half.y <= height+.12 or center.y-half.y >= height+HEIGHT: continue
		var q: Vector3 = row[2]*(p-center)
		var x := maxf(0,absf(q.x)-half.x)
		var z := maxf(0,absf(q.z)-half.z)
		if x*x+z*z <= RADIUS*RADIUS: return row[3]
	return ""
