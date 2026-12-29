extends Node3D
class_name Lagoon11Module

## 莲糖湾模块。所有坐标均为岛内局部坐标；世界偏移由主机接入层统一处理。

const FOCUS := Vector3(-512.0, 0.0, 9984.0)
const WATER_Y := 0.0
const TILE_SIZE := 256.0
const SEA_FLOOR_Y := -12.0

var _focus := FOCUS
var _night := 0.0
var _low_detail := false
var _tide_level := 0.0
var _visual_root: Node3D
var _collision_root: Node3D
var _water_material: StandardMaterial3D
var _wood_material: StandardMaterial3D
var _wet_wood_material: StandardMaterial3D
var _sand_material: StandardMaterial3D
var _mud_material: StandardMaterial3D
var _root_material: StandardMaterial3D
var _leaf_material: StandardMaterial3D
var _lotus_material: StandardMaterial3D
var _lamp_material: StandardMaterial3D
var _warm_material: StandardMaterial3D
var _anchor_material: StandardMaterial3D
var _anchors: Array[Dictionary] = []
var _blocked_rects: Array[Rect2] = []
var _build_zones: Array[Dictionary] = []
var _labels: Array[Label3D] = []
var _route_profiles := {
	"11_lagoon_route_home_loop": {
		"width_m": 3.6,
		"boat_points": [Vector3(-425.0, 0.0, 9980.0), Vector3(-410.0, 0.0, 9952.0)]
	},
	"11_lagoon_route_root_tide": {
		"width_m": 2.4,
		"boat_points": [Vector3(-395.0, 0.0, 10080.0), Vector3(-300.0, 0.0, 10110.0)]
	},
	"11_lagoon_route_root_return": {
		"width_m": 2.8,
		"boat_points": [Vector3(-340.0, 0.0, 10110.0), Vector3(-420.0, 0.0, 10070.0)]
	}
}

func _ready() -> void:
	_build_materials()
	_build_roots()
	_build_water()
	_build_ground_tiles()
	_build_village()
	_build_root_forest()
	_build_anchor_markers()
	_apply_quality()

func set_focus(p: Vector3) -> void:
	_focus = p

func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	var environment := get_node_or_null("LagoonEnvironment") as WorldEnvironment
	if environment and environment.environment:
		environment.environment.background_energy_multiplier = lerpf(0.72, 0.24, _night)
	for label in _labels:
		label.modulate = Color(1.0, 0.74, 0.44) if _night > 0.5 else Color(0.64, 0.93, 0.92)
	_apply_material_tone()

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	_apply_quality()

func set_tide(level: float) -> void:
	_tide_level = clampf(level, -0.35, 0.45)
	_refresh_tide_visual()

func tide_level() -> float:
	return _tide_level

func floor_height(p: Vector3) -> float:
	if p.x < -768.0 or p.x > -256.0 or p.z < 9728.0 or p.z > 10240.0:
		return -INF
	return _terrain_height(p.x, p.z)

func water_surface_height() -> float:
	return WATER_Y + _tide_level

func boat_depth(p: Vector3, draft_m: float = 0.8) -> float:
	var bottom := floor_height(p)
	if bottom == -INF:
		return -INF
	return water_surface_height() - bottom - draft_m

func route_diagnostic(route_id: String, actor_radius_m: float = 0.45, shoulder_clearance_m: float = 0.35, draft_m: float = 0.8) -> Dictionary:
	if not _route_profiles.has(route_id):
		return {"route_id": route_id, "ok": false, "reason": "unknown_route"}
	var profile: Dictionary = _route_profiles[route_id]
	var width_m := float(profile["width_m"])
	var two_person_required_m := actor_radius_m * 4.0 + shoulder_clearance_m
	var min_depth := INF
	for point in profile["boat_points"]:
		min_depth = minf(min_depth, boat_depth(point, draft_m))
	var depth_ok := min_depth >= 1.2
	var two_person_ok := width_m >= two_person_required_m
	return {
		"route_id": route_id,
		"ok": depth_ok and two_person_ok,
		"width_m": width_m,
		"two_person_required_m": two_person_required_m,
		"two_person_ok": two_person_ok,
		"min_boat_depth_m": min_depth,
		"boat_draft_m": draft_m,
		"boat_depth_ok": depth_ok,
		"tide_level_m": _tide_level
	}

