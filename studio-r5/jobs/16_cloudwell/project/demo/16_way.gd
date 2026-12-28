extends RefCounted

const Plan = preload("res://districts/glass_deep/16_cloudwell/16_plan.gd")
const Water = preload("res://districts/glass_deep/16_cloudwell/16_water.gd")
var graph := AStar3D.new()
var ids := {}
var known_start := -1
var known_end := -1
var path := PackedVector3Array()
var remaining := PackedFloat32Array()

func _init() -> void:
	# 连接点保留高度。桥面和洗脚滩在平面上重叠，但不直接连边。
	for name in Plan.ROADS:
		var line: Array = Plan.ROADS[name].duplicate()
		if name == "main":
			line.insert(1,Vector3(0,0,-9))
		if name == "south":
			line.insert(1,Plan.BACK)
		if name in ["east","south"]:
			var gate: Array = Plan.GATES["D16_17" if name=="east" else "D16_21"]
			line.append(gate[0]-gate[1]*11)
		var last := point(line[0])
		for i in range(1,line.size()):
			var a: Vector3 = line[i-1]
			var b: Vector3 = line[i]
			var splits := ceili(a.distance_to(b)/(5.0 if name in ["east","south","cut"] else 1.75))
			for j in range(1,splits+1):
				var to := point(b if j==splits else a.lerp(b,float(j)/splits))
				if last!=to:
					graph.connect_points(last,to)
				last=to

func point(p: Vector3) -> int:
	if not ids.has(p):
		ids[p]=ids.size()
		graph.add_point(ids[p],p)
	return ids[p]

func destination(w: RefCounted, home: bool) -> Dictionary:
	if home or w.meal==Water.Meal.SHARED:
		return {"title":"回井台落笔","goal":Plan.BACK,"id":"16_cloudwell/return"}
	if w.meal==Water.Meal.CARRIED:
		return {"title":"捧饭回歇肩席","goal":Plan.PLACES[0],"id":"16_cloudwell/story/01"}
	if w.grain>0 or w.meal>0:
		var text := "井底添谷开蒸"
		if w.meal==Water.Meal.COOKING:
			text = "候饭　%.1f 秒"%((Water.COOK_TIME-w.steam_ms)*.001)
		elif w.meal==Water.Meal.DONE:
			text = "揭盖取饭"
		return {"title":text,"goal":Plan.PLACES[4],"id":"16_cloudwell/story/05"}
	if w.joined:
		return {"title":"割一束云谷" if w.wet[0]==1000 else "到头田看水","goal":Plan.FIELDS[0].interaction,"id":"16_cloudwell/field/00"}
	return {"title":"循水声接竹槽","goal":Plan.STORIES[0][1],"id":"16_cloudwell/story/00"}

func next(p_island: Vector3, w: RefCounted, home: bool) -> Dictionary:
	var result := destination(w,home)
	var here := p_island-Plan.SPAWN
	var goal: Vector3 = result.goal
	var source := graph.get_closest_point(here)
	var target := graph.get_closest_point(goal)
	if source!=known_start or target!=known_end:
		known_start=source
		known_end=target
		path=graph.get_point_path(source,target)
		if not path.is_empty() and path[-1].distance_to(goal)>.04:
			path.append(goal)
		remaining.resize(path.size())
		if not path.is_empty():
			remaining[-1]=0
		for i in range(path.size()-2,-1,-1):
			remaining[i]=remaining[i+1]+path[i].distance_to(path[i+1])
	result.route=path
	result.goal=goal+Plan.SPAWN
	result.p=result.goal
	result.distance=goal.distance_to(here)
	if path.is_empty() or result.distance<2.15:
		return result
	# 指向沿路前方约三米的点，小角度误差不会令提示在两个节点间翻转。
	var next_idx := 0
	while next_idx+1<path.size() and here.distance_to(path[next_idx])<3.14:
		next_idx+=1
	result.p=path[next_idx]+Plan.SPAWN
	result.distance=here.distance_to(path[next_idx])+remaining[next_idx]
	return result
