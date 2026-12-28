extends SceneTree

const L := preload("../districts/glass_tide/modules/10_abyss/reef_layout.gd")
const Scene := preload("../districts/glass_tide/modules/10_abyss/module.tscn")
const ORIGIN := Vector3(9482,0,10182)
const UP := Vector3.UP
var stage
var space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	call_deferred("_run")

func hash_bytes(bytes: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish().hex_encode()

func ground(p: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + UP*3.0,p - UP*22))
	return hit.position.y if hit else -INF

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := args[0]
	stage = Scene.instantiate()
	root.add_child(stage)
	await physics_frame
	await physics_frame
	space = stage.get_world_3d().direct_space_state
	var sig := {"layout":FileAccess.get_sha256("res://districts/glass_tide/modules/10_abyss/reef_layout.gd"),
		"anchors":hash_bytes(var_to_bytes(stage.anchors())), "routes":hash_bytes(var_to_bytes(L.ROUTES))}
	var meshes := {}
	for c in stage.get_children():
		if c is StaticBody3D:
			sig[str(c.name)] = hash_bytes(c.get_child(0).shape.get_faces().to_byte_array())
		if c is MeshInstance3D:
			meshes[str(c.name)] = c.mesh.surface_get_array_len(0)/3
	var db: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/anchors.json")).anchors
	var missing := []
	for a in stage.anchors():
		if not db.any(func(item): return item.id == a.id):
			missing.append(a.id)
	var heights := {}
	var ok := true
	for side in [-1,1]:
		var line := []
		var max_step := 0.0
		var previous := -1.67
		# 最低潮时脚下取海面下 1.05 m 或坡面。每 25 cm 横穿一次完整上岸段。
		for j in range(57):
			var p: Vector3 = ORIGIN + L.F * side * (7.5 + j*0.25) - L.R * 4.7
			var floor_y := ground(p)
			var feet := maxf(-1.67,floor_y)
			max_step = maxf(max_step,absf(feet - previous))
			previous = feet
			if j%4 == 0:
				line.append(snappedf(floor_y,0.001))
		var height := ground(ORIGIN + L.F * side * 21.5)
		var miss := absf(previous - height)
		heights[str(side)] = {"bed_or_ramp_y":line,"top_gap":miss,"peak_step":max_step}
		print("方向 ",side," 末端落差 ",miss," m；25 cm 内最大落差 ",max_step," m")
		ok = ok and miss < 0.04 and max_step < 0.12
	var result := {"engine":Engine.get_version_info().string,"signature":sig,"meshes":meshes,
		"missing_in_table":missing,"shore":heights,"both_approaches":ok}
	var reset_dist := {}
	for id in ["tide_mouth","return_side_a","return_side_b","fold_wall","breath_02","upper_bridge"]:
		for item in stage.anchors():
			if item.id != "10_abyss_" + id:
				continue
			var foot: Vector3 = item.position
			var recovered: Vector3 = stage.recovery_position(foot)
			var horizontal := (recovered - foot) * Vector3(1,0,1)
			reset_dist[id] = snappedf(horizontal.length(),0.001)
	print("原地重进水平偏移（米） ",reset_dist)
	result["recovery_xz"] = reset_dist
	if phase == "after":
		var cases := []
		for pos in [L.PORT,L.MOUTH,L.AIR1,L.BEND,L.SIDE_A,L.AIR2,L.CROWN,L.AIR3,L.OUTLET,L.LOOKOUT]:
			var p: Vector3 = pos
			cases.append({"saved":[p.x,p.y,p.z],"expected":[p.x,p.y+0.12,p.z]})
		for side in [-1,1]:
			var water: Vector3 = ORIGIN + L.F*side*11.0 - L.R*8.0 - UP*0.9
			cases.append({"saved":[water.x,water.y,water.z],"expected":[9482,1.82,10182]})
		var slot := FileAccess.open(args[1].path_join("isolated_slot.json"),FileAccess.WRITE)
		slot.store_string(JSON.stringify(cases,"\t",true,true))
		slot.close()
	var out := FileAccess.open(args[1].path_join(phase+"_probe.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(result,"\t"))
	out.close()
	print("挂点表缺项 ",missing," 三角面 ",meshes)
	if phase == "before":
		print("岸坡对照完成 改前")
		quit(0 if not ok and heights["-1"].top_gap > 3.0 and heights["1"].top_gap > 3.0 else 1)
		return
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1].path_join("before_probe.json")))
	for key in baseline.signature:
		if sig.get(key) != baseline.signature[key]:
			print("原碰撞、挂点或地表变更 ",key)
			ok = false
	print("岸坡对照完成 改后")
	quit(0 if ok and missing.is_empty() else 1)
