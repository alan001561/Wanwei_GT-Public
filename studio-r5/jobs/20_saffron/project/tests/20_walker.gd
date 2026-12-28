extends RefCounted

const MOVER = preload("res://demo/20_motion.gd")
var area
var body
var failures := []
var metres := 0.0
var steps := 0
var worst_y := 0.0
var report := {}
var worst_floor := 0.0
var rays := 0
var _ray := PhysicsRayQueryParameters3D.new()

func setup(module, parent: Node) -> void:
	area = module
	body = MOVER.new()
	body.setup(area,area.ORIGIN)
	parent.add_child(body)
	_ray.collision_mask = 1
	_ray.hit_back_faces = true

func start(p: Vector3) -> void:
	body.position = p
	body.last_safe = p

func line(name: String, points: Array, fresh: bool=true, stride: float=.27, sample_ray: bool=true) -> bool:
	if fresh:
		start(points[0])
	elif body.position.distance_to(points[0])>.03:
		failures.append([name,"断点",body.position,points[0]])
		return false
	var before: float = body.travelled
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	for i in range(1,points.size()):
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var n := maxi(1,ceili(a.distance_to(b)/stride))
		for j in range(1,n+1):
			var wanted := a.lerp(b,j/float(n))
			var dif: Vector3 = wanted-body.position
			if not body.walk_step(Vector2(dif.x,dif.z)):
				failures.append([name,i,j,body.blocked_by,"当前",body.position-area.ORIGIN,"目标",wanted-area.ORIGIN])
				return false
			steps += 1
			var dy := absf(body.position.y-wanted.y)
			worst_y = maxf(worst_y,dy)
			if dy>.049:
				failures.append([name,"偏离目标层",body.position-area.ORIGIN,dy])
				return false
			if sample_ray and (j==n or steps%12==0):
				_ray.from = body.position+Vector3.UP*.58
				_ray.to = body.position-Vector3.UP*.43
				var hit := space.intersect_ray(_ray)
				rays += 1
				if hit.is_empty() or absf(hit.position.y-body.position.y)>.039:
					failures.append([name,"射线地面不符",body.position-area.ORIGIN,hit.get("position",null)])
					# 仅在失败时取相邻 2 毫米的诊断点。不能以相邻点补过正中射线。
					var diagnostics := []
					for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
						var q: Vector3 = body.position+side*.002
						_ray.from = q+Vector3.UP*.58
						_ray.to = q-Vector3.UP*.43
						var other := space.intersect_ray(_ray)
						diagnostics.append(null if other.is_empty() else other.position.y-area.ORIGIN.y)
					print("地面复核 · 岛内 (%.9f, %.9f, %.9f)，东、西、北、南各移 2 毫米的相对高 " % [body.position.x,body.position.y,body.position.z],diagnostics)
					return false
				worst_floor = maxf(worst_floor,absf(hit.position.y-body.position.y))
	var distance: float = body.travelled-before
	metres += distance
	report[name] = snappedf(distance,.001)
	return true

func world(list: Array) -> Array:
	var result := []
	for p in list:
		result.append(area.island(p))
	return result

func inside() -> void:
	for key in area.index.walks:
		var arr := world(area.index.walks[key])
		if line(key,arr,true,.155):
			arr.reverse()
			line(key+"_back",arr,false,.155)
	for house in area.index.houses:
		var arr := world([house.outer,house.door,house.center,house.door,house.outer])
		line(house.name,arr,true,.126)

func outer() -> float:
	var distance := 0.0
	for name in area.index.routes:
		var route = area.index.routes[name]
		var points := world(route.points)
		if route.gate!="":
			points.pop_back()
			points.pop_back()
			points.append(area.sites["20_saffron_end_"+route.gate].stand)
		if line(name,points):
			distance += report[name]
			points.reverse()
			line(name+"_back",points,false)
	return distance
