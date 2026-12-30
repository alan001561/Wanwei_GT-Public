extends Node3D
class_name GlassTideAssembly

const NO_SURFACE := -INF
const INVALID_CHUNK := Vector2i(-1, -1)
const MODULE_ROOT := "res://districts/glass_tide/modules/"
const MODULE_IDS := [
	"02_harbor", "03_streets", "04_rooms", "05_celadon", "06_terrace",
	"07_glacier", "08_kiln", "09_arch", "10_abyss", "11_lagoon",
	"12_salt", "13_sailing", "14_skyline"
]
const CONTRACT := [&"set_focus", &"set_night", &"set_low_detail", &"floor_height", &"blocked", &"anchors"]
const FESTIVALS := ["03_streets","06_terrace","08_kiln","11_lagoon","12_salt"]
const DISTRICTS := ["02","06","08","11","12"]
const FETE_NAMES := ["绞糖桥灯市","云笼蒸坊","辣汤天池","银耳莲亭","一勺秋"]
const STEP_UP_M := 0.9
const TILE_SIZE_M := 256.0
const TILE_COUNT := 128
const ISLAND_MIN_M := -16384.0
const ISLAND_MAX_M := 16384.0
const WORLD_OFFSET := Vector3(28672.0, -0.15, 8192.0)

const REGION_DEFINITIONS := [
	{"id": "02_lampspike_harbor", "owner": "02", "ix": [48, 79], "iz": [48, 79]},
	{"id": "05_celadon_shoal", "owner": "05", "ix": [0, 47], "iz": [48, 79]},
	{"id": "06_cloudshoot_crag", "owner": "06", "ix": [0, 47], "iz": [0, 47]},
	{"id": "07_condensed_milk_gorge", "owner": "07", "ix": [48, 79], "iz": [0, 47]},
	{"id": "08_red_glaze_ring", "owner": "08", "ix": [80, 127], "iz": [0, 47]},
	{"id": "09_whale_song_gate", "owner": "09", "ix": [80, 127], "iz": [48, 79]},
	{"id": "10_star_salt_abyss", "owner": "10", "ix": [80, 127], "iz": [80, 127]},
	{"id": "11_lotus_sugar_bay", "owner": "11", "ix": [48, 79], "iz": [80, 127]},
	{"id": "12_cinnamon_honey_terrace", "owner": "12", "ix": [0, 47], "iz": [80, 127]}
]

const GATE_DEFINITIONS := [
	{"id": "gt_gate_W0", "name": "W0", "position": Vector2(-16384.0, -1024.0)},
	{"id": "gt_gate_WC", "name": "WC", "position": Vector2(-4096.0, -768.0)},
	{"id": "gt_gate_NW", "name": "NW", "position": Vector2(-10048.0, -4096.0)},
	{"id": "gt_gate_NN", "name": "NN", "position": Vector2(-4096.0, -8704.0)},
	{"id": "gt_gate_NE", "name": "NE", "position": Vector2(4096.0, -9600.0)},
	{"id": "gt_gate_EN", "name": "EN", "position": Vector2(10496.0, -4096.0)},
	{"id": "gt_gate_CE", "name": "CE", "position": Vector2(4096.0, 896.0)},
	{"id": "gt_gate_ES", "name": "ES", "position": Vector2(10496.0, 4096.0)},
	{"id": "gt_gate_SE", "name": "SE", "position": Vector2(4096.0, 9984.0)},
	{"id": "gt_gate_CS", "name": "CS", "position": Vector2(-768.0, 4096.0)},
	{"id": "gt_gate_SW", "name": "SW", "position": Vector2(-4096.0, 10496.0)},
	{"id": "gt_gate_WS", "name": "WS", "position": Vector2(-9344.0, 4096.0)},
	{"id": "gt_gate_CN", "name": "CN", "position": Vector2(1152.0, -4096.0)}
]

