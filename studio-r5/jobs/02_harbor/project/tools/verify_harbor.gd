extends SceneTree

const Profile = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")
const Scene = preload("res://districts/glass_tide/modules/02_harbor/module.tscn")

var handoff_root := ""
var report_path := ""

func _initialize() -> void:
	handoff_root = _arg_value("--handoff", "res://generated")
	report_path = _arg_value("--report", "")
	var report := _verify()
	if report_path != "":
		var file := FileAccess.open(report_path, FileAccess.WRITE)
		if file == null:
			quit(2)
			return
		file.store_string(JSON.stringify(report, "  "))
		file.close()
	print(JSON.stringify({"passed":report.passed, "failures":report.failures, "measured":report.measured}))
	quit(0 if report["passed"] else 1)

func _arg_value(flag: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == flag:
			return args[i + 1]
	return fallback

func _verify() -> Dictionary:
	var checks: Array = []
	var failures: Array = []
	var tile_count := 0
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
			tile_count += 1
			var tile_name := "x%03d_z%03d" % [ix, iz]
			var height_path := handoff_root.path_join("tiles").path_join(tile_name).path_join("height_mm.i32")
			var edge_path := handoff_root.path_join("tiles").path_join(tile_name).path_join("edges.json")
			var height_bytes := FileAccess.get_file_as_bytes(height_path).size()
			var height_ok := height_bytes == 257 * 257 * 4
			checks.append({"tile": tile_name, "height_bytes": height_bytes, "height_ok": height_ok})
			if not height_ok:
				failures.append(tile_name + " height_mm.i32 字节数错误")
			if not FileAccess.file_exists(edge_path):
				failures.append(tile_name + " 缺少 edges.json")
			else:
				var edge_text := FileAccess.get_file_as_string(edge_path)
				var parsed = JSON.parse_string(edge_text)
				if parsed == null or not parsed.has("edges"):
					failures.append(tile_name + " edges.json 结构错误")
	_validate_shared_edges(failures)
	var pad_checks := _validate_pads()
	checks.append_array(pad_checks["checks"])
	failures.append_array(pad_checks["failures"])
	var measured := {}
	_validate_core(failures,measured)
	var gates := _validate_gates()
	checks.append(gates)
	if not gates["passed"]:
		failures.append("四个通水口 metadata 不完整")
	checks.append({"tile_count": tile_count, "expected": 64, "passed": tile_count == 64})
	return {
		"contract": "GT-1.1",
		"owner": "02_harbor",
		"version": "0.1.1",
		"passed": failures.is_empty(),
		"checks": checks,
		"failures": failures,
		"measured": measured
	}

func _validate_shared_edges(failures: Array) -> void:
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST):
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
			var east := _read_edge_heights(ix, iz, "E")
			var west := _read_edge_heights(ix + 1, iz, "W")
			if east != west:
				failures.append("X 接缝不一致: %03d/%03d - %03d/%03d" % [ix, iz, ix + 1, iz])
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST):
			var south := _read_edge_heights(ix, iz, "S")
			var north := _read_edge_heights(ix, iz + 1, "N")
			if south != north:
				failures.append("Z 接缝不一致: %03d/%03d - %03d/%03d" % [ix, iz, ix, iz + 1])

func _read_edge_heights(ix: int, iz: int, edge: String) -> PackedInt32Array:
	var path := handoff_root.path_join("tiles").path_join("x%03d_z%03d" % [ix, iz]).path_join("height_mm.i32")
	var file := FileAccess.open(path, FileAccess.READ)
	file.big_endian = false
	var values := PackedInt32Array()
	for i in range(257):
		var index := 0
		if edge == "N":
			index = i
		elif edge == "S":
			index = 256 * 257 + i
		elif edge == "W":
			index = i * 257
		else:
			index = i * 257 + 256
		file.seek(index * 4)
		values.append(file.get_32())
	file.close()
	return values

func _validate_pads() -> Dictionary:
	var checks: Array = []
	var failures: Array = []
	var pads_path := "res://districts/glass_tide/modules/02_harbor/pads.json"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(pads_path))
	for pad in parsed["pads"]:
		var p := Vector3(float(pad["position_xz_m"][0]), 0.0, float(pad["position_xz_m"][1]))
		var measured := Profile.floor_height(p)
		var expected := float(pad["floor_y_m"])
		var ok := absf(measured - expected) <= 0.001
		for corner in pad.build_polygon_xz_m:
			var sample := Vector3(corner[0],expected,corner[1])
			ok = ok and absf(Profile.floor_height(sample) - expected) <= 0.001
		for offset in [-1.0,0.0,1.0]:
			var q := p + Vector3(offset,expected,1)
			ok = ok and not Profile.blocked(q) and absf(Profile.floor_height(q) - expected) < 0.01
		checks.append({"pad": pad["id"], "expected_y_m": expected, "measured_y_m": measured, "passed": ok})
		if not ok:
			failures.append(pad["id"] + " 门前或地脚标高/阻挡异常")
	return {"checks": checks, "failures": failures}

