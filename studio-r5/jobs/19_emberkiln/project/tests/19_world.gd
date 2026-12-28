extends SceneTree

const Ground = preload("res://districts/glass_deep/19_emberkiln/19_ground.gd")
const Materials = preload("res://districts/glass_deep/19_emberkiln/19_materials.gd")
const Plan = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Edges = preload("19_edges.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var here := Node3D.new()
	root.add_child(here)
	var world := Ground.new(here,Materials.new())
	await physics_frame
	await physics_frame
	var issues: Array[String] = []
	for id in world.open:
		var faults := Edges.audit(world,id)
		print(id," 真实地坪和拱 · ",faults)
		issues.append_array(faults)
		var trace := Edges.deform(world,id)
		print(id," 故障注入 · ",trace)
		if trace.size()!=1 or not trace[0].contains("ΔY="):
			issues.append("故障未定位")
		issues.append_array(Edges.audit(world,id))
	for local in [Vector3.ZERO,Vector3(0,0,153),Vector3(0,-11,153),Vector3(0,-3.6,-46)]:
		var p: Vector3 = Plan.O+local
		var cast := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.0,p-Vector3.UP*2.0,1)
		var hit := here.get_world_3d().direct_space_state.intersect_ray(cast)
		print("位置 ",p," 查询 ",world.floor_height(p)," 物理 ",hit.get("position"))
		if hit.is_empty() or absf(hit.position.y-p.y)>0.001 or absf(world.floor_height(p)-p.y)>0.001:
			issues.append("层差 "+str(p))
	print("地面三角数 ",world.triangle_count," 横投影含交叉面积 ",world.area," 失败 ",issues)
	here.queue_free()
	await process_frame
	if issues.is_empty():
		print("19_WORLD_OK")
	quit(int(not issues.is_empty()))
