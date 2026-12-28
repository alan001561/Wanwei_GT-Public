extends Node3D
## 只在总装显式调用 inspect_target 时取样。所有输入、挂点与报告均使用岛内坐标。

const REQUIRED := {
	"set_focus": [TYPE_VECTOR3, TYPE_NIL],
	"set_night": [TYPE_FLOAT, TYPE_NIL],
	"set_low_detail": [TYPE_BOOL, TYPE_NIL],
	"floor_height": [TYPE_VECTOR3, TYPE_FLOAT],
	"blocked": [TYPE_VECTOR3, TYPE_BOOL],
	"anchors": [TYPE_NIL, TYPE_ARRAY],
}
const HALF_EXTENT := 16384.0
var _focus := Vector3.ZERO
var _night := 0.0
var _low_detail := false


func set_focus(local_point: Vector3) -> void:
	_focus = local_point


func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)


func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled


# 验收节点没有地表、阻挡或外放挂点，参与总装查询时不能重复计入被测对象。
func floor_height(_local_point: Vector3) -> float:
	return -INF


func blocked(_local_point: Vector3) -> bool:
	return false


func anchors() -> Array:
	return []


func _in_island(position_m: Vector3) -> bool:
	return (position_m.is_finite()
		and position_m.x >= -HALF_EXTENT and position_m.x < HALF_EXTENT
		and position_m.z >= -HALF_EXTENT and position_m.z < HALF_EXTENT)


func _check_contract(target: Node, errors: Array) -> void:
	# 只读反射，不主动修改被测对象的焦点、昼夜与档位。未声明类型的查询仍核实实际返回值。
	var methods := {}
	for info in target.get_method_list():
		var key := str(info["name"])
		if REQUIRED.has(key) and not methods.has(key):
			methods[key] = info
	for method in REQUIRED:
		if not methods.has(method):
			errors.append({"code": "missing_method", "method": method})
			continue
		var parameters: Array = methods[method]["args"]
		var expected: Array = REQUIRED[method]
		var result_type: int = methods[method]["return"]["type"]
		var count := 0 if expected[0] == TYPE_NIL else 1
		if (parameters.size() != count
				or (count == 1 and parameters[0]["type"] not in [TYPE_NIL, expected[0]])
				or result_type not in [TYPE_NIL, expected[1]]):
			errors.append({"code": "invalid_method_signature", "method": method,
				"argument_count": parameters.size(), "return_type": result_type})


func inspect_target(target: Node, points: Array = []) -> Dictionary:
	var errors: Array = []
	var samples: Array = []
	var report := {
		"passed": false, "errors": errors, "samples": samples,
		"focus": _focus, "night": _night, "low_detail": _low_detail,
	}
	if not is_instance_valid(target) or target == self:
		errors.append({"code": "invalid_target"})
		return report
	_check_contract(target, errors)
	if not errors.is_empty():
		return report

	var seen := {}
	var entries: Variant = target.call(&"anchors")
	if not entries is Array:
		errors.append({"code": "invalid_anchors"})
		return report
	for i in range(entries.size()):
		var entry: Variant = entries[i]
		if not entry is Dictionary:
			errors.append({"code": "invalid_anchor", "index": i})
			continue
		var key: Variant = entry.get("id")
		var kind: Variant = entry.get("kind")
		var point: Variant = entry.get("position")
		if (typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or str(key).strip_edges().is_empty()
				or typeof(kind) not in [TYPE_STRING, TYPE_STRING_NAME] or str(kind).strip_edges().is_empty()):
			errors.append({"code": "invalid_anchor", "index": i})
			continue
		var anchor_id := str(key).strip_edges()
		if seen.has(anchor_id):
			errors.append({"code": "duplicate_id", "id": anchor_id, "first": seen[anchor_id], "second": i})
		else:
			seen[anchor_id] = i
		if not point is Vector3 or not _in_island(point):
			errors.append({"code": "invalid_anchor_position", "id": anchor_id})
	report["unique_ids"] = seen.size()

	# 同一 XZ 可连续传入不同 Y，保留桥面、洞下分别查询的实测结果。
	var probes: Array = [_focus] if points.is_empty() else points
	for location in probes:
		if not location is Vector3 or not _in_island(location):
			errors.append({"code": "invalid_sample", "position": location})
			continue
		var height: Variant = target.call(&"floor_height", location)
		var solid: Variant = target.call(&"blocked", location)
		if typeof(height) != TYPE_FLOAT or is_nan(height) or height == INF or typeof(solid) != TYPE_BOOL:
			errors.append({"code": "invalid_query_result", "position": location})
			continue
		samples.append({"position": location, "blocked": solid, "has_ground": height != -INF,
			"height_m": null if height == -INF else height})
	report["passed"] = errors.is_empty()
	return report
