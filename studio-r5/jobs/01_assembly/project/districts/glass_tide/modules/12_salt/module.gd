extends Node3D
class_name SaltVillageModule

const TILE_SIZE := 256.0
const PATCH_MIN_X := -10496.0
const PATCH_MAX_X := -9984.0
const PATCH_MIN_Z := 10240.0
const PATCH_MAX_Z := 10752.0
const FOCUS := Vector3(-10240.0, 0.0, 10496.0)
const ISLAND_SEA_LEVEL := 0.0

var _detail_root: Node3D
var _terrain_root: Node3D
var _water_root: Node3D
var _town_root: Node3D
var _sun: DirectionalLight3D
var _night_lanterns: Array[OmniLight3D] = []
var _windmill_rotor: Node3D
var _night_amount := 0.0
var _low_detail := false
var _focus := FOCUS
var _materials: Dictionary = {}
var _anchors: Array[Dictionary] = []
var _blocking_rects: Array[Rect2] = []
var _blocking_circles: Array[Dictionary] = []

func _ready() -> void:
	_build_module()

func _process(delta: float) -> void:
	if _windmill_rotor and not _low_detail:
		_windmill_rotor.rotation.z += delta * 0.32

func set_focus(p: Vector3) -> void:
	_focus = p
	if _detail_root:
		_detail_root.position = Vector3.ZERO

func set_night(amount: float) -> void:
	_night_amount = clampf(amount, 0.0, 1.0)
	if _sun:
		_sun.light_energy = lerpf(1.25, 0.28, _night_amount)
		_sun.light_color = Color("#d8edff").lerp(Color("#7587c4"), _night_amount)
	for lantern in _night_lanterns:
		if is_instance_valid(lantern):
			lantern.visible = _night_amount > 0.05
			lantern.light_energy = lerpf(0.0, 3.2, _night_amount)
	for key in ["window", "warm_light"]:
		if _materials.has(key):
			var material: StandardMaterial3D = _materials[key]
			material.emission_energy_multiplier = lerpf(0.0, 2.6, _night_amount)

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	if _detail_root:
		_detail_root.visible = not enabled

func floor_height(p: Vector3) -> float:
	if p.x < PATCH_MIN_X or p.x > PATCH_MAX_X or p.z < PATCH_MIN_Z or p.z > PATCH_MAX_Z:
		return -INF
	return _height_m(p.x, p.z)

func blocked(p: Vector3) -> bool:
	for rect in _blocking_rects:
		if rect.has_point(Vector2(p.x, p.z)):
			return true
	for circle in _blocking_circles:
		var center: Vector2 = circle.center
		var radius: float = circle.radius
		if Vector2(p.x, p.z).distance_to(center) <= radius:
			return true
	return false

func anchors() -> Array:
	return _anchors.duplicate(true)

func _build_module() -> void:
	_materials = _make_materials()
	_terrain_root = Node3D.new()
	_terrain_root.name = "Terrain_4Tiles"
	add_child(_terrain_root)
	_water_root = Node3D.new()
	_water_root.name = "SaltWaterSystem"
	add_child(_water_root)
	_town_root = Node3D.new()
	_town_root.name = "WhiteWallTown"
	add_child(_town_root)
	_detail_root = Node3D.new()
	_detail_root.name = "FineDetails"
	add_child(_detail_root)
	_build_terrain()
	_build_water_system()
	_build_town()
	_build_windmill()
	_build_route_details()
	_build_lighting()
	_register_anchors()
	set_night(_night_amount)

func _make_materials() -> Dictionary:
	var result: Dictionary = {}
	result.ground = _material(Color("#9a8067"), 0.92, 0.08)
	result.ground_light = _material(Color("#c4a988"), 0.88, 0.12)
	result.white_wall = _material(Color("#e9e3d2"), 0.84, 0.04)
	result.wall_shadow = _material(Color("#b8c0ba"), 0.9, 0.02)
	result.roof = _material(Color("#7a4d3a"), 0.9, 0.06)
	result.wood = _material(Color("#5c3e2d"), 0.88, 0.05)
	result.stone = _material(Color("#5f7472"), 0.92, 0.08)
	result.salt = _material(Color("#ead7c0"), 0.58, 0.34)
	result.salt_crust = _material(Color("#f4eee2"), 0.46, 0.48)
	result.water = _material(Color("#5ca6a2"), 0.18, 0.66)
	result.water.albedo_color = Color("#5ca6a2")
	result.window = _emissive_material(Color("#f2b15d"), Color("#f2b15d"), 0.0)
	result.warm_light = _emissive_material(Color("#f6c46e"), Color("#f6c46e"), 0.0)
	result.canvas = _material(Color("#d0b28a"), 0.78, 0.02)
	result.iron = _material(Color("#43585b"), 0.52, 0.34)
	return result

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _emissive_material(color: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color, 0.42, 0.05)
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = energy
	return material

