extends RefCounted
## 盐渡的近程引路。窄门、遮挡和湿池使用工位的实际位置，格网不参与地面或碰撞。
const STEP:=.4
const CLEAR:=.568
const BOUNDS:=Rect2i(-150,-140,296,256)
var city:=AStarGrid2D.new()
var occupied:={}
var ponds:=[]
var edges:=[]
var from_last:=Vector2i.MAX
var to_last:=Vector2i.MAX
var cached:=PackedVector2Array()

func setup(terrain: RefCounted) -> void:
	city.region=BOUNDS
	city.cell_size=Vector2.ONE*STEP
	city.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	city.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	city.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	city.update()
	for row in terrain.blocks:
		var dim: Vector3=row[1]
		var position: Vector3=row[2]
		if position.y>1.74 or position.y+dim.y<.035: continue
		var reach:=Vector2(dim.x,dim.z).length()+CLEAR
		for c in area(position,reach):
			var delta: Vector3=row[0]*point(c)
			if absf(delta.x)<dim.x+CLEAR and absf(delta.z)<dim.z+CLEAR:
				occupied[c]=true
	for row in terrain.circles:
		var position: Vector3=row[0]
		if position.y>1.74 or position.y+row[2]<.035: continue
		var reach: float=row[1]+CLEAR
		for c in area(position,reach):
			if Vector2(position.x,position.z).distance_to(Vector2(c)*STEP)<reach:
				occupied[c]=true
	for c in occupied: city.set_point_solid(c)
	for pond in terrain.waters:
		ponds.append(pond)
		edges.append([-1,[]])

func point(c: Vector2i) -> Vector3:
	return Vector3(c.x*STEP,0.,c.y*STEP)

func area(center: Vector3,radius: float) -> Array:
	var cells:=[]
	var p:=Vector2(center.x,center.z)
	var a:=Vector2i(((p-Vector2.ONE*radius)/STEP).floor()).max(BOUNDS.position)
	var b:=Vector2i(((p+Vector2.ONE*radius)/STEP).ceil()).min(BOUNDS.end-Vector2i.ONE)
	for z in range(a.y,b.y+1):
		for x in range(a.x,b.x+1):
			cells.append(Vector2i(x,z))
	return cells

func update_water() -> void:
	for i in ponds.size():
		var pond: Dictionary=ponds[i]
		if edges[i][0]==pond.water: continue
		from_last=Vector2i.MAX
		for cell in edges[i][1]:
			city.set_point_solid(cell,occupied.has(cell))
		edges[i]=[pond.water,[]]
		if pond.water<=0: continue
		var center: Vector3=pond.shape.position
		var shore:=Geometry2D.offset_polygon(pond.outline,CLEAR,Geometry2D.JOIN_ROUND)
		if shore.is_empty(): continue
		for cell in area(center,6.):
			var v:=point(cell)-center
			if Geometry2D.is_point_in_polygon(Vector2(v.x,v.z),shore[0]):
				edges[i][1].append(cell)
				city.set_point_solid(cell)

func closest(p: Vector2) -> Vector2i:
	var center:=Vector2i((p/STEP).round()).max(BOUNDS.position).min(BOUNDS.end-Vector2i.ONE)
	if not city.is_point_solid(center): return center
	var best:=center
	var d:=INF
	for dxy in range(1,10):
		for dx in range(-dxy,dxy+1):
			for dy in range(-dxy,dxy+1):
				if maxi(absi(dx),absi(dy))!=dxy: continue
				var c:=center+Vector2i(dx,dy)
				if not BOUNDS.has_point(c) or city.is_point_solid(c): continue
				var score:=p.distance_squared_to(Vector2(c)*STEP)
				if score<d:
					d=score
					best=c
		if d<INF: return best
	return best

func clear_segment(a: Vector2,b: Vector2) -> bool:
	var steps:=ceili(a.distance_to(b)/(STEP*.44))
	for i in range(1,steps):
		var c:=Vector2i((a.lerp(b,float(i)/steps)/STEP).round())
		if not BOUNDS.has_point(c) or city.is_point_solid(c): return false
	return true

func point_towards(q: Vector3,goal: Vector3) -> Dictionary:
	update_water()
	var a:=Vector2(q.x,q.z)
	var b:=Vector2(goal.x,goal.z)
	var src:=closest(a)
	var dst:=closest(b)
	if src!=from_last or dst!=to_last:
		cached=city.get_point_path(src,dst)
		from_last=src
		to_last=dst
	if cached.is_empty() or (cached.size()<3 and a.distance_to(b)<.78):
		return {"target":goal,"length":q.distance_to(goal)}
	var index:=mini(cached.size()-1,22)
	while index>1 and not clear_segment(a,cached[index]): index-=1
	var attract:=cached[index]
	var distance:=a.distance_to(attract)
	for i in range(index+1,cached.size()): distance+=cached[i].distance_to(cached[i-1])
	return {"target":Vector3(attract.x,0,attract.y),"length":distance}
