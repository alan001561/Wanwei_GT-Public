extends RefCounted
## 把配方、路书和手札转换为演示层的中文提示。所有操作仍需在实际工位复核。
const Salt = preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
const Surface = preload("res://districts/glass_deep/26_saltchime/26_surface.gd")
const Streets = preload("res://demo/26_streets.gd")
const DEST := ["跟着一餐","归程石","东 · 海眼","北 · 风井","南 · 煨云","自由行"]
const GOALS := ["","hub","D26_27","D21_26","D26_31",""]
var region: Node3D
var routes := []
var destinations := {}
var sites := {}
var graph := {}
var streets:=Streets.new()
var banks:={}
var path_cells:={}

func path_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/48.),floori(p.z/48.))

func setup(module: Node3D) -> void:
	region=module
	for item in region.layout.sites:
		sites[item.kind+str(int(item.i))] = Surface.vec(item.p)
	for room in region.layout.rooms:
		sites[room.kind+"0"]=Surface.vec(room.approach[-1])
	for pond in region.layout.pools:
		sites["pool"+str(int(pond.i))]=Surface.vec(pond.stop)
	sites.draw0=Vector3(-7.,0.,1.1)
	streets.setup(region.art.terrain)
	for path in region.layout.paths:
		var line := PackedVector3Array()
		var distances := PackedFloat32Array([0.])
		var total := 0.
		for q in path.points:
			var p := Surface.vec(q)
			if line.size()>0:
				total+=p.distance_to(line[-1])
				distances.append(total)
			line.append(p)
		var a: String = path.from
		var b: String = path.to
		routes.append({"a":a,"b":b,"line":line,"dist":distances,"length":total,"path":path})
		if a=="hub": banks[b]=line[-1]
		for i in range(line.size()-1):
			var cell:=path_cell(line[i])
			if not path_cells.has(cell): path_cells[cell]=[]
			path_cells[cell].append(Vector2i(routes.size()-1,i))
		if not graph.has(a): graph[a]={}
		if not graph.has(b): graph[b]={}
		graph[a][b]=total
		graph[b][a]=total
	for goal in GOALS:
		if goal.is_empty(): continue
		var scores := {goal:0.}
		var via := {}
		var queue := [goal]
		while not queue.is_empty():
			var here: String = queue.pop_front()
			for next in graph[here]:
				var cost: float = scores[here]+graph[here][next]
				if cost < scores.get(next,INF):
					scores[next]=cost
					via[next]=here
					queue.append(next)
		destinations[goal] = [scores,via]

static func _row(title: String, verb: String, idx: int = 0) -> Array:
	return [title,verb,idx]

