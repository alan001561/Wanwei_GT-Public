extends RefCounted
class_name SailingRouteData

const MANIFEST_PATH := "res://districts/glass_tide/modules/13_sailing/route_manifest.json"
const BLOCK_SIZE := 256.0
const ISLAND_MIN := -16384.0
const ISLAND_MAX := 16384.0

static var _manifest_cache: Dictionary = {}

static func manifest() -> Dictionary:
    if _manifest_cache.is_empty():
        var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
        if file == null:
            return {}
        var parsed = JSON.parse_string(file.get_as_text())
        if parsed is Dictionary:
            _manifest_cache = parsed
    return _manifest_cache

static func routes() -> Array:
    return manifest().get("routes", [])

static func gates() -> Array:
    return manifest().get("gates", [])

static func harbor() -> Dictionary:
    return manifest().get("harbor", {})

static func point_to_v3(point: Array, y := 0.0) -> Vector3:
    return Vector3(float(point[0]), y, float(point[1]))

static func route_points(route: Dictionary, y := 0.0) -> Array[Vector3]:
    var result: Array[Vector3] = []
    for point in route.get("points", []):
        result.append(point_to_v3(point, y))
    return result

static func gate_position(gate_id: String, y := 0.0) -> Vector3:
    for gate in gates():
        if gate.get("id", "") == gate_id:
            return point_to_v3(gate.get("position", [0.0, 0.0]), y)
    return Vector3.ZERO

static func route_by_id(route_id: String) -> Dictionary:
    for route in routes():
        if route.get("id", "") == route_id:
            return route
    return {}

static func inside(p: Vector3) -> bool:
    return p.x >= ISLAND_MIN and p.x < ISLAND_MAX and p.z >= ISLAND_MIN and p.z < ISLAND_MAX

static func anchors() -> Array:
    var result: Array = []
    var h := harbor()
    result.append(_anchor("dock", "harbor", point_to_v3(h.get("dock", [-96.0, 64.0]), 0.18)))
    result.append(_anchor("spawn", "spawn", point_to_v3(h.get("spawn", [-66.0, 64.0]), 0.18)))
    result.append(_anchor("wait", "mooring", point_to_v3(h.slow_point)))
    for gate in gates():
        result.append(_anchor("gate_" + gate.get("id", ""), "interface", point_to_v3(gate.get("position", [0.0, 0.0]), 0.18)))
    for route in routes():
        var route_id: String = route.get("id", "route")
        var stop_index := 0
        for stop in route.get("mid_stops", []):
            result.append(_anchor("%s_stop_%02d" % [route_id, stop_index], "mid_stop", point_to_v3(stop, 0.18)))
            stop_index += 1
    return result

static func _anchor(suffix: String, kind: String, position: Vector3) -> Dictionary:
    return {
        "id": "13_sailing_" + suffix,
        "kind": kind,
        "position": position,
        "block": Vector2i(floori((position.x - ISLAND_MIN) / BLOCK_SIZE), floori((position.z - ISLAND_MIN) / BLOCK_SIZE))
    }

