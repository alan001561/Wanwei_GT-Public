extends Node3D
class_name SailingRouteLayer

const RouteData = preload("route_data.gd")
const Ship = preload("junk.gd")
var _guides := Node3D.new()
var _lamp := StandardMaterial3D.new()
var _lights: Array[MeshInstance3D] = []
var _nearby: Array[MeshInstance3D] = []
var _focus := Vector3.ZERO
var _low := false

func _ready() -> void:
    _guides.name = "RouteGuides"
    _guides.visible = false
    add_child(_guides)
    var buoy := Ship.buoy_mesh(_lamp)
    var occupied := {}
    for anchor in RouteData.anchors():
        if anchor.kind not in ["interface", "mid_stop"]:
            continue
        var p: Vector3 = anchor.position
        if occupied.has(p):
            continue
        occupied[p] = true
        # 航标在航带边缘，绝不竖在航道中心。西口向内收两米。
        var cross_x: bool = anchor.id.get_slice("_", 3) in ["CN", "CS", "NW", "EN", "ES", "WS"]
        p += (Vector3.RIGHT if cross_x else Vector3.BACK) * (67.0 if anchor.kind == "interface" else 32.0)
        p.x = maxf(p.x, -16382.0)
        var light := MeshInstance3D.new()
        light.mesh = buoy
        light.name = anchor.id
        light.position = p
        add_child(light)
        _lights.append(light)
    set_focus(_focus)

func set_focus(p: Vector3) -> void:
    _focus = p
    _nearby.clear()
    for marker in _lights:
        marker.visible = marker.position.distance_squared_to(p) < (640000.0 if _low else 1440000.0)
        if marker.visible:
            _nearby.append(marker)

func float_lights(ocean) -> void:
    for marker in _nearby:
        marker.position.y = ocean.height_at(marker.position)

func set_low_detail(enabled: bool) -> void:
    _low = enabled
    set_focus(_focus)

func set_night(amount: float) -> void:
    _lamp.emission_energy_multiplier = 0.6 + amount * 2.4

func set_guides(enabled: bool) -> void:
    _guides.visible = enabled
    if not enabled or _guides.get_child_count() > 0:
        return
    for route in RouteData.routes():
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.albedo_color = Color("#ffb14b") if route.id == "outer_ring" else Color("#7cf9dd")
        var line := ImmediateMesh.new()
        line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
        for point in RouteData.route_points(route, 0.42):
            line.surface_add_vertex(point)
        line.surface_end()
        var guide := MeshInstance3D.new()
        guide.name = route.id
        guide.mesh = line
        _guides.add_child(guide)