func choices(near: Dictionary) -> Array:
	if near.is_empty():
		return []
	var k: String = near.kind
	var s: Dictionary = region.workshop.s
	var i := int(near.i)
	var options := []
	match k:
		"draw":
			return [_row("接一桶浓卤" if s.pail<0 else "桶中已有卤","draw")]
		"pool":
			var pool: Dictionary = s.ponds[i]
			if not pool.cut: return [_row("疏通木闸  ·  开池","cut",i)]
			if not pool.load: return [_row("倒入浓卤" if s.pail>=0 else "需先接一桶浓卤","pour",i)]
			if pool.age>=Salt.END: return [_row("刮取三撮原晶","rake",i)]
			return [_row("舀回浓卤","reverse",i)]
		"stove":
			if not s.built: return [_row("清灶支锅","build")]
			if s.pan>=0:
				if s.pan==Salt.END and s.roast==0:
					if Salt.inventory(s)+3>Salt.BINS and s.raw>=3:
						return [_row("收盐续焙  ·  文火大粒","relay",0),_row("收盐续焙  ·  旺火细雪","relay",1)]
					return [_row("收起%s盐"%Salt.SALT[s.heat],"lift")]
				return [_row("转旺火" if s.heat==0 else "转文火","turn")]
			if s.raw>=3:
				options.append(_row("焙原晶  ·  文火大粒","cook",0))
				options.append(_row("焙原晶  ·  旺火细雪","cook",1))
			if s.pail>=0:
				options.append(_row("煎浓卤  ·  文火大粒","boil",0))
				options.append(_row("煎浓卤  ·  旺火细雪","boil",1))
			if options.is_empty(): options.append(_row("先带原晶或一桶浓卤来","cook",0))
		"pick":
			return [_row("挑一只霜瓜","pick",0),_row("择一颗青梅","pick",1)]
		"pickle":
			for j in 4:
				var grain := floori(j/2.)
				if s.salt[grain] and s.fruit[j%2]:
					options.append(_row(Salt.SALT[grain]+" + "+Salt.FRUIT[j%2]+"  ·  "+Salt.FOODS[j],"pickle",j))
			if options.is_empty(): options.append(_row("还需一撮盐和瓜或梅","pickle",0))
		"serve":
			for j in 4:
				if s.food[j]:
					options.append(_row("摆上 "+Salt.FOODS[j]+"  × "+str(s.food[j]),"serve",j))
			if options.is_empty(): options.append(_row("看看今日的席面","book"))
		"story":
			return [_row("重读" if s.seen & (1<<i) else "拾起一段旧事","read",i)]
		"rest": return [_row("换一盏灯  ·  "+("入夜" if region.night<.5 else "天明"),"night"),_row("记下旅程","save")]
		"map": return [_row("查看盐路与工位","map")]
		"chime": return [_row("敲响镇潮铃","chime")]
		"gate": return [_row("循盐灯回到归程石","home"),_row("在本侧记下旅程","save")]
		"return": return [_row("保存并结束本地旅程","finish"),_row("保存，继续逛逛","save"),_row("看一眼路书","map")]
	return options

func progress(near: Dictionary) -> String:
	if near.is_empty(): return ""
	var s: Dictionary = region.workshop.s
	if near.kind=="pool":
		var pond: Dictionary = s.ponds[int(near.i)]
		var stage := Salt.stage(pond)
		if pond.load and pond.age<Salt.END:
			return "%s  ·  余水 %d 盏  ·  约 %d 秒起晶" % [stage,Salt.water(pond.age),ceili((Salt.END-pond.age)*.25)]
		if pond.mark>0 and not pond.load:
			return "干池  ·  旧水线 %d 盏  ·  已收 %d 回" % [pond.mark,pond.yield]
		return stage
	if near.kind=="stove" and s.pan>=0:
		var ticks: int = s.roast if s.roast>0 else Salt.END-s.pan
		var rate := 2 if s.heat==0 else 4
		return "%s  ·  %s" % ["文火" if s.heat==0 else "旺火","起晶了" if ticks==0 else "约 %d 秒"%ceili(ticks*.25/rate)]
	if near.kind=="gate":
		return near.id+"  ·  独立旅程的尽头"
	return ""

func task(q: Vector3 = Vector3.ZERO) -> Array:
	var s: Dictionary = region.workshop.s
	if Salt.total(s.food)>0:
		return ["路口摊 · 与人分一碗",sites.serve0]
	if s.pail>=0:
		var best:=-1
		var cost:=INF
		for i in s.ponds.size():
			if s.ponds[i].load: continue
			var d:=q.distance_to(sites["pool"+str(i)])+(0. if s.ponds[i].cut else 2.)
			if d<cost:
				cost=d
				best=i
		if best>=0:
			return [Salt.POOL_NAMES[best]+"池 · "+("倒入浓卤" if s.ponds[best].cut else "开池晒盐"),sites["pool"+str(best)]]
		if s.pan<0: return ["听火亭 · 直接煎卤",sites.stove0]
	# 一碗已上席就提示归途。玩家另接一桶或主动挑菜后，再把引路交回工序。
	if Salt.total(s.sold)>0 and Salt.total(s.fruit)==0 and s.pail<0 and s.pan<0 and s.raw==0:
		var active:=false
		for pond in s.ponds:
			if pond.load: active=true
		if not active: return ["一饭已齐 · 随时可归",Vector3(0.,0.,7.5)]
	if Salt.total(s.salt)>0:
		return ["封雪坊 · 配盐入瓮",sites.pickle0] if Salt.total(s.fruit)>0 else ["朝露棚 · 挑一味菜",sites.pick0]
	if s.raw>0 or s.pan>=0:
		return ["听火亭 · 调火收晶",sites.stove0]
	for i in s.ponds.size():
		var pond: Dictionary = s.ponds[i]
		if pond.load:
			var rest := ceili((Salt.END-pond.age)*.25)
			return [Salt.POOL_NAMES[i]+"池 · "+("收晶" if rest<=0 else "还有 %d 秒"%rest),sites["pool"+str(i)]]
	if Salt.total(s.sold)>0:
		return ["一饭已齐 · 随时可归",Vector3(0.,0.,7.5)]
	return ["滴雪泉 · 接一桶卤",sites.draw0]

