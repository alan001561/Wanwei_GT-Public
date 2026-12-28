extends RefCounted

## 层高参与寻路。同一平面投影下，驳货道与楼上的集市只在真实坡口接回。
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const CROSS := [107.0, 32.0, -33.0, -88.3]
const LEVEL := [-228.0, -218.0, -208.0, -198.0]
const SPINES := [-81.0, -32.0, 65.0]
var graph := AStar3D.new()
var nodes := {}
var paths := []
var hints := {}

func _node(p: Vector3) -> int:
	var key := Vector3i((p * 1000).round())
	if not nodes.has(key):
		nodes[key] = graph.get_available_point_id()
		graph.add_point(nodes[key], p)
	return nodes[key]

func _link(a: Vector3, b: Vector3, spacing := 2.8) -> void:
	var count := maxi(1, ceili(a.distance_to(b) / spacing))
	var prev := _node(a)
	for j in range(1, count + 1):
		var p := b if j == count else a.lerp(b, float(j) / count)
		var next := _node(p)
		if prev != next and not graph.are_points_connected(prev, next):
			graph.connect_points(prev, next)
			paths.append([graph.get_point_position(prev), graph.get_point_position(next)])
		prev = next

func _chain(points: Array, spacing := 2.8) -> void:
	for i in range(1, points.size()):
		_link(points[i - 1], points[i], spacing)

func setup(atlas: Dictionary) -> void:
	var streets := [[], [], [], []]
	var turns := [[], [], [], []]
	var aisles := {}
	for layer in range(4):
		var y: float = LEVEL[layer]
		for x in SPINES:
			streets[layer].append(Vector3(x, y, CROSS[layer]))
		turns[layer].append(Vector3(-32, y, CROSS[layer]))
	for e in atlas.links:
		if e[1] not in ["ramp", "under", "indoor", "city", "port"]:
			continue
		var points := []
		for p in e[2]:
			points.append(Walk.vec(p))
		var first: Vector3 = points[0]
		var last: Vector3 = points[-1]
		var floor_id := LEVEL.find(first.y)
		if e[1] == "city":
			streets[floor_id].append_array(points)
			continue
		if e[1] == "port":
			# 外路的最后一点是内侧十米的独立终点，导行不得越闩。
			if first.x == -32:
				turns[floor_id].append(first)
			else:
				var junction := Vector3(first.x, first.y, CROSS[floor_id])
				streets[floor_id].append(junction)
				_link(junction, first)
			_chain(points, 6.0)
			continue
		if e[1] == "indoor":
			streets[floor_id].append(first)
		elif e[1] == "under":
			var junction := Vector3(33, -228, 107)
			streets[0].append_array([junction, last])
			_link(junction, first)
		else:
			for end in [first, last]:
				var level := LEVEL.find(end.y)
				if end.x == -32:
					turns[level].append(end)
				else:
					_link(Vector3(end.x, end.y, CROSS[level]), end)
		_chain(points)
	for site in atlas.sites:
		var p := Walk.vec(site.position)
		match site.kind:
			"harvest", "home_table", "stove", "return":
				var lane := Vector3(-32, p.y, p.z)
				turns[LEVEL.find(p.y)].append(lane)
				_link(lane, p)
			"seat":
				p = Walk.vec(atlas.seats[int(site.seat)].approach)
				if not aisles.has(p.x):
					var aisle := Vector3(p.x, p.y, CROSS[3])
					streets[3].append(aisle)
					aisles[p.x] = [aisle]
				aisles[p.x].append(p)
			"story", "border":
				pass
			_:
				continue
		hints[site.id] = _node(p)
	turns[0].append(Walk.vec(atlas.spawn))
	for row in aisles.values():
		row.sort_custom(func(a, b): return a.z < b.z)
		_chain(row)
	for level in range(4):
		streets[level].sort_custom(func(a, b): return a.x < b.x)
		turns[level].sort_custom(func(a, b): return a.z < b.z)
		_chain(streets[level])
		_chain(turns[level])

func route(p: Vector3, id: String, walker) -> PackedVector3Array:
	if not hints.has(id):
		return PackedVector3Array()
	var nearest := graph.get_closest_point(p)
	var near := graph.get_point_position(nearest)
	# 门后、桌边以及上下叠层不能隔着碰撞体吸附。优先取脚下可直达的同层节点。
	if walker.step(p, near - p, false).distance_to(near) > .03:
		var best := INF
		for key in nodes.values():
			var q := graph.get_point_position(key)
			var d := q.distance_squared_to(p)
			if d >= best or d > 324 or absf(p.y - q.y) > 3:
				continue
			if walker.step(p, q - p, false).distance_to(q) < .03:
				nearest = key
				best = d
		if best == INF:
			return PackedVector3Array()
	return graph.get_point_path(nearest, hints[id])

func guide(p: Vector3, id: String, walker) -> Vector3:
	var way := route(p, id, walker)
	if way.is_empty():
		return p
	var next := way[0]
	for i in range(1, mini(8, way.size())):
		var delta := way[i] - p
		if delta.length_squared() > 144 or walker.step(p, delta, false).distance_to(way[i]) > .03:
			break
		next = way[i]
	return next
