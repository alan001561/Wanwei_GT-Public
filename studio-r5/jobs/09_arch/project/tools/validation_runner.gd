extends SceneTree

const MODULE_SCENE := preload("res://districts/glass_tide/modules/09_arch/module.tscn")
const C := Vector3(10240, 0, 512)
var scene
var space: PhysicsDirectSpaceState3D
var failures := PackedStringArray()


func check(ok: bool, label: String) -> void:
	if not ok and not failures.has(label):
		failures.append(label)


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(C + a, C + b))


func clear_box(start: Vector3, end: Vector3, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, C + start)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.motion = end - start
	var sweep := space.cast_motion(query)
	return sweep.size() == 2 and sweep[0] == 1.0


func check_passage() -> void:
	var size := Vector3(36, 32, 20)
	var north := Vector3(0, 8, -86)
	var south := Vector3(0, 8, 86)
	check(clear_box(north, south, size), "北向南通航")
	check(clear_box(south, north, size), "南向北通航")
	check(not clear_box(north, south, Vector3(49, 32, 20)), "过宽船体应被岩壁拦截")
	check(not clear_box(north, south, Vector3(20, 66, 20)), "超高桅杆应被拱腹拦截")
	for x in [-49.5, -34.5]:
		var entry := Vector3(x, 1, -97)
		var berth := Vector3(x, 1, -71)
		check(clear_box(entry, berth, Vector3(10, 10, 19)), "泊位进港")
		check(clear_box(berth, entry, Vector3(10, 10, 19)), "泊位离港")
	for side in [-1, 1]:
		var hit := ray(Vector3(0, 6, 0), Vector3(side * 35, 6, 0))
		check(not hit.is_empty() and absf(hit.position.x - C.x) > 18, "岩壁在岛内坐标")
		check(scene.blocked(C + Vector3(side * 26, 6, 0)), "岩壁实体")
		for z in range(-82, 83, 2):
			for y in [-8, 0, 24]:
				check(not scene.blocked(C + Vector3(side * 18, y, z)), "净空边界")
	var soffit := ray(Vector3.ZERO, Vector3.UP * 50)
	if soffit.is_empty() or not is_equal_approx(soffit.position.y, 39.8):
		for x in [-0.25, 0.0, 0.25]:
			print("soffit x=", x, " ", ray(Vector3(x, 0, 0), Vector3(x, 50, 0)))
	check(not soffit.is_empty() and is_equal_approx(soffit.position.y, 39.8), "拱腹高度")
	check(scene.floor_height(C) == -INF, "拱下航道无虚构地面")
	check(scene.floor_height(C + Vector3.UP * 44) == 43.5, "拱上回廊脚点")
	check(ray(scene.VIEW, scene.TARGET).is_empty(), "机位无遮挡")


func _init() -> void:
	call_deferred("_run_validation")


func _run_validation() -> void:
	scene = MODULE_SCENE.instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	space = scene.get_world_3d().direct_space_state
	var ids := {}
	for entry in scene.anchors():
		check(entry.id.begins_with("09_arch_") and not ids.has(entry.id), "挂点 ID")
		ids[entry.id] = true
		check(entry.position is Vector3 and entry.kind != "", "挂点字段")
	check(ids.size() >= 20, "挂点不完整")
	check(scene.position == Vector3.ZERO, "模块根偏移")
	var triangle_count := 0
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		check(mesh.material_override != null, "材质 " + mesh.name)
		triangle_count += mesh.mesh.get_faces().size() / 3
		if mesh.name in ["WaterfallRibbons", "WaterfallSpray", "ShoalFoam"]:
			var margin := 4.2 if mesh.name == "WaterfallSpray" else 0.0
			for vertex in mesh.mesh.get_faces():
				check(absf(vertex.x) - margin > 18, "水效侵占航道")
	for low in [false, true]:
		scene.set_night(1.0 if low else 0.0)
		scene.set_low_detail(low)
		scene.set_focus(C + Vector3.RIGHT * (400 if low else 0))
		check(scene.water.spray.visible != low, "飞沫分级")
		for label in ["WhaleGate_ArchBand", "WharfTimber", "WaterfallRibbons", "RidgeWalk", "HarbourLights"]:
			check(scene.get_node("WhaleGate/" + label).is_visible_in_tree(), label + "远景丢失")
		check_passage()
	scene.set_focus(C)
	scene.set_low_detail(false)
	check(scene.water.spray.visible, "近景恢复")
	var route := [Vector3(-52, 1.5, -58), Vector3(-52, 1.5, -43)]
	for i in 4:
		var side := 1 if i % 2 == 0 else -1
		var z := -43 + 6 * i
		var y := 1.5 + 10.5 * i
		route.append(Vector3(-38 - 12 * side, y, z))
		route.append(Vector3(-38 + 12 * side, y + 10.5, z))
		route.append(Vector3(-38 + 14 * side, y + 10.5, z))
		route.append(Vector3(-38 + 14 * side, y + 10.5, z + 6))
	route.append(Vector3(-52, 43.5, 0))
	route.append(Vector3(50, 43.5, 0))
	var samples := 0
	for i in range(1, route.size()):
		var a: Vector3 = route[i - 1]
		var b: Vector3 = route[i]
		var n := ceili(a.distance_to(b) / 0.24)
		for j in n:
			var p := a.lerp(b, (j + 0.5) / n)
			var ground := ray(p + Vector3.UP * 2.0, p + Vector3.DOWN * 0.33)
			check(not ground.is_empty() and absf(ground.position.y - p.y) < 0.025, "物理步道段 %d" % i)
			check(absf(scene.floor_height(C + p) - p.y) < 0.025, "脚点段 %d" % i)
			samples += 1
	print("09_arch | anchors=%d triangles=%d route_samples=%d | view=%s look_at=%s" % [
		ids.size(), triangle_count, samples, C + scene.VIEW, C + scene.TARGET])
	if not failures.is_empty():
		printerr("09_arch FAIL ", failures)
		quit(2)
		return
	print("36m x [-8m,24m] both directions, wide/tall rejection, two berths, stairs, LOD: PASS")
	print("09_arch validation: PASS")
	quit()
