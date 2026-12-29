extends Node3D
class_name KilnModule08

## 赤釉环运行模块。
## 根节点永远位于岛内原点；本模块不叠加总装世界偏移。

const TILE_SIZE := 256.0
const TILE_MIN_X := 10240.0
const TILE_MAX_X := 10752.0
const TILE_MIN_Z := -10752.0
const TILE_MAX_Z := -10240.0
const FEATURE_CENTER := Vector3(10496.0, 0.0, -10496.0)
const ISLAND_MIN := -16384.0
const ISLAND_MAX := 16384.0
const SEA_LEVEL := 0.0
const GATE_NE := Vector3(4096.0, 0.0, -9600.0)
const GATE_EN := Vector3(10496.0, 0.0, -4096.0)

var _focus := FEATURE_CENTER
var _night_amount := 0.0
var _low_detail := false
var _terrain_material: StandardMaterial3D
var _basalt_material: StandardMaterial3D
var _terrace_material: StandardMaterial3D
var _kiln_material: StandardMaterial3D
var _kiln_glow_material: StandardMaterial3D
var _safe_route_material: StandardMaterial3D
var _challenge_route_material: StandardMaterial3D
var _warning_material: StandardMaterial3D
var _steam_material: StandardMaterial3D
var _glass_material: StandardMaterial3D
var _rest_material: StandardMaterial3D
var _light_nodes: Array[Light3D] = []
var _detail_nodes: Array[Node3D] = []
var _blockers: Array[AABB] = []
var _anchor_records: Array[Dictionary] = []
var _route_records: Array[Dictionary] = []
var _hazard_records: Array[Dictionary] = []
var _cover_records: Array[Dictionary] = []
var _drop_records: Array[Dictionary] = []

func _ready() -> void:
	position = Vector3.ZERO
	_make_materials()
	_make_environment()
	_build_tiles()
	_build_caldera()
	_build_routes()
	_build_supports()
	_build_anchors()
	_build_route_data()
	set_night(_night_amount)
	set_low_detail(_low_detail)

## 将镜头或外部导航焦点设置到岛内局部坐标。
func set_focus(p: Vector3) -> void:
	_focus = p
	var beacon := get_node_or_null("FocusBeacon") as Node3D
	if beacon:
		beacon.position = Vector3(p.x, floor_height(p) + 1.0, p.z)

## amount=0 为日间，amount=1 为夜间；只改变本模块局部灯光和环境。
func set_night(amount: float) -> void:
	_night_amount = clampf(amount, 0.0, 1.0)
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = lerpf(1.1, 0.28, _night_amount)
		sun.light_color = Color(1.0, 0.82, 0.66).lerp(Color(0.36, 0.54, 0.74), _night_amount)
	var environment_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if environment_node and environment_node.environment:
		environment_node.environment.ambient_light_energy = lerpf(0.78, 0.34, _night_amount)
		environment_node.environment.background_color = Color("#163b45").lerp(Color("#07151f"), _night_amount)
	for light in _light_nodes:
		if is_instance_valid(light):
			light.light_energy = lerpf(0.65, 2.2, _night_amount)

## 低配模式关闭蒸汽与远处细节，不影响危险区的颜色、路线和警示。
func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	for node in _detail_nodes:
		if is_instance_valid(node):
			node.visible = not enabled

## 未制作海面或模块外地面返回 -INF。
func floor_height(p: Vector3) -> float:
	if p.x < TILE_MIN_X or p.x >= TILE_MAX_X or p.z < TILE_MIN_Z or p.z >= TILE_MAX_Z:
		return -INF
	return _height_formula(p.x, p.z)

## 仅把窑体、冷却台边墙和硫气裂隙视为阻挡；路线本身保持可通行。
func blocked(p: Vector3) -> bool:
	if p.x < ISLAND_MIN or p.x >= ISLAND_MAX or p.z < ISLAND_MIN or p.z >= ISLAND_MAX:
		return true
	for blocker in _blockers:
		if blocker.has_point(Vector3(p.x, blocker.position.y, p.z)):
			return true
	return false

## 返回挂点、边界通水口和验证路线的稳定记录。
func anchors() -> Array:
	return _anchor_records.duplicate(true)

func route_records() -> Array:
	return _route_records.duplicate(true)

func hazard_records() -> Array:
	return _hazard_records.duplicate(true)

