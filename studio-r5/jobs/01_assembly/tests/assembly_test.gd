extends SceneTree

const IDS := [
	"02_harbor", "03_streets", "04_rooms", "05_celadon", "06_terrace",
	"07_glacier", "08_kiln", "09_arch", "10_abyss", "11_lagoon",
	"12_salt", "13_sailing", "14_skyline"
]
var fixtures: Array[PackedScene] = []
var failures := 0

# In-memory resources only: never put fake scenes in the project's modules/.
class TestModule extends Node3D:
	var focus := Vector3.ZERO
	var night := -1.0
	var low := false
	var id: String
	func _ready() -> void:
		id = get_meta("module_id")
		if id == "02_harbor":
			for x in range(-4, 5):
				for z in range(-2, 3):
					var mesh := MeshInstance3D.new()
					mesh.name = "Tile_%03d_%03d" % [64+x, 64+z]
					var plane := PlaneMesh.new()
					plane.size = Vector2(256, 256)
					plane.subdivide_width = 16
					plane.subdivide_depth = 16
					mesh.mesh = plane
					mesh.position = Vector3(x*256+128, 2, z*256+128)
					add_child(mesh)
	func set_focus(p: Vector3) -> void:
		focus = p
	func set_night(n: float) -> void:
		night = n
	func set_low_detail(enabled: bool) -> void:
		low = enabled
	func floor_height(p: Vector3) -> float:
		match id:
			"03_streets": return 8.0 if p.x < 100 else -1e30
			"04_rooms": return 12.0 if p.x < 100 else -INF
			"06_terrace": return -1e20 if p.x < -12000 else 6.0
			_: return float(id.left(2))
	func blocked(p: Vector3) -> bool:
		return id in ["06_terrace", "14_skyline"] or (id == "04_rooms" and p.z < 0)
	func anchors() -> Array:
		return [
			{"id": id + "_a", "position": [1, 2, 3], "node_path": "/root/bad"},
			{"id": "dup", "local_position": Vector3(6, 7, 8)},
			{"id": "outside", "position": Vector3(16384, 1, 0)}
		]

func _make_fixtures() -> void:
	for id in IDS:
		var scene := PackedScene.new()
		var module := TestModule.new()
		module.name = id
		module.position = Vector3(99, 0, 99)
		_check(scene.pack(module) == OK, "pack")
		module.free()
		scene.take_over_path("res://districts/glass_tide/modules/%s/module.tscn" % id)
		fixtures.append(scene)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	if mode == "fixture":
		_make_fixtures()
	var scene := load("res://districts/glass_tide/island.tscn") as PackedScene
	var island := scene.instantiate()
	island.position = Vector3(28672, -0.15, 8192)
	island.set_night(1.5)
	island.set_low_detail(true)
	root.add_child(island)
	var state: Dictionary = island.module_state()
	var loader = island.get_node("StreamLoader")
	print("CHECK ", mode, " accepted=", state.accepted, " invalid=", state.invalid,
			" anchors=", island.anchors().size(), " rejected=", state.rejected_anchors.size())
	_check(not island.has_node("DemoLayer") and not island.has_node("Modules"), "legacy scene")
	_check(island.get_module_by_id("15") == null, "unknown module")
	_check(state.invalid.is_empty(), "invalid modules")
	_check(state.night_amount == 1 and loader.low_detail, "initial state")
	for id in state.accepted:
		var module = island.get_module_by_id(id)
		_check(module == island.get_module_by_id(id.left(2)), "lookup " + id)
		_check(module.get_parent() == island and module.position == Vector3.ZERO, "module origin")
	var seen := {}
	for anchor in island.anchors():
		_check(not seen.has(anchor.id) and not anchor.has("node_path"), "unstable anchor")
		_check(anchor.position is Vector3 and anchor.position == anchor.local_position, "position")
		seen[anchor.id] = anchor
	match mode:
		"empty":
			_check(state.accepted.is_empty() and seen.is_empty(), "invented module or anchor")
			_check(island.floor_height(Vector3(-4096, 0, -768)) == -INF, "invented gate bed")
			_check(not island.blocked(Vector3.ZERO), "empty water")
		"local":
			_check(state.accepted == ["12_salt"], "local discovery")
			_check(island.floor_height(Vector3.ZERO) == -INF, "unmade harbor")
			_test_local(island, loader)
		"harbor":
			_check(state.accepted == ["02_harbor", "13_sailing", "14_skyline"], "harbor integration")
		"route":
			_check(state.accepted == ["02_harbor", "03_streets", "04_rooms", "13_sailing"], "route integration")
		"fixture", "all":
			_check(state.accepted == IDS, "expected 13 standard modules")
			if mode == "fixture" and state.accepted == IDS:
				_test_fixture(island, loader, seen)
	if mode in ["harbor", "route", "all"] and island.get_module_by_id("02") and island.get_module_by_id("13"):
		_test_harbor(island, loader)
	if mode in ["route", "all"] and island.get_module_by_id("04"):
		_test_rooms(island, loader)
	_test_grid(island)
	print("CHECK ", loader.stream_state(), " peak bytes=", OS.get_static_memory_peak_usage())
	if failures == 0:
		print("PASS assembly ", mode)
	quit(int(failures != 0))

