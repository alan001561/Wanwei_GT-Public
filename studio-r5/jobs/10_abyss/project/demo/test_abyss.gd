extends SceneTree

const L := preload("../districts/glass_tide/modules/10_abyss/reef_layout.gd")
const Scene := preload("../districts/glass_tide/modules/10_abyss/module.tscn")
const UP := Vector3.UP
var stage
var space: PhysicsDirectSpaceState3D
var fails := {}
var samples := 0
var body_query := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String, p := Vector3.ZERO) -> void:
	if not value:
		if not fails.has(label):
			print("FAIL ", label, " @ ", p)
		fails[label] = fails.get(label, 0) + 1


func ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.hit_back_faces = true
	return space.intersect_ray(q)


func _run() -> void:
	stage = Scene.instantiate()
	root.add_child(stage)
	await physics_frame
	await physics_frame
	space = stage.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.42
	body_query.shape = capsule
	check(stage.position == Vector3.ZERO, "模块原点")
	var ids := {}
	for a in stage.anchors():
		check(a.id.begins_with("10_abyss_") and not ids.has(a.id), "挂点冲突")
		ids[a.id] = true
		if a.kind == "water_gate":
			check(stage.floor_height(a.position) == -INF and not stage.blocked(a.position), "净空")
		if a.kind in ["breath_platform","supply_platform","reef_corridor","fishing_hut",
				"salt_crystal_court","return_side_path","deep_abyss_lookout","bridge_deck","teammate_rescue"]:
			check(absf(stage.floor_height(a.position) - a.position.y) < 0.08, "挂点高度 " + a.id, a.position)
			check(not stage.blocked(a.position + UP), "挂点堵塞 " + a.id, a.position)
	for p in [L.CROWN, L.AIR2]:
		var hit := ray(p + UP * 0.6, p - UP)
		check(not hit.is_empty() and absf(hit.position.y - p.y) < 0.01, "桥洞物理分层", p)
		check(stage.blocked(p - UP * 0.3) and not stage.blocked(p + UP), "上下实体", p)
		var safe: Vector3 = stage.recovery_position(p + L.F * 3.0)
		check(absf(safe.y - p.y - 0.12) < 0.02 and not stage.blocked(safe), "恢复选层", p)
	var roof := ray(L.AIR2 + UP * 2.2, L.CROWN)
	check(not roof.is_empty() and roof.position.y > 9 and roof.position.y < 14, "相机上探")
	if roof:
		print("桥下 / 拱腹 / 桥面  ", stage.floor_height(L.AIR2), " / ", roof.position.y, " / ", stage.floor_height(L.CROWN))
		check(stage.blocked(roof.position + UP * 0.2) and not stage.blocked(roof.position - UP * 0.3), "拱腹内外")
	for view in L.VIEWS:
		var hit := ray(view[0], view[1])
		check(hit.is_empty(), "观景遮挡 " + str(view[0]), hit.get("position", Vector3.ZERO))
	stage.set_focus(L.AIR2)
	stage.set_low_detail(true)
	stage.set_night(1)
	check(stage.get_node("GuideLanterns").visible and stage.get_node("CrownSalt").visible
		and not stage.get_node("SaltChips").visible and stage.get_node("TideMarks").visible, "低配引导")
	for minute in [0, 64, 96]:
		stage.set_tide_minute(minute)
		var y: float = stage.get_node("Channel").position.y
		check(absf(y - float({0:-0.62,64:0.0,96:0.48}[minute])) < 0.001, "潮位输入")
		for i in range(-24, 25):
			var water := L.AIR2 - L.R * 8.0 + L.F * i
			water.y = y
			check(ray(water + UP * 0.75, water - UP * 1.25).is_empty() and not stage.blocked(water), "水槽障碍", water)
		for route_index in L.ROUTES.size():
			for reverse in [false,true]:
				var route: Array = L.ROUTES[route_index].duplicate()
				if reverse:
					route.reverse()
				trace_route(route, str(route_index), y)
		stage.set_low_detail(false)
		stage.set_night(0.0)
	print("挂点 ", ids.size(), " 路线采样 ", samples, " 异常 ", fails)
	quit(0 if fails.is_empty() else 1)


func trace_route(route: Array, label: String, tide: float) -> void:
	for i in range(route.size() - 1):
		var a: Vector3 = route[i]
		var b: Vector3 = route[i + 1]
		var count := ceili(a.distance_to(b) / 1.75)
		var prev := a + UP
		for j in range(count + 1):
			var p := a.lerp(b, float(j) / count)
			var h: float = stage.floor_height(p)
			var hit := ray(p + UP * 0.4, p - UP * 0.5)
			check(absf(h - p.y) < 0.32 and h > tide + 0.9, label + " 踏面高度", p)
			check(not hit.is_empty() and absf(hit.position.y - h) < 0.025, label + " 碰撞对照", p)
			check(not stage.blocked(p + UP), label + " 身体净空", p)
			if j > 0:
				body_query.transform = Transform3D(Basis.IDENTITY, prev + UP * 0.08)
				body_query.motion = p + UP - prev
				var motion := space.cast_motion(body_query)
				check(motion[0] >= 0.999, label + " 胶囊扫掠", p)
			var obstacle := ray(p + UP * 0.43, p + UP * 2.5)
			if obstacle:
				check(false, label + " 垂直净空 " + str(obstacle.collider.name), p)
			if j:
				check(ray(prev, p + UP).is_empty(), label + " 穿墙", p)
			prev = p + UP
			samples += 1
