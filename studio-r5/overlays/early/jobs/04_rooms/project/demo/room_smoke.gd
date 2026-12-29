extends SceneTree

const MODULE_SCENE := preload("res://districts/glass_tide/modules/04_rooms/module.tscn")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var module = MODULE_SCENE.instantiate()
	root.add_child(module)
	await process_frame

	var manifest: Array = module.interior_manifest()
	if manifest.size() != 20:
		_fail("manifest count is %d" % manifest.size())
		return

	var anchors: Array = module.anchors()
	if anchors.size() < 100:
		_fail("anchor count is %d" % anchors.size())
		return

	var h01: Dictionary = manifest[0]
	if h01["door_id"] != "04_rooms/H01/door":
		_fail("H01 door id mismatch")
		return
	if h01["threshold"] != Vector3(-16.0, 0.0, 40.0):
		_fail("H01 threshold mismatch: %s" % h01["threshold"])
		return
	if module.floor_height(Vector3(-16.0, 0.0, 35.0)) == -INF:
		_fail("H01 floor query returned -INF")
		return

	var test_point := Vector3(-16.0, 0.0, 39.8)
	if not module.blocked(test_point):
		_fail("closed H01 door is not blocking")
		return
	module.set_door_open("04_rooms/H01/door", true, 0.0)
	if module.blocked(test_point):
		_fail("open H01 door is still blocking")
		return
	module.set_door_open("04_rooms/H01/door", false, 0.0)
	if not module.blocked(test_point):
		_fail("closed H01 door stopped blocking")
		return

	var state: Dictionary = module.serialize_state()
	module.set_night(1.0)
	module.set_low_detail(true)
	module.restore_state(state)

	print("ROOM_SMOKE PASS | rooms=%d | anchors=%d | H01 door collision follows state" % [manifest.size(), anchors.size()])
	quit(0)

func _fail(message: String) -> void:
	push_error("ROOM_SMOKE FAIL | " + message)
	quit(1)
