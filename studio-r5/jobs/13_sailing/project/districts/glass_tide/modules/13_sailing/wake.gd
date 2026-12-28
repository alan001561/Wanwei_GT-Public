extends MeshInstance3D

const Foam = preload("shaders/foam.gdshader")
const LIFE := 3.2
const TOUCH_LIFE := .34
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
var _drive := 0.
var _power := 0.
var _axis := Vector3.ZERO
var _touch: Array[Dictionary] = [{},{}]
var _immersed := [false,false]
var _travel := 0.

# 总控加速领航时，单个绘制帧内可收到 24 个连续的物理步。单次跳位不能算作快航。
func note_step(meters: float) -> void:
    if meters > 2.:
        _travel = -1.
    elif _travel >= 0.:
        _travel = minf(_travel+meters, 48.)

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
    _drive = 0.
    _power = 0.
    _axis = Vector3.ZERO
    _travel = 0.
    for i in 2:
        _touch[i].clear()
        _immersed[i] = false

func advance(delta: float, p: Vector3, yaw: float, speed: float, ocean, contacts: Array = []) -> void:
    var limit := maxf(5.,_travel+.05)
    _travel = 0.
    var moving := absf(speed) > .12
    if not moving and _history.is_empty():
        return
    if not ocean.has_water(p, ocean.bed_at(p)):
        reset()
        return
    var bow := Vector3.FORWARD.rotated(Vector3.UP, yaw)
    if _direction != 0.0 and (_last.distance_to(p) > limit \
            or (moving and signf(speed) != _direction) or bow.dot(_axis) < .5):
        reset()
        if not moving:
            return
    _axis = bow
    _last = p
    _timer += delta
    for i in contacts.size():
        var hit: Vector3 = contacts[i]
        if hit.is_finite() and not _immersed[i] and moving:
            _touch[i] = {"p":Vector3(hit.x,0.,hit.z),"born":_timer,
                "out":bow.cross(Vector3.UP)*(-1. if i==0 else 1.),"fore":bow}
        _immersed[i] = hit.is_finite()
        if not _touch[i].is_empty() and _timer-_touch[i].born>=TOUCH_LIFE:
            _touch[i].clear()
    while not _history.is_empty() and _timer - _history.back().born >= LIFE:
        _history.pop_back()
    # 只滤波水花，不平滑船位。停舵后同侧的舷沫短暂衰减，已留下的浪按各自出生时刻衰减。
    _drive = lerpf(_drive, smoothstep(.12, 1.4, absf(speed)), 1.-exp(-delta*(6. if moving else 10.)))
    _power = lerpf(_power, smoothstep(.3, 10., absf(speed)), 1.-exp(-delta*5.))
    if moving:
        _direction = signf(speed)
    var throttle := _power
    var front := bow * _direction
    var stern := p - front * (4.48 if _direction > 0 else 4.83)
    var step := 0.0
    if moving:
        var right := front.cross(Vector3.UP)
        # 总控可在同一水线点直接重设朝向。切断突跳，避免旧尾迹从船底拉到另一头。
        if not _history.is_empty() and right.dot(_history[0].axis) < .5:
            _history.clear()
            _distance = 0.
        step = 0.0 if _history.is_empty() else stern.distance_to(_history[0].p)
        if _history.is_empty() or step > (1.08 if low_detail else .53):
            # 只在已确认连续的步间补点，防止稀疏三角带跨过浪峰、浅岸和弯道。
            var pieces := ceili(step/(2. if low_detail else 1.25))
            if pieces>1:
                var previous := _history[0]
                for k in range(1,pieces):
                    var u := float(k)/pieces
                    _history.push_front({"p":previous.p.lerp(stern,u),
                        "axis":previous.axis.lerp(right,u).normalized(),
                        "born":lerpf(previous.born,_timer,u),
                        "strength":lerpf(previous.strength,throttle,u),
                        "drive":lerpf(previous.drive,_drive,u),"distance":_distance+step*u})
            _distance += step
            step = 0.
            _history.push_front({"p": stern, "axis": right, "born": _timer,
                "strength": throttle, "drive": _drive, "distance": _distance})
        else:
            _history[0].drive = maxf(_history[0].drive, _drive)
            _history[0].strength = maxf(_history[0].strength, throttle)
    var budget := 40 if low_detail else 84
    while _history.size() > budget:
        _history.pop_back()
    _strips.clear_surfaces()
    _count = 0
    if _history.is_empty():
        reset()
        return
    _foam.set_shader_parameter("age", fposmod(_timer, 128.0))
    _foam.set_shader_parameter("economy", low_detail)
    var wash := _drive > .004
    if not wash and _history.size() < 2 and _touch[0].is_empty() and _touch[1].is_empty():
        return
    _strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _foam)
    # 两条舷侧浪直接接进各自的旧航迹，标准档另有舵后回卷。
    var s := fposmod(_distance, 256.)
    for flank: float in [-1.,1.,0.]:
        var churn := flank == 0.
        if (churn and low_detail) or ((churn or not wash) and _history.size() < 2):
            continue
        _new_strip = true
        if wash and not churn:
            var right := front.cross(Vector3.UP) * flank
            var samples := 9 if low_detail else 16
            var length := 9.83 if _direction > 0. else 9.92
            for i in samples:
                var t := float(i) / samples
                var station := t if _direction > 0 else 1.-t
                var beam := .33 + .57*station + 1.07*pow(sin(station*PI),.79)
                var shoulder := (.16 + (.19+.42*throttle)*sin(PI*t) + .23*t)*(.45+.55*_drive)
                var center := stern + front*((1.-t)*length) + right*(beam+.17*throttle)
                var opacity := smoothstep(0.,.18,t)*(.28+.72*throttle)*_drive
                _pair(center,right*shoulder,opacity,s+step+(1.-t)*length,flank,ocean)
        for i in _history.size():
            var mark := _history[i]
            var age: float = (_timer-mark.born)/LIFE
            var power: float = mark.strength
            var start := .90 if _direction > 0 else .33
            var spread := start + .17*power + age*(1.32+4.82*power)
            var width := .46 + 1.24*age if not churn else minf(1.85,spread*.89)
            var opacity := (.25+.75*power)*(1.-smoothstep(.02,1.,age))*float(mark.drive)
            if _history.size() == 1:
                opacity *= _drive
            # 高速或换档时可能先碰到点数上限，末端也要淡出。
            opacity *= 1.-smoothstep(.80,1.,float(i)/(budget-1))
            var axis: Vector3 = mark.axis * (1. if churn else flank)
            var center: Vector3 = mark.p + mark.axis*(spread*flank)
            var along: float = s - (_distance - mark.distance)
            _pair(center,axis*width,opacity,along,flank,ocean)
    for mark in _touch:
        if not mark.is_empty():
            _crescent(mark,ocean)
    _strips.surface_end()

