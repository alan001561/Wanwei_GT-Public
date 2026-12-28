extends SceneTree

const Ground = preload("res://districts/glass_deep/18_snowcell/18_ground.gd")
const Assets = preload("res://districts/glass_deep/18_snowcell/18_mesh.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Assets.ART+"chart.json"))
	var body := StaticBody3D.new()
	root.add_child(body)
	var map := Ground.new()
	var art := Assets.new()
	var ok := map.build(data,body)
	var path := art.instance(body,"path")
	print("地层 %d 顶点，支承 %d 顶点，载入 %d 个网格表面" % [map.triangles.size(),map.backing.size(),art.surfaces_read])
	await physics_frame
	await physics_frame
	var state := root.world_3d.direct_space_state
	for p in [Vector3(0,-228,-4096),Vector3(0,-220,-4188),Vector3(0,-237,-4188),Vector3(160,-264,-2061),Vector3(-2035,-300,-3424),Vector3(2035,-252,-3680)]:
		var hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+Vector3.DOWN))
		var y := map.height(p)
		print("查询 ",p," 插值 ",y," 物理 ",hit.get("position")," 法线 ",hit.get("normal"))
		ok = ok and absf(p.y-y)<0.001 and hit.has("position") and absf(hit.position.y-p.y)<0.001
	ok = ok and path.mesh != null and art.issues.is_empty()
	for route in data.routes:
		var last := Ground.vec(route.p[0])
		var bad := 0
		for v in route.p:
			var next := Ground.vec(v)
			var ticks := maxi(1,ceili(last.distance_to(next)/0.25))
			for j in range(1,ticks+1):
				var eye := last.lerp(next,float(j)/ticks)
				if not map.walkable(eye) or absf(map.height(eye)-eye.y)>0.009:
					if bad < 2:
						print("异常 ",route.key," ",eye," 选层 ",map.height(eye)," 接触 ",map.solid_at(eye))
					bad += 1
			last = next
		ok = ok and bad == 0
		print(route.key," 误差或阻断点 ",bad)
	body.queue_free()
	await process_frame
	quit(0 if ok else 1)
