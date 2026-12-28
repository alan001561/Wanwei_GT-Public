extends Node3D
class_name SailingOceanSurface

const OceanShader = preload("shaders/ocean_depth.gdshader")
const RouteData = preload("route_data.gd")
const PERIOD := 400.0 * PI
const WAVE_A := Vector3(0.242, 0.112, 1.60)
const WAVE_B := Vector3(-0.196, 0.437, 2.15)
const WAVE_C := Vector3(0.857, -0.327, 2.95)
const AMPLITUDE := Vector3(0.145, 0.067, 0.028)
var _water := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _plane := PlaneMesh.new()
var _clock := 0.0
var _wind := Vector2.RIGHT
var _depth: Image
var _area := Rect2()
var _low := false
var _soundings: RefCounted
var _depth_texture: ImageTexture

func bind_soundings(chart: RefCounted) -> void:
    # F5 会重用同一份 chart。局部图在绑定前后分别是米深和毫米高程，
    # 无论地址是否相等都先卸下，失败状态仍由权威海图拒航。
    set_depth_map(null, Rect2())
    _soundings = chart
    var active := chart != null and bool(chart.active)
    _material.set_shader_parameter("chart_active", active)
    if active:
        var values := PackedFloat32Array(Array(chart.grid))
        var lattice := Image.create_from_data(513,513,false,Image.FORMAT_RF,values.to_byte_array())
        _material.set_shader_parameter("sea_controls",ImageTexture.create_from_image(lattice))
    else:
        _material.set_shader_parameter("sea_controls", null)

func _init() -> void:
    _material.shader = OceanShader
    _material.set_shader_parameter("wave_a", WAVE_A)
    _material.set_shader_parameter("wave_b", WAVE_B)
    _material.set_shader_parameter("wave_c", WAVE_C)
    _material.set_shader_parameter("amplitude", AMPLITUDE)

func _ready() -> void:
    _plane.size = Vector2.ONE * 2
    _plane.subdivide_width = 127
    _plane.subdivide_depth = 127
    _water.name = "GlassTide"
    _water.mesh = _plane
    _water.material_override = _material
    _water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _water.custom_aabb = AABB(Vector3(-16384, -1, -16384), Vector3(32768, 2, 32768))
    _water.sorting_use_aabb_center = false
    _material.render_priority = -8
    add_child(_water)

func set_focus(p: Vector3) -> void:
    var center := Vector2(p.x, p.z).snapped(Vector2.ONE * 4.0)
    _material.set_shader_parameter("patch_center", center.clamp(Vector2.ONE * -16384, Vector2.ONE * 16384))

func set_low_detail(enabled: bool) -> void:
    if _low == enabled:
        return
    _low = enabled
    _plane.subdivide_width = 79 if enabled else 127
    _plane.subdivide_depth = _plane.subdivide_width
    _material.set_shader_parameter("economy", enabled)

func set_night(amount: float) -> void:
    _material.set_shader_parameter("night_amount", amount)

func bind_sunlight(sun: DirectionalLight3D, canopy: ProceduralSkyMaterial, wet: float) -> void:
    _material.set_shader_parameter("sun_dir",sun.global_basis.z.normalized())
    _material.set_shader_parameter("sun_radiance",Vector3(sun.light_color.r,sun.light_color.g,
            sun.light_color.b)*clampf(sun.light_energy,0.,1.35))
    var top:=canopy.sky_top_color
    _material.set_shader_parameter("zenith",Vector3(top.r,top.g,top.b))
    _material.set_shader_parameter("shower",clampf(wet,0.,1.))

func set_weather(wind: Vector2, current: Vector2, water: Color, sky: Color) -> void:
    if wind.length_squared() > 0.0001:
        _wind = wind.normalized()
    _material.set_shader_parameter("wind_dir", _wind)
    _material.set_shader_parameter("current", current)
    _material.set_shader_parameter("water_tint", Vector3(water.r, water.g, water.b))
    _material.set_shader_parameter("sky_tint", Vector3(sky.r, sky.g, sky.b))

func set_depth_map(image: Image, area: Rect2) -> void:
    _depth = null
    _area = Rect2()
    if image != null and not image.is_empty() and area.has_area() and (not _soundings or _soundings.active):
        _depth = image
        if _depth.get_format()!=Image.FORMAT_RF:
            _depth = _depth.duplicate()
            _depth.convert(Image.FORMAT_RF)
        _area = area
        _material.set_shader_parameter("depth_rect", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
        if _depth_texture and _depth_texture.get_size()==Vector2(_depth.get_size()):
            _depth_texture.update(_depth)
        else:
            _depth_texture = ImageTexture.create_from_image(_depth)
        _material.set_shader_parameter("bathymetry", _depth_texture)
    else:
        _material.set_shader_parameter("bathymetry", null)
        _depth_texture = null
    _material.set_shader_parameter("has_depth", _depth != null)

func bed_at(p: Vector3) -> float:
    if _soundings:
        return _soundings.bed(p.x,p.z)
    var point := Vector2(p.x, p.z)
    if not RouteData.inside(p) or _depth == null or not _area.has_point(point):
        return -INF
    var uv := (point - _area.position) / _area.size
    var pixel := Vector2i(uv * Vector2(_depth.get_size())).min(_depth.get_size() - Vector2i.ONE)
    var depth := _depth.get_pixelv(pixel).r
    return -INF if depth >= 1000.0 else -depth

func advance(delta: float) -> void:
    _clock = fposmod(_clock + delta, PERIOD)
    _material.set_shader_parameter("wave_time", _clock)

func _phase(q: Vector2, wave: Vector3) -> float:
    return q.x * wave.x + q.y * wave.y - _clock * wave.z

func height_at(p: Vector3) -> float:
    return height_over(p, bed_at(p))

# 无图独立预览沿用开放海面；权威海图缺页、岸上以及半开边界之外不生水花。
func has_water(p: Vector3, bed: float) -> bool:
    return RouteData.inside(p) and bed < 0.0 and (is_finite(bed) or _soundings == null)

func height_over(p: Vector3, bed: float) -> float:
    var v := Vector2(p.x, p.z)
    var q := Vector2(v.dot(_wind), v.dot(_wind.orthogonal()))
    var h := AMPLITUDE.x * sin(_phase(q, WAVE_A)) + AMPLITUDE.y * sin(_phase(q, WAVE_B)) + AMPLITUDE.z * sin(_phase(q, WAVE_C))
    var shelter := smoothstep(22.0, 142.0, v.distance_to(Vector2(-96, 64)))
    var shoal := 1.0 if not is_finite(bed) else smoothstep(0.0, 2.5, -bed)
    return h * lerpf(0.16, 1.0, shelter) * shoal
