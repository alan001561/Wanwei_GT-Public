extends RefCounted
## 室外分岔用实际路网，圃内由可达面与陈设推导局部寻路。只产生方向，所有脚步都走同一碰撞。
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var land
var edges := []
var vertices := {}
var gallery := PackedVector3Array()
var grids:={}
var stops:={}
const FORKS:=["W1","W2","E1","E2","N1","N2","S1","S2"]
var follow := PackedVector3Array()
var next := 0
var title := ""
var goal := G.ORIGIN
var travelling := false
var stall := 0.
var last := Vector3.INF
var note := ""
var pin := ""

func connect_track(a: String,b: String,line: PackedVector3Array) -> void:
	vertices[a]=line[0]
	vertices[b]=line[-1]
	var length:=0.
	for k in range(1,line.size()):length+=line[k-1].distance_to(line[k])
	edges.append([a,b,line,length])

func closest_index(line: PackedVector3Array,p: Vector3) -> int:
	var idx:=0
	var dist:=INF
	for i in line.size():
		var next_dist:=line[i].distance_squared_to(p)
		if next_dist<dist:
			dist=next_dist
			idx=i
	return idx

func _init(ground,sites: Array=[]) -> void:
	land=ground
	for site in sites:
		if site.has("segment"):stops[int(site.segment)]=site
	for index in land.routes.size():
		var path: Dictionary=land.routes[index]
		var line:=PackedVector3Array()
		for xyz in path.line:
			var q:=G.vec(xyz)
			if not G.contains(q+G.ORIGIN) or ground.at_end(q):continue
			line.append(q+G.ORIGIN)
		if path.a=="UW":
			gallery=line
			continue
		if stops.has(index):
			var stop: Dictionary=stops[index]
			var k:=closest_index(line,G.ORIGIN+G.vec(stop.access))
			var mid:="H%02d"%index
			connect_track(path.a,mid,line.slice(0,k+1))
			connect_track(mid,path.b,line.slice(k))
		else:connect_track(path.a,path.b,line)

func halt() -> void:
	travelling=false
	stall=0.
	next=0
	follow=PackedVector3Array()
	last=Vector3.INF

func route_keys(start: String,end: String) -> Array:
	var cost:={start:0.}
	var previous:={}
	var open:=[start]
	while not open.is_empty():
		var k: String=open[0]
		for x in open:
			if cost[x]<cost[k]:k=x
		open.erase(k)
		if k==end:break
		for link in edges:
			if k!=link[0] and k!=link[1]:continue
			var b: String=link[1] if link[0]==k else link[0]
			var weight: float=cost[k]+link[3]
			if weight<cost.get(b,INF):
				cost[b]=weight
				previous[b]=[k,link]
				if not b in open:open.append(b)
	var chain:=[]
	var u:=end
	while u!=start and previous.has(u):
		var data: Array=previous[u]
		var line: PackedVector3Array=data[1][2].duplicate()
		if data[1][0]!=data[0]:line.reverse()
		chain.push_front(line)
		u=data[0]
	return [chain,cost.get(end,INF)]

func push(q: Vector3) -> void:
	if follow.is_empty() or follow[-1].distance_to(q)>.025:follow.append(q)

func build_grid(key: String) -> AStarGrid2D:
	if grids.has(key):return grids[key]
	var grid:=AStarGrid2D.new()
	var pad: Array=land.pads[key]
	var center:=G.vec(pad[0])
	var pitch:=.68 if key=="A" else .49
	var radius:=ceili(pad[1]/pitch)
	grid.region=Rect2i(-radius,-radius,radius*2+1,radius*2+1)
	grid.cell_size=Vector2(pitch,pitch)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			var v:=Vector3(x*pitch,0,z*pitch)
			var q:=center+v
			if v.length()>pad[1]-2.1 or land.obstacle(q,.59 if key=="A" else .475)!="" or (key=="A" and absf(q.x)>33.8 and q.z< -3. and q.z> -22.):
				grid.set_point_solid(Vector2i(x,z),true)
	grids[key]=grid
	return grid

func closest_cell(q: Vector3,grid: AStarGrid2D) -> Vector2i:
	var pitch:=grid.cell_size.x
	var a:=Vector2i(roundi(q.x/pitch),roundi(q.z/pitch))
	if grid.is_in_boundsv(a) and not grid.is_point_solid(a):return a
	var best:=INF
	var r:=Vector2i.ZERO
	for x in range(-8,9):
		for z in range(-8,9):
			var b:=a+Vector2i(x,z)
			if not grid.is_in_boundsv(b) or grid.is_point_solid(b):continue
			var d:=Vector2(q.x,q.z).distance_to(Vector2(b)*pitch)
			if d<best:
				best=d
				r=b
	return r

