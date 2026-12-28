extends SceneTree
## 仅测试验收逻辑。无可见几何、存档和网络，不代表真实桥面或地形。

const MODULE := "res://districts/glass_tide/modules/15_audit/module.tscn"
var failures: Array = []
var count := 0


class LayerQueries extends Node:
	var repeat_id := false
	var focus := Vector3.ZERO
	var night := 0.0
	var reduced := false

	func set_focus(value: Vector3) -> void:
		focus = value

	func set_night(value: float) -> void:
		night = value

	func set_low_detail(value: bool) -> void:
		reduced = value

	func floor_height(point: Vector3) -> float:
		if point.x < -4096:
			return -INF
		return 5.0 if point.y >= 4.0 else -12.0

	func blocked(point: Vector3) -> bool:
		return point.y >= 4.0 and point.y < 5.0

	func anchors() -> Array:
		var dock := {"id": "test_dock", "kind": "dock", "position": Vector3(-96, 5, 64)}
		return [dock, dock.duplicate()] if repeat_id else [dock]


class WrongSignature extends Node:
	var calls := 0

	func set_focus(_point: Vector3) -> void:
		calls += 1

	func set_night(_value: String) -> void:
		calls += 1

	func set_low_detail(_value: bool) -> void:
		calls += 1

	func floor_height(_point: Vector3) -> float:
		calls += 1
		return -INF

	func blocked(_point: Vector3) -> bool:
		calls += 1
		return false

	func anchors() -> Array:
		calls += 1
		return []


func expect(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var target := LayerQueries.new()
	root.add_child(target)
	for cycle in range(2):
		var packed := ResourceLoader.load(MODULE, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if not packed is PackedScene:
			failures.append("load_scene")
			break
		var probe: Variant = packed.instantiate()
		root.add_child(probe)
		var focus := Vector3(-4096, 5.2, -768)
		var path := [Vector3(-4096.001, 0, -768), focus, Vector3(-4095.999, 0, -768),
			Vector3(-4096, 4.5, -768), Vector3(-4096, 0, -768)]
		for mode in [false, true]:
			probe.set_focus(focus)
			probe.set_night(1.0 if mode else 0.0)
			probe.set_low_detail(mode)
			var forward: Dictionary = probe.inspect_target(target, path)
			expect(forward.passed and forward.unique_ids == 1, "forward")
			expect(forward.focus == focus and forward.low_detail == mode, "local_focus")
			expect(forward.night == float(mode), "night")
			expect(probe.floor_height(focus) == -INF and not probe.blocked(focus) and probe.anchors().is_empty(), "neutral")
			var samples: Array = forward.samples
			expect(samples.size() == path.size() and not samples[0].has_ground, "no_floor")
			expect(samples[1].height_m == 5.0 and samples[4].height_m == -12.0, "height_layers")
			expect(samples[3].blocked and not samples[4].blocked, "clearance")
			path.reverse()
			var reverse: Dictionary = probe.inspect_target(target, path)
			path.reverse()
			reverse.samples.reverse()
			expect(reverse.passed and reverse.samples == samples, "turn_back")
		target.repeat_id = true
		var bad: Dictionary = probe.inspect_target(target)
		expect(not bad.passed and bad.errors[0].code == "duplicate_id", "duplicate_anchor")
		target.repeat_id = false
		expect(probe.inspect_target(target).passed, "retry")
		expect(not probe.inspect_target(target, [Vector3(16384, 0, 0)]).passed, "upper_bound")
		expect(probe.inspect_target(target, [Vector3(-16384, 0, -16384)]).passed, "lower_bound")
		expect(not probe.inspect_target(probe).passed, "no_recursion")
		expect(not probe.inspect_target(root).passed, "missing_methods")
		var invalid := WrongSignature.new()
		var contract: Dictionary = probe.inspect_target(invalid)
		expect(not contract.passed and contract.errors[0].code == "invalid_method_signature", "signature")
		expect(invalid.calls == 0, "reject_before_call")
		invalid.free()
		probe.free()
		await process_frame
	target.free()
	print("R5_PROBE ", JSON.stringify({"checks": count, "failures": failures, "cycles": 2,
		"version": Engine.get_version_info().string, "display": DisplayServer.get_name()}))
	quit(0 if failures.is_empty() else 1)
