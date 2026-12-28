extends RefCounted
## 可收起的指路签只指向下一处实际弯道。以分层路床投影选路，桥下不抄近路上桥。
const Geo=preload("res://districts/glass_deep/24_fanwood/24_strata.gd")
const A=Geo.A
const P=preload("res://districts/glass_deep/24_fanwood/24_places.gd")
const PRESETS:=["收起路签","送穗留席","沿路回家","北林环行","南林环行"]
const LINKS:=[
	["home","dew","lip","lift","lee","mill","steam","fork"],
	["home","dew","lip","lift","lee","mill","w1","nw","n1","under","low","fork"],
	["home","dew","lip","e1","e2","se","s1"]
]
var mode:=0
var guide:=""
var ahead:=Vector3.INF
var last:=Vector3.INF
var last_goal:=""
var next:=""
var stage:=""
var line:=""
var points:Array=[]
var cells:Dictionary={}
var dist:Dictionary={}
var last_home:=false

func cycle() -> String:
	mode=(mode+1)%PRESETS.size()
	last=Vector3.INF
	stage=""
	if not mode: line=""
	return PRESETS[mode]

func _prepare(land:Geo) -> void:
	for road:Dictionary in land.roads:
		var row:=land.polyline(road.a,road.b)
		var run:=PackedFloat32Array([0.])
		for i in row.size()-1:
			run.append(run[-1]+row[i].distance_to(row[i+1]))
			var center:=row[i].lerp(row[i+1],.5)
			var key:=Vector2i(floori(center.x/48.),floori(center.z/48.))
			if not cells.has(key): cells[key]=[]
			cells[key].append(Vector2i(road.id,i))
		points.append({"p":row,"d":run})

func _cost(land:Geo,from:String,to:String) -> float:
	if from==to: return 0.
	var key:=from+"-"+to
	if not dist.has(key):
		var path:=land.shortest(from,to)
		var length:=0.
		for i in path.size()-1:
			length+=points[land.link_id(path[i],path[i+1])].d[-1]
		dist[key]=length
	return dist[key]

func _route_target(p:Vector3,goal:String) -> String:
	var destination:String=P.STOPS[goal][0] if goal!="return" else "home"
	if mode==2: return "home"
	if mode==1 and goal!="mill": return destination
	var cycle_nodes:Array=LINKS[0 if mode==1 else mode-2]
	if stage.is_empty():
		var best:=INF
		for key:String in cycle_nodes:
			var delta:=p.distance_squared_to(A.at(key))
			if delta<best:
				best=delta
				stage=key
		# 从首穗开签时已经在外出的路上，不能先把人指回出生点再折返。
		if stage=="home" and p.z<0. and absf(p.x-A.START.x)<.5+absf(p.z) and p.distance_to(A.START)<21.:
			stage=cycle_nodes[1]
	if stage in cycle_nodes and p.distance_to(A.at(stage))<5.5:
		if mode==1 and stage=="mill": return stage
		stage=cycle_nodes[(cycle_nodes.find(stage)+1)%cycle_nodes.size()]
	return stage

func update(land:Geo,p:Vector3,goal:String,yaw:float) -> String:
	if mode==0: return ""
	if points.is_empty(): _prepare(land)
	if goal!=last_goal and mode==1: stage=""
	var target:=_route_target(p,goal)
	var at_home:=p.distance_to(A.START)<7.
	if p.distance_squared_to(last)>1.6 or goal!=last_goal or target!=guide or at_home!=last_home:
		last=p
		last_goal=goal
		last_home=at_home
		guide=target
		var endpoint:=A.at(target)
		if mode==2 or (mode==1 and goal=="return"):
			endpoint+=Vector3.BACK*8.
		elif mode==1 and P.STOPS.has(goal) and P.STOPS[goal][0]==target:
			endpoint=P.point(goal)
		next=target
		ahead=endpoint
		var length:=p.distance_to(endpoint)
		if p.distance_to(A.at(target))>float(A.NODES[target][3])+3.:
			var key:=Vector2i(floori(p.x/48.),floori(p.z/48.))
			var nearest:=INF
			var index:=Vector2i.ZERO
			var s:=0.
			for x in range(-1,2):
				for z in range(-1,2):
					for address:Vector2i in cells.get(key+Vector2i(x,z),[]):
						var row:PackedVector3Array=points[address.x].p
						var q:=Geometry3D.get_closest_point_to_segment(p,row[address.y],row[address.y+1])
						if q.distance_squared_to(p)>=nearest: continue
						nearest=q.distance_squared_to(p)
						index=address
						s=points[index.x].d[index.y]+q.distance_to(row[index.y])
			if is_finite(nearest):
				var road:Dictionary=land.roads[index.x]
				var run:PackedFloat32Array=points[index.x].d
				var a:=s+_cost(land,road.a,target)
				var b:=run[-1]-s+_cost(land,road.b,target)
				var end:String=road.a if a<b else road.b
				length=minf(a,b)+endpoint.distance_to(A.at(target))
				if A.at(end).distance_to(p)<6. and end!=target:
					next=land.shortest(end,target)[1]
					ahead=land.polyline(end,next)[1]
				else:
					next=end
					var row:PackedVector3Array=points[index.x].p
					var t:=clampf(s+(-11. if a<b else 11.),0.,run[-1])
					var j:=clampi(run.bsearch(t)-1,0,row.size()-2)
					ahead=row[j].lerp(row[j+1],inverse_lerp(run[j],run[j+1],t))
		var stop:=A.title(target)
		if mode==1 and P.STOPS.has(goal) and P.STOPS[goal][0]==target: stop=P.STOPS[goal][3]
		if mode==2 or (mode==1 and goal=="return"): stop="归程灯"
		line="%s  ·  %s  约 %d 米"%[PRESETS[mode],stop,ceili(length)]
	var wish:Vector3=Basis(Vector3.UP,-yaw)*Geo.flat(ahead-p)
	var i:=posmod(roundi(atan2(wish.x,-wish.z)*4./PI),8)
	return ("•" if wish.length()<1. else ["↑","↗","→","↘","↓","↙","←","↖"][i])+"  "+line
