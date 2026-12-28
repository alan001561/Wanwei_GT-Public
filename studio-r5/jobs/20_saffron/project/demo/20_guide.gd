extends RefCounted
## 路标沿真实走廊连接。只给方向，不移动玩家或改变区域权限。
var graph := AStar3D.new()
var ids := {}
var pins := {}
var area
var mode := 0
var modes := ["随香走","归灯台","西关","南关","高处晾廊","染坊暗街","换铺","自在漫游"]
var label := ""
var path := PackedVector3Array()
var destination := Vector3.ZERO
var next := Vector3.ZERO
var length := 0.0
var target := ""
var trails = preload("20_trails.gd").new()
var shop := -1
var post := -1

func point(p: Vector3) -> int:
	var key := Vector3i(((p-area.ORIGIN)*100.0).round())
	if not ids.has(key):
		var i := ids.size()
		ids[key] = i
		graph.add_point(i,p)
	return ids[key]

func route(points: Array, local: bool=true) -> void:
	var prev := -1
	for element in points:
		var pos: Vector3 = area.island(element) if local else element
		if prev>=0:
			var first := graph.get_point_position(prev)
			var n := maxi(1,ceili(first.distance_to(pos)/7.0))
			for j in range(1,n+1):
				var i := point(first.lerp(pos,j/float(n)))
				if prev!=i and not graph.are_points_connected(prev,i):
					graph.connect_points(prev,i)
				prev = i
		else:
			prev = point(pos)

func setup(module) -> void:
	area = module
	trails.setup(area)
	for key in trails.walks:
		route(trails.walks[key])
	for tag in area.index.routes:
		var lane: Dictionary = area.index.routes[tag]
		if lane.gate!="":
			var name: String = "20_saffron_end_"+lane.gate
			var mark: Vector3 = area.sites[name].stand
			pins[name] = point(mark)
		route(trails.links[tag])
	for lane in [
		[[-52.53,0,28.74],[-48,0,26],[-48,0,23]],
		[[52.53,0,28.74],[48,0,26],[48,0,23]],
		[[-48,9,-25.62],[-47.96,9,-26]],
		[[-48,9,-25.62],[-15.42,9,-25.62],[15.42,9,-25.62],[48,9,-25.62]],
		[[0,-10,17],[0,-10,66]],
		[[0,-10,17],[0,-10,-8],[-10.45,-10,-9.28]],
		[[0,0,0],[0,0,7.6]],
		[[0,0,0],[3.2,0,-4.23],[10,0,-6.33]],
		[[0,0,-4.71],[0,0,-20.94]],
		[[0,-10,-8],[0,-10,-20.94]],
		[[-52.53,0,-44],[-61,0,-44]],
		[[52.53,0,-44],[61,0,-44],[61,0,-40],[61,-10,10],[61,-10,13],[51,-10,13],[32,-10,15],[27,-10,12.36],[14,-10,12.36],[0,-10,17]]
	]:
		route(lane)
	# 逐户把拱下的街心、门槛和案前连起来，避免最近点引导隔墙或隔楼取物。
	for side in [-1,1]:
		for height in [0,-10]:
			route([[0,height,-20.94],[5.5*side,height,-20.94],[16.5*side,height,-20.94],[27.5*side,height,-20.94],[38.5*side,height,-20.94]])
		route([[27.5*side,0,-20.94],[28.36*side,0,-12],[28.36*side,0,-.39],[28.36*side,0,11.22],[28.36*side,0,22.83],[23*side,0,28.74]])
		route([[19.4*side,0,0],[28.36*side,0,-.39]])
	for house in area.index.houses:
		var id: String = house.id.replace("_house_","_story_")
		var outside: Vector3 = area.island(house.outer)
		var hall := outside
		if house.level!="坡市":
			hall.z = area.ORIGIN.z-20.94
		var shop_lane := [hall,outside,area.island(house.door),area.sites[id].stand]
		route(shop_lane,false)
		pins[id] = point(area.sites[id].stand)
	for f in area.sites.values():
		if f.kind in ["story","end"]:
			continue
		var closest := graph.get_closest_point(f.stand)
		if f.kind=="post":
			closest = point(area.island(area.index.routes[f.road].points[int(f.step)]))
		pins[f.id] = point(f.stand)
		if closest!=pins[f.id]:
			route([graph.get_point_position(closest),f.stand],false)

func objective() -> String:
	var d: Dictionary = area.ledger.data
	if shop>=0:
		return "story_"+str(shop)
	if post>=0:
		return "post_"+str(post)
	if mode>0:
		return ["","return","end_D19_20","end_D20_25","dry_1","dry_3","trade",""][mode]
	if area.ledger.count()>0:
		return "taste"
	if d.perfect>0:
		return "return"
	if d.powder>0:
		return "blend"
	if d.dried>0:
		return "mill"
	for k in 4:
		if d.racks[k]>=0:
			return "dry_%d" % k
	if d.fresh>0:
		return "dry_0"
	return "harvest"

func cycle() -> void:
	if shop>=0 or post>=0 or trails.selected>=0:
		set_mode(0)
	else:
		set_mode((mode+1)%modes.size())

func set_mode(value: int) -> void:
	mode = value
	shop = -1
	post = -1
	trails.select(-1,Vector3.ZERO)

func visit(index: int) -> void:
	set_mode(0)
	shop = index

func find_post(index: int) -> void:
	set_mode(0)
	post = index

func cycle_trail(p: Vector3) -> void:
	shop = -1
	post = -1
	mode = 0
	trails.select((trails.selected+1)%trails.NAMES.size(),p)

func _follow(p: Vector3) -> void:
	trails.advance(p)
	target = "20_saffron_return"
	label = trails.NAMES[trails.selected]+" · 归灯"
	destination = area.sites[target].stand
	var first: Vector3 = trails.track[trails.cursor]
	path = trails.track.slice(trails.cursor)
	length = float(trails.remaining[trails.cursor])+p.distance_to(first)
	next = first
	if p.distance_to(first)>7.5:
		var back := graph.get_point_path(graph.get_closest_point(p),graph.get_closest_point(first))
		if not back.is_empty():
			back.append_array(path)
			path = back
			length = 0
			var last := p
			for at in path:
				length += last.distance_to(at)
				last = at
			next = path[1] if path.size()>1 and p.distance_to(path[0])<1.42 else path[0]
			label = "回接 · "+trails.NAMES[trails.selected]

func update(p: Vector3) -> void:
	if trails.selected>=0:
		_follow(p)
		return
	var suffix := objective()
	target = "" if suffix.is_empty() else "20_saffron_"+suffix
	path.clear()
	length = 0.0
	if target.is_empty():
		label = "自在漫游"
		next = p
		return
	var entry: Dictionary = area.sites[target]
	label = entry.title
	destination = entry.stand
	if entry.kind=="dry":
		var time: float = area.ledger.data.racks[int(entry.rack)]
		if time>0:
			label += "  %.1f 秒" % time
		elif time==0:
			label += " · 收筛"
	if suffix=="return" and mode==0:
		label = "已合味 · 归灯或继续走访"
	var closest := graph.get_closest_point(p)
	path = graph.get_point_path(closest,pins[target])
	if path.is_empty():
		path.append(destination)
	next = path[0]
	if path.size()>1:
		var a := path[0]
		var b := path[1]
		if p.distance_to(a)<2.54 or (p-a).dot(b-a)>0:
			next = b
	var last := p
	for q in path:
		length += last.distance_to(q)
		last = q
	if p.distance_to(destination)<4.23:
		next = destination
		length = p.distance_to(destination)