func _height_m(x: float, z: float) -> float:
	var dx := x - FOCUS.x
	var dz := z - FOCUS.z
	var slope := clampf((dx + 256.0) / 512.0, 0.0, 1.0) * 16.0
	var terrace := floorf((slope + 1.5) / 3.5) * 3.5
	var contour := sin(dx * 0.035) * 0.34 + cos(dz * 0.029) * 0.26
	var drainage := sin((dx + dz) * 0.012) * 0.18
	var height := 2.4 + terrace + contour + drainage
	if _in_rect(x, z, Rect2(-10435.0, 10272.0, 170.0, 80.0)):
		height = 2.1 + contour * 0.15
	if _in_rect(x, z, Rect2(-10362.0, 10392.0, 130.0, 76.0)):
		height = 2.4 + contour * 0.12
	if _in_rect(x, z, Rect2(-10206.0, 10496.0, 172.0, 100.0)):
		height = 11.5 + contour * 0.25
	return height

func _in_rect(x: float, z: float, rect: Rect2) -> bool:
	return rect.has_point(Vector2(x, z))

func _build_terrain() -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "SteppedCoastalGround"
	mesh_instance.mesh = _make_terrain_mesh()
	mesh_instance.material_override = _materials.ground
	_terrain_root.add_child(mesh_instance)
	var terrace_band := _box("TerraceBand", Vector3(-10070.0, 10.8, 10542.0), Vector3(245.0, 0.6, 220.0), _materials.ground_light)
	_terrain_root.add_child(terrace_band)
	_blocking_rects.append(Rect2(-10198.0, 10498.0, 152.0, 90.0))
	_blocking_rects.append(Rect2(-10076.0, 10618.0, 126.0, 76.0))

func _make_terrain_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_materials.ground)
	var grid := 32
	for z in range(grid):
		for x in range(grid):
			var x0 := PATCH_MIN_X + float(x) * TILE_SIZE / grid
			var x1 := PATCH_MIN_X + float(x + 1) * TILE_SIZE / grid
			var z0 := PATCH_MIN_Z + float(z) * TILE_SIZE / grid
			var z1 := PATCH_MIN_Z + float(z + 1) * TILE_SIZE / grid
			_add_ground_triangle(surface, Vector3(x0, _height_m(x0, z0), z0), Vector3(x1, _height_m(x1, z0), z0), Vector3(x1, _height_m(x1, z1), z1))
			_add_ground_triangle(surface, Vector3(x0, _height_m(x0, z0), z0), Vector3(x1, _height_m(x1, z1), z1), Vector3(x0, _height_m(x0, z1), z1))
	surface.generate_normals()
	return surface.commit()

func _add_ground_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var tint := Color("#9a8067")
	if a.y > 10.0:
		tint = Color("#b79876")
	surface.set_color(tint)
	surface.add_vertex(a)
	surface.set_color(tint.lightened(0.025))
	surface.add_vertex(b)
	surface.set_color(tint.darkened(0.02))
	surface.add_vertex(c)

func _build_water_system() -> void:
	_add_pool("RoseSaltPool_A", Vector3(-10350.0, 2.26, 10312.0), Vector3(160.0, 0.12, 72.0))
	_add_pool("RoseSaltPool_B", Vector3(-10298.0, 2.58, 10430.0), Vector3(118.0, 0.12, 70.0))
	_add_channel("InletChannel", Vector3(-10444.0, 2.2, 10466.0), Vector3(22.0, 0.18, 212.0), 0.0)
	_add_channel("DrainageChannel", Vector3(-10188.0, 6.35, 10510.0), Vector3(18.0, 0.18, 210.0), 0.0)
	_add_pool("CrystalPool", Vector3(-10246.0, 3.18, 10392.0), Vector3(72.0, 0.1, 52.0))

func _add_pool(name: String, position: Vector3, size: Vector3) -> void:
	var pool := _box(name, position, size, _materials.water)
	_water_root.add_child(pool)
	var crust := _box(name + "_SaltRim", position + Vector3(0.0, -0.04, 0.0), Vector3(size.x + 4.0, 0.08, size.z + 4.0), _materials.salt_crust)
	_water_root.add_child(crust)

