extends SceneTree
## 原件与改件共用。无 GPU，所有位置相对石门轴心；日志另标注岛内坐标。
const SCENE := preload("res://districts/glass_tide/modules/09_arch/module.tscn")
const C := Vector3(10240, 0, 512)
const FRONT := Vector3(-26, 11, -141)
const BACK := Vector3(12, 6, 144)
var site
var space: PhysicsDirectSpaceState3D
var before := OS.get_environment("ARCH_EDITION") == "before"
var problems := PackedStringArray()


func _init() -> void:
	call_deferred("_run")


func expect(value: bool, explanation: String) -> void:
	if not value and not problems.has(explanation):
		problems.append(explanation)


func ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(C + a, C + b, mask))


func sweep(a: Vector3, b: Vector3, size: Vector3, mask := 1, turn := 0.0) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.collision_mask = mask
	for end in [b, a]:
		ask.transform = Transform3D(Basis(Vector3.UP, turn), C + end)
		if not space.intersect_shape(ask, 1).is_empty():
			return false
	ask.motion = b - a
	return space.cast_motion(ask)[0] == 1.0


func _run() -> void:
	site = SCENE.instantiate()
	root.add_child(site)
	await physics_frame
	await physics_frame
	space = site.get_world_3d().direct_space_state
	print("版本 ", OS.get_environment("ARCH_EDITION"), "，显示=", DisplayServer.get_name())
	_channel()
	_budgets()
	_water()
	_depth()
	await _visuals()
	await _state()
	if not problems.is_empty():
		printerr("09_arch FAIL ", problems)
		quit(2)
		return
	print("09_arch R5: PASS")
	quit()


func _channel() -> void:
	var middle := ray(Vector3.ZERO, Vector3.UP * 70)
	expect(not middle.is_empty() and is_equal_approx(middle.position.y, 39.8), "拱底中轴")
	var lowest := Vector3(0, INF, 0)
	var narrowest := INF
	var section := Vector2.ZERO
	var valid := 0
	for iz in range(-36, 37):
		var z := iz * 0.5
		for ix in range(-36, 37):
			var a := Vector3(ix * 0.5, 0, z)
			var hit := ray(a, a + Vector3.UP * 60)
			if hit.is_empty():
				continue
			valid += 1
			if hit.position.y < lowest.y:
				lowest = hit.position
		for iy in range(-16, 49):
			var p := Vector3(0, iy * 0.5, z)
			var l := ray(p, p + Vector3.LEFT * 70)
			var r := ray(p, p + Vector3.RIGHT * 70)
			if l.is_empty() or r.is_empty():
				continue
			var width: float = r.position.x - l.position.x
			if width < narrowest:
				narrowest = width
				section = Vector2(p.y, p.z)
	print("拱心上射 ", middle.get("position"), "，半米格命中 ", valid, " 最低 ", lowest,
		"，横射最窄 m=", narrowest, " (y,相对z)=", section)
	expect(valid > 4200 and lowest.y > 24 and narrowest > 36, "断面")
	var a := Vector3(0, 8, -86)
	var b := Vector3(0, 8, 86)
	for path in [[a, b], [b, a]]:
		expect(not sweep(path[0], path[1], Vector3(2, 64, 1)), "40 m 桅应被挡")
		expect(sweep(path[0], path[1], Vector3(36, 32, 20)), "失败后 36 m 重试")
		for offset in [-6, 6]:
			var lane := Vector3(offset, 0, 0)
			expect(sweep(path[0] + lane, path[1] + lane, Vector3(8.4, 32, 19)), "双船错航")
	for i in 37:
		expect(sweep(Vector3(6, 8, 0), Vector3(6, 8, 0), Vector3(8.4, 32, 19),
			1, deg_to_rad(i * 5.0)), "东侧船道掉头")
	print("±6 双向包络 8.4×32×19；东侧每 5° 原地 180°；超高后重试；累积异常=", problems)


func _budgets() -> void:
	for config in [[0, false], [150, false], [400, false], [0, true]]:
		site.set_low_detail(config[1])
		site.set_focus(C + Vector3.RIGHT * config[0])
		var bins := {}
		var faces := 0
		for m in site.find_children("*", "MeshInstance3D", true, false):
			if m.is_visible_in_tree():
				var count := int(m.mesh.get_faces().size() / 3.0)
				bins[m.name] = count
				faces += count
		print("焦距与低配 ", config, " 面=", faces, " 批=", bins.size(), " ", bins)
	site.set_focus(C)
	site.set_low_detail(false)