const WEST_CHANNEL := [
	Vector2(-16384.0, -1024.0), Vector2(-14848.0, -1024.0),
	Vector2(-12800.0, -1440.0), Vector2(-10496.0, -1024.0),
	Vector2(-8576.0, -384.0), Vector2(-6400.0, -512.0),
	Vector2(-4352.0, -768.0), Vector2(-4096.0, -768.0),
	Vector2(-3648.0, -768.0), Vector2(-2560.0, -576.0),
	Vector2(-1472.0, -384.0), Vector2(-832.0, -224.0),
	Vector2(-512.0, -96.0), Vector2(-320.0, 32.0),
	Vector2(-192.0, 64.0), Vector2(-128.0, 64.0)
]

var _focus := Vector3(-66, 0, 64)
var _has_focus := false
var _night_amount := 0.0
var _low_detail := false
var _anchors: Dictionary = {}
var _modules: Dictionary = {}
var _rejected_anchors: Array[Dictionary] = []
var _missing: Array[String] = []
var _invalid: Array[String] = []
var _ocean_enabled := true
var festivals := {}
var trails: Array[PackedVector3Array] = []
var coast:Node3D
var ferry

func connect_ferry(stage) -> void:
	ferry=stage
	for record in ferry.anchors():
		_merge_anchor("01_assembly",record)
	ferry.set_night(_night_amount)
	ferry.set_low_detail(_low_detail)
	ferry.set_focus(_focus)

func _notification(what: int) -> void:
	if what == NOTIFICATION_POST_ENTER_TREE and _has_focus and has_node("StreamLoader"):
		$StreamLoader.resume_stream()

func attach_coast() -> bool:
	if not coast:
		coast=preload("res://voyage/coast/shore.gd").new()
		coast.name="Coast"
		add_child(coast)
		coast.set_low_detail(_low_detail)
		coast.set_night(_night_amount)
		coast.set_focus(_focus)
	return coast._initialized

func _ready() -> void:
	for id in MODULE_IDS:
		_load_module(id)
	var harbor := get_module_by_id("02")
	var streets := get_module_by_id("03")
	if harbor and harbor.has_method("finish_terrain_sampling"):
		harbor.finish_terrain_sampling()
	if harbor and streets and streets.has_method("plant_after_survey"):
		streets.plant_after_survey(harbor)
	for id in _modules:
		for record in _modules[id].call("anchors"):
			_merge_anchor(id, record)
	_register_festivals()
	_resolve_marker($Dock, ["03_streets_dock", "02_harbor_dock"], ["03", "02"])
	_resolve_marker($Spawn, ["02_harbor_spawn", "03_streets_spawn_plaza"], ["02", "03"])
	_resolve_marker($Summit, ["02_harbor_summit"], ["02"])
	$StreamLoader.configure(self)
	set_ocean_enabled(_ocean_enabled)
	set_night(_night_amount)
	set_low_detail(_low_detail)
	set_focus(_focus if _has_focus else $Spawn.position)

func _register_festivals() -> void:
	trails.resize(FESTIVALS.size())
	for i in FESTIVALS.size():
		var id: String=FESTIVALS[i]
		var path := MODULE_ROOT+id+"/festival/landmark.gd"
		if not ResourceLoader.exists(path):
			_missing.append(path)
			continue
		var recipe:=load(path) as Script
		if not _dependencies_valid(recipe,{}) or not _cached_scripts_valid(path):
			_invalid.append(path)
			continue
		var stop: Node3D=recipe.new()
		if not CONTRACT.all(stop.has_method) or not stop.has_method("trail") or not stop.has_method("vista"):
			stop.free()
			_invalid.append(path)
			continue
		stop.name="Festival_"+id
		festivals[DISTRICTS[i]]=stop
		add_child(stop)
		trails[i]=stop.trail()
		for anchor in stop.anchors():
			_merge_anchor(id,anchor)
		for end: int in [0,-1]:
			var kind: String="arrival" if end==0 else "imprint"
			_merge_anchor(id,{"id":id+"_fete_"+kind,"kind":kind,"position":trails[i][end]})
	_stream_festivals(_focus)

func _stream_festivals(p: Vector3) -> void:
	for i in FESTIVALS.size():
		var stop: Node3D=festivals.get(DISTRICTS[i])
		if not stop:
			continue
		var near:=trails[i][-1].distance_squared_to(p)<(1300 if stop.visible else 1150)**2
		if stop.visible != near:
			stop.visible=near
			stop.process_mode=PROCESS_MODE_INHERIT if near else PROCESS_MODE_DISABLED
		stop.set_focus(p)

