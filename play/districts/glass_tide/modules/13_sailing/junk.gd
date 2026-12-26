extends Node3D

const Loft = preload("loft.gd")
const WOOD := Color("#79432d")
const DARK := Color("#402b27")
const JADE := Color("#13716d")
const GOLD := Color("#f4ba60")
const HEMP := Color("#d2a674")
const RED := Color("#bb4425")
const MILK := Color("#f6e4b2")
const MAST := Vector3(0, 0, -1.58)
const TOP := Vector3(0, 8.16, -1.58)
var _body := MeshInstance3D.new()
var _ornaments := MeshInstance3D.new()
var _lamp := StandardMaterial3D.new()
var _planks := Loft.new()
var _trim := Loft.new()
var _lights := Loft.new()

func _ready() -> void:
    _body.name = "RiceBowlJunk"
    _ornaments.name = "RiggingAndCarving"
    add_child(_body)
    _body.add_child(_ornaments)
    _hull()
    _rig()
    _awning()
    _fittings()
    var mesh := ArrayMesh.new()
    _planks.commit(mesh)
    _lights.commit(mesh, _light_material(_lamp))
    _body.mesh = mesh
    var detail := ArrayMesh.new()
    _trim.commit(detail)
    _ornaments.mesh = detail

func trim(pitch: float, heel: float) -> void:
    _body.rotation = Vector3(pitch, 0, heel)

func set_night(amount: float) -> void:
    _lamp.emission_energy_multiplier = 0.48 + 2.6 * amount

func set_low_detail(enabled: bool) -> void:
    _ornaments.visible = not enabled

# 肋位 t=0 为艏，t=1 为艉。船底收窄，舷墙外张，首尾上翘。
func _rail(t: float, beam: float, level: float) -> Vector3:
    var width := 0.044 + 1.53 * pow(maxf(sin(t * PI), 0.0), 0.71) + 0.51 * pow(t, 4.0)
    var lift := 1.02 * pow(1.0 - t, 5.0) + 0.67 * pow(t, 5.0)
    return Vector3(beam * width, level + lift, lerpf(-5.8, 5.1, t))

func _hull() -> void:
    var section := [Vector2(0, -0.85), Vector2(.38, -.73), Vector2(.68, -.51),
        Vector2(.87, -.19), Vector2(.94, .09), Vector2(.963, .18), Vector2(.98, .39),
        Vector2(1, .53), Vector2(1, .59), Vector2(1.02, .76), Vector2(1.03, .84),
        Vector2(.91, .84), Vector2(.91, .57)]
    var colors := [DARK, WOOD, Color("#5e342b"), RED, GOLD, Color("#143f47"),
        JADE, GOLD, WOOD, RED, HEMP, DARK]
    for i in 28:
        var a := i / 28.0
        var b := (i + 1) / 28.0
        for side in [-1.0, 1.0]:
            for j in colors.size():
                var u: Vector2 = section[j]
                var v: Vector2 = section[j + 1]
                var color: Color = colors[j]
                _planks.quad(_rail(a, side * u.x, u.y), _rail(b, side * u.x, u.y),
                    _rail(b, side * v.x, v.y), _rail(a, side * v.x, v.y), color.darkened(0.035 * (i % 3)))
                if i == 27 or i == 0:
                    var t := b if i == 27 else a
                    _planks.quad(_rail(t, 0, u.y), _rail(t, side * u.x, u.y),
                        _rail(t, side * v.x, v.y), _rail(t, 0, v.y), color)
            _planks.spar(_rail(a, side * 1.01, .86), _rail(b, side * 1.01, .86), .056, DARK)
            if i % 2 == 1:
                _trim.spar(_rail(a, side * 1.015, .2), _rail(a, side * 1.045, .79), .029, WOOD)
            if i >= 3 and i <= 24:
                if i % 3 == 0:
                    _planks.spar(_rail(a, side * .97, .83), _rail(a, side * .97, 1.21), .043, WOOD)
                    _trim.band(_rail(a, side * .97, 1.19), .057, .065, .85, GOLD)
                _planks.spar(_rail(a, side * .97, 1.17), _rail(b, side * .97, 1.17), .031, JADE)
        for j in 13:
            var l := -.921 + j * .142
            var r := l + .142
            var oak := Color("#c78a52").darkened(.042 * ((j * 7 + i / 7) % 4))
            _planks.quad(_rail(a, l, .575), _rail(b, l, .575), _rail(b, r, .575), _rail(a, r, .575), oak)
            _trim.quad(_rail(a, l, .578), _rail(b, l, .578), _rail(b, l + .006, .578), _rail(a, l + .006, .578), WOOD)
    _planks.spar(Vector3(0, .33, -5.69), Vector3(0, 2.22, -6.14), .135, JADE, .74, 8)
    _planks.spar(Vector3(0, 2.18, -6.12), Vector3(0, 2.34, -6.16), .125, GOLD, .42, 8)
    for side in [-1.0, 1.0]:
        var eye := _rail(.085, side * 1.03, .35)
        var n := Vector3(side, 0, -.54).normalized()
        _trim.spar(eye, eye + n * .05, .145, GOLD, 1., 14)
        _trim.spar(eye + n * .05, eye + n * .063, .103, MILK, 1., 14)
        _trim.spar(eye + n * .063, eye + n * .077, .064, DARK, 1., 12)
    _planks.spar(Vector3(0, -.69, 5.36), Vector3(0, 1.73, 5.13), .086, WOOD)
    _planks.spar(Vector3(0, 1.66, 5.13), Vector3(0, 1.42, 3.69), .065, DARK, .61)
    _planks.quad(Vector3(0, -.73, 5.33), Vector3(0, -.64, 6.01), Vector3(0, .6, 5.72), Vector3(0, 1, 5.19), RED)

