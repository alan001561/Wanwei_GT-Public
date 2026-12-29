extends RefCounted
## 路网仅提供指路点。玩家仍用物理行走，锚点和地址没有传送能力。
const TILE := 24.
var graph := AStar3D.new()
var keys := {}
var coords := {}
var lines: Array = []
var nearest_segments := {}
var drawings: Array = []
var branches := {}
var floors := {}
var walls := {}
var fences := {}
var interactive := {}

static func address(p: Vector3) -> Vector2i:
	if not p.is_finite() or p.x<6144 or p.x>=10240 or p.z < -10240 or p.z>=-6144 or p.y < -680 or p.y>=-96:
		return Vector2i(-1,-1)
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

static func page(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/TILE),floori(p.z/TILE))

func register(index: Dictionary, lo: Vector3, hi: Vector3, rec, margin := .01):
	var pad := Vector3(margin,0.,margin)
	var a := page(lo-pad)
	var b := page(hi+pad)
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var key := Vector2i(x,z)
			if not index.has(key):
				index[key]=[]
			index[key].append(rec)

func floor_face(a: Vector3,b: Vector3,c: Vector3):
	var u := Vector2(b.x-a.x,b.z-a.z)
	var v := Vector2(c.x-a.x,c.z-a.z)
	var det := u.cross(v)
	if absf(det)<.00001:
		return
	var entry := [a,Vector2(v.y,-v.x)/det,Vector2(-u.y,u.x)/det,b.y-a.y,c.y-a.y]
	register(floors,a.min(b).min(c),a.max(b).max(c),entry)

func local_height(p: Vector3) -> float:
	var best := -INF
	var gap := INF
	for f in floors.get(page(p),[]):
		var a: Vector3 = f[0]
		var xz := Vector2(p.x-a.x,p.z-a.z)
		var s := xz.dot(f[1])
		var t := xz.dot(f[2])
		if s<-.000012 or t<-.000012 or s+t>1.000012:
			continue
		var y: float = a.y+s*f[3]+t*f[4]
		var d := p.y-y
		if d<=5. and d>=-1.86 and absf(d)<gap:
			gap=absf(d)
			best=y
	return best

func obstacle(center: Vector3, inverse: Transform3D, half: Vector3, gate: String):
	var r := Vector3.ONE*(Vector2(half.x,half.z).length()+.34)
	register(walls,center-r,center+r,[inverse,half,gate])

func fence(a: Vector3,b: Vector3):
	register(fences,a.min(b),a.max(b),[a,b],.43)

func contact(p: Vector3, gate_open: Dictionary, r := .30) -> bool:
	var index := page(p)
	for rec in walls.get(index,[]):
		if rec[2]!="" and gate_open.get(rec[2],false):
			continue
		var local: Vector3 = rec[0]*p
		var half: Vector3 = rec[1]
		if local.y+1.72<=-half.y or local.y>=half.y:
			continue
		var x := maxf(0.,absf(local.x)-half.x)
		var z := maxf(0.,absf(local.z)-half.z)
		if x*x+z*z < r*r-.000001:
			return true
	for rec in fences.get(index,[]):
		var q := Geometry3D.get_closest_point_to_segment(p,rec[0],rec[1])
		if absf(p.y-q.y)<1.04 and Vector2(p.x-q.x,p.z-q.z).length_squared() < (r+.058)*(r+.058)-.000001:
			return true
	return false

func point(id: String,p: Vector3) -> int:
	if keys.has(id):
		return keys[id]
	var n := graph.get_available_point_id()
	graph.add_point(n,p)
	keys[id] = n
	coords[id] = p
	return n

func record(id: String, p: Vector3, kitchen := -1, slot := -1):
	register(interactive,p,p,[id,p,kitchen,slot],2.86)

func link(a: int,b: int):
	if a==b or graph.are_points_connected(a,b):
		return
	graph.connect_points(a,b)
	var p := graph.get_point_position(a)
	var q := graph.get_point_position(b)
	register(nearest_segments,p.min(q),p.max(q),[a,b,p,q],18.)

