extends Node3D
class_name CeladonModule

const NO_FLOOR := -1.0e20
const TILE_ORIGIN := Vector2(-10240.0, -256.0)
const TILE_SIZE := 512.0

var _route_points: Array = []
var _anchor_records: Array = []
var _blocked_rects: Array = []
var _low_detail := false
var _night := 0.0
var _focus := Vector3.ZERO
var _interacted: Dictionary = {}
var _sea_material: StandardMaterial3D

func _ready() -> void:
	_load_route()
	_load_anchors()
	_build_module()

func set_focus(p: Vector3) -> void:
	_focus = p
	var detail_nodes := get_tree().get_nodes_in_group("celadon_detail")
	for node in detail_nodes:
		if is_instance_valid(node):
			node.visible = not _low_detail or node.global_position.distance_to(_focus) < 160.0

func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	for node in get_tree().get_nodes_in_group("celadon_lantern"):
		if node is OmniLight3D:
			node.light_energy = lerpf(0.75, 3.5, _night)
	for node in get_tree().get_nodes_in_group("celadon_fire"):
		if node is OmniLight3D:
			node.light_energy = lerpf(0.9, 4.0, _night)

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	set_focus(_focus)

func floor_height(p: Vector3) -> float:
	if p.x >= TILE_ORIGIN.x and p.x < TILE_ORIGIN.x + TILE_SIZE and p.z >= TILE_ORIGIN.y and p.z < TILE_ORIGIN.y + TILE_SIZE:
		return _height_formula(p.x, p.z)
	if p.x > -10170.0 and p.x < -10030.0 and p.z > 40.0 and p.z < 220.0:
		return _height_formula(p.x, clampf(p.z, -256.0, 255.0))
	return NO_FLOOR

func blocked(p: Vector3) -> bool:
	for rect in _blocked_rects:
		if rect.has_point(Vector2(p.x, p.z)):
			return true
	return false

func anchors() -> Array:
	return _anchor_records.duplicate(true)

func activate_anchor(anchor_id: String) -> String:
	for record in _anchor_records:
		if String(record.get("id", "")) == anchor_id:
			_interacted[anchor_id] = true
			return _interaction_text(String(record.get("kind", "")))
	return "这里没有可识别的挂点。"

