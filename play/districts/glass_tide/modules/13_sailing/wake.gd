extends MeshInstance3D

const Foam = preload("shaders/foam.gdshader")
const LIFE := 3.2
var low_detail := false
var _strips := ImmediateMesh.new()
var _foam := ShaderMaterial.new()
var _history: Array[Dictionary] = []
var _timer := 0.0
var _direction := 0.0
var _last := Vector3.ZERO

func _ready() -> void:
    mesh = _strips
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _foam.shader = Foam
    _foam.render_priority = -6

func set_night(amount: float) -> void:
    _foam.set_shader_parameter("night_amount", amount)

func reset() -> void:
    _history.clear()
    _strips.clear_surfaces()
    _direction = 0.0
    _timer = 0

func advance(delta: float, p: Vector3, yaw: float, speed: float, ocean) -> void:
    var moving := absf(speed) > 0.34
    if not moving and _history.is_empty():
        return
    if _direction != 0.0 and (_last.distance_to(p) > maxf(5., absf(speed) * delta * 3.) or (moving and signf(speed) != _direction)):
        reset()
    _last = p
    _timer += delta
    while not _history.is_empty() and _timer - _history.back().born >= LIFE:
        _history.pop_back()
    var throttle := smoothstep(0.3, 10., absf(speed))
    if moving:
        _direction = signf(speed)
        var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw) * _direction
        var right := forward.cross(Vector3.UP)
        var stern := p - forward * (4.48 if speed > 0 else 4.83)
        var step := 0.0 if _history.is_empty() else stern.distance_to(_history[0].p)
        if _history.is_empty() or step > (1.08 if low_detail else .53):
            _history.push_front({"p": stern, "axis": right, "born": _timer, "strength": throttle})
            if _history.size() > (40 if low_detail else 84):
                _history.pop_back()
    _strips.clear_surfaces()
    if _history.is_empty():
        _direction = 0.
        return
    _foam.set_shader_parameter("age", fposmod(_timer, 128.0))
    if _history.size() > 1:
        for flank in [-1., 1., 0.]:
            if low_detail and flank == 0.:
                continue
            _strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
            for mark in _history:
                var age: float = (_timer - mark.born) / LIFE
                var spread: float = .72 + age * (1.3 + 5.2 * mark.strength)
                var width: float = (.39 + age * 1.04) if flank != 0 else spread * .79
                var opacity: float = (.22 + .78 * mark.strength) * (1. - smoothstep(.09, 1., age))
                var center: Vector3 = mark.p + mark.axis * (spread * flank)
                _pair(center, mark.axis * width, opacity * (.44 if flank == 0 else 1.), ocean)
            _strips.surface_end()
    if moving:
        var front := Vector3.FORWARD.rotated(Vector3.UP, yaw) * _direction
        for flank in [-1., 1.]:
            var right: Vector3 = front.cross(Vector3.UP) * flank
            _strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
            for i in 13:
                var t := i / 12.
                var center := p + front * (5.27 - t * 10.) + right * (.18 + 1.87 * sin(2.01 * t))
                var opacity := sin(t * PI) * (.31 + .69 * throttle)
                _pair(center, right * (.21 + .54 * t), opacity, ocean)
            _strips.surface_end()

func _pair(center: Vector3, offset: Vector3, opacity: float, ocean) -> void:
    for u in [0., 1.]:
        var point := center + offset * (2.0 * float(u) - 1.)
        point.y += ocean.height_at(point) + .043
        _strips.surface_set_uv(Vector2(u, 0.))
        var strength := 0.0 if ocean.bed_at(point) >= 0.0 else opacity
        _strips.surface_set_color(Color(1., 1., 1., strength))
        _strips.surface_add_vertex(point)
