# 示意图、路标和终点回城共用米制折线。导航按三维距离择路，不为旅人移动或解锁。
extends RefCounted
const Geo = preload("41_ground.gd")
const Quarters = preload("41_quarters.gd")
const CHOICES := ["", "return", "D36_41", "D41_42", "under_north", "under_east", "free"]
const PLACE := {
	"buy":"石阶市集", "mill":"涌轮磨坊", "oven":"环光厨房", "side":"剧场东侧门",
	"table":"观景长台", "return":"歇脚处", "D36_41":"北涧驿", "D41_42":"东峡驿",
	"under_north":"北水道下", "under_east":"东水道下", "free":"自在漫游"
}
var graph := AStar3D.new()
var ids := {}
var links := []
var stops := {}
var selection := 0
var route := PackedVector3Array()
var cue := ""
var meters := 0.0
var street := ""
var segment := ""
var turn := 0.0
var next := Vector3.ZERO
var last := Vector3.INF
var pinned:=""

func _id(p: Vector3) -> int:
	if not ids.has(p):
		ids[p] = ids.size()
		graph.add_point(ids[p],p)
	return ids[p]

func _join(points: Array, label: String) -> void:
	var previous := -1
	for row in points:
		var here := _id(Geo.vec(row) if row.size()==3 else Vector3(row[0],0,row[1]))
		if previous>=0 and previous!=here and not graph.are_points_connected(previous,here):
			graph.connect_points(previous,here)
			links.append([previous,here,label])
		previous=here

func setup(city: Dictionary) -> void:
	# 市内择路沿可通行的街道转折，门口单独成段，避免指针直穿墙身。
	var m: Dictionary=city.markers
	_join([m.spawn,[0,-8],m.buy,[0,-18],[0,-24],[0,-26],[4,-30],[4,-34.35],m.mill],"桂柱街")
	_join([[4,-34.35],[-6,-34.35],[-11,-34.35],[-14.5,-52],[-25,-55.6],[-25,-60],m.oven],"水磨巷")
	_join([[-25,-55.6],[-33.48,-51.23],[-44.5,-44.75],m.side,[-68,-44.75],[-80,-44.75],[-91,-43.76],m.table],"剧场廊")
	# 长台下来的归席道与西门街在同一平面相交，两侧共享该转弯点。
	var west_crossing:=[-103,-36]
	var cross_line:=Quarters.HORIZON.slice(0,-1)
	cross_line.reverse()
	_join([m.table,west_crossing,[-103,-27.41],[-89.6,-17.37]]+cross_line+[m.spawn,[0,4],m.return],"归席道")
	_join(Quarters.HORIZON.slice(-2),"归席道")
	_join([[0,-24],[-7,-29],[-6,-34.35],city.paths.north[0]],"北门")
	_join([[0,4],city.paths.east[0]],"东门")
	_join([[-89.6,-17.37],[-89.6,-36],west_crossing,[-109.4,-36],[-113.6,-36],city.paths.valley[0]],"西门")
	_join([city.paths.valley[-1],[-17,34],[-9,28],[-8.3,14],m.return],"南门")
	for lane in city.paths:
		var rows: Array = city.paths[lane].duplicate()
		if lane=="north" or lane=="east":rows.insert(4,city.layers[lane][0])
		if lane=="north":rows.insert(4,Quarters.PASSAGES.trace_drift[0])
		if lane=="valley":rows.insert(11,Quarters.PASSAGES.trace_cold[0])
		_join(rows,{"north":"北水道","east":"东水道","valley":"谷底石路","spring":"泉脉小径","orchard":"桂园支路"}[lane])
	for key in ["buy","mill","oven","side","table","return","D36_41","D41_42"]:
		stops[key]=_id(Geo.vec(m[key]))
	stops.under_north=_id(Geo.vec(city.layers.north[1]))
	stops.under_east=_id(Geo.vec(city.layers.east[1]))
	Quarters.attach(self,city)
	# 由桂树和引路灯之间穿到蓄水池东岸，接北排三户和剧场侧门。
	# 三路使用同一处池畔转弯点，保留从西廊回长台的旧路。
	var pool_turn:=[-41.6,-63]
	_join([[-25,-55.6],[-36.85,-56.25],pool_turn,[-46,-67.85]],"蓄水庭院")
	_join([pool_turn,[-44.5,-54.2],[-44.5,-44.75]],"蓄水庭院")

func choose(idx: int) -> void:
	pinned=""
	selection=posmod(idx,CHOICES.size())
	last=Vector3.INF

func pin(id: String) -> bool:
	if not stops.has(id) or not Quarters.VISITS.has(id):return false
	choose(0)
	pinned=id
	return true

func place(id: String) -> String:
	if Quarters.VISITS.has(id):return Quarters.VISITS[id][0]
	return PLACE.get(id,"桂柱城")

func locate(p: Vector3, yaw: float, target: String) -> void:
	var goal: String=CHOICES[selection] if selection else target
	if pinned!="":goal=pinned
	if goal=="":goal="free"
	if goal!=cue or p.distance_squared_to(last)>.49:
		cue=goal
		last=p
		route.clear()
		meters=0
		var nearest:=INF
		var foot:=p
		var edge: Array=[]
		for link in links:
			var a:=graph.get_point_position(link[0])
			var b:=graph.get_point_position(link[1])
			var q:=Geometry3D.get_closest_point_to_segment(p,a,b)
			var cost:=p.distance_squared_to(q)
			if cost<nearest:
				foot=q
				edge=link
				nearest=cost
		street=edge[2]
		segment=street
		if nearest>24.0*24.0:street="北庭"
		if goal=="free":
			next=p
			turn=0.0
			return
		var best:=INF
		for id in [edge[0],edge[1]]:
			var candidate:=graph.get_point_path(id,stops[goal])
			if candidate.is_empty():continue
			var cost:=p.distance_to(foot)+foot.distance_to(candidate[0])
			for j in range(1,candidate.size()):cost+=candidate[j-1].distance_to(candidate[j])
			if cost<best:
				best=cost
				route=PackedVector3Array([p,foot])
				route.append_array(candidate)
		if route.is_empty():return
		meters=best
		next=route[-1]
		# 城里必须靠近门柱或路灯旁的拐点才转向。长路上可更早看向弯后。
		var advance:=.93 if absf(p.x)<120.0 and absf(p.z)<114.0 else 2.3
		for i in range(1,route.size()):
			if route[i].distance_to(p)>(2.3 if i==1 else advance):
				next=route[i]
				break
	if cue!="free":
		var local:=(next-p).rotated(Vector3.UP,-yaw)
		turn=atan2(local.x,-local.z)
