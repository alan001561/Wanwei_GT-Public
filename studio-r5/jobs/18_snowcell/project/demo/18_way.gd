extends RefCounted
## 从最近的实际路段沿既有路网找下一个转向点。距离含高度，不会把桥下认作桥面。

var tracks := {}
var links := {}
var target := Vector3.ZERO
var turn := Vector3.ZERO
var distance := 0.0
var road := ""
var _previous := Vector3.INF
var _target_key := ""

func setup(place) -> void:
	for leg in place.chart.routes:
		var path: PackedVector3Array = place.routes[leg.key]
		var offsets := PackedFloat32Array([0.])
		for i in range(1,path.size()):
			offsets.append(offsets[-1]+path[i-1].distance_to(path[i]))
		var track := {"p":path,"d":offsets,"len":offsets[-1],"a":leg.a,"b":leg.b,"name":leg.name}
		tracks[leg.key] = track
		for k in [leg.a,leg.b]:
			if not links.has(k):
				links[k] = []
			links[k].append(leg.key)

func _locate(p: Vector3) -> Dictionary:
	var best := INF
	var result := {}
	for k in tracks:
		var r: Dictionary = tracks[k]
		var path: PackedVector3Array = r.p
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			var q := Geometry3D.get_closest_point_to_segment(p,a,b)
			var d := q.distance_squared_to(p)
			if d<best:
				best = d
				result = {"key":k,"s":r.d[i-1]+q.distance_to(a),"side":sqrt(d),"point":q}
	return result

func _from(track: Dictionary, s: float) -> Vector3:
	var offsets: PackedFloat32Array = track.d
	var path: PackedVector3Array = track.p
	if s<=0.:
		return path[0]
	for i in range(1,path.size()):
		if offsets[i]>=s:
			return path[i-1].lerp(path[i],(s-offsets[i-1])/maxf(.001,offsets[i]-offsets[i-1]))
	return path[-1]

func refresh(place, force: bool=false) -> void:
	var wanted: String = place.objective()
	var p: Vector3 = place.focus
	var goal: Vector3 = place.station(wanted)
	if not force and _target_key==wanted and p.distance_to(_previous)<.84 and goal.distance_to(target)<.84:
		return
	_target_key = wanted
	_previous = p
	target = goal
	distance = p.distance_to(goal)
	turn = goal
	road = "问火暖房" if p.distance_to(place.START)<17. else "眠乳冷窖"
	if distance<13.0:
		return
	var at := _locate(p)
	var finish := _locate(goal)
	var src: Dictionary = tracks[at.key]
	var end: Dictionary = tracks[finish.key]
	road = src.name
	var cost := {}
	var outgoing := {}
	var unvisited := links.keys()
	for k in unvisited:
		cost[k] = INF
	cost[end.a] = finish.s
	cost[end.b] = end.len-finish.s
	while not unvisited.is_empty():
		var next: String = unvisited[0]
		for k in unvisited:
			if cost[k]<cost[next]:
				next = k
		unvisited.erase(next)
		for key in links[next]:
			var r: Dictionary = tracks[key]
			var other: String = r.a if r.b==next else r.b
			if cost[next]+r.len<cost[other]:
				cost[other] = cost[next]+r.len
				outgoing[other] = key
	var forward: bool = cost[src.b]+src.len-at.s < cost[src.a]+at.s
	var to_node: float = src.len-at.s if forward else at.s
	var contact: String = src.b if forward else src.a
	var middle: float = cost[contact]+to_node
	if at.key==finish.key and absf(finish.s-at.s)<=middle:
		middle = absf(finish.s-at.s)
		forward = finish.s>=at.s
		to_node = middle
	distance = at.side+middle+finish.side
	if at.side>5.6:
		turn = at.point
	elif to_node>8.:
		turn = _from(src,at.s+minf(to_node,15.)*(1. if forward else -1.))
	elif middle>10.:
		var r: Dictionary = tracks[outgoing.get(contact,finish.key)]
		var d := minf(12.,middle-to_node)
		turn = _from(r,d if contact==r.a else r.len-d)
		road = r.name
