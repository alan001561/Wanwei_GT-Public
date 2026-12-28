extends RefCounted

# 单独的步行指引图。短线在坊内引向台前空地，长线沿真实岔口返回。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
var graph := AStar3D.new()
var points: Dictionary = {}
var ids: Array[int] = []
var segments: Array = []
var workshop: Array[int] = []
var borders: Dictionary = {}
var home := 0
var current := PackedVector3Array()
var goal := -1
var remaining := 0.0
var index := 0
var pointer := Vector3.ZERO

func _id(p: Vector3) -> int:
	if not points.has(p):
		var point := graph.get_available_point_id()
		graph.add_point(point,p)
		points[p] = point
		ids.append(point)
	return points[p]

func link(path: Array) -> void:
	for i in range(path.size()-1):
		var a := _id(path[i])
		var b := _id(path[i+1])
		if a!=b and not graph.are_points_connected(a,b):
			graph.connect_points(a,b)
			segments.append([a,b,path[i],path[i+1]])

func _init() -> void:
	var court := P.place([0,-3.6,-46])
	var gate := P.place([0,-3.6,-32])
	var south := P.place([0,0,10])
	home = _id(P.HOME)
	link([P.HOME,P.O,P.place([0,0,-7])])
	link([P.O,south])
	link([P.place([0,-3.6,-29]),gate,court])
	link([P.O,P.place([-10,0,4])])
	link([P.O,P.place([10,0,4])])
	for i in range(P.PATHS.size()):
		var nodes: Array = []
		var raw: Array = P.PATHS[i][2]
		for j in range(raw.size()):
			if i in [1,2] and j==1:
				# 两条栈道在主路中段接平，显式插点后，出栈便能转向边口。
				nodes.append(P.place(P.PATHS[7 if i==1 else 8][2][-1]))
			if i in [1,2,3] and j==raw.size()-1:
				var id: String = P.SEAMS.keys()[i-1]
				borders[id] = _id(P.inward(id,11.4))
				nodes.append(P.inward(id,11.4))
			else:
				nodes.append(P.place(raw[j]))
		link(nodes)
	for sign_side in [-1,1]:
		link([P.place([35*sign_side if sign_side==-1 else 43,-3.6,-46]),
			P.place([31*sign_side,-3.6,-46]),P.place([21*sign_side,-3.6,-46]),
			P.place([20.0*sign_side,-3.6,-48]),P.place([10*sign_side,-3.6,-48]),court])
	for i in range(P.WORK.size()):
		var f := P.site(P.WORK[i])
		var start := f*Vector3(0,0,1.43)
		workshop.append(_id(start))
		link([start,f*Vector3(0,0,3.41),gate if i in [0,6] else court])

func nearest(p: Vector3) -> int:
	# 桥面两端的节点可比桥下的节点远。先在三维中心线上找落脚段，再在该段选端点。
	var nearest_id := graph.get_closest_point(p)
	var shortest := p.distance_squared_to(graph.get_point_position(nearest_id))
	if shortest<0.0001:
		return nearest_id
	for edge in segments:
		var a: Vector3 = edge[2]
		var b: Vector3 = edge[3]
		var q := Geometry3D.get_closest_point_to_segment(p,a,b)
		var d := q.distance_squared_to(p)
		if d<shortest:
			shortest = d
			nearest_id = edge[0] if q.distance_squared_to(a)<q.distance_squared_to(b) else edge[1]
	return nearest_id

func direct(p: Vector3, target: int, reset := false) -> Vector3:
	if goal!=target or current.is_empty() or reset:
		goal = target
		var start := nearest(p)
		current = graph.get_point_path(start,target)
		index = 0
		if current.size()>1:
			var leg := current[0].distance_to(current[1])
			if p.distance_to(current[1])<leg-0.17:
				index = 1
	while index<current.size()-1 and current[index].distance_to(p)<1.42:
		index += 1
	if current.is_empty():
		return p
	pointer = current[index]
	remaining = p.distance_to(pointer)
	for j in range(index+1,current.size()):
		remaining += current[j-1].distance_to(current[j])
	return pointer