func _water() -> void:
	var rims := []
	for stream in site.water.STREAMS:
		var source: Vector3 = site.water._point(stream, 0.5, 0)
		var lip: Vector3 = site.water._point(stream, 0.5, 0.2)
		var end: Vector3 = site.water._point(stream, 0.5, 1.0)
		var min_gap := INF
		var high := -INF
		var low := INF
		for i in 17:
			for j in range(22, 101):
				var p: Vector3 = site.water._point(stream, i / 16.0, j / 100.0)
				if j == 100:
					high = maxf(high, p.y)
					low = minf(low, p.y)
				if p.y > 43.08:
					continue
				var stone := ray(p, p + Vector3.BACK * 30)
				if not stone.is_empty():
					min_gap = minf(min_gap, stone.position.z - p.z - C.z)
		print("瀑：源、唇、落点（岛内）", C+source, C+lip, C+end,
			"；落沿 y=[", low, ",", high, "]；岩隙最小 ", min_gap)
		if not before:
			expect(low < 0 and high < 0 and min_gap > 0.15, "落沿未浸海或瀑流入石")
		rims.append(end)


func _depth() -> void:
	var count := 0
	var minimum := 99999
	for id in ["x103_z065", "x103_z066", "x104_z065", "x104_z066"]:
		var prefix := OS.get_environment("ARCH_GRID").path_join(id)
		var m = JSON.parse_string(FileAccess.get_file_as_string(prefix.path_join("edges.json")))
		var data := FileAccess.get_file_as_bytes(prefix.path_join("height_mm.i32"))
		expect(data.size() == 257 * 257 * 4, "高度文件")
		for x in range(10222, 10259):
			for z in range(416, 609):
				var i := x - int(m.origin_xz_m[0])
				var j := z - int(m.origin_xz_m[1])
				if i >= 0 and i < 256 and j >= 0 and j < 256:
					minimum = mini(minimum, -data.decode_s32(4 * (j * 257 + i)))
					count += 1
	print("原地块只读水深 n=", count, " 最浅 mm=", minimum)
	expect(count == 7141 and minimum >= 8000, "水深")


func _visuals() -> void:
	# 只在验证场景从显示三角形创建不同查询层，不能用正式的碰撞盒代替。
	for distance in [0, 400]:
		site.set_focus(C + Vector3.LEFT * distance)
		var temp := Node3D.new()
		temp.position = C
		root.add_child(temp)
		for visual in site.find_children("*", "MeshInstance3D", true, false):
			if not visual.is_visible_in_tree() or visual.name in ["潮蚀岩床", "HoneyGrass",
					"ErodedToe","WaterfallSpray","PlumeFilaments"]:
				continue
			var body := StaticBody3D.new()
			body.name = visual.name
			body.collision_layer = 4 if visual.name == "WaterfallRibbons" else (8 if visual.name == "ShoalFoam" else 2)
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			var mesh := ConcavePolygonShape3D.new()
			mesh.backface_collision = true
			mesh.set_faces(visual.mesh.get_faces())
			shape.shape = mesh
			body.add_child(shape)
			temp.add_child(body)
		await physics_frame
		await physics_frame
		for s in [-1,1]:
			var start := Vector3(0,8,s*86)
			expect(sweep(start, start * Vector3(1,1,-1), Vector3(36,32,20), 14), "可见网格通航")
		for x in [-49.5, -34.5]:
			expect(sweep(Vector3(x,1,-97),Vector3(x,1,-71),Vector3(10,10,19),14), "可见网格泊位")
		_sight(distance)
		_contacts(distance)
		if distance == 0:
			_step_route()
		temp.free()
	site.set_focus(C)


func _sight(distance: int) -> void:
	for pair in [[FRONT, Vector3(-6,21,-16)], [BACK, Vector3(0,19,0)],
			[Vector3(-93,12,-99),Vector3(-31,22,-30)]]:
		var eye: Vector3 = pair[0]
		var basis := Basis.looking_at(eye.direction_to(pair[1])).inverse()
		var centers := []
		var seen := 0
		for level in [Vector3(-24,14,-40),Vector3(-52,24.5,-34),Vector3(-24,35,-28),
				Vector3(50,50,0),Vector3(35,1,-33)]:
			var v: Vector3 = basis * (level-eye)
			var screen := Vector2(320,180) + Vector2(v.x,-v.y) * (180.0 / (-v.z * tan(deg_to_rad(29))))
			var hit := ray(eye, level, 2)
			if hit.is_empty():
				seen += 1
			centers.append([screen.round(), "-" if hit.is_empty() else str(hit.collider.name)])
		print("焦距 ", distance, " 眼 ", eye, " 三门/钟/瀑 640×360 理论像素与首挡 ",centers)
		if eye == FRONT:
			expect(seen >= 4, "主视角地标遮挡")
		if eye != BACK and eye != FRONT:
			continue
		var open := 0
		for x in range(-12,13,2):
			for y in range(2,25,2):
				var p := Vector3(x,y,0)
				if ray(eye, p + eye.direction_to(p)*27.0, 14).is_empty():
					open += 1
		print("洞内视线通透 ",open," / 156")
		expect(open >= 140, "正返航轮廓")