func _load_module(id: String) -> void:
	# Check each standard resource independently, including remapped scenes in a PCK.
	var path := MODULE_ROOT + id + "/module.tscn"
	if not ResourceLoader.exists(path, "PackedScene"):
		_missing.append(id)
		return
	var scene := load(path) as PackedScene
	if not scene or not _cached_scripts_valid(path):
		_invalid.append(id)
		return
	var module := scene.instantiate()
	if not module is Node3D or not CONTRACT.all(module.has_method) or not _dependencies_valid(module.get_script(), {}):
		if module:
			module.free()
		_invalid.append(id)
		return
	module.transform = Transform3D.IDENTITY
	module.set_meta("module_id", id)
	_modules[id] = module
	if id=="02_harbor" and module.has_method("begin_terrain_sampling") and module.has_method("finish_terrain_sampling"):
		module.call("begin_terrain_sampling")
	add_child(module)
	# Standalone previews may ship their own sunlight and world. The host owns both.
	for light in module.find_children("*", "DirectionalLight3D", true, false):
		light.visible = false
	for world in module.find_children("*", "WorldEnvironment", true, false):
		world.environment = null

func _cached_scripts_valid(path: String) -> bool:
	# A dynamic field's preload need not appear in the script's constant map.
	var folder := path.get_base_dir()
	for file in ResourceLoader.list_directory(folder):
		if not file.ends_with(".gd"):
			continue
		var dependency := ResourceLoader.get_cached_ref(folder.path_join(file)) as Script
		if dependency and not dependency.can_instantiate() and not dependency.is_abstract():
			return false
	return true

func _dependencies_valid(script: Script, visited: Dictionary) -> bool:
	# A failed preload can still leave a root with all six method names.
	# Reject before _ready tries to sample a broken profile for every vertex.
	if not script or not script.can_instantiate():
		return false
	if visited.has(script):
		return true
	visited[script] = true
	for value in script.get_script_constant_map().values():
		if value is Script and not _dependencies_valid(value, visited):
			return false
	return true

func get_module_by_id(id: String) -> Node:
	if id.length() == 2 and id[0] in ["0","1"] and id.is_valid_int():
		var index := id.to_int() - 2
		if index < 0 or index >= MODULE_IDS.size():
			return null
		id = MODULE_IDS[index]
	var module: Variant = _modules.get(id)
	return module if is_instance_valid(module) else null

func _broadcast(method: StringName, value: Variant) -> void:
	if ferry:
		ferry.call(method,value)
	if coast:
		coast.call(method,value)
	if method==&"set_focus":
		_stream_festivals(value)
	else:
		for stop in festivals.values():
			stop.call(method,value)
	for id in _modules:
		var module := get_module_by_id(id)
		if module:
			module.call(method, value)

func set_ocean_enabled(enabled: bool) -> void:
	_ocean_enabled = enabled
	var sailing := get_module_by_id("13")
	for id in ["02","11"]:
		var coast := get_module_by_id(id)
		if coast and coast.has_method("use_shared_ocean"):
			coast.call("use_shared_ocean",sailing != null or not enabled)
	if sailing and sailing.has_method("set_ocean_enabled"):
		sailing.call("set_ocean_enabled", enabled)
	elif sailing:
		var ocean := sailing.get_node_or_null("OceanSurface") as Node3D
		if ocean:
			ocean.visible = enabled
	for sea in ["SeaSurface", "CeladonSea"]:
		for surface in find_children(sea, "Node3D", true, false):
			surface.visible = false

func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	_has_focus = true
	_focus = p
	if is_node_ready():
		$StreamLoader.set_focus(p)
	_broadcast(&"set_focus", p)

func set_night(amount: float) -> void:
	if not is_finite(amount):
		return
	_night_amount = clampf(amount, 0.0, 1.0)
	_broadcast(&"set_night", _night_amount)

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	if is_node_ready():
		$StreamLoader.set_low_detail(enabled)
	_broadcast(&"set_low_detail", enabled)

