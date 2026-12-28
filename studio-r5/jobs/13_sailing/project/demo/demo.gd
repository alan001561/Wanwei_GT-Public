extends Node3D

@onready var module = $SailingModule
@onready var boat: Node3D = $Boat
@onready var camera: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $Sun
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var _night := false
var _low_detail := false
var _toggle_lock := false
var _hud: Label
var _status: Label

func _ready() -> void:
    _build_hud()
    module.set_boat_pose(boat.position, boat.rotation.y, 0.)
    module.set_focus(boat.position)
    _set_night(false)
    _update_camera()

func _process(_delta: float) -> void:
    if Input.is_key_pressed(KEY_N) or Input.is_key_pressed(KEY_L):
        if not _toggle_lock:
            if Input.is_key_pressed(KEY_N):
                _set_night(not _night)
            else:
                _low_detail = not _low_detail
                module.set_low_detail(_low_detail)
            _toggle_lock = true
    else:
        _toggle_lock = false
    module.set_focus(boat.position)
    _update_camera()
    _update_hud()

func _set_night(enabled: bool) -> void:
    _night = enabled
    module.set_night(1.0 if enabled else 0.0)
    sun.light_energy = 0.32 if enabled else 0.84
    sun.light_color = Color("#8fbfd8") if enabled else Color("#fff2d0")
    var environment := world_environment.environment
    environment.ambient_light_energy = 0.42 if enabled else 0.55
    environment.ambient_light_color = Color("#24485f") if enabled else Color("#8ab9ba")
    environment.background_color = Color("#061826") if enabled else Color("#7da6ad")
    environment.fog_light_color = Color("#12293f") if enabled else Color("#81b2b7")
    environment.fog_sky_affect = 1.0
    environment.fog_enabled = not enabled

func _update_camera() -> void:
    var target := boat.position + Vector3.UP * 3.4
    var desired := target + Vector3(-10.0, 5.3, 15.0).rotated(Vector3.UP, boat.rotation.y)
    camera.position = desired
    camera.look_at(target, Vector3.UP)

func _build_hud() -> void:
    var canvas := CanvasLayer.new()
    canvas.name = "DemoHUD"
    add_child(canvas)
    _hud = Label.new()
    _hud.position = Vector2(26.0, 22.0)
    _hud.add_theme_font_size_override("font_size", 20)
    _hud.add_theme_color_override("font_color", Color("#e4fff7"))
    _hud.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
    _hud.add_theme_constant_override("shadow_offset_x", 2)
    _hud.add_theme_constant_override("shadow_offset_y", 2)
    canvas.add_child(_hud)
    _status = Label.new()
    _status.position = Vector2(26.0, 160.0)
    _status.add_theme_font_size_override("font_size", 16)
    _status.add_theme_color_override("font_color", Color("#ffd48a"))
    canvas.add_child(_status)

func _update_hud() -> void:
    var p: Vector3 = boat.position
    var depth: float = -module.floor_height(p)
    _hud.text = "13_sailing · 灯穗港试航\n自动试航 · N 昼夜 · L 低配\nX %.0f  Z %.0f  |  %s  |  %s" % [
        p.x, p.z, "水深 %.1f m" % depth if is_finite(depth) else "未接入测深", "夜航" if _night else "日航"
    ]
    _status.text = "航道颜色：浅礁 / 近岸 / 深槽 / 外海　　当前模式：%s" % ("低配" if _low_detail else "兼容渲染")

