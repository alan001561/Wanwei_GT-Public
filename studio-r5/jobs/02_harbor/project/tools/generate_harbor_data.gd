extends SceneTree

const Profile = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")

var output_root := ""
var handoff_root := ""
var module_root := ""

func _initialize() -> void:
	output_root = _arg_value("--output", "res://generated")
	handoff_root = _arg_value("--handoff", "res://../handoff/v0.1.0")
	module_root = "res://districts/glass_tide/modules/02_harbor"
	_generate_all()
	quit()

func _arg_value(flag: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == flag:
			return args[i + 1]
	return fallback

func _generate_all() -> void:
	_ensure_dir(output_root)
	_ensure_dir(output_root.path_join("tiles"))
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
			_generate_tile(output_root, ix, iz)
	_generate_index(output_root)

func _ensure_dir(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))

func _generate_tile(root: String, ix: int, iz: int) -> void:
	var tile_name := "x%03d_z%03d" % [ix, iz]
	var tile_dir := root.path_join("tiles").path_join(tile_name)
	_ensure_dir(tile_dir)
	var height_path := tile_dir.path_join("height_mm.i32")
	var file := FileAccess.open(height_path, FileAccess.WRITE)
	file.big_endian = false
	var origin_x := float(ix) * Profile.TILE_SIZE_M + Profile.TILE_ORIGIN_M
	var origin_z := float(iz) * Profile.TILE_SIZE_M + Profile.TILE_ORIGIN_M
	for z in range(257):
		for x in range(257):
			var p := Vector3(origin_x + x, 0.0, origin_z + z)
			file.store_32(int(round(Profile.floor_height(p) * 1000.0)))
	file.close()
	var edges := {
		"version": 1,
		"tile_id": tile_name,
		"has_ground": true,
		"origin_xz_m": [origin_x, origin_z],
		"edges": {}
	}
	for edge_name in ["N", "E", "S", "W"]:
		edges["edges"][edge_name] = _edge_record(ix, iz, edge_name)
	var edge_file := FileAccess.open(tile_dir.path_join("edges.json"), FileAccess.WRITE)
	edge_file.store_string(JSON.stringify(edges, "  "))
	edge_file.close()

func _edge_record(ix: int, iz: int, edge_name: String) -> Dictionary:
	var state_bytes := PackedByteArray()
	var normal_bytes := PackedByteArray()
	for i in range(257):
		var p: Vector3
		if edge_name == "N":
			p = Vector3(float(ix) * 256.0 - 16384.0 + i, 0.0, float(iz) * 256.0 - 16384.0)
		elif edge_name == "S":
			p = Vector3(float(ix) * 256.0 - 16384.0 + i, 0.0, float(iz + 1) * 256.0 - 16384.0)
		elif edge_name == "W":
			p = Vector3(float(ix) * 256.0 - 16384.0, 0.0, float(iz) * 256.0 - 16384.0 + i)
		else:
			p = Vector3(float(ix + 1) * 256.0 - 16384.0, 0.0, float(iz) * 256.0 - 16384.0 + i)
		var state := Profile.material_state(p)
		_append_u32_le(state_bytes, state)
		var n := Profile.normal_at(p)
		_append_i16_le(normal_bytes, _quantize_normal(n.x))
		_append_i16_le(normal_bytes, _quantize_normal(n.y))
		_append_i16_le(normal_bytes, _quantize_normal(n.z))
	var edge_id := ""
	if edge_name == "N":
		edge_id = "H%03d_%03d" % [ix, iz]
	elif edge_name == "S":
		edge_id = "H%03d_%03d" % [ix, iz + 1]
	elif edge_name == "W":
		edge_id = "V%03d_%03d" % [ix, iz]
	else:
		edge_id = "V%03d_%03d" % [ix + 1, iz]
	return {
		"edge_id": edge_id,
		"order": "plus_x" if edge_name in ["N", "S"] else "plus_z",
		"material_sha256": _sha256(state_bytes),
		"normal_sha256": _sha256(normal_bytes),
		"roads": [],
		"waterways": []
	}

func _quantize_normal(value: float) -> int:
	return int(round(clampf(value, -1.0, 1.0) * 32767.0))

func _append_u32_le(buffer: PackedByteArray, value: int) -> void:
	buffer.append(value & 0xff)
	buffer.append((value >> 8) & 0xff)
	buffer.append((value >> 16) & 0xff)
	buffer.append((value >> 24) & 0xff)

func _append_i16_le(buffer: PackedByteArray, value: int) -> void:
	var unsigned_value := value if value >= 0 else value + 65536
	buffer.append(unsigned_value & 0xff)
	buffer.append((unsigned_value >> 8) & 0xff)

func _sha256(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

func _generate_index(root: String) -> void:
	var index := {
		"version": 1,
		"owner": "02_harbor",
		"tile_size_m": 256,
		"height_sampling_m": 1,
		"height_format": "little_endian_i32_millimeters",
		"tile_range": {"ix": [Profile.TILE_FIRST, Profile.TILE_LAST], "iz": [Profile.TILE_FIRST, Profile.TILE_LAST]},
		"tiles": []
	}
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
			index["tiles"].append({
				"tile_id": "x%03d_z%03d" % [ix, iz],
				"ix": ix,
				"iz": iz,
				"kind": "ground",
				"height_file": "tiles/x%03d_z%03d/height_mm.i32" % [ix, iz],
				"edges_file": "tiles/x%03d_z%03d/edges.json" % [ix, iz]
			})
	var file := FileAccess.open(root.path_join("tiles").path_join("index.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(index, "  "))
	file.close()