func _test_harbor(island, loader) -> void:
	var dock: Vector3 = island.get_node("Dock").position
	var spawn: Vector3 = island.get_node("Spawn").position
	var summit: Vector3 = island.get_node("Summit").position
	print("CHECK markers ", dock, " ", spawn, " ", summit)
	_check(dock.is_equal_approx(Vector3(-96, 1.25, 64)), "dock on seabed")
	_check(spawn.is_equal_approx(Vector3(-66, 2.4, 64)), "spawn height")
	_check(summit.is_equal_approx(Vector3(736, 190, -736)), "summit height")
	island.set_ocean_enabled(false)
	_check(not island.get_module_by_id("13").get_node("OceanSurface").visible, "hide sea")
	island.set_ocean_enabled(true)
	var saved: Array = island.anchors()
	var floor_y: float = island.floor_height(spawn)
	var blocked: bool = island.blocked(spawn)
	var sky = island.get_module_by_id("14")
	for low in [true, false]:
		island.set_low_detail(low)
		island.set_night(1.0 if low else 0.0)
		island.set_focus(Vector3(-14848, 0, -1024))
		_drain(loader)
		island.set_focus(spawn)
		_drain(loader)
		if sky and sky.has_method("current_state"):
			var state: Dictionary = sky.current_state()
			_check(state.low_detail == low and state.night_amount == float(low), "environment sync")
			_check(state.focus == spawn, "environment focus is not island-local")
		_check(island.anchors() == saved, "anchor lost on return")
		_check(island.floor_height(spawn) == floor_y and island.blocked(spawn) == blocked, "quality changed walking")
		print("CHECK low=", low, " ", loader.stream_state())
	_check(is_finite(floor_y) and not blocked, "unwalkable spawn")

func _test_rooms(island, loader) -> void:
	var rooms = island.get_module_by_id("04")
	var entries: Array = rooms.interior_manifest()
	_check(not entries.is_empty(), "room manifest")
	if entries.is_empty():
		return
	var door: String = entries[0].door_id
	var p: Vector3 = entries[0].threshold
	island.set_focus(p)
	rooms.set_door_open(door, false, 0.0)
	_check(island.blocked(p), "closed door")
	rooms.set_door_open(door, true, 0.0)
	_check(not island.blocked(p), "open door")
	var state: Dictionary = rooms.serialize_state()
	island.set_focus(Vector3(-14000, 0, 0))
	_drain(loader)
	island.set_focus(p)
	_drain(loader)
	_check(not island.blocked(p) and rooms.serialize_state() == state, "room state lost")
	rooms.set_door_open(door, false, 0.0)
	rooms.restore_state(state)
	_check(not island.blocked(p), "door restore")
	print("CHECK door ", door, " at ", p)

func _test_grid(island) -> void:
	for x in range(128):
		for z in range(128):
			var cell := Vector2i(x, z)
			var p: Vector3 = island.chunk_origin(cell)
			_check(island.chunk_for_island(p) == cell, "cell round trip")
			_check(island.world_chunk(cell) == cell + Vector2i(48, -32), "world chunk")
			_check(island.world_to_island(island.island_to_world(p)).is_equal_approx(p), "world offset")
	for p in [Vector3(16384, 0, 0), Vector3(0, 0, -16385), Vector3.INF]:
		_check(island.chunk_for_island(p) == Vector2i(-1, -1), "edge clamped")
		_check(island.blocked(p) and island.floor_height(p) == -INF, "outside")