func _add_channel(name: String, position: Vector3, size: Vector3, rotation_y: float) -> void:
	var channel := _box(name, position, size, _materials.water)
	channel.rotation.y = rotation_y
	_water_root.add_child(channel)
	var bank := _box(name + "_StoneBank", position + Vector3(0.0, -0.08, 0.0), Vector3(size.x + 4.0, 0.18, size.z + 4.0), _materials.stone)
	bank.rotation.y = rotation_y
	_water_root.add_child(bank)

func _build_town() -> void:
	_add_house("WhiteHouse_01", Vector3(-10182.0, 13.2, 10518.0), Vector3(66.0, 24.0, 52.0), 0.04)
	_add_house("WhiteHouse_02", Vector3(-10078.0, 16.8, 10568.0), Vector3(58.0, 30.0, 46.0), -0.06)
	_add_house("WhiteHouse_03", Vector3(-10038.0, 20.0, 10660.0), Vector3(74.0, 34.0, 50.0), 0.0)
	_add_house("MochiWorkshop", Vector3(-10100.0, 12.9, 10498.0), Vector3(48.0, 22.0, 38.0), -0.02)
	_add_warehouse(Vector3(-10300.0, 5.1, 10486.0))
	_add_tea_platform(Vector3(-10008.0, 30.2, 10682.0))
	_add_interior_corridor(Vector3(-10118.0, 17.0, 10538.0))
	_add_road(Vector3(-10386.0, 3.0, 10528.0), Vector3(24.0, 0.22, 390.0), 0.0)
	_add_road(Vector3(-10164.0, 11.0, 10535.0), Vector3(210.0, 0.22, 18.0), 0.0)

func _add_house(name: String, position: Vector3, size: Vector3, rotation_y: float) -> void:
	var root := Node3D.new()
	root.name = name
	root.position = position
	root.rotation.y = rotation_y
	_town_root.add_child(root)
	var body := _box("PlasteredBody", Vector3(0.0, 0.0, 0.0), size, _materials.white_wall)
	root.add_child(body)
	var roof := _box("ClayTileRoof", Vector3(0.0, size.y * 0.5 + 1.4, 0.0), Vector3(size.x + 8.0, 2.6, size.z + 8.0), _materials.roof)
	root.add_child(roof)
	var balcony := _box("TimberBalcony", Vector3(0.0, 1.0, size.z * 0.5 + 2.0), Vector3(size.x * 0.62, 1.4, 5.0), _materials.wood)
	root.add_child(balcony)
	for x in [-size.x * 0.26, size.x * 0.26]:
		var window := _box("WarmWindow", Vector3(x, size.y * 0.05, size.z * 0.5 + 1.2), Vector3(8.0, 10.0, 0.5), _materials.window)
		root.add_child(window)
		var light := OmniLight3D.new()
		light.name = "WindowLantern"
		light.position = Vector3(x, size.y * 0.05, size.z * 0.5 + 5.0)
		light.omni_range = 18.0
		light.light_color = Color("#f2b15d")
		light.shadow_enabled = false
		root.add_child(light)
		_night_lanterns.append(light)

func _add_warehouse(position: Vector3) -> void:
	var root := Node3D.new()
	root.name = "SaltWarehouse"
	root.position = position
	_town_root.add_child(root)
	root.add_child(_box("WarehouseBody", Vector3.ZERO, Vector3(74.0, 12.0, 42.0), _materials.wall_shadow))
	root.add_child(_box("WarehouseRoof", Vector3(0.0, 7.0, 0.0), Vector3(82.0, 2.8, 50.0), _materials.roof))
	root.add_child(_box("LoadingDeck", Vector3(0.0, -5.8, 24.0), Vector3(58.0, 1.6, 8.0), _materials.wood))
	for x in [-22.0, -7.0, 8.0, 23.0]:
		root.add_child(_box("SaltSack", Vector3(x, -3.5, 25.0), Vector3(8.0, 7.0, 6.0), _materials.salt))
	_blocking_rects.append(Rect2(position.x - 37.0, position.z - 21.0, 74.0, 42.0))

func _add_tea_platform(position: Vector3) -> void:
	var root := Node3D.new()
	root.name = "MoonTeaPlatform"
	root.position = position
	_detail_root.add_child(root)
	root.add_child(_box("Platform", Vector3.ZERO, Vector3(76.0, 1.6, 48.0), _materials.wood))
	root.add_child(_box("ClothCanopy", Vector3(0.0, 14.0, 0.0), Vector3(68.0, 0.8, 40.0), _materials.canvas))
	for x in [-28.0, 28.0]:
		for z in [-16.0, 16.0]:
			root.add_child(_cylinder("CanopyPost", Vector3(x, 7.0, z), 1.4, 14.0, _materials.wood))

