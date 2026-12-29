extends RefCounted
## 导航由实际路心与功能入口生成，行走仍由玩家控制。
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Life=preload("res://districts/glass_deep/40_bluecloth/40_life.gd")
const TARGETS:=["story","D39_40","D40_45","return","free"]
const NAMES:=["灯街邀约","西口 · 缠溪","南口 · 篷渡","回避雨坪","自由漫游"]
const MEETING:=[Vector3(-4.03,0,-5),Vector3(3.26,0,-5.63),Vector3(-2.91,0,-16.88),Vector3(9.495,0,-36.),Vector3(25.689,0,-42.36),Vector3(0.,0.,7.),Vector3(0.,0.,7.)]
var graph:=AStar3D.new()
var nodes:={}
var routes:={}
var target:=0
var point:=Vector3.ZERO
var aim:=Vector3.ZERO
var title:=""
var remaining:=0.
var route:=PackedVector3Array()
var block
var _last:=Vector3(0,999,0)
var _last_key:=""
var pin:=""
var cells:={}

func _cell(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/10.),floori(p.z/10.))

func _id(p:Vector3) -> int:
	var key:=Vector3i((p*100.).round())
	if nodes.has(key):return nodes[key]
	var i:=nodes.size()
	nodes[key]=i
	graph.add_point(i,p)
	var index:=_cell(p)
	if not cells.has(index):cells[index]=[]
	cells[index].append(i)
	return i

func _link(points:PackedVector3Array) -> void:
	if points.size()<2:return
	var prev:=_id(points[0])
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		var n:=maxi(1,ceili(a.distance_to(b)/3.46))
		for j in n:
			var index:=_id(a.lerp(b,(j+1.)/n))
			if prev!=index and not graph.are_points_connected(prev,index):graph.connect_points(prev,index)
			prev=index

func setup(district) -> void:
	block=district
	routes=block.floor_data.walks
	graph.reserve_space(3300)
	for x:float in [-27.5,0.,27.5]:
		var rail:=PackedVector3Array()
		for z:float in [7.,0.,-4.,-5.,-5.63,-15.,-16.88,-21.,-29.,-35.,-36.,-38.,-39.,-42.36,-48.,-59.]:
			rail.append(Vector3(x,0,z))
		_link(rail)
	for z:float in [-59.,-48.,-15.,7.]:
		_link(PackedVector3Array([Vector3(-27.5,0,z),Vector3(0,0,z),Vector3(27.5,0,z)]))
	for r in Paths.ROOMS:
		var center:=0. if absf(r[0])<19. else signf(r[0])*27.5
		var outer:=Vector3(center,0,r[1])
		var threshold:=Vector3(r[0],0,r[1])
		var inside:Vector3=threshold+Vector3.RIGHT*r[2]*2.23
		_link(PackedVector3Array([outer,threshold,inside]))
	for i in 5:
		var p:Vector3=MEETING[i]
		if i==3:_link(PackedVector3Array([Vector3(6.,0.,-36.),Vector3(8.23,0.,-36.),p]))
		else:_link(PackedVector3Array([Vector3(27.5 if i==4 else 0.,0.,p.z),p]))
	for key:String in ["D39_40","D40_45","gallery","aqueduct","canal"]:_link(routes[key])
	_refresh(Vector3.ZERO)

func cycle(dir:=1) -> void:
	target=posmod(target+dir,TARGETS.size())
	_last_key=""

func select(key:String) -> void:
	if TARGETS.has(key):target=TARGETS.find(key)
	_last_key=""

func update(p:Vector3,force:=false) -> void:
	var id:="%s_%d"%[TARGETS[target],block.life.state.stage]
	if force or _last_key!=id or p.distance_squared_to(_last)>.43:
		_refresh(p)
		_last_key=id
		_last=p

func _clear(p:Vector3,q:Vector3) -> bool:
	# 第一段接线和罗盘指向也必须可走。按脚下支承取样，禁止隔着墙或桌角斜抄。
	var n:=maxi(1,ceili(p.distance_to(q)/.116))
	for i in range(1,n+1):
		var foot:=p.lerp(q,float(i)/n)
		if block.floor_data.stops(foot):return false
	return true

func _join(p:Vector3) -> int:
	var nearest:=graph.get_closest_point(p)
	if _clear(p,graph.get_point_position(nearest)):return nearest
	# 常见于店里贴着侧墙或柜台。只试附近同层路点，保留最短的可行折线。
	var center:=_cell(p)
	var candidates:=[]
	for u in range(-1,2):
		for v in range(-1,2):
			for i in cells.get(center+Vector2i(u,v),[]):
				var node:=graph.get_point_position(i)
				if absf(p.y-node.y)>1.3 or node.distance_squared_to(p)>100.:continue
				candidates.append([p.distance_squared_to(node),i,node])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	for item:Array in candidates:
		if _clear(p,item[2]):return item[1]
	var length:=INF
	var chosen:=-1
	var elbow:=Vector3.ZERO
	for item:Array in candidates:
		var node:Vector3=item[2]
		if item[0]>=length*length:break
		for q:Vector3 in [Vector3(p.x,p.y,node.z),Vector3(node.x,p.y,p.z)]:
			var total:=q.distance_to(p)+q.distance_to(node)
			if total>=length or not _clear(p,q) or not _clear(q,node):continue
			length=total
			elbow=q
			chosen=item[1]
	if chosen!=-1:route.append(elbow)
	return chosen

func _refresh(p:Vector3) -> void:
	var stage:int=block.life.state.stage
	title=NAMES[target]
	route.clear()
	match TARGETS[target]:
		"story":
			title=Life.STAGE_LABELS[stage]
			point=MEETING[stage]
		"return":point=MEETING[5]
		"free":
			remaining=0.
			aim=p
			return
		_:point=routes[TARGETS[target]][-1]
	remaining=0.
	aim=p
	route.append(p)
	var start:=_join(p)
	if start<0:
		route.clear()
		return
	var finish:=graph.get_closest_point(point)
	var path:=graph.get_point_path(start,finish)
	if path.is_empty():
		route.clear()
		return
	for q in path:
		if route[-1].distance_squared_to(q)<.000001:continue
		route.append(q)
	for i in range(1,route.size()):remaining+=route[i-1].distance_to(route[i])
	var next:=0
	for j in range(1,route.size()):
		next=j
		if p.distance_to(route[j])>3.95:
			break
	while next>1 and not _clear(p,route[next]):next-=1
	aim=route[next]
	if p.distance_to(point)<3.8 and _clear(p,point):
		aim=point
		remaining=p.distance_to(point)