func blocked(p: Vector3) -> bool:
	for rect in _blocked_rects:
		if rect.has_point(Vector2(p.x, p.z)):
			return true
	return false

func anchors() -> Array:
	return _anchors.duplicate(true)

func _build_roots() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "LagoonVisuals"
	add_child(_visual_root)
	_collision_root = Node3D.new()
	_collision_root.name = "LagoonCollisions"
	add_child(_collision_root)

	var environment := WorldEnvironment.new()
	environment.name = "LagoonEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#082a30")
	env.background_energy_multiplier = 0.72
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#72c6c0")
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	add_child(environment)

	var sun := DirectionalLight3D.new()
	sun.name = "LagoonSun"
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color("#b7e9e0")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

func _build_materials() -> void:
	_water_material = _material(Color("#3cbbb8"), 0.2, 0.0, 0.28)
	_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wood_material = _material(Color("#5d3e2a"), 0.88, 0.0)
	_wet_wood_material = _material(Color("#344d4a"), 0.62, 0.0)
	_sand_material = _material(Color("#c6aa70"), 0.93, 0.0)
	_mud_material = _material(Color("#3e5d56"), 0.98, 0.0)
	_root_material = _material(Color("#344e3e"), 0.9, 0.0)
	_leaf_material = _material(Color("#4f8e77"), 0.96, 0.0)
	_lotus_material = _material(Color("#dc9bba"), 0.72, 0.0)
	_lamp_material = _material(Color("#ffd779"), 0.24, 0.0)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = Color("#ffb44a")
	_lamp_material.emission_energy_multiplier = 2.8
	_warm_material = _material(Color("#ef9a4f"), 0.45, 0.0)
	_warm_material.emission_enabled = true
	_warm_material.emission = Color("#e87b2e")
	_warm_material.emission_energy_multiplier = 1.7
	_anchor_material = _material(Color("#8ef3dc"), 0.25, 0.0)
	_anchor_material.emission_enabled = true
	_anchor_material.emission = Color("#48d9c4")
	_anchor_material.emission_energy_multiplier = 1.4

func _material(color: Color, roughness: float, metallic: float, alpha: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.roughness = roughness
	material.metallic = metallic
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "浅海潟湖"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1850.0, 1850.0)
	plane.material = _water_material
	water.mesh = plane
	water.position = Vector3(-512.0, water_surface_height(), 9984.0)
	_visual_root.add_child(water)

	var ripple_root := Node3D.new()
	ripple_root.name = "潮纹"
	ripple_root.position.y = water_surface_height()
	_visual_root.add_child(ripple_root)
	for i in range(12):
		var x := -900.0 + float(i % 4) * 270.0
		var z := 9550.0 + float(i / 4) * 270.0
		var ripple := _box("水面潮纹", Vector3(110.0, 0.018, 0.045), Vector3(x, 0.03, z), _anchor_material, ripple_root)
		ripple.rotation_degrees.y = -12.0 + float(i % 3) * 9.0

func _build_ground_tiles() -> void:
	for ix in [61, 62]:
		for iz in [102, 103]:
			var origin := Vector3(float(ix * 256 - 16384), 0.0, float(iz * 256 - 16384))
			var tile := _box("地形块_%d_%d" % [ix, iz], Vector3(TILE_SIZE, 3.5, TILE_SIZE), origin + Vector3(128.0, -10.25, 128.0), _mud_material)
			tile.visible = not _low_detail
			_build_tile_island(origin)