func floor_height(p: Vector3) -> float:
	if not _inside_island(p):
		return NO_SURFACE
	if ferry and p.y>.04 and ferry.inside(p):
		return ferry.floor_height(p)
	var owner_id := region_for_chunk(chunk_for_island(p)).left(2)
	var stop: Node3D=festivals.get(owner_id)
	if stop and p.y>.04:
		var deck: float=stop.floor_height(p)
		if is_finite(deck) and deck>0.0 and deck<=p.y+STEP_UP_M:
			return deck
	if coast and p.y>.04:
		var apron:float=coast.floor_height(p)
		if is_finite(apron):
			return apron
	var ground := _sample(owner_id, p)
	# Only the harbor has independent walkable overlays. Do not snap a boat
	# up to a bridge, or let sailing's approximate depth replace terrain.
	if owner_id == "02":
		for id in ["03", "04"]:
			var surface := _sample(id, p)
			# 街道与岸坡相交时，最近高度会让下一步钻到铺装下面。
			# 行人先保留脚下可达的路面；高架路与船只仍按层分离。
			if p.y>.04 and absf(surface-p.y)<=STEP_UP_M:
				ground=surface
			elif surface <= p.y + STEP_UP_M and absf(surface - p.y) <= absf(ground - p.y):
				ground = surface
	elif ground > p.y + STEP_UP_M and absf(p.y) <= STEP_UP_M:
		# Only use a lower layer inside a documented navigable opening.
		var module := get_module_by_id(owner_id)
		if owner_id == "09" and absf(p.x - 10240) <= 15 and absf(p.z - 512) <= 44:
			if not module.call("blocked", p):
				return NO_SURFACE
		elif owner_id == "11" and module.has_method("boat_depth") and module.has_method("water_surface_height"):
			var depth := float(module.call("boat_depth", p, 0.0))
			if is_finite(depth) and depth > 0.0 and not module.call("blocked", p):
				return float(module.call("water_surface_height")) - depth
	return ground

func _sample(id: String, p: Vector3) -> float:
	var module := get_module_by_id(id)
	if not module:
		return NO_SURFACE
	var height := float(module.call("floor_height", p))
	# Several modules still use finite -1e20/-1e30 sentinels.
	return height if is_finite(height) and height > -1.0e9 else NO_SURFACE

func blocked(p: Vector3) -> bool:
	if not _inside_island(p):
		return true
	if ferry and p.y>.04 and ferry.inside(p):
		return ferry.blocked(p)
	var owner_id := region_for_chunk(chunk_for_island(p)).left(2)
	var stop: Node3D=festivals.get(owner_id)
	if stop:
		if stop.blocked(p):
			return true
		var deck: float=stop.floor_height(p)
		if p.y>.04 and is_finite(deck) and absf(deck-p.y)<.12:
			return false
	if coast and p.y>.04 and is_finite(coast.floor_height(p)):
		return coast.blocked(p)
	var ground := _sample(owner_id, p)
	var on_overlay := false
	if owner_id == "02":
		for id in ["04", "03"]:
			var overlay := get_module_by_id(id)
			if not overlay:
				continue
			var surface := _sample(id, p)
			# A wall or a door leaf may be just outside the walkable polygon.
			if surface != NO_SURFACE and absf(surface - p.y) > STEP_UP_M:
				continue
			if overlay.call("blocked", p):
				return true
			on_overlay = on_overlay or surface != NO_SURFACE
	if on_overlay:
		return false
	var terrain := get_module_by_id(owner_id)
	# Arch pillars have collision even where there is no walkable floor.
	if terrain and (ground != NO_SURFACE or owner_id == "09"):
		if owner_id != "02" or ground >= -0.25 or absf(p.y) > STEP_UP_M:
			return terrain.call("blocked", p)
	var sea := get_module_by_id("13")
	return sea != null and absf(p.y) <= STEP_UP_M and sea.call("blocked", p)

func anchors() -> Array:
	var result: Array = []
	for anchor_id in _anchors:
		result.append(_anchors[anchor_id].duplicate(true))
	return result

