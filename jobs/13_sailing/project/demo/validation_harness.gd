extends Node

const RouteData = preload("res://districts/glass_tide/modules/13_sailing/route_data.gd")

func _ready() -> void:
    call_deferred("_run_checks")

func _run_checks() -> void:
    var manifest := RouteData.manifest()
    var routes: Array = manifest.get("routes", [])
    var gates: Array = manifest.get("gates", [])
    var anchors := RouteData.anchors()
    print("[13_sailing] routes=%d gates=%d anchors=%d" % [routes.size(), gates.size(), anchors.size()])
    print("[13_sailing] dock=%s spawn=%s" % [RouteData.harbor().get("dock", []), RouteData.harbor().get("spawn", [])])
    for route in routes:
        var points: Array = route.get("points", [])
        print("[13_sailing] route=%s points=%d width=%.0f min_depth=%.1f" % [
            route.get("id", ""), points.size(), route.get("width_m", 0.0), route.get("min_depth_m", 0.0)
        ])
    print("[13_sailing] 航点统计完成，未接入九区地形。")