func _load_route() -> void:
	var file := FileAccess.open("res://districts/glass_tide/modules/05_celadon/route.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var raw_points: Array = parsed.get("points", [])
		for raw in raw_points:
			_route_points.append(Vector3(float(raw.get("x", 0.0)), 0.0, float(raw.get("z", 0.0))))

func _load_anchors() -> void:
	var file := FileAccess.open("res://districts/glass_tide/modules/05_celadon/anchors.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Array:
		return
	for raw in parsed:
		var position_data: Array = raw.get("position", [0.0, 0.0, 0.0])
		_anchor_records.append({
			"id": String(raw.get("id", "")),
			"kind": String(raw.get("kind", "")),
			"position": Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
		})

func _build_module() -> void:
	var terrain := Node3D.new()
	terrain.name = "CeladonTerrain"
	add_child(terrain)
	_build_terrain(terrain)
	_build_sea()
	_build_route_guides()
	_build_distant_port_reference()
	_build_village()
	_build_orchard()
	_build_shelter_and_fire()
	_build_boat_deck()
	_build_anchor_markers()
	set_night(0.0)

func _height_formula(x: float, z: float) -> float:
	var hill_center := Vector2(-10020.0, 48.0)
	var distance := Vector2(x, z).distance_to(hill_center)
	var ridge := clampf(1.0 - distance / 235.0, 0.0, 1.0)
	var rolling := 1.15 + 2.1 * ridge
	rolling += 0.34 * sin((x + 10000.0) * 0.045) * cos((z - 20.0) * 0.036)
	var beach_lift := clampf((x + 10240.0) / 140.0, 0.0, 1.0) * 0.35
	return maxf(0.18, rolling + beach_lift)

func _build_terrain(parent: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var divisions := 32
	var step := TILE_SIZE / float(divisions)
	for z_index in range(divisions):
		for x_index in range(divisions):
			var x0 := TILE_ORIGIN.x + x_index * step
			var x1 := x0 + step
			var z0 := TILE_ORIGIN.y + z_index * step
			var z1 := z0 + step
			var p00 := Vector3(x0, _height_formula(x0, z0), z0)
			var p10 := Vector3(x1, _height_formula(x1, z0), z0)
			var p01 := Vector3(x0, _height_formula(x0, z1), z1)
			var p11 := Vector3(x1, _height_formula(x1, z1), z1)
			surface.set_uv(Vector2(0.0, 0.0))
			surface.add_vertex(p00)
			surface.set_uv(Vector2(1.0, 0.0))
			surface.add_vertex(p10)
			surface.set_uv(Vector2(0.0, 1.0))
			surface.add_vertex(p01)
			surface.set_uv(Vector2(1.0, 0.0))
			surface.add_vertex(p10)
			surface.set_uv(Vector2(1.0, 1.0))
			surface.add_vertex(p11)
			surface.set_uv(Vector2(0.0, 1.0))
			surface.add_vertex(p01)
	surface.generate_normals()
	var mesh := surface.commit()
	var ground := MeshInstance3D.new()
	ground.name = "HandFinishedCeladonGround"
	ground.mesh = mesh
	ground.material_override = _make_material(Color("#718f83"), 0.94)
	parent.add_child(ground)

func _build_sea() -> void:
	_sea_material = _make_material(Color("#0d5d67"), 0.22, Color("#0c6870"), 0.22)
	_sea_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sea_material.albedo_color.a = 0.78
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(24000.0, 14000.0)
	var sea := MeshInstance3D.new()
	sea.name = "CeladonSea"
	sea.position = Vector3(-8000.0, 0.0, 0.0)
	sea.mesh = sea_mesh
	sea.material_override = _sea_material
	add_child(sea)

func _build_route_guides() -> void:
	if _route_points.size() < 2:
		return
	var route_parent := Node3D.new()
	route_parent.name = "WestToDockWaterway"
	add_child(route_parent)
	var water_surface := SurfaceTool.new()
	water_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(_route_points.size() - 1):
		var a: Vector3 = _route_points[index]
		var b: Vector3 = _route_points[index + 1]
		var direction := Vector2(b.x - a.x, b.z - a.z).normalized()
		var side := Vector2(-direction.y, direction.x) * 24.0
		var a_left := Vector3(a.x + side.x, -0.06, a.z + side.y)
		var a_right := Vector3(a.x - side.x, -0.06, a.z - side.y)
		var b_left := Vector3(b.x + side.x, -0.06, b.z + side.y)
		var b_right := Vector3(b.x - side.x, -0.06, b.z - side.y)
		water_surface.set_uv(Vector2(0.0, 0.0))
		water_surface.add_vertex(a_left)
		water_surface.set_uv(Vector2(1.0, 0.0))
		water_surface.add_vertex(b_left)
		water_surface.set_uv(Vector2(0.0, 1.0))
		water_surface.add_vertex(a_right)
		water_surface.set_uv(Vector2(1.0, 0.0))
		water_surface.add_vertex(b_left)
		water_surface.set_uv(Vector2(1.0, 1.0))
		water_surface.add_vertex(b_right)
		water_surface.set_uv(Vector2(0.0, 1.0))
		water_surface.add_vertex(a_right)
		if index % 2 == 0:
			_add_route_lantern(route_parent, a + Vector3(0.0, 0.8, 0.0), index)
	_add_route_lantern(route_parent, _route_points.back() + Vector3(0.0, 0.8, 0.0), _route_points.size())
	_add_branch_guide(route_parent, [
		Vector3(-10048.0, 0.0, -4096.0),
		Vector3(-10112.0, 0.0, -3072.0),
		Vector3(-10240.0, 0.0, -2048.0)
	], "NorthWest")
	_add_branch_guide(route_parent, [
		Vector3(-9344.0, 0.0, 4096.0),
		Vector3(-9600.0, 0.0, 3072.0),
		Vector3(-9920.0, 0.0, 2048.0)
	], "WestSouth")
	water_surface.generate_normals()
	var water_mesh := MeshInstance3D.new()
	water_mesh.name = "MeasuredSafeCorridor48m"
	water_mesh.mesh = water_surface.commit()
	water_mesh.material_override = _sea_material
	route_parent.add_child(water_mesh)
	_add_bird_flock(route_parent, Vector3(-14700.0, 14.0, -980.0))
	_add_bird_flock(route_parent, Vector3(-10490.0, 20.0, -1005.0))
	_add_bird_flock(route_parent, Vector3(-4200.0, 16.0, -740.0))

func _add_branch_guide(parent: Node3D, points: Array, branch_name: String) -> void:
	var branch_parent := Node3D.new()
	branch_parent.name = "%sBranchWaterway" % branch_name
	parent.add_child(branch_parent)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(points.size() - 1):
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		var direction := Vector2(b.x - a.x, b.z - a.z).normalized()
		var side := Vector2(-direction.y, direction.x) * 24.0
		var a_left := Vector3(a.x + side.x, -0.06, a.z + side.y)
		var a_right := Vector3(a.x - side.x, -0.06, a.z - side.y)
		var b_left := Vector3(b.x + side.x, -0.06, b.z + side.y)
		var b_right := Vector3(b.x - side.x, -0.06, b.z - side.y)
		surface.add_vertex(a_left)
		surface.add_vertex(b_left)
		surface.add_vertex(a_right)
		surface.add_vertex(b_left)
		surface.add_vertex(b_right)
		surface.add_vertex(a_right)
		if index == 0:
			_add_route_lantern(branch_parent, a + Vector3(0.0, 0.8, 0.0), index)
	surface.generate_normals()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "SafeBranchCorridor48m"
	mesh_instance.mesh = surface.commit()
	mesh_instance.material_override = _sea_material
	branch_parent.add_child(mesh_instance)

func _build_distant_port_reference() -> void:
	var port := Node3D.new()
	port.name = "MainPortReference"
	add_child(port)
	_add_box(port, Vector3(-96.0, 0.55, 64.0), Vector3(28.0, 0.55, 6.0), _make_material(Color("#745139"), 0.88), true, "Dock")
	_add_box(port, Vector3(-66.0, 0.9, 64.0), Vector3(1.4, 1.8, 1.4), _make_material(Color("#b9d6c5"), 0.72), false, "SpawnBeacon")
	_add_box(port, Vector3(736.0, 1.0, -736.0), Vector3(2.0, 2.0, 2.0), _make_material(Color("#d6ae6a"), 0.72, Color("#b67b2a"), 0.25), false, "SummitReference")
	_add_lantern(port, Vector3(-96.0, 2.4, 64.0), 2.0)

func _build_village() -> void:
	var village := Node3D.new()
	village.name = "CitrusFishingVillage"
	add_child(village)
	_add_house(village, Vector3(-10070.0, 2.7, -42.0), Vector3(24.0, 5.0, 18.0), Color("#b9a586"), Color("#346b69"), "FishersHouse")
	_add_house(village, Vector3(-10112.0, 2.8, -16.0), Vector3(20.0, 5.0, 16.0), Color("#c7b48d"), Color("#427778"), "PickleWorkshop")
	_add_house(village, Vector3(-10036.0, 2.9, 12.0), Vector3(18.0, 5.5, 14.0), Color("#aa9a7f"), Color("#2e5f62"), "SaltDryingShed")
	_add_box(village, Vector3(-10090.0, 1.2, -80.0), Vector3(88.0, 0.35, 4.0), _make_material(Color("#6a4d38"), 0.9), true, "TreeShadePath")
	_add_box(village, Vector3(-10070.0, 1.0, -102.0), Vector3(54.0, 0.28, 5.0), _make_material(Color("#93745d"), 0.92), true, "LandingWalkway")
	_register_blocker(Vector3(-10070.0, 2.7, -42.0), Vector3(24.0, 5.0, 18.0))
	_register_blocker(Vector3(-10112.0, 2.8, -16.0), Vector3(20.0, 5.0, 16.0))
	_register_blocker(Vector3(-10036.0, 2.9, 12.0), Vector3(18.0, 5.5, 14.0))
	_add_lantern(village, Vector3(-10081.0, 5.0, -55.0), 1.5)
	_add_lantern(village, Vector3(-10067.0, 4.9, -91.0), 1.3)

func _build_orchard() -> void:
	var orchard := Node3D.new()
	orchard.name = "AmberCitrusOrchard"
	add_child(orchard)
	var citrus_positions := [
		Vector3(-10174.0, 5.4, -6.0),
		Vector3(-10138.0, 6.2, 18.0),
		Vector3(-10105.0, 5.5, 52.0),
		Vector3(-10166.0, 5.8, 75.0),
		Vector3(-10115.0, 6.1, 98.0)
	]
	for index in range(citrus_positions.size()):
		_add_citrus_tree(orchard, citrus_positions[index], index)

func _build_shelter_and_fire() -> void:
	var detail := Node3D.new()
	detail.name = "ShelterAndFire"
	add_child(detail)
	_add_box(detail, Vector3(-10128.0, 3.2, 92.0), Vector3(18.0, 0.35, 12.0), _make_material(Color("#6f4d39"), 0.95), true, "RainShelterFloor")
	_add_box(detail, Vector3(-10128.0, 7.1, 92.0), Vector3(20.0, 0.25, 14.0), _make_material(Color("#3e6b68"), 0.88), true, "RainShelterCanopy")
	_add_box(detail, Vector3(-10136.0, 5.2, 92.0), Vector3(0.6, 4.0, 0.6), _make_material(Color("#59402e"), 0.94), true, "ShelterPostA")
	_add_box(detail, Vector3(-10120.0, 5.2, 92.0), Vector3(0.6, 4.0, 0.6), _make_material(Color("#59402e"), 0.94), true, "ShelterPostB")
	_add_campfire(detail, Vector3(-10096.0, 2.5, 78.0))
	_add_well(detail, Vector3(-10074.0, 2.8, -22.0))
	_register_blocker(Vector3(-10128.0, 5.0, 92.0), Vector3(20.0, 5.0, 14.0))

func _build_boat_deck() -> void:
	var boat := Node3D.new()
	boat.name = "ShelteredBoatDeck"
	add_child(boat)
	_add_box(boat, Vector3(-10186.0, 1.45, -206.0), Vector3(20.0, 0.6, 6.0), _make_material(Color("#6c4d36"), 0.86), true, "SkiffDeck")
	_add_box(boat, Vector3(-10186.0, 2.4, -206.0), Vector3(1.2, 2.0, 1.2), _make_material(Color("#bfa070"), 0.8), true, "SkiffMast")
	_add_box(boat, Vector3(-10186.0, 3.8, -206.0), Vector3(0.25, 2.3, 6.0), _make_material(Color("#e8d8a9"), 0.72), false, "SkiffSail")
	_add_lantern(boat, Vector3(-10178.0, 2.8, -206.0), 1.8)

func _build_anchor_markers() -> void:
	var anchors_parent := Node3D.new()
	anchors_parent.name = "InteractionAnchors"
	add_child(anchors_parent)
	for record in _anchor_records:
		var marker := Node3D.new()
		marker.name = String(record.get("id", "anchor"))
		marker.set_meta("anchor_id", String(record.get("id", "")))
		marker.set_meta("anchor_kind", String(record.get("kind", "")))
		marker.position = record.get("position", Vector3.ZERO)
		marker.add_to_group("celadon_detail")
		anchors_parent.add_child(marker)
		_add_anchor_marker(marker, String(record.get("kind", "")))

func _add_anchor_marker(parent: Node3D, kind: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.18
	mesh.bottom_radius = 0.30
	mesh.height = 0.08
	mesh.radial_segments = 12
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	marker.material_override = _make_material(_kind_color(kind), 0.55, _kind_color(kind), 0.2)
	parent.add_child(marker)
	if kind in ["return_beacon", "rain_shelter", "fresh_water", "temporary_campfire"]:
		_add_lantern(parent, Vector3(0.0, 0.8, 0.0), 0.8)

func _add_house(parent: Node3D, position: Vector3, size: Vector3, wall_color: Color, roof_color: Color, node_name: String) -> void:
	var house := Node3D.new()
	house.name = node_name
	house.position = position
	parent.add_child(house)
	_add_box(house, Vector3.ZERO, size, _make_material(wall_color, 0.93), true, "WallVolume")
	var roof := CylinderMesh.new()
	roof.top_radius = 0.0
	roof.bottom_radius = maxf(size.x, size.z) * 0.38
	roof.height = 3.2
	roof.radial_segments = 4
	var roof_node := MeshInstance3D.new()
	roof_node.position = Vector3(0.0, size.y * 0.5 + 1.25, 0.0)
	roof_node.rotation.y = PI * 0.25
	roof_node.mesh = roof
	roof_node.material_override = _make_material(roof_color, 0.86)
	house.add_child(roof_node)
	_add_box(house, Vector3(0.0, -size.y * 0.1, size.z * 0.5 + 0.08), Vector3(4.0, 3.1, 0.22), _make_material(Color("#4b3a2c"), 0.96), false, "Door")

func _add_citrus_tree(parent: Node3D, position: Vector3, index: int) -> void:
	var tree := Node3D.new()
	tree.name = "CitrusTree_%02d" % index
	tree.position = position
	parent.add_child(tree)
	tree.add_to_group("celadon_detail")
	_add_cylinder(tree, Vector3(0.0, 1.7, 0.0), 0.34, 3.4, _make_material(Color("#6d4e34"), 0.92), "Trunk")
	for offset in [Vector3(-1.1, 3.6, 0.0), Vector3(0.9, 3.9, 0.4), Vector3(0.0, 4.2, -0.7), Vector3(0.5, 4.6, 0.0)]:
		_add_sphere(tree, offset, 1.35, _make_material(Color("#567d59"), 0.9), "LeafMass")
	for fruit_offset in [Vector3(-0.55, 3.8, 0.85), Vector3(0.65, 4.2, -0.35), Vector3(0.2, 4.8, 0.45)]:
		_add_sphere(tree, fruit_offset, 0.22, _make_material(Color("#d78b35"), 0.68, Color("#7b3d12"), 0.04), "CitrusFruit")

func _add_well(parent: Node3D, position: Vector3) -> void:
	var well := Node3D.new()
	well.name = "FreshWaterWell"
	well.position = position
	parent.add_child(well)
	_add_cylinder(well, Vector3.ZERO, 1.4, 0.9, _make_material(Color("#9eb4a4"), 0.82), "StoneRing")
	_add_cylinder(well, Vector3(0.0, 0.5, 0.0), 0.9, 0.08, _make_material(Color("#275d61"), 0.3, Color("#0e8b91"), 0.25), "Water")

func _add_campfire(parent: Node3D, position: Vector3) -> void:
	var fire := Node3D.new()
	fire.name = "TemporaryCampfire"
	fire.position = position
	parent.add_child(fire)
	_add_sphere(fire, Vector3.ZERO, 0.42, _make_material(Color("#e9a13b"), 0.44, Color("#ff7d1b"), 2.2), "FireCore")
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		_add_cylinder(fire, Vector3(cos(angle) * 0.65, 0.0, sin(angle) * 0.65), 0.14, 1.3, _make_material(Color("#684732"), 0.92), "Firewood")
	var light := OmniLight3D.new()
	light.light_color = Color("#f9a94a")
	light.omni_range = 11.0
	light.light_energy = 0.9
	light.position = Vector3(0.0, 1.2, 0.0)
	light.add_to_group("celadon_fire")
	fire.add_child(light)

func _add_route_lantern(parent: Node3D, position: Vector3, index: int) -> void:
	var marker := Node3D.new()
	marker.name = "CeramicFlame_%02d" % index
	marker.position = position
	parent.add_child(marker)
	_add_cylinder(marker, Vector3(0.0, 0.7, 0.0), 0.24, 1.4, _make_material(Color("#7b5b45"), 0.83), "Pole")
	_add_sphere(marker, Vector3(0.0, 1.45, 0.0), 0.26, _make_material(Color("#f0a04b"), 0.43, Color("#e96c1e"), 2.0), "Flame")
	var light := OmniLight3D.new()
	light.light_color = Color("#f2ae63")
	light.omni_range = 10.0
	light.light_energy = 0.75
	light.position = Vector3(0.0, 1.5, 0.0)
	light.add_to_group("celadon_lantern")
	marker.add_child(light)

func _add_bird_flock(parent: Node3D, center: Vector3) -> void:
	for index in range(5):
		var bird := Node3D.new()
		bird.name = "SeaBird_%02d" % index
		bird.position = center + Vector3(float(index - 2) * 8.0, sin(float(index) * 1.5) * 1.4, cos(float(index) * 0.7) * 5.0)
		bird.add_to_group("celadon_detail")
		parent.add_child(bird)
		_add_box(bird, Vector3.ZERO, Vector3(1.5, 0.08, 0.38), _make_material(Color("#f1ead9"), 0.72), false, "Wing")

func _add_lantern(parent: Node3D, position: Vector3, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = position
	lamp.light_color = Color("#efb36a")
	lamp.omni_range = 8.0
	lamp.light_energy = energy
	lamp.add_to_group("celadon_lantern")
	parent.add_child(lamp)

func _add_box(parent: Node3D, position: Vector3, size: Vector3, material: Material, collision: bool, node_name: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.name = "%sCollision" % node_name
		body.position = position
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)
	return instance

func _add_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, material: Material, node_name: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _add_sphere(parent: Node3D, position: Vector3, radius: float, material: Material, node_name: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _register_blocker(center: Vector3, size: Vector3) -> void:
	_blocked_rects.append(Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z))

func _make_material(color: Color, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	return material

func _kind_color(kind: String) -> Color:
	match kind:
		"citrus_harvest":
			return Color("#e2a044")
		"shell_pickup":
			return Color("#d7d2bd")
		"fresh_water":
			return Color("#72d9d1")
		"rain_shelter":
			return Color("#75a8a1")
		"temporary_campfire":
			return Color("#e8893e")
		"boat_deck":
			return Color("#b9875a")
		"high_watch":
			return Color("#c2d7a2")
		"return_beacon":
			return Color("#f0b36a")
		_:
			return Color("#94c6b9")

func _interaction_text(kind: String) -> String:
	match kind:
		"citrus_harvest":
			return "采下成熟柑果：清甜的香气把归港路记在舌尖。"
		"shell_pickup":
			return "拾起潮线里的青瓷色贝壳。"
		"fresh_water":
			return "汲取淡水：可以补足横渡后的水囊。"
		"rain_shelter":
			return "进入苫棚避雨：雨声被柑叶和旧木分开。"
		"temporary_campfire":
			return "放下临时营火：火光会成为反向回航的暖色坐标。"
		"boat_deck":
			return "登上避风坞小艇甲板：低浪时可观察西进港灯号。"
		"high_watch":
			return "站上高坡：港湾、鸟群和归航灯列在同一视线里。"
		"return_beacon":
			return "记住返航灯号：夜间按琥珀—青碧—琥珀节奏回港。"
		_:
			return "这里可以停留片刻。"
