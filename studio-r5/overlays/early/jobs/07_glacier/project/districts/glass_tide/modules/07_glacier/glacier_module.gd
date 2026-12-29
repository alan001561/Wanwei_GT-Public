extends Node3D

## 07_glacier：凝酪峡、乳酪村、冰瀑栈道的可运行局部母件。
## 所有位置均为岛内坐标，不在模块内叠加世界接入偏移。

const NEG_INF := -1.0e20
const TILE_SIZE := 256.0
const REGION_MIN := Vector2(-512.0, -10240.0)
const REGION_MAX := Vector2(512.0, -9472.0)
const VALLEY_CENTER := Vector2(0.0, -9728.0)

var focus_point := Vector3(0.0, 12.0, -9728.0)
var night_amount := 0.0
var low_detail := false
var environment: Environment
var sun: DirectionalLight3D
var warm_lights: Array[OmniLight3D] = []
var focus_beacon: MeshInstance3D
var snow_material: StandardMaterial3D
var rock_material: StandardMaterial3D
var ice_material: StandardMaterial3D
var water_material: StandardMaterial3D
var wood_material: StandardMaterial3D
var cheese_material: StandardMaterial3D
var warm_material: StandardMaterial3D
var dark_ice_material: StandardMaterial3D
var anchor_cache: Array[Dictionary] = []

func _ready() -> void:
	_create_materials()
	_create_environment()
	_create_terrain_tiles()
	_create_landmarks()
	_create_routes()
	_create_waterways()
	_create_focus_beacon()
	_anchor_cache()
	set_night(0.0)

func set_focus(p: Vector3) -> void:
	focus_point = p
	if is_instance_valid(focus_beacon):
		focus_beacon.position = Vector3(p.x, floor_height(p) + 0.9, p.z)

func set_night(amount: float) -> void:
	night_amount = clamp(amount, 0.0, 1.0)
	if not is_instance_valid(environment):
		return
	environment.background_color = Color("#9bcfdf").lerp(Color("#061322"), night_amount)
	environment.ambient_light_color = Color("#b5e3ee").lerp(Color("#335b75"), night_amount)
	environment.ambient_light_energy = lerp(1.15, 0.48, night_amount)
	if is_instance_valid(sun):
		sun.light_energy = lerp(1.25, 0.22, night_amount)
	for light in warm_lights:
		if is_instance_valid(light):
			light.light_energy = lerp(1.8, 5.0, night_amount)

func set_low_detail(enabled: bool) -> void:
	low_detail = enabled
	for node in get_tree().get_nodes_in_group("07_glacier_low_detail"):
		if is_instance_valid(node) and node is Node3D:
			node.visible = not enabled

func floor_height(p: Vector3) -> float:
	if p.x < REGION_MIN.x or p.x >= REGION_MAX.x or p.z < REGION_MIN.y or p.z >= REGION_MAX.y:
		return NEG_INF
	return _sample_height(p.x, p.z)

func blocked(p: Vector3) -> bool:
	var floor_y := floor_height(p)
	if floor_y <= NEG_INF * 0.5:
		return true
	if p.y < floor_y - 1.0:
		return true
	var local_z := p.z - VALLEY_CENTER.y
	if abs(p.x) > 184.0 and local_z > -210.0 and local_z < 210.0:
		return true
	if _in_box_2d(p, Vector2(-92.0, -9758.0), Vector2(22.0, 28.0)):
		return true
	if _in_box_2d(p, Vector2(-32.0, -9744.0), Vector2(28.0, 24.0)):
		return true
	if _in_box_2d(p, Vector2(72.0, -9788.0), Vector2(25.0, 22.0)):
		return true
	return false

func anchors() -> Array:
	return anchor_cache.duplicate(true)

