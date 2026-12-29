extends RefCounted

## 只给下一段朝向，绝不移动主体。室内、桥上、桥下和侧坡各自沿实际踏面连接。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const O := Road.ORIGIN
const H := Road.RISE
var road: Road
var graph := AStar3D.new()
var points := PackedVector3Array()
var destinations := {}
var invalid := []
var _by_pos := {}
var _last := Vector3.INF
var _key := ""
var _point := Vector3.INF
var _path := PackedInt64Array()
var _closest := -1
var _cached_key := ""

func _node(q: Vector3) -> int:
	var p := q+O
	if not _by_pos.has(p):
		var k := points.size()
		_by_pos[p] = k
		points.append(p)
		graph.add_point(k,p)
	return _by_pos[p]

func clear(a: Vector3,b: Vector3) -> bool:
	var size := maxi(1,ceili(a.distance_to(b)/.246))
	for j in range(1,size+1):
		var p := a.lerp(b,float(j)/size)
		var y := road.floor_at(p)
		if absf(y-p.y)>.207 or not road.inside_obstacle(Vector3(p.x,y,p.z),.403).is_empty():
			return false
	return true

func _join(route: Array) -> void:
	var i := _node(route[0])
	for n in range(1,route.size()):
		var j := _node(route[n])
		if not graph.are_points_connected(i,j):
			if clear(points[i],points[j]):
				graph.connect_points(i,j)
			else:
				invalid.append([route[n-1],route[n]])
		i = j

func bind(r: Road) -> void:
	road = r
	var spine := []
	for z in [7,0,-5,-17,-29,-41,-45.2,-50]:
		spine.append(Vector3(0,0,z))
	spine.append(Vector3(0,H,-96))
	spine.append(Vector3(0,H,-105))
	spine.append(Vector3(0,H,-114))
	spine.append(Vector3(0,H,-119.9))
	_join(spine)
	destinations.inn = _node(spine.back())
	destinations["return"] = _node(spine[0])
	_join([spine[2],Vector3(-3.1,0,-5),Vector3(-3.1,0,-6.75)])
	destinations.sluice = _node(Vector3(-3.1,0,-6.75))
	_join([spine[6],Vector3(6.3,0,-45.2)])
	destinations.send2 = _node(Vector3(6.3,0,-45.2))
	for id in r.shops:
		if id=="inn":
			continue
		var c: Vector3 = r.shops[id][0]-O
		var s := signf(c.x)
		var center := Vector3(s*14.42,0,c.z)
		_join([Vector3(0,0,c.z),Vector3(s*9.78,0,c.z),center])
		_join([center,Vector3(s*14.24,0,c.z-1.69),Vector3(s*15.48,0,c.z-1.69)])
		destinations[id] = _node(center)
	for side in [-1,1]:
		var id := "D42_43" if side<0 else "D43_44"
		var bend := Vector3(62*side,0,-35)
		var low := Vector3(62*side,0,-86)
		_join([spine[0],Vector3(62*side,0,7),bend,low,Vector3(62*side,0,-105),
			Vector3(58*side,0,-105),Vector3(13*side,H,-105),spine[9]])
		_join([low,Vector3(0,0,-86)])
		var mouth := Vector3(73*side,0,-35)
		_join([bend,mouth])
		destinations[id] = _node(mouth)
	var north := Vector3(13.5,H,-124)
	_join([spine[9],Vector3(11.61,H,-105),Vector3(11.61,H,-111),Vector3(13.5,H,-116),north])
	destinations.D38_43 = _node(north)
	_join([Vector3(11.61,H,-105),Vector3(13,H,-105)])
	_join([spine.back(),Vector3(3.18,H,-119.84)])
	# 桥下只在两侧连坡，投影交叉处没有直接连线。
	for k in destinations:
		if graph.get_id_path(destinations["return"],destinations[k]).is_empty():
			invalid.append(k)

func _nearest(p: Vector3) -> int:
	# 不能仅凭 XZ 猜层。先按三维距离排列，再核查斜穿房墙与楼板的候选点。
	var ids := graph.get_point_ids()
	var best := -1
	var d := INF
	for k in ids:
		var test := p.distance_squared_to(points[k])
		if test<d:
			best = k
			d = test
	if best>=0 and clear(p,points[best]):
		return best
	var valid := -1
	d = INF
	for k in ids:
		var test := p.distance_squared_to(points[k])
		if test<d and test<42*42 and clear(p,points[k]):
			valid = k
			d = test
	return valid if valid>=0 else best

func next(p: Vector3,key: String) -> Vector3:
	if key==_key and p.distance_squared_to(_last)<.64 and p.distance_squared_to(_point)>1.04:
		return _point
	var anchor := _nearest(p)
	if _closest!=anchor or _cached_key!=key:
		_path = graph.get_id_path(anchor,destinations[key])
		_cached_key = key
		_closest = anchor
	_last = p
	_key = key
	_point = points[anchor]
	# 同一条直巷内省去中间点。只有膝高和头顶都无阻挡才会越过转角。
	for i in range(mini(_path.size(),5)-1,0,-1):
		var point := points[_path[i]]
		if clear(p,point):
			_point = point
			break
	return _point
