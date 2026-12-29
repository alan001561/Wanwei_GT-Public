extends RefCounted
## 路引只提供下一段可行走方向，沿现有地台与门廊接回。玩家可随时收起。

var zone
var graph: Dictionary={}
var positions: Dictionary={}
var option: Dictionary={}
var target: Dictionary={}
var previous:=Vector3.INF
var goal:=""
var through:=""
var last_event:=""
var back_to_bridge:=false
var _next_node:=0

func _init(district) -> void:
	zone=district
	for key in zone.atlas.places:
		_node(key,zone.place(key))
	for r in zone.atlas.routes:
		_path(r.start,r.end,r.points.slice(1,-1),r.name)
	for row in zone.actions:
		var id: String=row.id.get_slice("/",1)
		var n: int=row.index
		var start: String=""
		var via: Array=[]
		_node(row.id,row.position)
		match id:
			"lift":start="桥尾" if n==0 else "瀑脚"
			"climb":start=zone.atlas.action_paths[n].lo
			"lower":start=zone.atlas.action_paths[n].hi
			"zip":start="梭首"
			"return":start="桥头"
			"hut":
				var hut: Dictionary=zone.atlas.huts[n]
				start=hut.node
				via=hut.path.slice(0,3)
				if n==5:
					# 门廊沿天井来路即可进入，避免先走进磨坊又折返。
					start="天井"
					via=hut.path.slice(1,3)
			"gate":start=zone.atlas.gates[row.id.get_file()].end
		if not start.is_empty():
			_path(start,row.id,via,row.title)
	# 只在提示中表达捷径，两头仍需玩家主动操作。
	_shortcut("lift/0","lift/1",48.)
	for i in 3:
		_shortcut("climb/"+str(i),"lower/"+str(i),49.)
	_link(zone.PREFIX+"zip","梭尾",78.,"天蚕滑索",true)
	zone.changed.connect(_on_change)

func _on_change(reason: String) -> void:
	last_event=reason
	if reason.begins_with(zone.PREFIX+"end/"):
		back_to_bridge=true
	elif reason=="restore":
		back_to_bridge=false
	previous=Vector3.INF

func _node(id: String, p: Vector3) -> void:
	positions[id]=p
	graph[id]={}

func _path(a: String,b: String,points: Array,title: String) -> void:
	var last:=a
	for p in points:
		var pos: Vector3=zone.point(p)
		if pos.distance_to(positions[last])<.05:
			continue
		var name:="p"+str(_next_node)
		_next_node+=1
		_node(name,pos)
		_link(last,name,pos.distance_to(positions[last]),title)
		last=name
	_link(last,b,positions[last].distance_to(positions[b]),title)

func _link(a: String,b: String,weight: float,title: String,one_way:=false) -> void:
	graph[a][b]=[weight,title]
	if not one_way:
		graph[b][a]=[weight,title]

func _shortcut(a: String,b: String,weight: float) -> void:
	_link(zone.PREFIX+a,zone.PREFIX+b,weight,"上下层")

func _field(dest: String) -> void:
	# 由目标反推下一步。滑索单向，不提示从下端上索。
	option.clear()
	var cost:={dest:0.}
	var work: Array=[dest]
	var index:=0
	while index<work.size():
		var q: String=work[index]
		index+=1
		var rows: Dictionary=graph[q].duplicate()
		if q=="梭尾":
			rows[zone.PREFIX+"zip"]=[78.,"天蚕滑索"]
		for key in rows:
			if not graph[key].has(q):
				continue
			var value: float=cost[q]+rows[key][0]
			if value<cost.get(key,INF)-.0001:
				cost[key]=value
				option[key]=q
				work.append(key)

func get_target(p: Vector3) -> Dictionary:
	var book=zone.book.values
	if back_to_bridge and p.distance_to(zone.place("桥头"))<10.:
		back_to_bridge=false
	var dest: String=zone.PREFIX+("return" if back_to_bridge or book.served else ("hut/share" if book.curd else "hut/curd"))
	# 起点先把人带到吊篮。选走镜汀缓坡后路引按真实位置重新选择。
	if not book.water and not book.curd and not back_to_bridge and p.y> -248 and p.x< -8133 and p.z>8106:
		dest=zone.PREFIX+"lift/0"
	if goal!=dest:
		goal=dest
		_field(dest)
		previous=Vector3.INF
	if previous.is_finite() and previous.distance_squared_to(p)<1.:
		return target
	previous=p
	var nearby:=""
	var closest:=INF
	for key in zone.atlas.places:
		var d:=p.distance_squared_to(positions[key])
		if d<closest:
			closest=d
			nearby=key
	var cur:=""
	closest=INF
	for key in positions:
		if key!=goal and not option.has(key):
			continue
		var d:=p.distance_squared_to(positions[key])
		if d<closest:
			closest=d
			cur=key
	var title:="去涌泉豆坊"
	if book.curd:
		title="去合席茶庐"
	if goal.ends_with("return"):
		title="返回归碗处"
	if goal.ends_with("lift/0"):
		title="过桥找吊篮"
	for i in 8:
		if cur==dest or not option.has(cur):
			break
		var next: String=option[cur]
		var label: String=graph[cur][next][1]
		if label=="上下层" or label=="天蚕滑索":
			title="随篮下瀑脚" if cur.ends_with("lift/0") else ("随篮回旧桥" if cur.ends_with("lift/1") else "握索攀缘")
			if label=="天蚕滑索":
				title="滑回瀑脚"
			break
		if p.distance_to(positions[cur])>12.:
			break
		cur=next
	if nearby.begins_with("D"):
		nearby="边口"
	target={"title":title,"p":positions[cur],"near":nearby,"key":cur}
	return target