func cover_records() -> Array:
	return _cover_records.duplicate(true)

func drop_records() -> Array:
	return _drop_records.duplicate(true)

func _make_materials() -> void:
	_terrain_material = _material(Color("#314449"), 0.92, 0.16)
	_basalt_material = _material(Color("#1a2528"), 0.98, 0.12)
	_terrace_material = _material(Color("#465153"), 0.83, 0.2)
	_kiln_material = _material(Color("#6e3b2d"), 0.88, 0.05)
	_kiln_glow_material = _material(Color("#d75a27"), 0.42, 0.02, Color("#e75c24"), 3.0)
	_safe_route_material = _material(Color("#4fc4bd"), 0.7, 0.05, Color("#2faaa5"), 0.7)
	_challenge_route_material = _material(Color("#d38a45"), 0.68, 0.05, Color("#d66a2d"), 0.75)
	_warning_material = _material(Color("#d99b44"), 0.55, 0.02, Color("#df711e"), 1.3)
	_steam_material = _material(Color(0.68, 0.86, 0.82, 0.18), 1.0, 0.0)
	_steam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_steam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass_material = _material(Color(0.25, 0.73, 0.7, 0.22), 0.3, 0.02, Color("#52d1be"), 0.32)
	_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rest_material = _material(Color("#9a6a42"), 0.75, 0.0, Color("#b9783c"), 0.5)

