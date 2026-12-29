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
var _distance := 0.
var _tip := Vector3.ZERO
var _count := 0
var _new_strip := false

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
    _distance = 0.
    _count = 0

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
    var front := Vector3.FORWARD.rotated(Vector3.UP, yaw) * signf(speed)
    var stern := p - front * (4.48 if speed > 0 else 4.83)
    var step := 0.0
    if moving:
        _direction = signf(speed)
        var right := front.cross(Vector3.UP)
        # 总控可在同一水线点直接重设朝向。切断突跳，避免旧尾迹从船底拉到另一头。
        if not _history.is_empty() and right.dot(_history[0].axis) < .5:
            _history.clear()
            _distance = 0.
        step = 0.0 if _history.is_empty() else stern.distance_to(_history[0].p)
        if _history.is_empty() or step > (1.08 if low_detail else .53):
            _distance += step
            step = 0.
            _history.push_front({"p": stern, "axis": right, "born": _timer,
                "strength": throttle, "distance": _distance})
    var budget := 40 if low_detail else 84
    while _history.size() > budget:
        _history.pop_back()
    _strips.clear_surfaces()
    _count = 0
    if _history.is_empty():
        _direction = 0.
        return
    _foam.set_shader_parameter("age", fposmod(_timer, 128.0))
    _foam.set_shader_parameter("economy", low_detail)
    if not moving and _history.size() < 2:
        return
    _strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
    # 两条舷侧浪直接接进各自的旧航迹，标准档另有舵后回卷。
    var s := fposmod(_distance, 256.)
    for flank: float in [-1.,1.,0.]:
        var churn := flank == 0.
        if churn and (low_detail or _history.size() < 2):
            continue
        _new_strip = true
        if moving and not churn:
            var right := front.cross(Vector3.UP) * flank
            var samples := 9 if low_detail else 16
            var length := 9.83 if speed > 0. else 9.92
            for i in samples:
                var t := float(i) / samples
                var station := t if speed > 0 else 1.-t
                var beam := .33 + .57*station + 1.07*pow(sin(station*PI),.79)
                var shoulder := .16 + (.19+.42*throttle)*sin(PI*t) + .23*t
                var center := stern + front*((1.-t)*length) + right*(beam+.17*throttle)
                var opacity := smoothstep(0.,.18,t)*(.28+.72*throttle)
                _pair(center,right*shoulder,opacity,s+step+(1.-t)*length,flank,ocean)
        for i in _history.size():
            var mark := _history[i]
            var age: float = (_timer-mark.born)/LIFE
            var power: float = mark.strength
            var start := .90 if _direction > 0 else .33
            var spread := start + .17*power + age*(1.32+4.82*power)
            var width := .46 + 1.24*age if not churn else minf(1.85,spread*.89)
            var opacity := (.25+.75*power)*(1.-smoothstep(.02,1.,age))
            # 高速或换档时可能先碰到点数上限，末端也要淡出。
            opacity *= 1.-smoothstep(.80,1.,float(i)/(budget-1))
            var axis: Vector3 = mark.axis * (1. if churn else flank)
            var center: Vector3 = mark.p + mark.axis*(spread*flank)
            var along: float = s - (_distance - mark.distance)
            _pair(center,axis*width,opacity,along,flank,ocean)
    _strips.surface_end()

func _pair(center: Vector3, offset: Vector3, opacity: float, along: float, flank: float, ocean) -> void:
    for u in [0., 1.]:
        var point := center + offset * (2.0 * float(u) - 1.)
        point.y += ocean.height_at(point) + .043
        # 退化三角形断开独立条带，不跨船身拉面，整条船迹只提交一次。
        if _new_strip and _count > 0:
            _strips.surface_add_vertex(_tip)
            _strips.surface_add_vertex(point)
            _count += 2
        _new_strip = false
        _strips.surface_set_uv(Vector2(u, along))
        var strength := 0.0 if ocean.bed_at(point) >= 0.0 else opacity
        _strips.surface_set_color(Color(absf(flank), float(flank > 0.), 0., strength))
        _strips.surface_add_vertex(point)
        _tip = point
        _count += 1