# 各竹骨共用帆片边，背风侧鼓出；帆顶向艉收，帆脚高于篷顶。
func _sail(u: float, h: float) -> Vector3:
    var span := 4.75 - 1.1 * h * h
    var x := (u - .39) * span
    var y := 2.15 + 5.46 * h + u * (.43 + .29 * h)
    var fullness := .4 * sin(PI * u) + .078 * sin(PI * u) * absf(sin(7.0 * PI * h))
    return MAST + Vector3(x * .865, y, x * .5 - fullness + .42)

func _rig() -> void:
    _planks.spar(MAST + Vector3.UP * .55, TOP, .11, WOOD, .57, 10)
    for y in [.64, .89, 2.26, 3.89, 7.9, 8.12]:
        _planks.band(MAST + Vector3.UP * y, .134, .065, 1.0, GOLD if y > 7 else DARK)
    for j in 7:
        for i in 12:
            var u := i / 12.0
            var v := (i + 1) / 12.0
            for k in 3:
                var a := (j + k / 3.0) / 7.0
                var b := (j + (k + 1) / 3.0) / 7.0
                var ink := MILK.darkened(.024 * ((i + j) % 3))
                if j == 0 or i in [0, 11]:
                    ink = JADE
                elif j == 6:
                    ink = RED
                elif j == 1 and k == 0:
                    ink = GOLD
                _planks.quad(_sail(u, a), _sail(v, a), _sail(v, b), _sail(u, b), ink)
            var level := j / 7.0
            _planks.spar(_sail(u, level), _sail(v, level), .028, WOOD)
            if j == 6:
                _planks.spar(_sail(u, 1), _sail(v, 1), .04, WOOD)
        _trim.rope(_sail(1, j / 7.0), Vector3(1.38, 1.22, .62), .16, .009, HEMP)
    # 帆心为一碗热饭，三缕蒸汽延续灯穗的金色。
    for face in [-1.0, 1.0]:
        var bias: Vector3 = Vector3(.047, 0, -.089) * face
        for i in 20:
            var u := i / 20.0
            var v := (i + 1) / 20.0
            _trim.quad(_sail(.31 + .38 * u, .49) + bias, _sail(.31 + .38 * v, .49) + bias,
                _sail(.31 + .38 * v, .49 - .116 * sin(PI * v)) + bias,
                _sail(.31 + .38 * u, .49 - .116 * sin(PI * u)) + bias, RED)
            for x in [.43, .5, .57]:
                var a: float = x + .014 * sin(TAU * u)
                var b: float = x + .014 * sin(TAU * v)
                _trim.quad(_sail(a - .008, .52 + .137 * u) + bias, _sail(a + .008, .52 + .137 * u) + bias,
                    _sail(b + .008, .52 + .137 * v) + bias, _sail(b - .008, .52 + .137 * v) + bias, Color("#d7802a"))
    for side in [-1.0, 1.0]:
        _planks.rope(TOP, _rail(.39, .97 * side, 1.16), .06, .018, HEMP)
    _planks.rope(TOP, Vector3(0, 2.21, -6.14), .11, .02, HEMP)
    for i in 8:
        var a := TOP + Vector3(.07 * sin(i * .74), .05 - i * .023, i * .21)
        var b := TOP + Vector3(.07 * sin((i + 1) * .74), .027 - i * .023, (i + 1) * .21)
        _planks.quad(a, b, b + Vector3.DOWN * (.3 - i * .036), a + Vector3.DOWN * (.336 - i * .036), RED)