func _create_materials() -> void:
	snow_material = _material(Color("#d9edf5"), 0.88)
	rock_material = _material(Color("#334a57"), 0.98)
	ice_material = _material(Color(0.46, 0.82, 0.9, 0.72), 0.28)
	ice_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	water_material = _material(Color(0.17, 0.68, 0.76, 0.55), 0.16)
	water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood_material = _material(Color("#734a32"), 0.9)
	cheese_material = _material(Color("#e7b64e"), 0.8)
	warm_material = _material(Color("#ffbd63"), 0.45)
	warm_material.emission_enabled = true
	warm_material.emission = Color("#ffad55")
	warm_material.emission_energy_multiplier = 1.6
	dark_ice_material = _material(Color("#264b5b"), 0.62)

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.03
	return material

func _create_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#9bcfdf")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b5e3ee")
	environment.ambient_light_energy = 1.15
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_light_color = Color("#c0e6ef")
	environment.fog_light_energy = 0.78
	environment.fog_density = 0.006
	environment.fog_sky_affect = 0.72
	var world := WorldEnvironment.new()
	world.name = "GlacierWorldEnvironment"
	world.environment = environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.name = "SingleNightDrivenSun"
	sun.rotation_degrees = Vector3(-54.0, -32.0, 0.0)
	sun.light_color = Color("#c8f1ff")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _create_terrain_tiles() -> void:
	for iz in range(25, 27):
		for ix in range(63, 65):
			var tile := _create_tile(ix, iz)
			tile.name = "Ground_x%03d_z%03d" % [ix, iz]
			add_child(tile)

func _create_tile(ix: int, iz: int) -> MeshInstance3D:
	var west := float(ix * 256 - 16384)
	var north := float(iz * 256 - 16384)
	var resolution := 18
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z_index in range(resolution):
		for x_index in range(resolution):
			var x0 := west + float(x_index) * TILE_SIZE / resolution
			var x1 := west + float(x_index + 1) * TILE_SIZE / resolution
			var z0 := north + float(z_index) * TILE_SIZE / resolution
			var z1 := north + float(z_index + 1) * TILE_SIZE / resolution
			var p00 := Vector3(x0, _sample_height(x0, z0), z0)
			var p10 := Vector3(x1, _sample_height(x1, z0), z0)
			var p01 := Vector3(x0, _sample_height(x0, z1), z1)
			var p11 := Vector3(x1, _sample_height(x1, z1), z1)
			_add_vertex(surface, p00, Vector2(0.0, 0.0))
			_add_vertex(surface, p10, Vector2(1.0, 0.0))
			_add_vertex(surface, p11, Vector2(1.0, 1.0))
			_add_vertex(surface, p00, Vector2(0.0, 0.0))
			_add_vertex(surface, p11, Vector2(1.0, 1.0))
			_add_vertex(surface, p01, Vector2(0.0, 1.0))
	surface.generate_normals()
	var mesh := surface.commit()
	var tile := MeshInstance3D.new()
	tile.mesh = mesh
	tile.material_override = snow_material
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return tile

func _add_vertex(surface: SurfaceTool, position: Vector3, uv: Vector2) -> void:
	surface.set_uv(uv)
	surface.add_vertex(position)

func _sample_height(x: float, z: float) -> float:
	var local_z: float = z - VALLEY_CENTER.y
	var wall_ratio: float = clamp(abs(x) / 256.0, 0.0, 1.0)
	var west_east_wall: float = pow(wall_ratio, 1.72) * 122.0
	var rear_snow_bowl: float = max(0.0, clamp((local_z - 122.0) / 390.0, 0.0, 1.0)) * 46.0
	var basin: float = 5.5 + sin(x * 0.026) * 2.1 + sin(local_z * 0.023) * 1.8
	var snow_ripple: float = sin((x + local_z) * 0.074) * 0.55
	return basin + west_east_wall + rear_snow_bowl + snow_ripple

func _create_landmarks() -> void:
	_create_rock_spines()
	_create_village()
	_create_waterfall()
	_create_ice_cracks()
	_create_lamps()