func _validate_route(harbor, failures: Array) -> Dictionary:
	var measured := {"dock_depth_m":Profile.water_depth(Profile.DOCK_DECK), "street_error":0.0,
		"street_grade":0.0, "blocked":0, "street_min_y":INF, "street_samples":0}
	var streets := [Vector3(-66,2.4,64),Vector3(-16,2.8,40),Vector3(44,2.5,26)]
	for i in range(2):
		var a: Vector3 = streets[i]
		var b: Vector3 = streets[i+1]
		var side := (b - a).cross(Vector3.UP).normalized()
		var steps := ceili(a.distance_to(b) * 2.0)
		for lane in range(-5,6):
			var prev := 0.0
			for j in range(steps + 1):
				var p := a.lerp(b,float(j)/steps) + side * (lane * 0.75)
				var h: float = harbor.floor_height(p)
				if j > 0:
					measured.street_grade = maxf(measured.street_grade,absf(h - prev) * steps / a.distance_to(b))
				prev = h
				measured.street_error = maxf(measured.street_error,absf(h - p.y))
				measured.street_min_y = minf(measured.street_min_y,h)
				measured.blocked += int(harbor.blocked(p))
				measured.street_samples += 1
	if measured.street_error > 0.07 or measured.street_grade > 0.065 or measured.street_min_y < 2.3:
		failures.append("03 arrival street clearance")
	for x in range(-116,-65):
		for z in range(55,74):
			measured.blocked += int(harbor.blocked(Vector3(x,2.4,z)))
			if x <= -76 and harbor.floor_height(Vector3(x,0,z)) >= 0.75:
				failures.append("deck underside " + str(Vector2(x,z)))
	for k in range(32):
		var x := -78.0 + k * 0.25
		for z in range(60,69):
			if harbor.floor_height(Vector3(x,0,z)) > 1.55 + (x + 78.0) * (0.85/12.0) - 0.17:
				failures.append("ramp underside " + str(Vector2(x,z)))
	if measured.blocked > 0:
		failures.append("02 obstructs 03")
	for i in range(1, Profile.ROUTE_POINTS.size() - 1):
		var a: Vector2 = Profile.ROUTE_POINTS[i]
		var b: Vector2 = Profile.ROUTE_POINTS[i + 1]
		var distance := a.distance_to(b)
		var steps: int = maxi(1, int(ceil(distance / 8.0)))
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var point := a.lerp(b, t)
			if Profile.blocked(Vector3(point.x, 0.0, point.y)):
				failures.append("summit approach " + str(point))
	_validate_channel(harbor, failures, measured)
	return measured

func _validate_channel(harbor, failures: Array, measured: Dictionary) -> void:
	var min_depth := INF
	var count := 0
	var channel := [Vector2(-1024,-272),Vector2(-832,-224),Vector2(-512,-96),
			Vector2(-320,32),Vector2(-192,64),Vector2(-128,64),Vector2(-96,64)]
	for i in range(channel.size() - 1):
		var a: Vector2 = channel[i]
		var b: Vector2 = channel[i + 1]
		var side := (b-a).normalized().orthogonal()
		var steps := ceili(a.distance_to(b))
		for j in range(steps + 1):
			var center := a.lerp(b, float(j)/steps)
			for offset in range(-24,25):
				var p := center + offset * side
				if p.x >= Profile.DATA_MIN:
					min_depth = minf(min_depth, -harbor.floor_height(Vector3(p.x,0,p.y)))
					count += 1
	measured.approach_samples = count
	measured.depth_across_48m = min_depth
	if min_depth < 3 or count < 45000:
		failures.append("under-keel clearance")