func _roof(u: float, v: float) -> Vector3:
    var angle := lerpf(-1.36, 1.36, u)
    return Vector3(1.22 * sin(angle), 1.38 + 1.08 * cos(angle) + .12 * sin(PI * v), .54 + v * 2.68)

func _awning() -> void:
    for i in 20:
        var u := i / 20.0
        var v := (i + 1) / 20.0
        for j in 6:
            var a := j / 6.0
            var b := (j + 1) / 6.0
            var shade := Color("#268580").darkened(.065 * (i % 3))
            _planks.quad(_roof(u, a), _roof(v, a), _roof(v, b), _roof(u, b), shade)
            _trim.spar(_roof(u, a), _roof(u, b), .012, JADE, 1., 4)
        for t in [0., .33, .67, 1.]:
            _planks.spar(_roof(u, t), _roof(v, t), .038, HEMP)
    for edge in [0., 1.]:
        for lengthwise in [0., .5, 1.]:
            var p := _roof(edge, lengthwise)
            _planks.spar(p, Vector3(p.x * .87, .67, p.z), .051, WOOD)
        _planks.spar(_roof(edge, 0), _roof(edge, 1), .052, GOLD)
        _lantern(_roof(edge, 1) + Vector3(0, -.35, .02))

func _lantern(p: Vector3) -> void:
    _planks.band(p + Vector3.UP * .195, .084, .17, .24, DARK)
    _planks.band(p + Vector3.DOWN * .237, .102, .053, 1., RED)
    _lights.band(p + Vector3.DOWN * .19, .091, .19, 1.87, GOLD)
    _lights.band(p, .17, .195, .54, MILK)
    for i in 6:
        var rib := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
        _trim.spar(p + rib * .17, p + rib * .09 + Vector3.UP * .19, .009, RED, 1., 4)
        _trim.spar(p + rib * .17, p + rib * .09 + Vector3.DOWN * .19, .009, RED, 1., 4)
    _planks.band(p + Vector3.DOWN * .49, .052, .26, .36, RED)

func _fittings() -> void:
    _lantern(Vector3(0, 1.83, -5.97))
    for side in [-1., 1.]:
        var jar := Vector3(side * .68, .66, .93)
        _trim.band(jar, .164, .34, 1.33, Color("#49797b"))
        _trim.band(jar + Vector3.UP * .34, .218, .106, .49, Color("#85bfb0"))
        _trim.band(jar + Vector3.UP * .446, .123, .055, 1., RED)
        for j in 6:
            var a := .65 + .037 * j
            _trim.band(Vector3(.46 * side, a, -2.74), .216, .035, 1., HEMP, 14)
        _trim.band(Vector3(.46 * side, .872, -2.74), .146, .004, 1., DARK)

static func _light_material(lamp: StandardMaterial3D) -> StandardMaterial3D:
    lamp.emission_enabled = true
    lamp.emission = Color("#ff9829")
    lamp.roughness = .45
    return lamp

static func buoy_mesh(lamp: StandardMaterial3D) -> ArrayMesh:
    var hull := Loft.new()
    var glass := Loft.new()
    var mesh := ArrayMesh.new()
    hull.band(Vector3.DOWN * .22, .29, .44, 1.52, JADE)
    hull.band(Vector3.UP * .22, .47, .08, 1., GOLD)
    hull.band(Vector3.UP * .30, .44, .23, .36, RED)
    hull.band(Vector3.UP * .53, .076, .94, .83, WOOD)
    glass.band(Vector3.UP * 1.47, .153, .48, 1.14, GOLD)
    hull.band(Vector3.UP * 1.95, .311, .22, .15, JADE)
    hull.band(Vector3.UP * 2.17, .055, .106, .6, GOLD)
    hull.commit(mesh)
    glass.commit(mesh, _light_material(lamp))
    return mesh
