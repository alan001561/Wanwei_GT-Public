extends SceneTree

const REGION = preload("res://districts/glass_deep/23_hearth/module.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
var r
var failed := 0

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	r = REGION.instantiate()
	root.add_child(r)
	r.replay_lock = true
	await physics_frame
	await physics_frame
	if not r.initialized or not r.gallery.bad_groups.is_empty():
		print("23 初始化失败 ",r.last_error,r.gallery.bad_groups)
		quit(1)
		return
	print("23 已实例化 | 静态批 ", r.gallery.scenery.size(), " | 面 ",r.gallery.tris," | 地板 ",r.walker.triangles," | 遮挡体 ",r.walker.occluders)
	for e in r.atlas.links:
		var bad := false
		var points: Array = e[2]
		var distance := 0.0
		for i in range(1,points.size()):
			var a := Walk.vec(points[i-1])
			var b := Walk.vec(points[i])
			var d := a.distance_to(b)
			distance += d
			var n := maxi(1,ceili(d/.225))
			for step in range(n+1):
				var p := a.lerp(b,float(step)/n)
				var y: float = r.floor_height(p)
				if r.blocked(p) or absf(p.y-y) > .035:
					if not bad:
						print("23 路障 ",e[0]," / ",p," y=",y," 物件=",r.walker.obstruction(p))
						failed += 1
					bad = true
		if not bad:
			print("23 净空 ",e[0]," ",snappedf(distance,.01)," 米")
	for p in [Vector3(-32,-228,116),Vector3(33,-218,32),Vector3(33,-228,32),Vector3(65,-208,-33),Vector3(65,-228,-33),Vector3(146,-228,32)]:
		var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.75,p+Vector3.DOWN*2,1)
		var hit: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y-p.y)>.01:
			failed += 1
			print("23 物理面异常 ",p," ",hit)
		else:
			print("23 物理面 ",p," -> ",hit.position," 法线 ",hit.normal)
	for site in r.atlas.sites:
		var p := Walk.vec(site.position)
		if r.blocked(p):
			print("23 交互靠位被阻 ",site.id," ",p," ",r.walker.obstruction(p))
			failed += 1
	print("23 路网轻检问题数 ",failed)
	r.queue_free()
	await process_frame
	quit(1 if failed else 0)