func _validate_core(failures: Array, measured: Dictionary) -> void:
	var harbor = Scene.instantiate()
	harbor.build_runtime_mesh = false
	harbor.set_focus(Vector3(-66,2.4,64))
	harbor.set_low_detail(true)
	harbor.set_night(1.0)
	harbor._init_materials()
	if not harbor._water_material.get_shader_parameter("low_detail") or harbor._terrain_material.get_shader_parameter("night") != 1.0:
		failures.append("material init")
	if harbor.floor_height(Vector3(1024,0,0)) != -INF or harbor.blocked(Vector3(-1025,0,0)):
		failures.append("outside ownership")
	var ids := {}
	for anchor in harbor.anchors():
		if ids.has(anchor.id) or not anchor.id.begins_with("02_harbor"):
			failures.append("anchor id")
		ids[anchor.id] = anchor.position
	if ids.get("02_harbor_dock") != Vector3(-96,1.25,64) or ids.size() != 9:
		failures.append("dock deck anchor")
	_validate_mesh(harbor, failures, measured)
	measured.merge(_validate_route(harbor,failures))
	var emerged := 0
	for rock: Vector4 in Profile.REEFS:
		if harbor.floor_height(Vector3(rock.x,0,rock.y)) > 0.02:
			emerged += 1
	measured.exposed_reef_centers = emerged
	if emerged < 12:
		failures.append("reef relief")
	for point in Profile.HARBOR_POINTS:
		var door := Vector3(point.p.x,point.y,point.p.y)
		if absf(harbor.floor_height(door) - door.y) > 0.001:
			failures.append("mesh pad " + point.id)
	for i in range(Profile.FRONT_WALK.size() - 1):
		for j in range(41):
			var a: Vector2 = Profile.FRONT_WALK[i]
			var q := a.lerp(Profile.FRONT_WALK[i+1],j / 40.0)
			var p := Vector3(q.x,0,q.y)
			if (q.x <= -10.5 and q.y < 40) or harbor.floor_height(p) < 2.39 or harbor.blocked(p):
				failures.append("inn bypass " + str(q))
				break
	var pad_error := 0.0
	for i in range(72):
		for radius in range(17):
			var q := Profile.SPAWN + Vector2.from_angle(TAU * i / 72) * radius * 0.25
			var pos := Vector3(q.x,2.4,q.y)
			pad_error = maxf(pad_error,absf(harbor.floor_height(pos) - 2.4))
			if harbor.blocked(pos):
				pad_error = INF
	measured.spawn_max_error = pad_error
	if pad_error > 0.001:
		failures.append("spawn disk")
	for tread in range(17):
		var pos := Vector3(-66 - tread,0,85)
		if absf(harbor.floor_height(pos) - (2.4 - 0.16 * tread)) > 0.001 or harbor.blocked(pos):
			failures.append("step " + str(tread))
	harbor.free()

func _validate_mesh(harbor, failures: Array, measured: Dictionary) -> void:
	var seams := {}
	var matches := 0
	for ix in [63,64]:
		for iz in [63,64]:
			var tile: Node3D = harbor._build_tile(ix,iz)
			var mesh: Mesh = tile.get_node("Ground").mesh
			var arrays := mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var shape: ConcavePolygonShape3D = tile.get_node("Collision").get_child(0).shape
			var faces := shape.get_faces()
			if faces.size() != idx.size() or not mesh.surface_get_material(0) is ShaderMaterial:
				failures.append("collision or material")
			for i in range(0,idx.size(),3):
				if (faces[i+2] - faces[i]).cross(faces[i+1] - faces[i]).y <= 0.0:
					failures.append("reversed ground")
					break
				if i % 39 == 0:
					var center := (faces[i] + faces[i+1] + faces[i+2]) / 3.0
					if absf(harbor.floor_height(center) - center.y) > 0.001:
						failures.append("collision mismatch " + str(center))
						break
			for i in verts.size():
				var v := verts[i]
				if v.x != 0 and v.z != 0:
					continue
				var key := Vector2(v.x,v.z)
				if seams.has(key):
					if seams[key] != [v.y,normals[i]]:
						failures.append("mesh border " + str(key))
					matches += 1
				seams[key] = [v.y,normals[i]]
			tile.free()
	measured.core_edge_matches = matches
	if matches != seams.size() + 2:
		failures.append("unpaired shared edges")

func _validate_gates() -> Dictionary:
	var waterways_path := "res://districts/glass_tide/modules/02_harbor/waterways.json"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(waterways_path))
	var ids := {}
	for gate in parsed["gates"]:
		ids[String(gate["id"])] = true
	var expected := ["gt_gate_WC", "gt_gate_CN", "gt_gate_CE", "gt_gate_CS"]
	var passed := true
	for gate_id in expected:
		if not ids.has(gate_id):
			passed = false
	return {"gate_ids": expected, "passed": passed}