func _add_interior_corridor(position: Vector3) -> void:
	var root := Node3D.new()
	root.name = "IndoorPassageToTea"
	root.position = position
	_detail_root.add_child(root)
	root.add_child(_box("PassageWallLeft", Vector3(-7.0, 0.0, 0.0), Vector3(2.0, 12.0, 46.0), _materials.white_wall))
	root.add_child(_box("PassageWallRight", Vector3(7.0, 0.0, 0.0), Vector3(2.0, 12.0, 46.0), _materials.white_wall))
	root.add_child(_box("PassageRoof", Vector3(0.0, 7.0, 0.0), Vector3(18.0, 1.8, 46.0), _materials.roof))
	root.add_child(_box("PassageFloor", Vector3(0.0, -5.8, 0.0), Vector3(14.0, 0.8, 46.0), _materials.stone))

func _add_road(position: Vector3, size: Vector3, rotation_y: float) -> void:
	var root := _box("WideCargoRoad", position, size, _materials.stone)
	root.rotation.y = rotation_y
	_town_root.add_child(root)

func _build_windmill() -> void:
	var root := Node3D.new()
	root.name = "SeaWindmill"
	root.position = Vector3(-10182.0, 8.0, 10442.0)
	_detail_root.add_child(root)
	root.add_child(_cylinder("WindmillStoneTower", Vector3(0.0, 12.0, 0.0), 5.8, 24.0, _materials.stone))
	root.add_child(_box("WindmillCap", Vector3(0.0, 25.0, 0.0), Vector3(12.0, 3.0, 12.0), _materials.roof))
	var hub := Node3D.new()
	hub.name = "WindmillRotor"
	hub.position = Vector3(0.0, 23.8, 5.8)
	root.add_child(hub)
	_windmill_rotor = hub
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var blade := _box("CanvasBlade", Vector3(0.0, 9.0, 0.0), Vector3(1.5, 17.0, 1.0), _materials.canvas)
		blade.rotation.z = angle
		hub.add_child(blade)
	_blocking_circles.append({"center": Vector2(root.position.x, root.position.z), "radius": 8.0})

func _build_route_details() -> void:
	var path_root := Node3D.new()
	path_root.name = "OldEmbankmentReturnPath"
	_detail_root.add_child(path_root)
	for index in range(14):
		var t := float(index) / 13.0
		var position := Vector3(lerpf(-10170.0, -10035.0, t), 18.5 + t * 10.0, lerpf(10480.0, 10668.0, t))
		path_root.add_child(_box("EmbankmentStone", position, Vector3(7.0, 1.2, 12.0), _materials.stone))
	for index in range(10):
		var t := float(index) / 9.0
		var position := Vector3(lerpf(-10376.0, -10218.0, t), 4.0 + t * 5.0, 10472.0)
		path_root.add_child(_box("CanalMarker", position, Vector3(5.0, 1.0, 5.0), _materials.salt_crust))

func _build_lighting() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "CoastalSun"
	_sun.rotation_degrees = Vector3(-54.0, -32.0, 0.0)
	_sun.light_color = Color("#d8edff")
	_sun.light_energy = 1.25
	_sun.shadow_enabled = true
	add_child(_sun)

func _register_anchors() -> void:
	_anchors = [
		{"id": "12_salt_focus_crossing", "kind": "tile_focus", "position": FOCUS},
		{"id": "12_salt_ws_gate", "kind": "water_gate", "position": Vector3(-9344.0, 0.0, 4096.0)},
		{"id": "12_salt_sw_gate", "kind": "water_gate", "position": Vector3(-4096.0, 0.0, 10496.0)},
		{"id": "12_salt_salt_dock", "kind": "cargo_dock", "position": Vector3(-10372.0, 3.3, 10522.0)},
		{"id": "12_salt_wide_cargo_route", "kind": "road", "position": Vector3(-10164.0, 11.0, 10535.0)},
		{"id": "12_salt_windmill", "kind": "windmill", "position": Vector3(-10182.0, 32.0, 10442.0)},
		{"id": "12_salt_indoor_corridor", "kind": "indoor_corridor", "position": Vector3(-10118.0, 17.0, 10538.0)},
		{"id": "12_salt_moon_tea", "kind": "tea_platform", "position": Vector3(-10008.0, 30.2, 10682.0)},
		{"id": "12_salt_mochi_workshop", "kind": "production", "position": Vector3(-10100.0, 12.9, 10498.0)}
	]

func _box(name: String, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	return instance

func _cylinder(name: String, position: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.position = position
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.9
	mesh.bottom_radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.material_override = material
	return instance
