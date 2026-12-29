extends RefCounted
const Ways = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
const O := Ways.O
var net := AStar3D.new()
var points := {}
var pins := {}
var lookups := {}
var traces := []
var road_meters := 0.0
var road_counts := {}
var cache_start := -1
var cache_end := -1
var cache_line := PackedVector3Array()
var menu_targets := ["spring","dye","reel","loom","hall","inn","ferry","market","return","end_D28_29","end_D29_30","end_D24_29","end_D29_34"]

func _node(v: Vector3) -> int:
	var k := Vector3i(roundi(v.x*100),roundi(v.y*100),roundi(v.z*100))
	if points.has(k):
		return points[k]
	var id := net.get_point_count()
	points[k]=id
	net.add_point(id,v)
	return id

func _join(path: PackedVector3Array,lengths: bool=false,stamp: String="") -> void:
	var old := -1
	var line := PackedVector3Array()
	var total := 0.0
	for v in path:
		var idx := _node(v)
		if old>=0 and old!=idx and not net.are_points_connected(old,idx):
			net.connect_points(old,idx)
			if lengths:
				var distance := v.distance_to(net.get_point_position(old))
				total+=distance
				road_meters+=distance
		old=idx
		line.append(v+O)
	traces.append(line)
	if lengths:
		road_counts[stamp]=total

func _flat(list: Array) -> void:
	var route := PackedVector3Array()
	for xz in list:
		route.append(Vector3(xz[0],0,xz[1]))
	_join(route)

func build(district: Node3D) -> void:
	for r in district.roads.strips:
		var route: PackedVector3Array = r.center.duplicate()
		if not r.gate.is_empty():
			route[-1] = district.cues["end_"+r.gate].position-O
		_join(route,true,r.title)
	_flat([[0,28],[0,13.8],[0,8],[0,4],[0,0],[0,-6],[0,-7.7],[0,-17],[0,-21],[0,-34],[0,-36],[0,-48],[4,-56]])
	_flat([[0,4],[7,4],[21,4],[29,4]])
	_flat([[-39,0],[-23.3,0],[-13,0]])
	_flat([[-5,0],[0,0]])
	_flat([[-23.3,-34],[-13,-34]])
	_flat([[-5,-34],[0,-34]])
	_flat([[-39,-48],[-23.3,-48],[-23.3,-34],[-23.3,-10.8],[-23.3,0]])
	for key in district.cues:
		var cue: Dictionary = district.cues[key]
		var q: Vector3 = cue.position-O
		if cue.kind=="story":
			continue
		if key not in ["return"] and cue.kind!="terminus":
			_join(PackedVector3Array([Vector3(-23.3 if q.x< -13 else 0,0,q.z),q]))
		pins[key] = _node(q)
		lookups[key] = cue.title
	for note in district.street.letters:
		var hall: Dictionary = district.street.halls[note.hall]
		var door := Vector3(-23.3 if note.at.x< -13 else 0.0,0,hall.at.z)
		var local: Vector3 = hall.tr.affine_inverse()*note.at
		var flank := Vector3(2.318*signf(local.x),0,local.z)
		var throat := 1.462*signf(local.x)
		var way := PackedVector3Array([door,hall.tr*Vector3(0,0,1.99),hall.tr*Vector3(throat,0,1.81),
			hall.tr*Vector3(throat,0,-0.867),hall.tr*Vector3(flank.x,0,-1.07),hall.tr*flank,note.at])
		_join(way)
		pins[note.key] = _node(note.at)
		lookups[note.key] = note.title

func route(p: Vector3,key: String) -> PackedVector3Array:
	if not pins.has(key):
		return PackedVector3Array()
	var start := net.get_closest_point(p-O)
	var finish: int = pins[key]
	if start==cache_start and finish==cache_end:
		return cache_line
	var path := net.get_point_path(start,finish)
	for i in path.size():
		path[i]+=O
	cache_start=start
	cache_end=finish
	cache_line=path
	return path

func hint(p: Vector3,key: String) -> Dictionary:
	var line := route(p,key)
	if line.is_empty():
		return {}
	var i := 0
	if line.size()>1:
		var toward := line[1]-line[0]
		if p.distance_to(line[0])<1.94 or (p-line[0]).dot(toward)>0.0:
			i=1
	var length := p.distance_to(line[i])
	for j in range(i+1,line.size()):
		length+=line[j].distance_to(line[j-1])
	return {"next":line[i],"remaining":length,"title":lookups[key],"end":line[-1]}