func build(layout: Dictionary,bank):
	for label in layout.points:
		point(label,bank.vec(layout.points[label]))
	for e in layout.edges:
		var list := PackedVector3Array()
		var prev: int = keys[e[1]]
		for j in e[3].size():
			var p: Vector3 = bank.vec(e[3][j])
			list.append(p)
			if j==0:
				continue
			var next: int = keys[e[2]] if j==e[3].size()-1 else point("p%d_%d"%[lines.size(),j],p)
			link(prev,next)
			prev=next
		lines.append([e[0],e[1],e[2],list,e[4]])
	for item in layout.waterways:
		var a := PackedVector2Array()
		for p in item[1]:
			a.append(Vector2(p[0],p[2]))
		drawings.append(a)
	for j in layout.kitchens.size():
		var k: Dictionary = layout.kitchens[j]
		var c: Vector3 = bank.vec(k.hub_pos)
		var local := [keys[k.hub]]
		# 前廊、两侧绕行线和反手操作的后廊。视线被桌脚、廊柱或岩檐截断时不添加捷径。
		var pass_points := [
			[0,-2],[0,-5.22],[-5.51,-5.21],[-9.1,-5.25],[-11.15,-5.2],
			[-9.19,-8.74],[-2.25,-8.84],[-9.22,-10.28],[-2.24,-10.23],
			[-5.7,-10.48],[-5.7,-8.06],[.81,-5.1],[.81,-13.3],[0,-17.3],
			[3.54,-5.375],[7.36,-5.375],[10.41,-5.375],[-5.08,-7.325],
			[-2.59,-5.27],[-3.12,-7.54],[-8.27,-7.64],[-8.92,-7.26],[.14,6.0],
			[-10.56,-10.28],[-10.56,-9.46],[-10.59,-12.78],[-11.98,-12.78],[-11.98,-7.04],
			[-5.70,-12.82],[-5.70,-11.80],[-1.41,-12.82]]
		for n in pass_points.size():
			var p := c+Vector3(pass_points[n][0],0,pass_points[n][1])
			if local_height(p)!=-INF and not contact(p,{},.354):
				local.append(point("hall%d_%d"%[j,n],p))
		for station in k.stations:
			var p: Vector3 = bank.vec(station.stand)
			local.append(point(k.hub+"_"+station.kind,p))
			record(station.kind,p,j)
		for t in range(j*2,j*2+2):
			var p: Vector3 = bank.vec(layout.stories[t].stand)
			local.append(point("story_"+str(t),p))
			record("story_"+str(t),p,j)
		for t in range(j*4,j*4+4):
			var p: Vector3 = bank.vec(layout.plates[t].stand)
			local.append(point("table_"+str(t),p))
			record("table",p,j,t)
		if j==0:
			local.append(point("return",Vector3(0,0,8)))
			local.append(point("Spawn",Vector3.ZERO))
			record("return",Vector3(0,0,8))
		for i in local.size():
			var p := graph.get_point_position(local[i])
			for j2 in i:
				var q := graph.get_point_position(local[j2])
				if clean_line(p,q,.347):
					link(local[i],local[j2])
		for id in local:
			assert(graph.get_point_connections(id).size()>0, "45 | 断开的院内点 "+str(graph.get_point_position(id)))
		branches[k.hub]=local
	for g in layout.gates:
		var p: Vector3 = bank.vec(g.terminal)
		var stand: Vector3 = p+bank.vec(g.inward)*1.36
		link(keys[g.id+"_16"],point(g.id+"_turn",stand))
		record(g.id,p)
	for ab in layout.stops:
		var q: Vector3 = bank.vec(ab[1])
		link(keys[ab[0]],point(ab[0]+"_rest",q))
		record("rest_"+ab[0],q)

func clean_line(p: Vector3,q: Vector3,radius:=.325) -> bool:
	var n := maxi(1,ceili(p.distance_to(q)/.162))
	for j in range(1,n):
		var test := p.lerp(q,float(j)/n)
		if contact(test,{},radius) or absf(local_height(test)-test.y)>.193:
			return false
	return true

func path_from(p: Vector3, goal: String) -> PackedVector3Array:
	var result := PackedVector3Array()
	if not keys.has(goal):
		return result
	var target: Vector3 = coords[goal]
	if p.distance_squared_to(target)<16.*16. and clean_line(p,target):
		result.append(target)
		return result
	var nearest := INF
	var best: Array = []
	var foot := Vector3.ZERO
	for item in nearest_segments.get(page(p),[]):
		var at := Geometry3D.get_closest_point_to_segment(p,item[2],item[3])
		var d := p.distance_squared_to(at)
		if d<nearest:
			best=item
			nearest=d
			foot=at
	if best.is_empty():
		return result
	var length := INF
	for side in [0,1]:
		var route := graph.get_point_path(best[side],keys[goal])
		if route.is_empty():
			continue
		var span := foot.distance_to(route[0])
		for j in range(1,route.size()):
			span+=route[j].distance_to(route[j-1])
		if span<length:
			length=span
			result=route
	if nearest>.63*.63:
		result.insert(0,foot)
	# 院内采用漏斗式可见性约简，门口保留一个转折，避免沿墙角擦过去。
	var far := 0
	for n in range(1,mini(result.size(),10)):
		if p.distance_to(result[n])>17.:
			break
		if clean_line(p,result[n],.354):
			far=n
	if far>0:
		result=result.slice(far)
	return result