# 一次入水一个向舷外展开的月牙，留在岛内水面，不随橹移动，不另建粒子或材质。
func _crescent(mark: Dictionary, ocean) -> void:
    var a: float = (_timer-mark.born)/TOUCH_LIFE
    var radius := .095 + .46*a*(2.-a)
    var fade := .84*(1.-smoothstep(.12,1.,a))
    var steps := 6 if low_detail else 12
    _new_strip = true
    for j in steps+1:
        var t := float(j)/steps
        var angle := (t-.5)*3.64
        var dir: Vector3 = mark.out*cos(angle)+mark.fore*sin(angle)*.79
        var center: Vector3 = mark.p + dir*radius
        _pair(center,dir*(.058+.036*a),fade*sin(PI*t),t*2.25,1.,ocean)

func _pair(center: Vector3, offset: Vector3, opacity: float, along: float, flank: float, ocean) -> void:
    for u in [0., 1.]:
        var point := center + offset * (2.0 * float(u) - 1.)
        var bed: float = ocean.bed_at(point)
        point.y += ocean.height_over(point, bed) + .043
        # 退化三角形断开独立条带，不跨船身拉面，整条船迹只提交一次。
        if _new_strip and _count > 0:
            _strips.surface_add_vertex(_tip)
            _strips.surface_add_vertex(point)
            _count += 2
        _new_strip = false
        _strips.surface_set_uv(Vector2(u, along))
        var strength := opacity if ocean.has_water(point, bed) else 0.
        _strips.surface_set_color(Color(absf(flank), float(flank > 0.), 0., strength))
        _strips.surface_add_vertex(point)
        _tip = point
        _count += 1