func island_to_world(p: Vector3) -> Vector3:
	return p + WORLD_OFFSET

func world_to_island(p: Vector3) -> Vector3:
	return p - WORLD_OFFSET

func chunk_for_island(p: Vector3) -> Vector2i:
	if not _inside_island(p):
		return INVALID_CHUNK
	return Vector2i(
		floori((p.x - ISLAND_MIN_M) / TILE_SIZE_M),
		floori((p.z - ISLAND_MIN_M) / TILE_SIZE_M)
	)

func world_chunk(chunk: Vector2i) -> Vector2i:
	if chunk.x < 0 or chunk.y < 0 or chunk.x >= TILE_COUNT or chunk.y >= TILE_COUNT:
		return INVALID_CHUNK
	return chunk + Vector2i(48, -32)

func chunk_origin(chunk: Vector2i) -> Vector3:
	return Vector3(float(chunk.x) * TILE_SIZE_M + ISLAND_MIN_M, 0.0, float(chunk.y) * TILE_SIZE_M + ISLAND_MIN_M)

func region_for_chunk(chunk: Vector2i) -> String:
	for region in REGION_DEFINITIONS:
		if chunk.x >= region["ix"][0] and chunk.x <= region["ix"][1] and chunk.y >= region["iz"][0] and chunk.y <= region["iz"][1]:
			return region["id"]
	return "ocean_reserved"

func gate_records() -> Array:
	return GATE_DEFINITIONS.duplicate(true)

func west_channel() -> Array:
	return WEST_CHANNEL.duplicate()

func module_state() -> Dictionary:
	return {
		"accepted": _modules.keys(),
		"missing": _missing.duplicate(),
		"invalid": _invalid.duplicate(),
		"rejected_anchors": _rejected_anchors.duplicate(true),
		"ocean_surface": "13_sailing" if _ocean_enabled and get_module_by_id("13") else "",
		"environment": "14_skyline" if get_module_by_id("14") else "",
		"focus": _focus,
		"low_detail": _low_detail,
		"night_amount": _night_amount
	}

func _resolve_marker(marker: Marker3D, references: Array, sources: Array) -> void:
	# A published deck has priority over the bathymetry at the same XZ.
	var height := NO_SURFACE
	for ref in references:
		if _anchors.has(ref):
			var p: Vector3 = _anchors[ref].position
			if is_equal_approx(p.x, marker.position.x) and is_equal_approx(p.z, marker.position.z):
				height = p.y
				break
	for id in sources:
		if height != NO_SURFACE:
			break
		height = _sample(id, marker.position)
	if height != NO_SURFACE:
		marker.position.y = height
		_merge_anchor("01_assembly", {
			"id": String(marker.name).to_lower(), "kind": "marker",
			"position": marker.position, "height_status": "resolved"
		})
		return

func _merge_anchor(module_id: String, record: Variant) -> void:
	var id := ""
	var p := Vector3.INF
	if record is Dictionary:
		var key: Variant = record.get("id")
		if key is String or key is StringName:
			id = String(key).strip_edges()
		var raw: Variant = record.get("local_position", record.get("position"))
		if raw is Vector3:
			p = raw
		elif raw is Array and raw.size() == 3 and raw.all(func(v): return v is float or v is int):
			p = Vector3(raw[0], raw[1], raw[2])
	var duplicate := _anchors.has(id) or (module_id != "01_assembly" and id in ["dock", "spawn", "summit"])
	if id.is_empty() or duplicate or not _inside_island(p):
		_rejected_anchors.append({
			"id": id, "owner": module_id,
			"reason": "duplicate" if duplicate else "invalid"
		})
		return
	var copy: Dictionary = record.duplicate(true)
	copy.erase("node_path")
	copy.erase("world_position")
	copy["id"] = id
	copy["owner"] = module_id
	copy["position"] = p
	copy["local_position"] = p
	_anchors[id] = copy

func _inside_island(p: Vector3) -> bool:
	return p.is_finite() and p.x >= ISLAND_MIN_M and p.x < ISLAND_MAX_M and p.z >= ISLAND_MIN_M and p.z < ISLAND_MAX_M
