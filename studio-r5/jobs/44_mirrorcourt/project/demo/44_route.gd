extends RefCounted

## 导览只认三维共点。九曲桥和桥下听水在投影上相交，但彼此没有虚构的台阶。
var points:=PackedVector3Array()
var index:Dictionary={}
var edges:Array[Vector2i]=[]
var adjacent:Array=[]
var visited:Dictionary={}
var stations:Array=[]
var next:=PackedInt32Array()
var cost:=PackedFloat64Array()
var goal:=0
var last:=Vector3(INF,INF,INF)
var path:=PackedVector3Array()
var distance:=0.0
var surface

static func vec(p:Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func vertex(v:Vector3) -> int:
	var key:=Vector3i((v*1000).round())
	if not index.has(key):
		index[key]=points.size()
		points.append(v)
		adjacent.append({})
	return index[key]

func connect_line(route:Array) -> void:
	var previous:=-1
	for p in route:
		var id:=vertex(vec(p))
		if previous!=-1 and id!=previous and not adjacent[previous].has(id):
			var length:=points[previous].distance_to(points[id])
			adjacent[previous][id]=length
			adjacent[id][previous]=length
			edges.append(Vector2i(previous,id))
		previous=id

func build(land:Dictionary,terrain_surface) -> void:
	surface=terrain_surface
	for id in land.paths:
		var route:Array=land.paths[id].duplicate()
		if id=="upper":route.push_front([0,0,0])
		if id=="north_home":route.insert(1,[0,0,-45.5])
		connect_line(route)
	connect_line([[-47,0,-23.1],[-43,0,-23.1]])
	connect_line([[47,0,-23.1],[43,0,-23.1]])
	connect_line([[10.5,0,-55.5],[7.71,0,-50.766],[5.033,0,-50.27],[0,0,-49.964],[0,0,-45.5]])
	connect_line([[-11.36,0,-55.5],[-11.36,0,-48.6],[-10,0,-45.5]])
	for i in 8:
		var c:Dictionary=land.courts[i]
		var local:=Basis(Vector3.UP,c.yaw)
		var line:Array=[]
		for pair in [[0,10],[0,5.479],[-5.036,5.184],[-7.445,4.812],[-7.31,.305],[-7.31,-1.863]]:
			var q:=vec(c.p)+local*Vector3(pair[0],0,pair[1])
			line.append([q.x,q.y,q.z])
		connect_line(line)
		var table:Array=[]
		for pair in [[0,0],[0,-.418],[3.298,-.419]]:
			var q:=vec(c.p)+local*Vector3(pair[0],0,pair[1])
			table.append([q.x,q.y,q.z])
		connect_line(table)
		# 窗扇可以随时合上。室内和室外各自接正门，屏风背面按后扉回接。
		for side in [-1,1]:
			for aisle in [[[0,5.55],[3.32*side,5.816]],[[0,0],[0,2.224],[3.32*side,2.224]]]:
				var way:Array=[]
				for pair in aisle:
					var q:=vec(c.p)+local*Vector3(pair[0],0,pair[1])
					way.append([q.x,q.y,q.z])
				connect_line(way)
		var rear:Array=[]
		for pair in [[0,0],[0,-3.063],[-3.212,-3.063]]:
			var q:=vec(c.p)+local*Vector3(pair[0],0,pair[1])
			rear.append([q.x,q.y,q.z])
		connect_line(rear)
	connect_line([[0,0,0],[7.916,0,0],[7.916,0,2.975]])
	stations.append({"name":"石埠归程钟","id":vertex(Vector3(0,0,8))})
	stations.append({"name":"水榭席案","id":vertex(Vector3(7.916,0,2.975))})
	for c in land.courts:
		stations.append({"name":c.name,"id":vertex(vec(c.approach))})
	for g in land.gates.values():
		stations.append({"name":g.name,"id":vertex(vec(g.turn))})
	select(0)

func select(which:int) -> void:
	goal=posmod(which,stations.size())
	var start:int=stations[goal].id
	next.resize(points.size())
	next.fill(-1)
	cost.resize(points.size())
	cost.fill(INF)
	cost[start]=0
	visited.clear()
	var pending:=[start]
	while not pending.is_empty():
		var best:=0
		for i in range(1,pending.size()):
			if cost[pending[i]]<cost[pending[best]]:best=i
		var current:int=pending.pop_at(best)
		if visited.has(current):continue
		visited[current]=true
		for other in adjacent[current]:
			var potential:float=cost[current]+adjacent[current][other]
			if potential>=cost[other]:continue
			cost[other]=potential
			next[other]=current
			pending.append(other)
	last=Vector3(INF,INF,INF)

func reachable(p:Vector3,q:Vector3) -> bool:
	var count:=ceili(p.distance_to(q)/.185)
	for i in range(1,count+1):
		var v:=p.lerp(q,i/float(count))
		var h:float=surface.walkable(v)
		if not is_finite(h) or absf(h-v.y)>.135:return false
	return true

func trace(p:Vector3,force:bool=false) -> PackedVector3Array:
	if not force and last.distance_squared_to(p)<(.38 if p.length_squared()<15000.0 else 6.25):return path
	last=p
	var foot:=p
	var id:=-1
	distance=INF
	var candidates:Array=[]
	for edge in edges:
		var a:=points[edge.x]
		var b:=points[edge.y]
		var q:=Geometry3D.get_closest_point_to_segment(p,a,b)
		var separation:=q.distance_squared_to(p)
		if separation>144.0:continue
		var da:=q.distance_to(a)+cost[edge.x]
		var db:=q.distance_to(b)+cost[edge.y]
		var d:=minf(da,db)+sqrt(separation)
		candidates.append([separation,d,q,edge.x if da<db else edge.y])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	var nearest:=INF
	for c in candidates:
		if c[0]>nearest+.03:break
		if c[1]>=distance or not reachable(p,c[2]):continue
		nearest=minf(nearest,c[0])
		foot=c[2]
		id=c[3]
		distance=c[1]
	path=PackedVector3Array([p])
	if p.distance_to(foot)>.04:path.append(foot)
	while id>=0 and path.size()<points.size()+3:
		if points[id].distance_to(path[-1])>.04:path.append(points[id])
		id=next[id]
	return path

func bearing(p:Vector3) -> String:
	trace(p)
	if not is_finite(distance):return "请先回到最近的石径"
	var v:=Vector3.ZERO
	for point in path:
		var step:=point-p
		if v.length()>.85 and v.normalized().dot(step.normalized())<.87:break
		v=step
		if v.length()>6.2:break
	if distance<2.4:return "已经到达"
	var compass:=["北","东北","东","东南","南","西南","西","西北"]
	return "向"+compass[posmod(roundi(atan2(v.x,-v.z)/(PI*.25)),8)]+"  约 %d 米"%roundi(distance)