func _create_rock_spines() -> void:
	for side in [-1.0, 1.0]:
		for index in range(7):
			var z: float = -10065.0 + float(index) * 55.0
			var x: float = side * (180.0 + float(index % 3) * 12.0)
			var y: float = floor_height(Vector3(x, 0.0, z)) + 10.0
			var rock: MeshInstance3D = _mesh_box("IceMoraine_%s_%02d" % ["W" if side < 0.0 else "E", index], Vector3(x, y, z), Vector3(30.0, 18.0 + float(index % 3) * 8.0, 42.0), rock_material)
			rock.rotation_degrees = Vector3(0.0, float(index * 11), side * 7.0)

func _create_village() -> void:
	_create_hut("WarmSoupDock", Vector3(-92.0, floor_height(Vector3(-92.0, 0.0, -9758.0)), -9758.0), true)
	_create_hut("CheeseCellar", Vector3(-30.0, floor_height(Vector3(-30.0, 0.0, -9744.0)), -9744.0), false)
	_create_hut("WindShelter", Vector3(72.0, floor_height(Vector3(72.0, 0.0, -9788.0)), -9788.0), false)
	_create_label("暖汤码头", Vector3(-92.0, 18.0, -9771.0), Color("#ffcc79"))
	_create_label("乳酪窖", Vector3(-30.0, 17.0, -9758.0), Color("#f0d37a"))
	_create_label("背风回廊", Vector3(72.0, 19.0, -9803.0), Color("#cbe8ee"))

func _create_hut(label_name: String, position: Vector3, warm: bool) -> void:
	var root := Node3D.new()
	root.name = label_name
	root.position = position
	add_child(root)
	_mesh_box("BackWall", Vector3(0.0, 5.0, -5.0), Vector3(13.0, 10.0, 0.8), wood_material, root)
	_mesh_box("WestWall", Vector3(-6.1, 5.0, 0.0), Vector3(0.8, 10.0, 10.0), wood_material, root)
	_mesh_box("EastWall", Vector3(6.1, 5.0, 0.0), Vector3(0.8, 10.0, 10.0), wood_material, root)
	_mesh_box("Floor", Vector3(0.0, 0.25, 0.0), Vector3(13.0, 0.5, 10.0), wood_material, root)
	var roof_mesh := CylinderMesh.new()
	roof_mesh.top_radius = 0.0
	roof_mesh.bottom_radius = 9.0
	roof_mesh.height = 7.0
	roof_mesh.radial_segments = 4
	var roof := MeshInstance3D.new()
	roof.name = "SnowRoof"
	roof.mesh = roof_mesh
	roof.material_override = snow_material
	roof.position = Vector3(0.0, 13.0, -0.2)
	roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	root.add_child(roof)
	if warm:
		var hearth := _mesh_box("HearthGlow", Vector3(0.0, 2.2, -3.6), Vector3(2.0, 1.4, 0.7), warm_material, root)
		hearth.add_to_group("07_glacier_low_detail")
		_create_warm_light(root, Vector3(0.0, 7.0, -2.2))

func _create_waterfall() -> void:
	var waterfall_root := Node3D.new()
	waterfall_root.name = "OverhangingIcefall"
	add_child(waterfall_root)
	for index in range(5):
		var x := 74.0 + float(index) * 7.0
		var z := -9858.0 + float(index % 2) * 4.0
		var y := floor_height(Vector3(x, 0.0, z)) + 56.0
		var sheet := _mesh_box("IcefallSheet_%02d" % index, Vector3(x, y, z), Vector3(5.5, 108.0, 3.2), ice_material, waterfall_root)
		sheet.add_to_group("07_glacier_low_detail")
		var edge := _mesh_box("IcefallEdge_%02d" % index, Vector3(x + 3.1, y, z + 0.8), Vector3(0.45, 110.0, 3.8), dark_ice_material, waterfall_root)
		edge.add_to_group("07_glacier_low_detail")
	_create_water_pool("IcefallPool", Vector3(90.0, floor_height(Vector3(90.0, 0.0, -9858.0)) + 0.35, -9858.0), Vector2(48.0, 23.0))
	_create_label("冰瀑脚", Vector3(95.0, 28.0, -9880.0), Color("#c4f2ff"))