func _contacts(distance: int) -> void:
	var cross := 0
	var impact := 0
	var sources := 0
	for stream in site.water.STREAMS:
		for i in 15:
			var u := (i + 1.0)/16.0
			var head: Vector3 = site.water._point(stream,u,0.0)
			var bed := ray(head+Vector3.UP*0.25,head+Vector3.DOWN*0.42,2)
			if not bed.is_empty():
				sources += 1
			var p: Vector3 = site.water._point(stream,u,1.0)
			var probe := Vector3(p.x,0,p.z)
			var fall := ray(probe+Vector3.FORWARD*1.5,probe+Vector3.BACK*1.5,4)
			if not fall.is_empty():
				cross += 1
				probe = fall.position-C
			var foam := ray(probe+Vector3.UP,probe+Vector3.DOWN*0.1,8)
			if not foam.is_empty() and foam.position.y > 0.04:
				impact += 1
	print("焦距 ",distance," 三股共45列：源床/穿海/有沫=",sources,"/",cross,"/",impact)
	if not before:
		expect(sources == 45 and cross == 45 and impact == 45, "水源至落点")


func _step_route() -> void:
	var route := PackedVector3Array([Vector3(-42,1.5,-76),Vector3(-42,1.5,-58),
		Vector3(-49.5,1.5,-58),Vector3(-49.5,1.5,-48),Vector3(-52,1.5,-48),
		Vector3(-52,1.5,-43)])
	for i in 4:
		var dx := 1 if i % 2 == 0 else -1
		var start := Vector3(-38 - 12 * dx, 1.5 + i * 10.5, -43 + 6*i)
		var end := start + Vector3(24 * dx, 10.5, 0)
		route.append(start)
		route.append(end)
		route.append(end+Vector3.RIGHT * 2 * dx)
		route.append(end+Vector3(2*dx,0,6))
	route.append(Vector3(-52,43.5,0))
	route.append(Vector3(50,43.5,0))
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = capsule
	ask.collision_mask = 3
	for direction in 2:
		var samples := 0
		var blocked := {}
		for i in range(1,route.size()):
			var a := route[i-1]
			var b := route[i]
			var count := ceili(a.distance_to(b)/0.22)
			for j in count:
				var p := a.lerp(b, float(j)/count)
				# 相对斜坡抬脚 27 cm：21 cm 阶高+圆足沿斜率的切线余量。
				ask.transform = Transform3D(Basis.IDENTITY,C+p+Vector3.UP*1.17)
				for hit in space.intersect_shape(ask,4):
					if not blocked.has(hit.collider.name):
						blocked[hit.collider.name] = p
				expect(absf(site.floor_height(C+p)-p.y)<0.026, "步道脚点")
				samples += 1
		print("折阶往返方向=",direction," 探针=",samples," 碰到=",blocked)
		if not before:
			expect(blocked.is_empty(),"折阶穿插")
		route.reverse()


func _state() -> void:
	var saved: Array = site.anchors()
	var manifest := []
	for mark in saved:
		manifest.append(JSON.stringify(mark))
	var fingerprint := "\n".join(manifest).sha256_text()
	print("挂点指纹 ",fingerprint)
	for api in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors"]:
		expect(site.has_method(api), api)
	var counts := []
	for d in [0,122,134,123,116,246,249,229,225,90,400,2]:
		site.set_focus(C+Vector3.FORWARD*d)
		counts.append(1 if site.water.spray.visible else 0)
	if not before:
		expect(counts == [1,1,0,0,1,0,0,0,0,1,0,1], "细节回差")
		for pair in [[260,2],[232,2],[222,1],[230,1],[50,0]]:
			site.set_focus(C + Vector3.BACK * pair[0])
			expect(site._lod == pair[1], "远近切换")
	for low in [true,false]:
		site.set_low_detail(low)
		for amount in [1.5,0.36,-0.5,0]:
			site.set_night(amount)
			var n := clampf(amount,0,1)
			expect(site.night_amount == n, "昼夜钳位")
			for m in site.water.materials:
				expect(is_equal_approx(m.get_shader_parameter("night"),n), "水光联动")
			if not before:
				expect(is_equal_approx(site.cliff.rock_material.get_shader_parameter("night"),n), "岩光联动")
			expect(site.get_node("WhaleGate/HarbourLights").visible, "航标保留")
			for l in site.harbor.lights:
				expect(l.visible != low, "灯光分档")
	print("喷雾切换 ",counts,"；昼夜往返、低配及远近切换累积异常 ",problems)
	site.free()
	await process_frame
	site = SCENE.instantiate()
	root.add_child(site)
	await physics_frame
	await physics_frame
	space = site.get_world_3d().direct_space_state
	expect(site.anchors()==saved and site.night_amount == 0.0 and not site.low_detail,"重载恢复")
	expect(sweep(Vector3(0,8,86),Vector3(0,8,-86),Vector3(36,32,20)), "重载逆航")
	print("场景重载挂点一致=",site.anchors()==saved)