func _build_tile_island(origin: Vector3) -> void:
	var center := origin + Vector3(128.0, 0.0, 128.0)
	var h := _terrain_height(center.x, center.z)
	var island := _box("潮泥浅滩", Vector3(188.0, maxf(2.0, h + 12.0), 132.0), center + Vector3(-6.0, (h - 12.0) * 0.5, -14.0), _mud_material)
	island.visible = not _low_detail
	var sand := _box("沙嘴", Vector3(74.0, 2.4, 34.0), center + Vector3(47.0, -0.6, 42.0), _sand_material)
	sand.rotation_degrees.y = -12.0
	sand.visible = not _low_detail

func _build_village() -> void:
	var pier_start := Vector3(-422.0, 1.7, 9954.0)
	_create_pier("并排下船栈桥甲", pier_start, Vector3(-520.0, 2.7, 10005.0), 3.0)
	_create_pier("并排下船栈桥乙", pier_start + Vector3(42.0, 0.0, 0.0), Vector3(-478.0, 2.7, 10047.0), 3.0)
	_create_bridge("莲糖湾主木桥", Vector3(-488.0, 2.8, 10014.0), Vector3(-548.0, 3.1, 10032.0))
	_create_bridge("根林返村小路一", Vector3(-395.0, 1.5, 10080.0), Vector3(-330.0, 1.7, 10038.0))
	_create_bridge("根林返村小路二", Vector3(-340.0, 1.5, 10110.0), Vector3(-420.0, 2.0, 10070.0))

	_create_platform("晒网平台", Vector3(-565.0, 4.6, 10042.0), Vector3(92.0, 0.6, 42.0), _wet_wood_material)
	_create_platform("浮村合席", Vector3(-498.0, 4.7, 10072.0), Vector3(74.0, 0.6, 52.0), _wood_material)
	_create_hut("高脚棚", Vector3(-550.0, 8.3, 10054.0), Vector3(38.0, 12.0, 30.0))
	_create_workshop("藕糖作坊", Vector3(-476.0, 8.2, 10035.0))
	_create_cooking_area("公共灶", Vector3(-510.0, 5.8, 10072.0))
	_create_boat_dock(Vector3(-410.0, 2.2, 9952.0))
	_create_camp(Vector3(-482.0, 5.5, 10093.0))
	_create_lotus_pond(Vector3(-622.0, 1.0, 10008.0))
	_create_lotus_pond(Vector3(-664.0, 1.1, 10049.0))

	_block_rect(Rect2(-590.0, 10023.0, 65.0, 40.0))
	_block_rect(Rect2(-501.0, 10019.0, 56.0, 35.0))
	_block_rect(Rect2(-540.0, 10052.0, 86.0, 46.0))
	_build_zones = [
		{"id": "11_lagoon_build_camp", "polygon": PackedVector2Array([Vector2(-474, 10084), Vector2(-437, 10084), Vector2(-437, 10108), Vector2(-474, 10108)]), "clearance_m": 3.0, "geology": "压实浮木平台", "wave_risk": "低", "overlap_forbidden": true},
		{"id": "11_lagoon_build_sun", "polygon": PackedVector2Array([Vector2(-611, 10020), Vector2(-579, 10020), Vector2(-579, 10053), Vector2(-611, 10053)]), "clearance_m": 4.0, "geology": "湿泥浅滩", "wave_risk": "中", "overlap_forbidden": true},
		{"id": "11_lagoon_build_workshop", "polygon": PackedVector2Array([Vector2(-450, 10010), Vector2(-427, 10010), Vector2(-427, 10034), Vector2(-450, 10034)]), "clearance_m": 5.0, "geology": "桩基稳定层", "wave_risk": "低", "overlap_forbidden": true}
	]

func _create_pier(name: String, start: Vector3, end: Vector3, width: float) -> void:
	var length := start.distance_to(end)
	var midpoint := (start + end) * 0.5
	var platform := _box(name, Vector3(width, 0.55, length), midpoint, _wet_wood_material)
	platform.look_at(Vector3(end.x, platform.position.y, end.z), Vector3.UP)
	_add_box_collision(midpoint, Vector3(width, 0.55, length), name)
	for i in range(4):
		var t := (float(i) + 0.5) / 4.0
		var post_pos := start.lerp(end, t) + Vector3(-width * 0.33, -2.0, 0.0)
		_box("栈桥桩脚", Vector3(0.45, 4.8, 0.45), post_pos, _wood_material)
		_box("栈桥桩脚", Vector3(0.45, 4.8, 0.45), post_pos + Vector3(width * 0.66, 0.0, 0.0), _wood_material)