func _create_ice_cracks() -> void:
	for index in range(9):
		var z := -9930.0 + float(index) * 32.0
		var x := -18.0 + sin(float(index) * 1.7) * 24.0
		var y := floor_height(Vector3(x, 0.0, z)) + 0.16
		var crack := _mesh_box("IceCrack_%02d" % index, Vector3(x, y, z), Vector3(0.8, 0.08, 12.0), dark_ice_material)
		crack.rotation_degrees = Vector3(0.0, float(index * 19), 0.0)

func _create_lamps() -> void:
	var positions := [
		Vector3(-128.0, 0.0, -10048.0),
		Vector3(-112.0, 0.0, -9924.0),
		Vector3(-76.0, 0.0, -9802.0),
		Vector3(14.0, 0.0, -9692.0),
		Vector3(50.0, 0.0, -9790.0)
	]
	for index in range(positions.size()):
		var position: Vector3 = positions[index]
		var y := floor_height(position) + 4.0
		_mesh_box("LanternPost_%02d" % index, Vector3(position.x, y, position.z), Vector3(0.45, 6.0, 0.45), wood_material)
		_mesh_box("Lantern_%02d" % index, Vector3(position.x, y + 3.3, position.z), Vector3(1.5, 1.0, 1.5), warm_material)
		_create_warm_light(self, Vector3(position.x, y + 4.0, position.z))

func _create_routes() -> void:
	var safe_route := [
		Vector3(-148.0, 0.0, -10050.0),
		Vector3(-118.0, 0.0, -9930.0),
		Vector3(-92.0, 0.0, -9775.0),
		Vector3(-30.0, 0.0, -9758.0),
		Vector3(44.0, 0.0, -9793.0),
		Vector3(88.0, 0.0, -9828.0)
	]
	_create_route("SafeRoute_WarmSoupToBackCorridor", safe_route, 5.2, wood_material, 1.0)
	var high_route := [
		Vector3(46.0, 0.0, -9888.0),
		Vector3(58.0, 0.0, -9824.0),
		Vector3(82.0, 0.0, -9744.0),
		Vector3(122.0, 0.0, -9688.0)
	]
	_create_route("HighRoute_IcefallToCableReturn", high_route, 3.4, ice_material, 1.8)
	_create_bridge(Vector3(-18.0, 0.0, -9706.0), Vector3(30.0, 0.0, -9706.0))
	_create_label("牧铃桥", Vector3(6.0, 21.0, -9720.0), Color("#e6c879"))
	_create_label("雪眼台", Vector3(122.0, 34.0, -9674.0), Color("#d4f4ff"))
	_create_label("缆道回坡", Vector3(142.0, 44.0, -9644.0), Color("#d4f4ff"))

func _create_route(route_name: String, points: Array, width: float, material: Material, y_offset: float) -> void:
	var route_root := Node3D.new()
	route_root.name = route_name
	add_child(route_root)
	for index in range(points.size() - 1):
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		a.y = floor_height(a) + y_offset
		b.y = floor_height(b) + y_offset
		var deck := _beam_between("RouteSegment_%02d" % index, a, b, width, 0.42, material, route_root)
		if route_name.begins_with("HighRoute"):
			deck.add_to_group("07_glacier_low_detail")
	for point in points:
		var p: Vector3 = point
		p.y = floor_height(p) + y_offset + 0.4
		_mesh_box("SnowFootprint", p, Vector3(0.65, 0.06, 1.4), dark_ice_material, route_root)

func _create_bridge(a: Vector3, b: Vector3) -> void:
	var start := a
	var end := b
	start.y = floor_height(start) + 2.0
	end.y = floor_height(end) + 2.0
	var bridge_root := Node3D.new()
	bridge_root.name = "牧铃桥"
	add_child(bridge_root)
	_beam_between("BridgeDeck", start, end, 5.5, 0.55, wood_material, bridge_root)
	for side in [-1.0, 1.0]:
		var rail_a := start + Vector3(0.0, 2.6, side * 2.4)
		var rail_b := end + Vector3(0.0, 2.6, side * 2.4)
		_beam_between("BridgeRail", rail_a, rail_b, 0.18, 0.18, wood_material, bridge_root)
	bridge_root.add_to_group("07_glacier_low_detail")

