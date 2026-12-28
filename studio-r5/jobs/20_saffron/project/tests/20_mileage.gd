extends RefCounted
## 只接收走完步进的路段。原始编号与坐标无关，反向、同段换名均不加里程。
var catalog := {}
var seen := {}
var bins := {}
var totals := {}
var traversals := 0
var repeated := 0
var missing := 0
var single := 0
var measured := 0.0
var lower := 0.0

func _ordered(a: Vector3,b: Vector3) -> bool:
	return a.x<b.x or (a.x==b.x and (a.z<b.z or (a.z==b.z and a.y<b.y)))

func _key(a: Vector3,b: Vector3) -> String:
	var pairs := [a,b] if _ordered(a,b) else [b,a]
	var p := Vector3i((pairs[0]*1000.0).round())
	var q := Vector3i((pairs[1]*1000.0).round())
	return str(p)+"/"+str(q)

func setup(area) -> void:
	for key in area.index.routes:
		var lane: Dictionary = area.index.routes[key]
		totals[key] = 0.0
		# 关门前最后 16 米及全部城内连线、会口补线不入账。
		for i in range(1,lane.points.size()-(2 if lane.gate!="" else 0)):
			var a: Vector3 = area.island(lane.points[i-1])
			var b: Vector3 = area.island(lane.points[i])
			catalog[_key(a,b)] = key

func add(a: Vector3,b: Vector3,metres: float) -> void:
	var key := _key(a,b)
	if not catalog.has(key):
		return
	traversals += 1
	var direction := 1 if _ordered(a,b) else 2
	if seen.has(key):
		repeated += 1
		seen[key][2] |= direction
		seen[key][3] = minf(metres,seen[key][3])
	else:
		seen[key] = [a,b,direction,minf(metres,a.distance_to(b))]

func _cut(x: float,xx: float,t: Array) -> void:
	if is_equal_approx(xx-x,0.0):
		return
	for k in range(floori(minf(x,xx))+1,ceili(maxf(x,xx))):
		t.append((k-x)/(xx-x))

func finish() -> void:
	missing = catalog.size()-seen.size()
	for key in seen:
		var pair: Array = seen[key]
		if pair[2]!=3:
			single += 1
			continue
		var a := Vector2(pair[0].x,pair[0].z)
		var b := Vector2(pair[1].x,pair[1].z)
		var length: float = pair[3]
		totals[catalog[key]] += length
		measured += length
		# 再做一次独立保守估计。按 XZ 每一米格线切开，每格只取一条最长弦。
		# 不相同的采样方向、切段、回头以及重叠楼层也不可能在一格内重复相加。
		var cuts := [0.0,1.0]
		_cut(a.x,b.x,cuts)
		_cut(a.y,b.y,cuts)
		cuts.sort()
		var span := minf(length,a.distance_to(b))
		for i in range(1,cuts.size()):
			var width: float = cuts[i]-cuts[i-1]
			if width<.000001:
				continue
			var mid := a.lerp(b,(cuts[i]+cuts[i-1])*.5)
			var cell := Vector2i(mid.floor())
			bins[cell] = maxf(bins.get(cell,0.0),span*width)
	for amount in bins.values():
		lower += amount
