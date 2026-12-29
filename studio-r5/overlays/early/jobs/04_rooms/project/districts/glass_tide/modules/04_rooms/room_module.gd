extends Node3D
class_name GlassTideRooms04

## 《万味山海》琉璃潮洲 / 04_rooms
## Runtime source for H01-H20 interiors. All coordinates are island-local.

const OWNER := "04_rooms"
const CONTRACT := "GT-1.1"
const ROOM_DATA_PATH := "res://districts/glass_tide/modules/04_rooms/rooms.json"
const WORLD_OFFSET := Vector3(28672.0, -0.15, 8192.0)
const DOOR_OPEN_ANGLE := -1.16
const DOOR_ANIMATION_SECONDS := 0.45

var room_specs: Array[Dictionary] = []
var room_nodes: Dictionary = {}
var door_nodes: Dictionary = {}
var runtime_state: Dictionary = {}
var _anchors: Array[Dictionary] = []
var _floor_regions: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _decor_roots: Array[Node3D] = []
var _base_light_energy: Dictionary = {}
var _focus_point := Vector3.ZERO
var _night_amount := 0.0
var _low_detail := false

func _ready() -> void:
	_load_room_specs()
	_build_rooms()

func _load_room_specs() -> void:
	var file := FileAccess.open(ROOM_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("04_rooms: missing room data: %s" % ROOM_DATA_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("04_rooms: room data is not a dictionary")
		return
	var raw_rooms = parsed.get("rooms", [])
	if not raw_rooms is Array:
		push_error("04_rooms: room data has no rooms array")
		return
	for raw in raw_rooms:
		if raw is Dictionary:
			room_specs.append(raw)

func _build_rooms() -> void:
	for spec in room_specs:
		_build_room(spec)

func _build_room(spec: Dictionary) -> void:
	var room_id := String(spec.get("id", "H00"))
	var threshold := _threshold(spec)
	var width := float(spec.get("size", [10.0, 10.0])[0])
	var depth := float(spec.get("size", [10.0, 10.0])[1])
	var height := float(spec.get("height", 4.0))
	var floor_y := threshold.y
	var room := Node3D.new()
	room.name = room_id + "_" + String(spec.get("name", "Interior"))
	room.position = Vector3(threshold.x, floor_y, threshold.z - depth * 0.5)
	room.set_meta("interior_id", room_id)
	room.set_meta("door_id", _door_id(room_id))
	room.set_meta("local_origin", threshold)
	add_child(room)
	room_nodes[room_id] = room

	var floor_material := _material(String(spec.get("floor_color", "#526e6a")), 0.05)
	var wall_material := _material(String(spec.get("wall_color", "#756757")), 0.0)
	var accent_material := _material(String(spec.get("accent_color", "#e9b65f")), 0.75)
	var frame_material := _material("#a8b3a5", 0.18)

	_add_box(room, "Floor", Vector3(0.0, -0.05, 0.0), Vector3(width, 0.1, depth), floor_material, true)
	_add_box(room, "Ceiling", Vector3(0.0, height, 0.0), Vector3(width, 0.12, depth), wall_material, true)
	_add_box(room, "BackWall", Vector3(0.0, height * 0.5, -depth * 0.5), Vector3(width, height, 0.18), wall_material, true)
	_build_side_wall(room, spec, width, depth, height, wall_material, frame_material)
	_build_front_wall(room, width, depth, height, wall_material, frame_material, spec)
	_build_door(room, spec, width, depth, height, accent_material)
	_build_window_frame(room, spec, width, depth, height, frame_material)

	var decor := Node3D.new()
	decor.name = "Decor"
	room.add_child(decor)
	_decor_roots.append(decor)
	_add_unique_detail(decor, spec, width, depth, height, accent_material)

	var room_light := _add_light(room, "RoomLamp", Vector3(0.0, max(2.5, height - 0.65), -0.4), accent_material.albedo_color, 2.3, 7.5)
	room_light.set_meta("interior_id", room_id)
	_add_light(room, "WindowFill", _window_light_position(spec, width, depth, height), Color("#56c9c4"), 0.45, 5.0)

	_register_room_runtime(spec, width, depth, height)

func _build_front_wall(parent: Node3D, width: float, depth: float, height: float, wall_material: Material, frame_material: Material, spec: Dictionary) -> void:
	var door_width := float(spec.get("door_width", 2.4))
	var door_height := float(spec.get("door_height", 3.2))
	var segment_width := (width - door_width) * 0.5
	if segment_width > 0.18:
		_add_box(parent, "FrontWallLeft", Vector3(-(door_width + segment_width) * 0.5, height * 0.5, depth * 0.5), Vector3(segment_width, height, 0.18), wall_material, true)
		_add_box(parent, "FrontWallRight", Vector3((door_width + segment_width) * 0.5, height * 0.5, depth * 0.5), Vector3(segment_width, height, 0.18), wall_material, true)
	var lintel_height: float = maxf(0.22, height - door_height)
	_add_box(parent, "DoorLintel", Vector3(0.0, door_height + lintel_height * 0.5, depth * 0.5), Vector3(door_width, lintel_height, 0.18), frame_material, true)

func _build_side_wall(parent: Node3D, spec: Dictionary, width: float, depth: float, height: float, wall_material: Material, frame_material: Material) -> void:
	var window_side := String(spec.get("window_side", "right"))
	var window_center_z := float(spec.get("window_center_z", -0.8))
	var window_width := float(spec.get("window_width", 2.4))
	var window_height := float(spec.get("window_height", 1.4))
	var window_bottom: float = minf(2.0, maxf(1.15, height * 0.45))
	var side_sign := 1.0 if window_side == "right" else -1.0
	var side_x := side_sign * width * 0.5
	var wall_name := "RightWall" if side_sign > 0.0 else "LeftWall"
	var wall_thickness := 0.18
	var window_start := window_center_z - window_width * 0.5
	var window_end := window_center_z + window_width * 0.5
	var pre_length: float = maxf(0.0, window_start + depth * 0.5)
	var post_length: float = maxf(0.0, depth * 0.5 - window_end)
	if pre_length > 0.18:
		_add_box(parent, wall_name + "_Front", Vector3(side_x, height * 0.5, -depth * 0.5 + pre_length * 0.5), Vector3(wall_thickness, height, pre_length), wall_material, true)
	if post_length > 0.18:
		_add_box(parent, wall_name + "_Back", Vector3(side_x, height * 0.5, depth * 0.5 - post_length * 0.5), Vector3(wall_thickness, height, post_length), wall_material, true)
	var lower_height: float = maxf(0.2, window_bottom)
	var upper_height: float = maxf(0.2, height - window_bottom - window_height)
	_add_box(parent, wall_name + "_WindowLower", Vector3(side_x, lower_height * 0.5, window_center_z), Vector3(wall_thickness, lower_height, window_width), wall_material, true)
	_add_box(parent, wall_name + "_WindowUpper", Vector3(side_x, window_bottom + window_height + upper_height * 0.5, window_center_z), Vector3(wall_thickness, upper_height, window_width), wall_material, true)

func _build_window_frame(parent: Node3D, spec: Dictionary, width: float, _depth: float, height: float, frame_material: Material) -> void:
	var window_side := String(spec.get("window_side", "right"))
	var side_sign := 1.0 if window_side == "right" else -1.0
	var side_x := side_sign * width * 0.5
	var window_center_z := float(spec.get("window_center_z", -0.8))
	var window_width := float(spec.get("window_width", 2.4))
	var window_height := float(spec.get("window_height", 1.4))
	var window_bottom: float = minf(2.0, maxf(1.15, height * 0.45))
	var frame_depth := 0.08
	_add_box(parent, "WindowSill", Vector3(side_x + side_sign * 0.05, window_bottom, window_center_z), Vector3(0.22, 0.12, window_width + 0.24), frame_material, false)
	_add_box(parent, "WindowTopFrame", Vector3(side_x + side_sign * 0.05, window_bottom + window_height, window_center_z), Vector3(0.22, 0.12, window_width + 0.24), frame_material, false)
	_add_box(parent, "WindowFrontFrame", Vector3(side_x + side_sign * 0.05, window_bottom + window_height * 0.5, window_center_z - window_width * 0.5), Vector3(0.22, window_height, 0.12), frame_material, false)
	_add_box(parent, "WindowBackFrame", Vector3(side_x + side_sign * 0.05, window_bottom + window_height * 0.5, window_center_z + window_width * 0.5), Vector3(0.22, window_height, 0.12), frame_material, false)
	_add_anchor(String(spec["id"]), "window", Vector3(side_sign * (width * 0.5 - 0.28), window_bottom + window_height * 0.5, window_center_z))

func _build_door(parent: Node3D, spec: Dictionary, width: float, depth: float, _height: float, material: Material) -> void:
	var room_id := String(spec["id"])
	var door_width := float(spec.get("door_width", 2.4))
	var door_height := float(spec.get("door_height", 3.2))
	var hinge := AnimatableBody3D.new()
	hinge.name = "Door_" + _door_id(room_id)
	hinge.position = Vector3(-door_width * 0.5, 0.0, depth * 0.5)
	hinge.set_meta("door_id", _door_id(room_id))
	hinge.set_meta("blocks_when_closed", true)
	var panel := MeshInstance3D.new()
	panel.name = "DoorPanel"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(door_width, door_height, 0.12)
	panel.mesh = panel_mesh
	panel.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	panel.material_override = material
	hinge.add_child(panel)
	var collision := CollisionShape3D.new()
	collision.name = "DoorCollision"
	var collision_shape := BoxShape3D.new()
	collision_shape.size = Vector3(door_width, door_height, 0.12)
	collision.shape = collision_shape
	collision.position = panel.position
	hinge.add_child(collision)
	parent.add_child(hinge)
	door_nodes[_door_id(room_id)] = hinge
	runtime_state[_door_id(room_id)] = {
		"open": false,
		"angle": 0.0,
		"fire_state": "cold",
		"lamp_state": "on"
	}
	_add_anchor(room_id, "door", Vector3(0.0, 0.0, depth * 0.5))
	_add_anchor(room_id, "safe_enter", Vector3(0.0, 0.02, depth * 0.5 - 1.5))
	_add_anchor(room_id, "safe_exit", Vector3(0.0, 0.02, depth * 0.5 + 1.2))
	_add_anchor(room_id, "camera_limit", Vector3(0.0, 2.0, -0.5))

func _add_unique_detail(parent: Node3D, spec: Dictionary, width: float, depth: float, height: float, accent_material: Material) -> void:
	var room_id := String(spec["id"])
	var theme := String(spec.get("theme", "generic"))
	var center := Vector3(0.0, 0.0, -0.6)
	match theme:
		"inn":
			_add_table(parent, "SoupTable", Vector3(-1.7, 0.0, -1.0), 2.6, 1.0, accent_material)
			_add_stove(parent, Vector3(2.2, 0.0, -3.0), accent_material)
			_add_anchor(room_id, "seat", Vector3(-1.7, 0.45, -1.0))
			_add_anchor(room_id, "cook", Vector3(2.2, 0.3, -3.0))
		"fish_market":
			_add_counter(parent, Vector3(1.3, 0.0, -1.6), 4.6, accent_material)
			_add_crate_stack(parent, Vector3(-2.5, 0.0, -3.0), accent_material, 3)
			_add_anchor(room_id, "trade", Vector3(1.3, 0.75, -1.6))
		"sugar_lantern":
			_add_stove(parent, Vector3(-2.1, 0.0, -3.1), accent_material)
			_add_table(parent, "SugarTable", Vector3(1.7, 0.0, -1.1), 3.1, 0.9, accent_material)
			_add_lantern_row(parent, Vector3(-2.2, 2.6, 0.0), accent_material, 4)
			_add_anchor(room_id, "craft", Vector3(1.7, 0.4, -1.1))
		"tea_house":
			_add_table(parent, "TeaTable", Vector3(0.0, 0.0, -1.8), 2.2, 0.62, accent_material)
			_add_screen(parent, Vector3(-3.7, 0.0, -1.2), height, accent_material)
			_add_anchor(room_id, "tea", Vector3(0.0, 0.45, -1.8))
		"warehouse":
			_add_shelf_row(parent, Vector3(-3.8, 0.0, -1.0), 4, accent_material)
			_add_shelf_row(parent, Vector3(3.8, 0.0, -1.0), 4, accent_material)
			_add_counter(parent, Vector3(0.0, 0.0, -4.1), 2.6, accent_material)
			_add_anchor(room_id, "storage", Vector3(-3.8, 0.9, -1.0))
		"observatory":
			_add_telescope(parent, Vector3(0.8, 0.0, -1.9), accent_material)
			_add_table(parent, "StarChart", Vector3(-2.2, 0.0, -2.6), 2.5, 0.7, accent_material)
			_add_anchor(room_id, "map", Vector3(-2.2, 0.5, -2.6))
		"bath_house":
			_add_basin(parent, Vector3(1.4, 0.0, -2.0), accent_material)
			_add_bench(parent, Vector3(-2.2, 0.0, -1.6), 2.6, accent_material)
			_add_anchor(room_id, "water", Vector3(1.4, 0.5, -2.0))
		"sail_repair":
			_add_table(parent, "SailTable", Vector3(0.0, 0.0, -1.2), 3.8, 0.7, accent_material)
			_add_frame(parent, Vector3(3.0, 0.0, -2.6), 2.4, accent_material)
			_add_anchor(room_id, "craft", Vector3(0.0, 0.5, -1.2))
		"clinic":
			_add_bed(parent, Vector3(-2.0, 0.0, -2.4), accent_material)
			_add_shelf_row(parent, Vector3(3.7, 0.0, -1.0), 3, accent_material)
			_add_anchor(room_id, "heal", Vector3(-2.0, 0.55, -2.4))
		"post_station":
			_add_counter(parent, Vector3(0.0, 0.0, -2.2), 4.8, accent_material)
			_add_locker_row(parent, Vector3(-3.7, 0.0, -1.0), 4, accent_material)
			_add_anchor(room_id, "storage", Vector3(-3.7, 1.0, -1.0))
		"bookshop":
			_add_shelf_row(parent, Vector3(-3.8, 0.0, -1.0), 5, accent_material)
			_add_shelf_row(parent, Vector3(3.8, 0.0, -1.0), 5, accent_material)
			_add_table(parent, "ReadingTable", Vector3(0.0, 0.0, -2.8), 2.6, 0.65, accent_material)
			_add_anchor(room_id, "read", Vector3(0.0, 0.5, -2.8))
		"kiln":
			_add_stove(parent, Vector3(-2.2, 0.0, -3.3), accent_material)
			_add_table(parent, "ClayTable", Vector3(1.4, 0.0, -1.4), 2.8, 0.8, accent_material)
			_add_anchor(room_id, "craft", Vector3(1.4, 0.5, -1.4))
		"salt_kitchen":
			_add_counter(parent, Vector3(-1.6, 0.0, -3.0), 4.2, accent_material)
			_add_stove(parent, Vector3(2.8, 0.0, -3.0), accent_material)
			_add_anchor(room_id, "cook", Vector3(2.8, 0.3, -3.0))
		"music_shed":
			_add_stage(parent, Vector3(0.0, 0.0, -3.2), 4.0, accent_material)
			_add_frame(parent, Vector3(-3.3, 0.0, -1.0), 2.0, accent_material)
			_add_anchor(room_id, "music", Vector3(0.0, 0.5, -3.2))
		"ticket_booth":
			_add_counter(parent, Vector3(0.0, 0.0, -2.3), 4.4, accent_material)
			_add_bench(parent, Vector3(-2.0, 0.0, 0.0), 3.0, accent_material)
			_add_anchor(room_id, "trade", Vector3(0.0, 0.75, -2.3))
		"net_room":
			_add_frame(parent, Vector3(-2.8, 0.0, -1.0), 3.2, accent_material)
			_add_table(parent, "NetTable", Vector3(1.4, 0.0, -1.4), 2.8, 0.7, accent_material)
			_add_anchor(room_id, "craft", Vector3(1.4, 0.5, -1.4))
		"archive":
			_add_shelf_row(parent, Vector3(-3.5, 0.0, -1.3), 5, accent_material)
			_add_shelf_row(parent, Vector3(3.5, 0.0, -1.3), 5, accent_material)
			_add_table(parent, "ArchiveDesk", Vector3(0.0, 0.0, -3.5), 2.4, 0.7, accent_material)
			_add_anchor(room_id, "map", Vector3(0.0, 0.5, -3.5))
		"spice_shop":
			_add_shelf_row(parent, Vector3(-3.5, 0.0, -1.0), 4, accent_material)
			_add_counter(parent, Vector3(1.6, 0.0, -2.3), 3.6, accent_material)
			_add_stove(parent, Vector3(2.8, 0.0, -3.8), accent_material)
			_add_anchor(room_id, "trade", Vector3(1.6, 0.75, -2.3))
		"lantern_store":
			_add_lantern_row(parent, Vector3(-3.0, 2.3, -1.0), accent_material, 5)
			_add_shelf_row(parent, Vector3(3.4, 0.0, -1.0), 4, accent_material)
			_add_table(parent, "WickTable", Vector3(0.0, 0.0, -3.0), 2.8, 0.7, accent_material)
			_add_anchor(room_id, "craft", Vector3(0.0, 0.5, -3.0))
		"lookout":
			_add_telescope(parent, Vector3(-1.0, 0.0, -2.6), accent_material)
			_add_table(parent, "SignalDesk", Vector3(2.0, 0.0, -2.4), 2.8, 0.7, accent_material)
			_add_lantern_row(parent, Vector3(0.0, 3.0, -0.5), accent_material, 3)
			_add_anchor(room_id, "map", Vector3(2.0, 0.5, -2.4))
		_:
			_add_table(parent, "UtilityTable", center, 2.2, 0.7, accent_material)

	_add_anchor(room_id, "seat", Vector3(0.0, 0.45, -1.0))
	_add_anchor(room_id, "room_center", Vector3(0.0, 0.02, -0.4))
	_add_anchor(room_id, "focus", Vector3(0.0, min(2.4, height * 0.6), -0.8))

func _register_room_runtime(spec: Dictionary, width: float, depth: float, height: float) -> void:
	var room_id := String(spec["id"])
	var threshold := _threshold(spec)
	_floor_regions.append({
		"id": room_id,
		"min_x": threshold.x - width * 0.5,
		"max_x": threshold.x + width * 0.5,
		"min_z": threshold.z - depth,
		"max_z": threshold.z,
		"floor_y": threshold.y,
		"height": height,
		"door_width": float(spec.get("door_width", 2.4)),
		"depth": depth,
		"width": width
	})

func _threshold(spec: Dictionary) -> Vector3:
	var raw = spec.get("threshold", [0.0, 0.0])
	return Vector3(float(raw[0]), float(spec.get("floor_y", 0.0)), float(raw[1]))

func _door_id(room_id: String) -> String:
	return OWNER + "/" + room_id + "/door"

func _add_anchor(room_id: String, kind: String, room_local_position: Vector3) -> void:
	var spec := _find_spec(room_id)
	if spec.is_empty():
		return
	var threshold := _threshold(spec)
	var depth := float(spec.get("size", [10.0, 10.0])[1])
	var island_position := threshold + Vector3(room_local_position.x, room_local_position.y, room_local_position.z - depth * 0.5)
	_anchors.append({
		"id": OWNER + "/" + room_id + "/" + kind,
		"kind": kind,
		"position": island_position,
		"interior_id": room_id
	})

func _find_spec(room_id: String) -> Dictionary:
	for spec in room_specs:
		if String(spec.get("id", "")) == room_id:
			return spec
	return {}

func _material(color_hex: String, emission_strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color_hex)
	material.roughness = 0.74
	material.metallic = 0.12
	if emission_strength > 0.0:
		material.emission_enabled = true
		material.emission = Color(color_hex)
		material.emission_energy_multiplier = emission_strength
	return material

func _add_box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, material: Material, collision_enabled: bool) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	if collision_enabled:
		var body := StaticBody3D.new()
		body.name = node_name + "_Body"
		body.position = position
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return mesh_instance

func _add_light(parent: Node3D, node_name: String, position: Vector3, color: Color, energy: float, range_value: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_value
	light.shadow_enabled = true
	parent.add_child(light)
	_lights.append(light)
	_base_light_energy[light] = energy
	return light

func _window_light_position(spec: Dictionary, width: float, depth: float, height: float) -> Vector3:
	var side_sign := 1.0 if String(spec.get("window_side", "right")) == "right" else -1.0
	return Vector3(side_sign * (width * 0.5 - 0.6), min(height - 0.7, 2.3), float(spec.get("window_center_z", -0.8)))

func _add_table(parent: Node3D, node_name: String, position: Vector3, table_width: float, table_depth: float, material: Material) -> void:
	_add_box(parent, node_name + "_Top", position + Vector3(0.0, 0.78, 0.0), Vector3(table_width, 0.16, table_depth), material, true)
	for x in [-table_width * 0.38, table_width * 0.38]:
		for z in [-table_depth * 0.34, table_depth * 0.34]:
			_add_box(parent, node_name + "_Leg", position + Vector3(x, 0.36, z), Vector3(0.14, 0.72, 0.14), material, true)

func _add_counter(parent: Node3D, position: Vector3, length: float, material: Material) -> void:
	_add_box(parent, "CounterBase", position + Vector3(0.0, 0.55, 0.0), Vector3(length, 1.1, 0.72), material, true)
	_add_box(parent, "CounterLip", position + Vector3(0.0, 1.12, 0.0), Vector3(length + 0.12, 0.1, 0.84), material, true)

func _add_stove(parent: Node3D, position: Vector3, material: Material) -> void:
	_add_box(parent, "StoveBody", position + Vector3(0.0, 0.55, 0.0), Vector3(1.5, 1.1, 1.2), material, true)
	_add_cylinder(parent, "StovePot", position + Vector3(0.0, 1.25, 0.0), 0.48, 0.2, material)
	var glow := _add_light(parent, "StoveGlow", position + Vector3(0.0, 1.35, 0.0), Color("#ffaf4c"), 1.5, 3.0)
	glow.set_meta("is_fire_light", true)

func _add_bench(parent: Node3D, position: Vector3, length: float, material: Material) -> void:
	_add_box(parent, "BenchSeat", position + Vector3(0.0, 0.46, 0.0), Vector3(length, 0.16, 0.5), material, true)
	_add_box(parent, "BenchBack", position + Vector3(0.0, 0.9, -0.2), Vector3(length, 0.75, 0.12), material, true)

func _add_bed(parent: Node3D, position: Vector3, material: Material) -> void:
	_add_box(parent, "BedFrame", position + Vector3(0.0, 0.34, 0.0), Vector3(2.4, 0.68, 1.1), material, true)
	_add_box(parent, "BedBlanket", position + Vector3(0.0, 0.74, 0.0), Vector3(2.25, 0.12, 0.98), _material("#cfd5bd", 0.0), false)

func _add_basin(parent: Node3D, position: Vector3, material: Material) -> void:
	_add_cylinder(parent, "ShellBasin", position + Vector3(0.0, 0.48, 0.0), 1.1, 0.32, material)
	_add_light(parent, "WaterGlow", position + Vector3(0.0, 0.65, 0.0), Color("#5bd3cf"), 0.8, 2.6)

func _add_telescope(parent: Node3D, position: Vector3, material: Material) -> void:
	_add_cylinder(parent, "TelescopeTripod", position + Vector3(0.0, 0.65, 0.0), 0.72, 1.3, material)
	var tube := _add_cylinder(parent, "TelescopeTube", position + Vector3(0.0, 1.55, -0.1), 0.36, 2.2, material)
	tube.rotation_degrees = Vector3(68.0, 0.0, 0.0)

func _add_shelf_row(parent: Node3D, position: Vector3, level_count: int, material: Material) -> void:
	_add_box(parent, "ShelfBack", position + Vector3(0.0, 1.5, 0.0), Vector3(0.34, 3.0, 3.4), material, true)
	for level in range(level_count):
		var y := 0.42 + float(level) * 0.62
		_add_box(parent, "ShelfBoard", position + Vector3(0.18, y, 0.0), Vector3(0.42, 0.1, 3.5), material, true)

func _add_locker_row(parent: Node3D, position: Vector3, count: int, material: Material) -> void:
	for index in range(count):
		var z := position.z + float(index - count / 2) * 0.72
		_add_box(parent, "Locker_%02d" % index, Vector3(position.x, 0.95, z), Vector3(0.62, 1.8, 0.54), material, true)

func _add_lantern_row(parent: Node3D, position: Vector3, material: Material, count: int) -> void:
	for index in range(count):
		var z := position.z + float(index - count / 2) * 0.9
		_add_cylinder(parent, "Lantern_%02d" % index, Vector3(position.x, position.y, z), 0.22, 0.55, material)
		_add_light(parent, "LanternLight_%02d" % index, Vector3(position.x, position.y, z), Color("#ffc66a"), 0.55, 2.2)

func _add_crate_stack(parent: Node3D, position: Vector3, material: Material, count: int) -> void:
	for index in range(count):
		_add_box(parent, "Crate_%02d" % index, position + Vector3(0.0, 0.42 + float(index) * 0.82, float(index % 2) * 0.35), Vector3(0.9, 0.8, 0.9), material, true)

func _add_frame(parent: Node3D, position: Vector3, frame_height: float, material: Material) -> void:
	_add_box(parent, "FramePostA", position + Vector3(0.0, frame_height * 0.5, -1.3), Vector3(0.16, frame_height, 0.16), material, true)
	_add_box(parent, "FramePostB", position + Vector3(0.0, frame_height * 0.5, 1.3), Vector3(0.16, frame_height, 0.16), material, true)
	_add_box(parent, "FrameTop", position + Vector3(0.0, frame_height, 0.0), Vector3(0.16, 0.16, 2.7), material, true)

func _add_stage(parent: Node3D, position: Vector3, length: float, material: Material) -> void:
	_add_box(parent, "Stage", position + Vector3(0.0, 0.32, 0.0), Vector3(length, 0.64, 1.7), material, true)
	_add_box(parent, "StageRail", position + Vector3(0.0, 1.1, -0.72), Vector3(length, 0.12, 0.12), material, true)

func _add_screen(parent: Node3D, position: Vector3, height: float, material: Material) -> void:
	_add_box(parent, "ScreenPanel", position + Vector3(0.0, min(2.1, height * 0.56), 0.0), Vector3(0.12, 2.1, 2.4), material, true)
	_add_box(parent, "ScreenFoot", position + Vector3(0.0, 0.42, 0.0), Vector3(0.28, 0.84, 2.6), material, true)

func _add_cylinder(parent: Node3D, node_name: String, position: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance

func set_focus(p: Vector3) -> void:
	_focus_point = p
	set_meta("focus_point", p)

func set_night(amount: float) -> void:
	_night_amount = clampf(amount, 0.0, 1.0)
	for light in _lights:
		if not is_instance_valid(light):
			continue
		var base_energy := float(_base_light_energy.get(light, light.light_energy))
		var is_fire := bool(light.get_meta("is_fire_light", false))
		light.light_energy = base_energy * (1.0 + _night_amount * (0.65 if is_fire else 0.25))

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	for decor in _decor_roots:
		if is_instance_valid(decor):
			decor.visible = not enabled
	set_meta("low_detail", enabled)

func floor_height(p: Vector3) -> float:
	for region in _floor_regions:
		if p.x >= float(region["min_x"]) and p.x <= float(region["max_x"]) and p.z >= float(region["min_z"]) and p.z <= float(region["max_z"]):
			return float(region["floor_y"])
	return -INF

func blocked(p: Vector3) -> bool:
	for region in _floor_regions:
		var min_x := float(region["min_x"])
		var max_x := float(region["max_x"])
		var min_z := float(region["min_z"])
		var max_z := float(region["max_z"])
		if p.x < min_x - 0.25 or p.x > max_x + 0.25 or p.z < min_z - 0.25 or p.z > max_z + 0.25:
			continue
		var margin := 0.22
		if p.x <= min_x + margin or p.x >= max_x - margin or p.z <= min_z + margin:
			return true
		if p.z >= max_z - margin:
			var local_x := p.x - (min_x + max_x) * 0.5
			var door_open := bool(runtime_state.get(_door_id(String(region["id"])), {}).get("open", false))
			if absf(local_x) > float(region["door_width"]) * 0.5 or not door_open:
				return true
	return false

func anchors() -> Array:
	return _anchors.duplicate(true)

func set_door_open(door_id: String, open: bool, duration: float = DOOR_ANIMATION_SECONDS) -> void:
	if not door_nodes.has(door_id):
		return
	var hinge := door_nodes[door_id] as AnimatableBody3D
	if hinge == null:
		return
	var target_angle := DOOR_OPEN_ANGLE if open else 0.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(hinge, "rotation:y", target_angle, max(0.05, duration))
	var state: Dictionary = runtime_state.get(door_id, {})
	state["open"] = open
	state["angle"] = target_angle
	runtime_state[door_id] = state

func toggle_door(door_id: String) -> void:
	var state: Dictionary = runtime_state.get(door_id, {})
	set_door_open(door_id, not bool(state.get("open", false)))

func serialize_state() -> Dictionary:
	return runtime_state.duplicate(true)

func restore_state(state: Dictionary) -> void:
	for door_id in state.keys():
		var door_state = state[door_id]
		if door_state is Dictionary and door_nodes.has(String(door_id)):
			set_door_open(String(door_id), bool(door_state.get("open", false)), 0.0)
			runtime_state[String(door_id)] = door_state.duplicate(true)

func interior_manifest() -> Array:
	var manifest: Array = []
	for spec in room_specs:
		var threshold := _threshold(spec)
		var room_id := String(spec["id"])
		var door_id := _door_id(room_id)
		manifest.append({
			"door_id": door_id,
			"interior_id": OWNER + "/" + room_id,
			"safe_enter": OWNER + "/" + room_id + "/safe_enter",
			"safe_exit": OWNER + "/" + room_id + "/safe_exit",
			"camera_limit": OWNER + "/" + room_id + "/camera_limit",
			"threshold": threshold,
			"facilities": spec.get("facilities", []),
			"route": spec.get("route", ""),
			"window_side": spec.get("window_side", "right")
		})
	return manifest