func _drain(loader) -> void:
	for tick in range(100):
		var count: int = loader.stream_state().pending
		if count == 0:
			return
		loader._process(0.016)
		_check(loader.stream_state().pending == maxi(0, count - 3), "frame budget")
	_check(false, "did not settle")

func _test_local(island, loader) -> void:
	var p := Vector3(-10360, 3, 10350)
	var height: float = island.get_module_by_id("12").floor_height(p)
	_check(is_finite(height) and island.floor_height(p) == height, "salt height")
	var saved: Array = island.anchors()
	for trip in range(2):
		island.set_focus(p)
		_check(loader.stream_state().collision == 1, "no local collider")
		_check(loader.get_child(0).get_child(0).shape is ConcavePolygonShape3D, "empty collider")
		island.set_focus(Vector3.ZERO)
		_drain(loader)
		_check(loader.get_child_count() == 0, "stale collision")
		_check(island.anchors() == saved, "lost anchors")

func _test_fixture(island, loader, seen: Dictionary) -> void:
	_check(seen.dup.owner == "02_harbor" and not seen.has("outside"), "duplicate or outside")
	_check(island.module_state().rejected_anchors.size() == 25, "rejections")
	_check(seen["14_skyline_a"].local_position == Vector3(1, 2, 3), "array coordinates")
	_check(seen.dock.position == Vector3(-96, 8, 64), "deck height")
	_check(seen.spawn.position == Vector3(-66, 2, 64), "spawn height")
	_check(island.floor_height(Vector3(0, 0, 0)) == 2, "under bridge")
	_check(island.floor_height(Vector3(0, 8, 0)) == 8, "bridge")
	_check(island.floor_height(Vector3(0, 12, 0)) == 12, "room")
	_check(island.blocked(Vector3(0, 12, -1)) and not island.blocked(Vector3(0, 8, -1)), "room wall")
	_check(island.blocked(Vector3(101, 12, -1)), "wall outside floor polygon")
	for sample in [Vector3(-4097, 6, -4097), Vector3(-4096, 7, -4097),
		Vector3(4096, 8, -4097), Vector3(-4097, 5, -4096), Vector3(4096, 9, 0),
		Vector3(-4097, 12, 4096), Vector3(0, 11, 4096), Vector3(4096, 10, 4096)]:
		_check(island.floor_height(sample) == sample.y, "region %s" % sample)
		_check(island.blocked(sample) == (sample.y == 6), "cross-region block")
	_check(island.floor_height(Vector3(-14200, 2, -8200)) == -INF, "legacy sentinel")
	_test_stream(island, loader)

func _test_stream(island, loader) -> void:
	island.set_focus(Vector3.ZERO)
	_check(loader.stream_state().collision >= 4, "corner not protected immediately")
	island.set_focus(Vector3.ZERO)
	island.set_night(-1)
	island.set_low_detail(false)
	for id in IDS:
		var module = island.get_module_by_id(id)
		_check(module.focus == Vector3.ZERO and module.night == 0 and not module.low, "link " + id)
	_drain(loader)
	var high: Dictionary = loader.stream_state()
	_check(high.collision == 9 and high.visible == 25 and high.proxy == 20, "high layers")
	island.set_low_detail(true)
	_drain(loader)
	var low: Dictionary = loader.stream_state()
	_check(low.collision == 9 and low.visible == 9 and low.proxy == 26, "low layers")
	island.set_focus(Vector3(128, 2, 0))
	_check(loader.stream_state().ahead.x > loader.stream_state().center.x, "forward prefetch")
	island.set_focus(Vector3(32, 2, 0))
	_check(loader.stream_state().ahead.x < loader.stream_state().center.x, "reverse prefetch")
	for n in range(30):
		var p := Vector3(1, 2, 1) if n % 2 == 0 else Vector3(-1, 2, -1)
		island.set_focus(p)
		loader._process(0.016)
		var mesh = island.get_module_by_id("02").get_node("Tile_064_064" if p.x > 0 else "Tile_063_063")
		_check(mesh.visible and mesh.mesh is PlaneMesh, "turn lost current tile")
	island.set_focus(Vector3(800, 0, 0))
	island.set_focus(Vector3.ZERO)
	_drain(loader)
	_check(loader.stream_state().collision == 9, "stale requests")
	island.set_focus(Vector3(16384, 0, 0))
	_drain(loader)
	_check(loader.get_child_count() == 0 and loader.stream_state().visible == 0, "unload")
