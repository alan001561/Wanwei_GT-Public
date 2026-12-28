extends RefCounted

## 只计算沿既有路网的指向，不接管移动。桥上桥下用三维最近点区分。
const A=preload("res://districts/glass_deep/25_moonpool/25_atlas.gd")
const WISHES:=["quay","fire","reed","back"]
const PLACES:={
	"quay":"背风石座","fire":"白釉羹舍","reed":"芦芽渡","back":"回灯石",
	"west":"叠盐廊","north":"回音庐","east":"提水楼","loom":"雨梭坊",
	"salt":"微火驿","well":"沥泉亭","moss":"苔纸轩",
	"D24_25":"西口","D20_25":"北口","D25_30":"南口"
}
var book
var choice:=""
var destination:=""
var length_left:=0.0
var trail:=""
var ahead:=Vector3.ZERO
var routes:={}
var last:=Vector3(0,-1300,0)
var route_line:=PackedVector3Array()

func _len(v: PackedVector3Array) -> float:
	var total:=0.0
	for i in v.size()-1: total+=v[i].distance_to(v[i+1])
	return total

func _cache(key: String) -> void:
	destination=key
	routes.clear()
	# high、low 是桥上桥下的丈量点，位于路段中间，没有可供寻路的邻边。
	for knot in book.links:
		if book.links[knot].is_empty(): continue
		var line: PackedVector3Array=book.route(knot,key)
		if key in A.GATES: line[-1]=A.end_point(key)-A.GATES[key][1]*.8
		routes[knot]=[line,_len(line)]

func update(at: Vector3,stage: int,force:=false) -> void:
	var key: String=WISHES[stage] if choice.is_empty() else choice
	if key!=destination: _cache(key)
	elif not force and last.distance_squared_to(at)<.15: return
	last=at
	var delta:=INF
	var along:=0.0
	var segment:=0
	var row: Dictionary={}
	var foot:=Vector3.ZERO
	for road in book.roads:
		var v: PackedVector3Array=road.v
		var progress:=0.0
		for j in v.size()-1:
			var p:=Geometry3D.get_closest_point_to_segment(at,v[j],v[j+1])
			var d:=at.distance_squared_to(p)
			if d<delta:
				delta=d
				row=road
				foot=p
				segment=j
				along=progress+v[j].distance_to(p)
			progress+=v[j].distance_to(v[j+1])
	var v: PackedVector3Array=row.v
	trail=row.name
	var right: bool=along+routes[row.a][1]>row.length-along+routes[row.b][1]
	var path:=PackedVector3Array([at])
	if sqrt(delta)>2.4: path.append(foot)
	if right:
		for j in range(segment+1,v.size()-1):
			path.append(v[j])
		path.append_array(routes[row.b][0])
	else:
		for j in range(segment,0,-1):
			path.append(v[j])
		path.append_array(routes[row.a][0])
	if at.distance_to(path[-1])<5.2: path=PackedVector3Array([at,path[-1]])
	length_left=_len(path)
	route_line=path
	ahead=path[-1]
	var look:=3.3
	for j in path.size()-1:
		var distance:=path[j].distance_to(path[j+1])
		if distance>look:
			ahead=path[j].lerp(path[j+1],look/distance)
			break
		look-=distance

func angle_from(at: Vector3,yaw: float) -> float:
	var v:=ahead-at
	if v.length_squared()<.002: return 0.0
	return wrapf(atan2(v.x,-v.z)+yaw,-PI,PI)

func next_name() -> String:
	return PLACES.get(destination,"回灯石")