func _material(color: Color, roughness: float, metallic: float, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material

func _make_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#163b45")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#9bc7c0")
	environment.ambient_light_energy = 0.78
	environment.fog_enabled = true
	environment.fog_light_color = Color("#6faaa6")
	environment.fog_light_energy = 0.42
	environment.fog_density = 0.0042
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color("#ffd0a4")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	var beacon := MeshInstance3D.new()
	beacon.name = "FocusBeacon"
	beacon.mesh = _cylinder_mesh(0.8, 0.8, 2.0, _warning_material, 16)
	beacon.visible = false
	add_child(beacon)

func _build_tiles() -> void:
	var tile_specs := [
		{"ix": 104, "iz": 22, "origin": Vector3(10240.0, 0.0, -10752.0)},
		{"ix": 105, "iz": 22, "origin": Vector3(10496.0, 0.0, -10752.0)},
		{"ix": 104, "iz": 23, "origin": Vector3(10240.0, 0.0, -10496.0)},
		{"ix": 105, "iz": 23, "origin": Vector3(10496.0, 0.0, -10496.0)}
	]
	for spec in tile_specs:
		_build_tile(int(spec.ix), int(spec.iz), spec.origin as Vector3)

func _build_tile(ix: int, iz: int, origin: Vector3) -> void:
	var resolution := 16
	var step := TILE_SIZE / float(resolution)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(resolution):
		for column in range(resolution):
			var x0 := origin.x + float(column) * step
			var x1 := x0 + step
			var z0 := origin.z + float(row) * step
			var z1 := z0 + step
			var p00 := Vector3(x0, _height_formula(x0, z0), z0)
			var p10 := Vector3(x1, _height_formula(x1, z0), z0)
			var p01 := Vector3(x0, _height_formula(x0, z1), z1)
			var p11 := Vector3(x1, _height_formula(x1, z1), z1)
			_add_surface_triangle(surface, p00, p10, p11)
			_add_surface_triangle(surface, p00, p11, p01)
	var mesh := surface.commit()
	var ground := MeshInstance3D.new()
	ground.name = "Tile_%03d_%03d" % [ix, iz]
	ground.mesh = mesh
	ground.material_override = _terrain_material
	add_child(ground)

func _add_surface_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	surface.set_normal(normal)
	surface.add_vertex(a)
	surface.set_normal(normal)
	surface.add_vertex(b)
	surface.set_normal(normal)
	surface.add_vertex(c)

func _build_caldera() -> void:
	var center := FEATURE_CENTER
	_add_ring("OuterCoolingTerrace", 238.0, 194.0, 31.0, 9.0, _terrace_material, 48)
	_add_ring("InnerCoolingTerrace", 178.0, 138.0, 36.0, 8.0, _basalt_material, 48)
	_add_cylinder("CraterFloor", 136.0, 4.0, Vector3(center.x, 13.0, center.z), _basalt_material, 48)

	for i in range(10):
		var angle := -1.72 + float(i) * 0.18
		var radius := 166.0 + float(i % 3) * 6.0
		var point := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_box("BasaltStep_%02d" % i, Vector3(23.0, 5.0, 11.0), Vector3(point.x, 30.0 + float(i % 2) * 2.2, point.z), _basalt_material, angle, true)

	var crack_points := [
		Vector3(10388.0, 0.0, -10582.0),
		Vector3(10428.0, 0.0, -10535.0),
		Vector3(10479.0, 0.0, -10512.0),
		Vector3(10525.0, 0.0, -10532.0),
		Vector3(10572.0, 0.0, -10494.0)
	]
	for i in range(crack_points.size() - 1):
		_add_crack("SulfurFissure_%02d" % i, crack_points[i], crack_points[i + 1])

	_add_greenhouse(Vector3(10356.0, 26.5, -10382.0), 0.0, "WarmGlassPlot_A")
	_add_greenhouse(Vector3(10418.0, 27.5, -10354.0), 0.1, "WarmGlassPlot_B")
	_add_greenhouse(Vector3(10480.0, 28.0, -10382.0), -0.08, "WarmGlassPlot_C")
	_add_kiln(Vector3(10582.0, 26.0, -10608.0), "KilnHouse_A")
	_add_kiln(Vector3(10632.0, 24.5, -10654.0), "KilnHouse_B")
	_add_shelter_corridor(Vector3(10286.0, 24.0, -10384.0))

	# 少量远景蒸汽，夜间仍保留前兆的可见轮廓。
	for i in range(8):
		var p := center + Vector3(-220.0 + float(i % 4) * 145.0, 0.0, -60.0 + float(i / 4) * 110.0)
		var steam := _add_steam("SteamPuff_%02d" % i, Vector3(p.x, floor_height(p) + 14.0, p.z), 5.0 + float(i % 3) * 1.5)
		_detail_nodes.append(steam)

	# 让高险路线在视线里有一个明显的观焰台。
	_add_box("LookoutDeck", Vector3(72.0, 3.0, 42.0), Vector3(10674.0, 39.0, -10472.0), _terrace_material, 0.0, true)
	_add_box("LookoutRail", Vector3(72.0, 8.0, 2.0), Vector3(10674.0, 43.5, -10451.0), _basalt_material, 0.0, true)
	_anchor("08_kiln_lookout", "lookout", Vector3(10674.0, 42.0, -10472.0))

func _build_routes() -> void:
	var safe_path := [
		Vector3(10272.0, 0.0, -10708.0),
		Vector3(10318.0, 0.0, -10672.0),
		Vector3(10372.0, 0.0, -10636.0),
		Vector3(10420.0, 0.0, -10596.0),
		Vector3(10456.0, 0.0, -10542.0),
		Vector3(10480.0, 0.0, -10498.0)
	]
	var challenge_path := [
		Vector3(10480.0, 0.0, -10498.0),
		Vector3(10524.0, 0.0, -10534.0),
		Vector3(10594.0, 0.0, -10548.0),
		Vector3(10618.0, 0.0, -10508.0),
		Vector3(10648.0, 0.0, -10478.0),
		Vector3(10674.0, 0.0, -10472.0)
	]
	_add_route("SafeSupplyRoute", safe_path, 5.0, _safe_route_material)
	_add_route("HighRiskKilnRoute", challenge_path, 3.0, _challenge_route_material)
	_anchor("08_kiln_guesthouse_start", "guesthouse_start", safe_path[0])
	_anchor("08_kiln_cooling_exit", "cooling_exit", safe_path[safe_path.size() - 1])
	_anchor("08_kiln_furnace_lookout", "furnace_lookout", challenge_path[challenge_path.size() - 1])

	_add_warning_marker(Vector3(10348.0, 0.0, -10612.0), "SteamWarning")
	_add_warning_marker(Vector3(10524.0, 0.0, -10534.0), "KilnHazardWarning")
	_add_rest_point(Vector3(10392.0, 0.0, -10576.0), "RestPoint_Cooling")
	_add_rest_point(Vector3(10588.0, 0.0, -10562.0), "RestPoint_Kiln")
	_add_cover(Vector3(10408.0, 0.0, -10638.0), Vector3(22.0, 9.0, 20.0), "08_kiln_cover_slab_01")
	_add_cover(Vector3(10546.0, 0.0, -10574.0), Vector3(18.0, 8.0, 18.0), "08_kiln_cover_slab_02")
	_add_drop(Vector3(10464.0, 0.0, -10518.0), "08_kiln_drop_glaze_01", "glaze_shard")
	_add_drop(Vector3(10570.0, 0.0, -10544.0), "08_kiln_drop_sugar_01", "heat_sugar")

func _build_supports() -> void:
	_add_box("BackwindPort_NE", Vector3(42.0, 1.5, 42.0), Vector3(GATE_NE.x, -0.7, GATE_NE.z), _rest_material, 0.0, false)
	_add_box("BackwindPort_EN", Vector3(42.0, 1.5, 42.0), Vector3(GATE_EN.x, -0.7, GATE_EN.z), _rest_material, 0.0, false)
	_anchor("08_kiln_gate_NE", "water_gate", GATE_NE)
	_anchor("08_kiln_gate_EN", "water_gate", GATE_EN)
	_hazard_records.append({
		"id": "08_kiln_hazard_steam_forewarning",
		"stage": "approach",
		"trigger": "enter_steam_forewarning_band",
		"warning_seconds": 2.5,
		"cover_id": "08_kiln_cover_slab_01",
		"recovery_id": "08_kiln_rest_cooling"
	})
	_hazard_records.append({
		"id": "08_kiln_hazard_kiln_fireline",
		"stage": "challenge",
		"trigger": "cross_kiln_fireline",
		"warning_seconds": 1.7,
		"avoid_gap_m": 8.0,
		"cover_id": "08_kiln_cover_slab_02",
		"recovery_id": "08_kiln_rest_kiln"
	})

func _build_anchors() -> void:
	_anchor("08_kiln_camp_guesthouse", "inn", Vector3(10278.0, 25.0, -10708.0))
	_anchor("08_kiln_cooling_terrace", "cooling_terrace", Vector3(10412.0, 31.0, -10580.0))
	_anchor("08_kiln_steam_band", "hazard_warning", Vector3(10348.0, 27.0, -10612.0))
	_anchor("08_kiln_kiln_house_a", "kiln", Vector3(10582.0, 33.0, -10608.0))
	_anchor("08_kiln_kiln_house_b", "kiln", Vector3(10632.0, 31.5, -10654.0))
	_anchor("08_kiln_shelter_corridor", "shelter", Vector3(10286.0, 29.0, -10384.0))
	_anchor("08_kiln_greenhouse_a", "greenhouse", Vector3(10356.0, 31.0, -10382.0))
	_anchor("08_kiln_glaze_drop", "drop_candidate", Vector3(10464.0, 25.0, -10518.0))
	_anchor("08_kiln_sugar_drop", "drop_candidate", Vector3(10570.0, 25.0, -10544.0))
	_anchor("08_kiln_rest_cooling", "recovery", Vector3(10392.0, 27.0, -10576.0))
	_anchor("08_kiln_rest_kiln", "recovery", Vector3(10588.0, 27.0, -10562.0))

func _build_route_data() -> void:
	_route_records = [
		{
			"id": "08_kiln_safe_route",
			"kind": "safe",
			"start": "08_kiln_guesthouse_start",
			"end": "08_kiln_cooling_exit",
			"hazard_level": "high",
			"fallback": "reverse_to_cooling_exit"
		},
		{
			"id": "08_kiln_challenge_route",
			"kind": "challenge",
			"start": "08_kiln_cooling_exit",
			"end": "08_kiln_furnace_lookout",
			"hazard_level": "extreme",
			"fallback": "reverse_to_rest_kiln"
		}
	]

func _anchor(anchor_id: String, kind: String, p: Vector3) -> void:
	_anchor_records.append({
		"id": anchor_id,
		"kind": kind,
		"position": p
	})

func _add_cover(p: Vector3, size: Vector3, cover_id: String) -> void:
	_add_box(cover_id, size, Vector3(p.x, floor_height(p) + size.y * 0.5, p.z), _basalt_material, 0.0, true)
	_cover_records.append({
		"id": cover_id,
		"kind": "basalt_cover",
		"position": p,
		"size": size
	})

func _add_drop(p: Vector3, drop_id: String, kind: String) -> void:
	var y := floor_height(p) + 2.0
	var node := _add_cylinder(drop_id, 1.6, 3.2, Vector3(p.x, y, p.z), _warning_material, 12)
	node.scale = Vector3(1.0, 0.8, 1.0)
	_drop_records.append({
		"id": drop_id,
		"kind": kind,
		"position": Vector3(p.x, y, p.z)
	})

func _add_warning_marker(p: Vector3, label: String) -> void:
	var y := floor_height(p) + 6.0
	_add_box(label, Vector3(1.2, 12.0, 1.2), Vector3(p.x, y, p.z), _warning_material, 0.0, false)
	_add_cylinder(label + "_glow", 2.8, 0.55, Vector3(p.x, y + 6.3, p.z), _warning_material, 16)

func _add_rest_point(p: Vector3, label: String) -> void:
	var y := floor_height(p) + 0.5
	_add_ring(label, 8.0, 6.4, y, 0.65, _rest_material, 24)
	_anchor("08_kiln_" + label.to_snake_case().to_lower(), "recovery", Vector3(p.x, y, p.z))

func _add_route(route_id: String, points: Array, width: float, material: StandardMaterial3D) -> void:
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var delta: Vector3 = b - a
		var length := Vector2(delta.x, delta.z).length()
		var midpoint: Vector3 = (a + b) * 0.5
		midpoint.y = floor_height(midpoint) + 0.42
		_add_box(route_id + "_segment_%02d" % i, Vector3(length, 0.45, width), midpoint, material, -atan2(delta.z, delta.x), false)

func _add_ring(label: String, outer_radius: float, inner_radius: float, y: float, thickness: float, material: StandardMaterial3D, segments: int) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var outer0 := Vector3(FEATURE_CENTER.x + cos(a0) * outer_radius, y + thickness, FEATURE_CENTER.z + sin(a0) * outer_radius)
		var outer1 := Vector3(FEATURE_CENTER.x + cos(a1) * outer_radius, y + thickness, FEATURE_CENTER.z + sin(a1) * outer_radius)
		var inner0 := Vector3(FEATURE_CENTER.x + cos(a0) * inner_radius, y + thickness, FEATURE_CENTER.z + sin(a0) * inner_radius)
		var inner1 := Vector3(FEATURE_CENTER.x + cos(a1) * inner_radius, y + thickness, FEATURE_CENTER.z + sin(a1) * inner_radius)
		_add_surface_triangle(surface, outer0, outer1, inner1)
		_add_surface_triangle(surface, outer0, inner1, inner0)
		var outer0_bottom := outer0 - Vector3.UP * thickness
		var outer1_bottom := outer1 - Vector3.UP * thickness
		var inner0_bottom := inner0 - Vector3.UP * thickness
		var inner1_bottom := inner1 - Vector3.UP * thickness
		_add_surface_triangle(surface, outer1_bottom, outer0_bottom, inner1_bottom)
		_add_surface_triangle(surface, outer0_bottom, inner0_bottom, inner1_bottom)
		_add_surface_triangle(surface, outer0, outer0_bottom, outer1_bottom)
		_add_surface_triangle(surface, outer0, outer1_bottom, outer1)
		_add_surface_triangle(surface, inner1, inner1_bottom, inner0_bottom)
		_add_surface_triangle(surface, inner1, inner0_bottom, inner0)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.mesh = surface.commit()
	mesh_instance.material_override = material
	add_child(mesh_instance)
	return mesh_instance

func _add_box(label: String, size: Vector3, p: Vector3, material: StandardMaterial3D, rotation_y: float, add_blocker: bool) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = box
	node.position = p
	node.rotation.y = rotation_y
	add_child(node)
	if add_blocker:
		var half := size * 0.5
		var aabb := AABB(Vector3(p.x - half.x, p.y - half.y, p.z - half.z), size)
		_blockers.append(aabb)
		var body := StaticBody3D.new()
		body.name = label + "_Collision"
		body.position = p
		body.rotation.y = rotation_y
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		add_child(body)
	return node

func _add_cylinder(label: String, radius: float, height: float, p: Vector3, material: StandardMaterial3D, segments: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = _cylinder_mesh(radius, radius, height, material, segments)
	node.position = p
	add_child(node)
	return node

func _cylinder_mesh(top_radius: float, bottom_radius: float, height: float, material: StandardMaterial3D, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = material
	return mesh

func _add_crack(label: String, a: Vector3, b: Vector3) -> void:
	var delta := b - a
	var length := Vector2(delta.x, delta.z).length()
	var midpoint := (a + b) * 0.5
	midpoint.y = floor_height(midpoint) + 1.0
	_add_box(label, Vector3(length, 0.36, 2.4), midpoint, _kiln_glow_material, -atan2(delta.z, delta.x), false)
	var light := OmniLight3D.new()
	light.name = label + "_Light"
	light.position = midpoint + Vector3.UP * 1.4
	light.light_color = Color("#ff7440")
	light.light_energy = 0.75
	light.omni_range = 32.0
	add_child(light)
	_light_nodes.append(light)

func _add_greenhouse(p: Vector3, rotation_y: float, label: String) -> void:
	var base_y := floor_height(p) + 2.0
	_add_box(label + "_Base", Vector3(46.0, 1.0, 30.0), Vector3(p.x, base_y, p.z), _rest_material, rotation_y, true)
	var frame_y := base_y + 5.6
	for dx in [-20.0, 20.0]:
		for dz in [-12.0, 12.0]:
			_add_box(label + "_Post_%s_%s" % [str(dx), str(dz)], Vector3(1.2, 11.0, 1.2), Vector3(p.x + dx, frame_y, p.z + dz), _basalt_material, rotation_y, false)
	_add_box(label + "_GlassRoof", Vector3(46.0, 0.8, 30.0), Vector3(p.x, frame_y + 5.5, p.z), _glass_material, rotation_y, false)
	_add_box(label + "_Plot", Vector3(30.0, 0.45, 18.0), Vector3(p.x, base_y + 0.9, p.z), _safe_route_material, rotation_y, false)

func _add_kiln(p: Vector3, label: String) -> void:
	var y := floor_height(p) + 8.0
	_add_cylinder(label + "_Body", 15.0, 16.0, Vector3(p.x, y, p.z), _kiln_material, 24)
	_add_cylinder(label + "_Mouth", 8.0, 1.5, Vector3(p.x, y + 8.3, p.z), _kiln_glow_material, 20)
	_add_cylinder(label + "_Chimney", 4.5, 12.0, Vector3(p.x + 7.0, y + 13.0, p.z - 2.0), _basalt_material, 16)
	var light := OmniLight3D.new()
	light.name = label + "_FireLight"
	light.position = Vector3(p.x, y + 8.0, p.z + 2.0)
	light.light_color = Color("#ff9a4d")
	light.light_energy = 1.4
	light.omni_range = 48.0
	add_child(light)
	_light_nodes.append(light)
	_add_cover(Vector3(p.x + 26.0, 0.0, p.z + 8.0), Vector3(15.0, 7.0, 17.0), label + "_Cover")

func _add_shelter_corridor(p: Vector3) -> void:
	var y := floor_height(p) + 5.0
	_add_box("ShelterCorridor_Left", Vector3(4.0, 10.0, 76.0), Vector3(p.x - 14.0, y, p.z), _basalt_material, 0.0, true)
	_add_box("ShelterCorridor_Right", Vector3(4.0, 10.0, 76.0), Vector3(p.x + 14.0, y, p.z), _basalt_material, 0.0, true)
	_add_box("ShelterCorridor_Roof", Vector3(32.0, 3.0, 76.0), Vector3(p.x, y + 6.0, p.z), _terrace_material, 0.0, true)
	_anchor("08_kiln_shelter_exit", "shelter_exit", Vector3(p.x, y - 4.0, p.z + 38.0))

func _add_steam(label: String, p: Vector3, radius: float) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.6
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = _steam_material
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = sphere
	node.position = p
	add_child(node)
	return node

func _height_formula(x: float, z: float) -> float:
	var radial := Vector2(x, z).distance_to(Vector2(FEATURE_CENTER.x, FEATURE_CENTER.z))
	var ridge := sin(x * 0.018) * 1.7 + cos(z * 0.015) * 1.2 + sin((x + z) * 0.009) * 0.8
	if radial < 520.0:
		var t := radial / 520.0
		return 10.0 + 50.0 * t * t + ridge
	if radial < 980.0:
		var t := (radial - 520.0) / 460.0
		return 60.0 - 8.0 * t + ridge
	return 52.0 - 0.018 * (radial - 980.0) + ridge
