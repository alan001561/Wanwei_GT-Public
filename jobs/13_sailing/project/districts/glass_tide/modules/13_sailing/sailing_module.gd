extends Node3D
class_name SailingModule

const RouteData = preload("route_data.gd")
const Ship = preload("junk.gd")
const Trail = preload("wake.gd")

@onready var ocean_surface = $OceanSurface
@onready var route_layer = $RouteLayer
@onready var boat := Ship.new()
@onready var wake := Trail.new()
var _focus := Vector3(-96, 0, 64)
var _pose := Vector3(-96, 0, 64)
var _yaw := 0.0
var _speed := 0.0
var _night_amount := 0.0
var _low_detail := false
var _ocean_enabled := true
var _guides := false

func _ready() -> void:
    add_to_group("13_sailing_modules")
    boat.name = "Boat"
    wake.name = "Wake"
    add_child(boat)
    add_child(wake)
    set_focus(_focus)
    set_night(_night_amount)
    set_low_detail(_low_detail)
    set_ocean_enabled(_ocean_enabled)
    set_route_guides_enabled(_guides)
    set_boat_pose(_pose, _yaw, _speed)

func set_focus(p: Vector3) -> void:
    _focus = p
    if ocean_surface:
        ocean_surface.set_focus(p)
        route_layer.set_focus(p)

func set_night(amount: float) -> void:
    _night_amount = clampf(amount, 0.0, 1.0)
    if ocean_surface:
        ocean_surface.set_night(_night_amount)
        route_layer.set_night(_night_amount)
        boat.set_night(_night_amount)
        wake.set_night(_night_amount)

func set_low_detail(enabled: bool) -> void:
    _low_detail = enabled
    if ocean_surface:
        ocean_surface.set_low_detail(enabled)
        route_layer.set_low_detail(enabled)
        wake.low_detail = enabled
        boat.set_low_detail(enabled)

func set_route_guides_enabled(enabled: bool) -> void:
    _guides = enabled
    if route_layer:
        route_layer.set_guides(enabled)

func set_ocean_enabled(enabled: bool) -> void:
    _ocean_enabled = enabled
    if ocean_surface:
        ocean_surface.visible = enabled
        wake.visible = enabled
        if not enabled:
            wake.reset()
            boat.sculls.reset()
        _float_boat()

# 岛内水线点。总控保留平面位置、弧度航向与有符号米速的唯一控制权。
func set_boat_pose(p: Vector3, yaw: float, speed: float) -> void:
    if not p.is_finite() or not is_finite(yaw) or not is_finite(speed):
        return
    if p.distance_squared_to(_pose) > 32.0 * 32.0 and is_node_ready():
        wake.reset()
        boat.sculls.reset()
    elif _ocean_enabled and is_node_ready():
        wake.note_step(_pose.distance_to(p))
    _pose = p
    _yaw = yaw
    _speed = speed
    if ocean_surface:
        _float_boat()

func _process(delta: float) -> void:
    if _ocean_enabled:
        ocean_surface.advance(delta)
        _float_boat()
        boat.sculls.advance(delta, boat.transform * boat._body.transform, _speed, _yaw, ocean_surface)
        wake.advance(delta, _pose, _yaw, _speed, ocean_surface, boat.sculls.contacts)
        route_layer.float_lights(ocean_surface)

func _float_boat() -> void:
    boat.position = _pose
    boat.rotation = Vector3(0, _yaw, 0)
    if not _ocean_enabled:
        boat.trim(0, 0)
        return
    var bow := Vector3.FORWARD.rotated(Vector3.UP, _yaw) * 3.3
    var side := Vector3.RIGHT.rotated(Vector3.UP, _yaw) * 1.1
    var fore: float = ocean_surface.height_at(_pose + bow)
    var aft: float = ocean_surface.height_at(_pose - bow)
    var port: float = ocean_surface.height_at(_pose - side)
    var starboard: float = ocean_surface.height_at(_pose + side)
    boat.position.y += (fore + aft + port + starboard) * 0.25
    boat.trim(atan2(fore - aft, 6.6), atan2(starboard - port, 2.2))

# 可选区域水深图，R 为水深米数，非正值遮水。无图时海面不冒充可行走地面。
func set_depth_map(image: Image, area: Rect2) -> void:
    $OceanSurface.set_depth_map(image, area)

func set_weather(wind: Vector2, current: Vector2, water: Color, sky: Color) -> void:
    $OceanSurface.set_weather(wind, current, water, sky)

func floor_height(p: Vector3) -> float:
    return $OceanSurface.bed_at(p)

func blocked(p: Vector3) -> bool:
    var bed := floor_height(p)
    return is_nan(bed) or (bed != -INF and bed > -1.2)

func anchors() -> Array:
    return RouteData.anchors()

func route_manifest() -> Dictionary:
    return RouteData.manifest()