func route_to(q: Vector3, goal: String) -> Dictionary:
	var scores: Dictionary = destinations[goal][0]
	var via: Dictionary = destinations[goal][1]
	var nearest:=INF
	var pick: Dictionary
	var idx:=0
	var along:=0.
	var proj:=Vector3.ZERO
	var cell:=path_cell(q)
	for dx in range(-1,2):
		for dz in range(-1,2):
			for pair in path_cells.get(cell+Vector2i(dx,dz),[]):
				var route: Dictionary=routes[pair.x]
				var i: int=pair.y
				var points: PackedVector3Array=route.line
				var foot:=Geometry3D.get_closest_point_to_segment(q,points[i],points[i+1])
				var d:=q.distance_squared_to(foot)
				if d<nearest:
					nearest=d
					pick=route
					idx=i
					proj=foot
					along=pick.dist[i]+foot.distance_to(points[i])
	if pick.is_empty(): return {"target":Vector3.ZERO,"length":q.length(),"road":"盐渡"}
	var onward: float = pick.length-along+scores[pick.b]
	var backward: float = along+scores[pick.a]
	var direction:=1 if onward<backward else -1
	if direction<0: idx+=1
	var target:=proj
	var node: String = pick.b if direction>0 else pick.a
	var count := 0
	while target.distance_to(q)<9. and count<80:
		count+=1
		idx+=direction
		if idx<0 or idx>=pick.line.size():
			if node==goal:
				break
			var next: String = via[node]
			for path in routes:
				if (path.a==node and path.b==next) or (path.b==node and path.a==next):
					pick=path
					direction=1 if path.a==node else -1
					idx=0 if direction>0 else pick.line.size()-1
					break
			node=next
		target=pick.line[idx]
	return {"target":target,"length":minf(backward,onward)+sqrt(nearest),"road":pick.path.name}

func pointer(p: Vector3, choice: int) -> Dictionary:
	var q: Vector3 = p-region.HOME
	if choice==5:
		return {}
	var home := Vector3(0,0,7.5)
	var central := q.x>=-60. and q.x<=58. and q.z>=-56. and q.z<=46. and absf(q.y)<1.
	if central:
		if choice in [0,1]:
			var pair := task(q) if choice==0 else ["归程石",home]
			var local:=streets.point_towards(q,pair[1])
			local.target+=region.HOME
			local.name=pair[0]
			local.road="盐渡"
			return local
		var to: String=GOALS[choice]
		var bank: String=destinations[to][1].hub
		if q.distance_to(banks[bank])>1.35:
			var local:=streets.point_towards(q,banks[bank])
			local.target+=region.HOME
			local.name=DEST[choice]
			local.road="盐渡"
			local.length+=destinations[to][0][bank]
			return local
	var goal: String = GOALS[maxi(1,choice)]
	var r := route_to(q,goal)
	r.target+=region.HOME
	r.name=DEST[maxi(1,choice)]
	return r