func _create_waterways() -> void:
	_create_water_pool("WarmSpring", Vector3(-122.0, floor_height(Vector3(-122.0, 0.0, -10032.0)) + 0.3, -10032.0), Vector2(26.0, 18.0))
	_create_water_pool("ValleyChannel", Vector3(6.0, floor_height(Vector3(6.0, 0.0, -9708.0)) + 0.25, -9708.0), Vector2(12.0, 104.0))
	_create_label("暖汤码头", Vector3(-122.0, 12.0, -10015.0), Color("#ffd68a"))
	var gate_positions := [
		Vector3(-4096.0, 0.0, -8704.0),
		Vector3(4096.0, 0.0, -9600.0),
		Vector3(1152.0, 0.0, -4096.0)
	]
	var gate_names := ["NN", "NE", "CN"]
	for index in range(gate_positions.size()):
		anchor_cache.append({
			"id": "07_glacier_gate_" + gate_names[index].to_lower(),
			"kind": "water_gate",
			"position": gate_positions[index],
			"width_m": 128.0,
			"water_level_m": 0.0
		})

func _create_water_pool(pool_name: String, position: Vector3, size: Vector2) -> void:
	var pool := _mesh_box(pool_name, position, Vector3(size.x, 0.18, size.y), water_material)
	pool.add_to_group("07_glacier_low_detail")

func _create_focus_beacon() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.7
	mesh.height = 1.4
	focus_beacon = MeshInstance3D.new()
	focus_beacon.name = "FocusBeacon"
	focus_beacon.mesh = mesh
	focus_beacon.material_override = warm_material
	add_child(focus_beacon)
	set_focus(focus_point)

func _create_warm_light(parent: Node, position: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "WarmAmberLight"
	light.position = position
	light.light_color = Color("#ffb45f")
	light.omni_range = 18.0
	light.light_energy = 1.8
	parent.add_child(light)
	warm_lights.append(light)
	return light

func _create_label(text_value: String, position: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text_value
	label.position = position
	label.font_size = 32
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = Color(0.02, 0.08, 0.12, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)

func _mesh_box(node_name: String, position: Vector3, size: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

func _beam_between(node_name: String, a: Vector3, b: Vector3, width: float, thickness: float, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, thickness, a.distance_to(b))
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.position = (a + b) * 0.5
	parent.add_child(node)
	node.look_at_from_position(node.position, b, Vector3.UP)
	return node

func _in_box_2d(p: Vector3, center: Vector2, half_size: Vector2) -> bool:
	return abs(p.x - center.x) <= half_size.x and abs(p.z - center.y) <= half_size.y

func _anchor_cache() -> void:
	anchor_cache.append_array([
		{"id": "07_glacier_warm_soup_dock", "kind": "safe_port", "position": Vector3(-122.0, 7.0, -10032.0)},
		{"id": "07_glacier_bell_bridge", "kind": "bridge", "position": Vector3(6.0, 9.0, -9706.0)},
		{"id": "07_glacier_cheese_cellar", "kind": "interior", "position": Vector3(-30.0, 6.0, -9744.0)},
		{"id": "07_glacier_backwind_corridor", "kind": "safe_route", "position": Vector3(72.0, 9.0, -9788.0)},
		{"id": "07_glacier_icefall_foot", "kind": "high_route", "position": Vector3(90.0, 58.0, -9858.0)},
		{"id": "07_glacier_ice_trough", "kind": "high_route", "position": Vector3(58.0, 26.0, -9824.0)},
		{"id": "07_glacier_snow_eye_platform", "kind": "high_route", "position": Vector3(122.0, 34.0, -9688.0)},
		{"id": "07_glacier_cable_return_slope", "kind": "high_route", "position": Vector3(142.0, 46.0, -9644.0)},
		{"id": "07_glacier_warm_respawn", "kind": "respawn", "position": Vector3(-92.0, 7.0, -9758.0)},
		{"id": "07_glacier_room_shelter", "kind": "safe_room", "position": Vector3(-92.0, 5.0, -9758.0)}
	])
