extends RefCounted

const Plan = preload("16_plan.gd")
const Data = preload("16_catalog.gd")
const BASE := "res://districts/glass_deep/16_cloudwell/models/16_"
const GRID := 8.0
const GAP := 0.002
var nodes := {}
var faces := PackedVector3Array()
var bins := {}
var gate_flags := {"D16_17": false, "D16_21": false}
var solids := []
var segments := {}
var gates := {}

static func key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/GRID), floori(p.z/GRID))

func add_triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	var lower := key(a.min(b).min(c) - Vector3(GAP,0,GAP))
	var upper := key(a.max(b).max(c) + Vector3(GAP,0,GAP))
	var idx := faces.size()
	faces.append(a)
	faces.append(b)
	faces.append(c)
	for x in range(lower.x,upper.x+1):
		for z in range(lower.y,upper.y+1):
			var id := Vector2i(x,z)
			if not bins.has(id):
				bins[id] = []
			bins[id].append(idx)

static func mesh_for(item: Dictionary) -> ArrayMesh:
	return load(BASE + str(item.name) + ".res") as ArrayMesh

static func section(mesh: ArrayMesh, i: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(i)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedVector3Array()
	out.resize(idx.size())
	for j in idx.size():
		out[j] = pts[idx[j]]
	return out

func build() -> void:
	for item in Data.MESHES:
		if item.kind == "gate":
			continue
		# 常驻可行走面只加载一次。装饰、庄稼和远景不参与楼层选取。
		if item.name not in ["stone_routes","terrace_beds","sleeve_D16_17","sleeve_D16_21"]:
			continue
		var mesh := mesh_for(item)
		for i in mesh.get_surface_count():
			if not mesh.surface_get_name(i).ends_with("@walk"):
				continue
			var tris := section(mesh,i)
			for j in range(0,tris.size(),3):
				add_triangle(tris[j],tris[j+1],tris[j+2])
	for block in Data.SOLIDS:
		solids.append([block[0],Vector2(block[1],block[2]),block[3],block[4],block[5]])

func height_local(q: Vector3) -> float:
	# 同一投影内择与脚底最近的层。不可由桥脚一步吸到桥面。
	var best := -INF
	var error := INF
	for idx in bins.get(key(q), []):
		var a := faces[idx]
		var b := faces[idx+1] - a
		var c := faces[idx+2] - a
		var p := q - a
		var determinant := b.x*c.z-c.x*b.z
		if absf(determinant) < 0.0000001:
			continue
		var u := (p.x*c.z-c.x*p.z)/determinant
		var v := (b.x*p.z-p.x*b.z)/determinant
		if u < -0.00002 or v < -0.00002 or u+v > 1.00002:
			continue
		var y := a.y + b.y*u + c.y*v
		var delta := absf(q.y-y)
		if y-q.y > 1.16 or q.y-y > 3.85 or delta >= error:
			continue
		best = y
		error = delta
	return best

func floor_height(p: Vector3) -> float:
	if not Plan.inside(p):
		return -INF
	return height_local(p-Plan.SPAWN) + Plan.SPAWN.y

func obstruction(q: Vector3, y: float, radius := 0.28) -> String:
	if not is_finite(y):
		return "无落脚面"
	for id in Plan.GATES:
		if gate_flags[id]:
			continue
		var spec: Array = Plan.GATES[id]
		var v: Vector3 = q-spec[0]
		var dir: Vector3 = spec[1]
		if v.dot(dir) >= -10.18-radius and absf(v.dot(Vector3.UP.cross(dir))) <= 6.2:
			return id
	if q.x > 64.0 or q.z > 34.0 or q.x < -62.0 or q.z < -97.0:
		return ""
	for block in solids:
		var b: Vector3 = block[0]
		if y >= b.y+block[2]-0.02 or y+1.73 <= b.y:
			continue
		var uv := Vector2(q.x-b.x,q.z-b.z).rotated(block[3])
		var gap: Vector2 = uv.abs() - block[1]
		if gap.max(Vector2.ZERO).length_squared() < radius*radius:
			return block[4] if block[4] else "建筑构件"
	return ""

func blocked(p: Vector3) -> bool:
	if not Plan.inside(p):
		return true
	var q := p-Plan.SPAWN
	return not obstruction(q,height_local(q)).is_empty()

func walk(p: Vector3, step: Vector3) -> Vector3:
	# 所有方向共用相同的防穿透子步。堵在柱角时允许沿接触面滑动。
	var count := maxi(1,ceili(step.length()/.24))
	var delta := step/count
	for j in count:
		var target := p + delta
		if not blocked(target):
			p = target
		elif not blocked(p+Vector3(delta.x,0,0)):
			p.x += delta.x
		elif not blocked(p+Vector3(0,0,delta.z)):
			p.z += delta.z
		p.y = floor_height(p)
	return p

func mesh_shape(body: StaticBody3D, item: Dictionary, mesh: ArrayMesh) -> void:
	var tris := PackedVector3Array()
	for i in mesh.get_surface_count():
		var tag := mesh.surface_get_name(i)
		if tag.ends_with("@walk") or tag.ends_with("@solid"):
			tris.append_array(section(mesh,i))
	if tris.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tris)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.name = "16_" + item.name
	node.position = item.position
	body.add_child(node)
	nodes[item.name] = node

func add_box(body: StaticBody3D, title: String, p: Vector3, size: Vector3, angle: float) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var node := CollisionShape3D.new()
	node.name = title
	node.position = p
	node.rotation.y = angle
	node.shape = box
	body.add_child(node)
	return node

func register_solids(body: StaticBody3D) -> void:
	for i in solids.size():
		var ob: Array = solids[i]
		var width: Vector2 = ob[1]
		add_box(body,"16_frame_%d"%i,ob[0]+Vector3.UP*ob[2]*.5,Vector3(width.x*2,ob[2],width.y*2),ob[3])
	for id in Plan.GATES:
		var g: Array = Plan.GATES[id]
		var size := Vector3(.36,10,12) if id == "D16_17" else Vector3(12,10,.36)
		gates[id] = add_box(body,"16_"+id,g[0]+Vector3.UP*5.0-g[1]*10.0,size,0.0)
		gates[id].disabled = gate_flags[id]

func open(id: String, enabled: bool) -> void:
	if gate_flags.has(id):
		gate_flags[id] = enabled
		if gates.has(id):
			gates[id].set_deferred("disabled",enabled)