func across_court(p: Vector3,dest: Vector3,key: String="A") -> void:
	if p.distance_to(dest)<.36:return
	var grid:=build_grid(key)
	var base: Vector3=vertices[key]
	var path:=grid.get_point_path(closest_cell(p-base,grid),closest_cell(dest-base,grid))
	var direction:=Vector2.ZERO
	for k in range(path.size()-1):
		var step:=path[k+1]-path[k]
		if k==0 or not step.is_equal_approx(direction):push(base+Vector3(path[k].x,0.,path[k].y))
		direction=step
	if not path.is_empty():push(base+Vector3(path[-1].x,0.,path[-1].y))
	push(dest)

func down(p: Vector3) -> Vector3:
	var j:=closest_index(gallery,p)
	if j<gallery.size()*.5:
		for i in range(j,-1,-1):push(gallery[i])
	else:
		for i in range(j,gallery.size()):push(gallery[i])
	var foot:=follow[-1]+Vector3.BACK*4.15
	push(foot)
	return foot

func upstairs(p: Vector3,dest: Vector3) -> void:
	var middle:=closest_index(gallery,dest)
	var entrance:=closest_index(gallery,p)
	if p.y<G.ORIGIN.y+.17:
		entrance=0 if p.x<=G.ORIGIN.x else gallery.size()-1
		var foot:=gallery[entrance]+Vector3.BACK*4.15
		across_court(p,foot)
	var step:=1 if entrance<middle else -1
	for k in range(entrance,middle+step,step):push(gallery[k])
	push(dest)

func where(p: Vector3) -> String:
	for key in land.pads:
		if p.distance_to(vertices[key])<float(land.pads[key][1])+.85:return key
	return ""

func lead_to(origin: Vector3,site: Dictionary,caption: String) -> void:
	var key:="A"
	if site.has("segment"):key="H%02d"%int(site.segment)
	elif site.kind=="story" and site.i>=4:key=FORKS[int(site.i)-4]
	elif site.kind=="wild":key=FORKS[floori(site.i/3.)]
	elif site.kind=="gate":key="WENS"[int(site.i)]
	plan(origin,key,caption,G.ORIGIN+G.vec(site.access))

func plan(origin: Vector3,target_key: String,caption: String,local_end: Vector3=Vector3.INF) -> void:
	halt()
	note=""
	if not vertices.has(target_key):
		note="这段山路没有接上，仍可自行走动。"
		return
	title=caption
	pin=target_key
	goal=local_end if local_end.is_finite() else vertices[target_key]
	var p:=origin
	var start:=where(p)
	var high:=target_key=="A" and goal.y>G.ORIGIN.y+4.
	if not start.is_empty():
		if start==target_key and high:
			upstairs(p,goal)
			travelling=not follow.is_empty()
			return
		if start=="A" and p.y>G.ORIGIN.y+.17:p=down(p)
		across_court(p,goal if target_key==start else vertices[start],start)
		if start==target_key:
			travelling=not follow.is_empty()
			return
	else:
		var best:=INF
		var closest: Array=[]
		var idx:=0
		for link in edges:
			for j in link[2].size():
				var e: float=link[2][j].distance_squared_to(p)
				if e<best:
					best=e
					closest=link
					idx=j
		var line: PackedVector3Array=closest[2]
		var before:=0.
		for k in range(1,idx+1):before+=line[k-1].distance_to(line[k])
		var ca: float=route_keys(closest[0],target_key)[1]+before
		var cb: float=route_keys(closest[1],target_key)[1]+closest[3]-before
		start=closest[0] if ca<cb else closest[1]
		if start==closest[0]:
			for k in range(idx,-1,-1):push(line[k])
		else:
			for k in range(idx,line.size()):push(line[k])
	for line in route_keys(start,target_key)[0]:
		for point in line:push(point)
	if high:upstairs(G.ORIGIN,goal)
	elif land.pads.has(target_key):across_court(vertices[target_key],goal,target_key)
	elif local_end.is_finite():push(goal)
	travelling=not follow.is_empty()

func steer(p: Vector3,dt: float) -> Vector3:
	if not travelling:return Vector3.ZERO
	while next<follow.size():
		var dir: Vector3=follow[next]-p
		dir.y=0.
		if dir.length()>.26:
			if last.is_finite() and p.distance_to(last)<.002:stall+=dt
			else:stall=0.
			last=p
			if stall>1.4:
				note="前面有器物挡住了，挪两步可重新循灯。"
				halt()
				return Vector3.ZERO
			return dir.normalized()
		next+=1
	note="已到"+title
	halt()
	return Vector3.ZERO