func _create_bridge(name: String, start: Vector3, end: Vector3) -> void:
	var length := start.distance_to(end)
	var midpoint := (start + end) * 0.5
	var bridge := _box(name, Vector3(3.6, 0.42, length), midpoint, _wood_material)
	bridge.look_at(Vector3(end.x, bridge.position.y, end.z), Vector3.UP)
	_add_box_collision(midpoint, Vector3(3.6, 0.42, length), name)
	for i in range(2):
		var t := 0.32 + float(i) * 0.36
		var post_pos := start.lerp(end, t) + Vector3(0.0, -2.0, 0.0)
		_box("桥桩", Vector3(0.34, 4.2, 0.34), post_pos, _wood_material)

func _create_platform(name: String, position: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	_box(name, size, position, material)
	_add_box_collision(position, size, name)
	for x in [-0.42, 0.42]:
		for z in [-0.42, 0.42]:
			_box("浮台桩脚", Vector3(0.35, 4.8, 0.35), position + Vector3(size.x * x, -2.4, size.z * z), _wood_material)

func _create_hut(name: String, position: Vector3, size: Vector3) -> void:
	for x in [-0.42, 0.42]:
		for z in [-0.42, 0.42]:
			_box("高脚棚桩", Vector3(0.6, 7.5, 0.6), position + Vector3(size.x * x, -3.2, size.z * z), _wood_material)
	_box(name + "棚台", Vector3(size.x, 0.5, size.z), position, _wet_wood_material)
	var roof := _box(name + "遮雨棚", Vector3(size.x + 4.0, 0.5, size.z + 4.0), position + Vector3(0.0, 6.8, 0.0), _sand_material)
	roof.rotation_degrees.z = -4.0
	_add_box_collision(position, Vector3(size.x, 0.5, size.z), name)
	_lamp(position + Vector3(0.0, 4.6, size.z * 0.58), name + "灯笼")

func _create_workshop(name: String, position: Vector3) -> void:
	_box(name + "墙体", Vector3(28.0, 8.0, 22.0), position, _wood_material)
	var roof := _box(name + "屋顶", Vector3(31.0, 0.7, 25.0), position + Vector3(0.0, 4.7, 0.0), _sand_material)
	roof.rotation_degrees.z = -6.0
	_box(name + "糖锅", Vector3(5.0, 1.2, 5.0), position + Vector3(0.0, -3.3, 0.0), _warm_material)
	_lamp(position + Vector3(-8.0, 3.7, 0.0), name + "灯")
	_add_box_collision(position, Vector3(28.0, 8.0, 22.0), name)

func _create_cooking_area(position: Vector3) -> void:
	_box("公共灶灶台", Vector3(7.0, 1.0, 5.0), position, _wet_wood_material)
	_box("公共灶火盆", Vector3(2.5, 1.1, 2.5), position + Vector3(0.0, 0.7, 0.0), _warm_material)
	_lamp(position + Vector3(0.0, 3.6, 0.0), "公共灶暖灯")

func _create_boat_dock(position: Vector3) -> void:
	_box("小型船坞框", Vector3(20.0, 0.45, 8.0), position, _wet_wood_material)
	_box("船坞护栏左", Vector3(0.45, 2.0, 8.0), position + Vector3(-9.0, 1.0, 0.0), _wood_material)
	_box("船坞护栏右", Vector3(0.45, 2.0, 8.0), position + Vector3(9.0, 1.0, 0.0), _wood_material)
	_lamp(position + Vector3(0.0, 3.0, 0.0), "船坞航标")

func _create_camp(position: Vector3) -> void:
	_box("营地席位", Vector3(18.0, 0.2, 10.0), position, _sand_material)
	_box("合席桌", Vector3(5.5, 0.8, 2.2), position + Vector3(0.0, 0.6, 0.0), _wood_material)
	_box("合席火盆", Vector3(1.7, 0.9, 1.7), position + Vector3(0.0, 1.0, 0.0), _warm_material)
	_lamp(position + Vector3(-6.5, 3.0, -3.8), "营地灯笼")
	_lamp(position + Vector3(6.5, 3.0, 3.8), "营地灯笼")

func _create_lotus_pond(position: Vector3) -> void:
	var pond := _box("淡水荷塘", Vector3(30.0, 0.15, 18.0), position, _water_material)
	pond.rotation_degrees.y = -10.0
	for i in range(5):
		var offset := Vector3(-10.0 + float(i) * 4.7, 0.22, -3.0 + float(i % 2) * 4.0)
		var leaf := _cylinder("荷叶", 1.5, 0.08, position + offset, _leaf_material)
		leaf.scale = Vector3(1.3, 1.0, 0.8)
		_cylinder("莲花", 0.28, 0.5, position + offset + Vector3(0.0, 0.35, 0.0), _lotus_material)

func _build_root_forest() -> void:
	var forest_positions := [
		Vector3(-325.0, 2.2, 10052.0),
		Vector3(-286.0, 2.0, 10093.0),
		Vector3(-236.0, 1.6, 10126.0),
		Vector3(-185.0, 1.2, 10086.0),
		Vector3(-160.0, 1.0, 10158.0)
	]
	for i in range(forest_positions.size()):
		var p: Vector3 = forest_positions[i]
		var trunk := _cylinder("耐盐根林树干", 1.1 + float(i % 2) * 0.5, 8.0 + float(i % 3) * 2.0, p + Vector3(0.0, 2.4, 0.0), _root_material)
		trunk.rotation_degrees.z = -7.0 + float(i % 3) * 6.0
		_sphere("根冠", Vector3(4.5, 2.2, 3.8), p + Vector3(0.0, 8.0, 0.0), _leaf_material)
		_box("潮根横梁", Vector3(7.0, 0.38, 0.55), p + Vector3(1.4, -0.8, 2.2), _root_material)
	_create_mint_marker(Vector3(-216.0, 2.3, 10162.0), "隐蔽采蜜点")

func _build_anchor_markers() -> void:
	_anchors = [
		{"id": "11_lagoon_gate_cs", "kind": "gate", "position": Vector3(-768.0, 0.0, 4096.0)},
		{"id": "11_lagoon_gate_se", "kind": "gate", "position": Vector3(4096.0, 0.0, 9984.0)},
		{"id": "11_lagoon_gate_sw", "kind": "gate", "position": Vector3(-4096.0, 0.0, 10496.0)},
		{"id": "11_lagoon_meeting_water", "kind": "water_meeting", "position": Vector3(-425.0, 0.0, 9980.0)},
		{"id": "11_lagoon_disembark_a", "kind": "disembark", "position": Vector3(-422.0, 1.7, 9954.0)},
		{"id": "11_lagoon_disembark_b", "kind": "disembark", "position": Vector3(-380.0, 1.7, 9954.0)},
		{"id": "11_lagoon_lotus_pond_a", "kind": "resource_lotus", "position": Vector3(-622.0, 1.0, 10008.0)},
		{"id": "11_lagoon_lotus_pond_b", "kind": "resource_lotus", "position": Vector3(-664.0, 1.1, 10049.0)},
		{"id": "11_lagoon_sugar_workshop", "kind": "workshop", "position": Vector3(-476.0, 8.2, 10035.0)},
		{"id": "11_lagoon_public_stove", "kind": "public_stove", "position": Vector3(-510.0, 5.8, 10072.0)},
		{"id": "11_lagoon_shared_meal", "kind": "social_seat", "position": Vector3(-482.0, 5.5, 10093.0)},
		{"id": "11_lagoon_honey_hide", "kind": "resource_honey", "position": Vector3(-216.0, 2.3, 10162.0)},
		{"id": "11_lagoon_tide_crossing", "kind": "adventure_route", "position": Vector3(-300.0, 0.5, 10110.0)}
	]
	for anchor in _anchors:
		var p: Vector3 = anchor["position"]
		if p.distance_to(FOCUS) < 900.0:
			_cylinder("挂点_" + str(anchor["id"]), 0.22, 1.5, p + Vector3(0.0, 1.0, 0.0), _anchor_material)
			var label := Label3D.new()
			label.name = "标签_" + str(anchor["id"])
			label.text = str(anchor["kind"])
			label.position = p + Vector3(0.0, 2.8, 0.0)
			label.font_size = 28
			label.modulate = Color("#8ef3dc")
			label.outline_size = 6
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_visual_root.add_child(label)
			_labels.append(label)

func _create_mint_marker(position: Vector3, label_text: String) -> void:
	_cylinder("采蜜点", 0.4, 1.8, position, _warm_material)
	var label := Label3D.new()
	label.text = label_text
	label.position = position + Vector3(0.0, 2.2, 0.0)
	label.font_size = 28
	label.modulate = Color("#ffd779")
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual_root.add_child(label)
	_labels.append(label)

func _lamp(position: Vector3, label_name: String) -> void:
	_cylinder(label_name, 0.22, 1.0, position, _lamp_material)
	_sphere(label_name + "光晕", Vector3(0.6, 0.6, 0.6), position + Vector3(0.0, 0.8, 0.0), _lamp_material)

func _box(name: String, size: Vector3, position: Vector3, material: StandardMaterial3D, parent: Node3D = null) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	(parent if parent else _visual_root).add_child(mesh_instance)
	return mesh_instance

func _cylinder(name: String, radius: float, height: float, position: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.08
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	_visual_root.add_child(mesh_instance)
	return mesh_instance

func _sphere(name: String, size: Vector3, position: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.scale = size
	mesh_instance.position = position
	_visual_root.add_child(mesh_instance)
	return mesh_instance

func _add_box_collision(position: Vector3, size: Vector3, name: String) -> void:
	var body := StaticBody3D.new()
	body.name = "碰撞_" + name
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = position
	body.add_child(collider)
	_collision_root.add_child(body)

func _block_rect(rect: Rect2) -> void:
	_blocked_rects.append(rect)

func _terrain_height(x: float, z: float) -> float:
	var settlement := exp(-(((x + 520.0) * (x + 520.0)) / 26000.0 + ((z - 10025.0) * (z - 10025.0)) / 22000.0)) * 7.0
	var root_bank := exp(-(((x + 245.0) * (x + 245.0)) / 18000.0 + ((z - 10110.0) * (z - 10110.0)) / 30000.0)) * 4.6
	var sand_spit := exp(-(((x + 405.0) * (x + 405.0)) / 9000.0 + ((z - 9970.0) * (z - 9970.0)) / 3000.0)) * 3.2
	return SEA_FLOOR_Y + settlement + root_bank + sand_spit

func _apply_quality() -> void:
	if not is_instance_valid(_visual_root):
		return
	for node in _visual_root.get_children():
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			if mesh_node.name.contains("潮纹") or mesh_node.name.contains("根冠") or mesh_node.name.contains("荷叶"):
				mesh_node.visible = not _low_detail
	for label in _labels:
		label.visible = not _low_detail

func _refresh_tide_visual() -> void:
	if not is_instance_valid(_visual_root):
		return
	var water := _visual_root.get_node_or_null("浅海潟湖") as MeshInstance3D
	if water:
		water.position.y = water_surface_height()
	var ripples := _visual_root.get_node_or_null("潮纹") as Node3D
	if ripples:
		ripples.position.y = water_surface_height()

func _apply_material_tone() -> void:
	var tone := lerpf(1.0, 0.68, _night)
	for material in [_wood_material, _wet_wood_material, _sand_material, _mud_material, _root_material, _leaf_material, _lotus_material]:
		material.albedo_color = Color(material.albedo_color.r * tone, material.albedo_color.g * tone, material.albedo_color.b * tone, material.albedo_color.a)

