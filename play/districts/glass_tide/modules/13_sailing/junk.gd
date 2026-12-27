extends Node3D

const Loft = preload("loft.gd")
const Frame = preload("ship_mesh.gd")
const Lacquer = preload("shaders/lacquer.gdshader")
const RiceSail = preload("shaders/rice_sail.gdshader")
const Sculls = preload("sculls.gd")
const WOOD := Color("#79432d")
const DARK := Color("#402b27")
const JADE := Color("#13716d")
const GOLD := Color("#f4ba60")
const HEMP := Color("#d2a674")
const RED := Color("#bb4425")
const MILK := Color("#f6e4b2")
const MAST := Vector3(0, 0, -1.58)
const TOP := Vector3(0, 8.16, -1.58)
const STEP := Vector3(0, .55, -1.58)
const STEM := Vector3(0, 2.34, -6.16)
const SECTIONS := [Vector2(0, -.85), Vector2(.38, -.73), Vector2(.68, -.51),
    Vector2(.87, -.19), Vector2(.94, .09), Vector2(.963, .18), Vector2(.98, .39),
    Vector2(1, .53), Vector2(1, .59), Vector2(1.02, .76), Vector2(1.03, .84),
    Vector2(.91, .84), Vector2(.91, .57)]
const STRAKES := [DARK, WOOD, Color("#5e342b"), RED, GOLD, Color("#143f47"),
    JADE, GOLD, WOOD, RED, HEMP, DARK]
var _body := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _cloth := ShaderMaterial.new()
var sculls := Sculls.new()
var _models: Array[ArrayMesh] = [null, null]
var _low := false
var _planks: Frame
var _canvas: Frame

func _ready() -> void:
    _body.name = "RiceBowlJunk"
    _paint.shader = Lacquer
    _cloth.shader = RiceSail
    add_child(_body)
    _body.add_child(sculls)
    set_low_detail(_low)

func _build() -> ArrayMesh:
    _planks = Frame.new()
    _canvas = Frame.new()
    _hull()
    _rig()
    _awning()
    _fittings()
    Sculls.fit_sockets(_planks, _low)
    var mesh := ArrayMesh.new()
    _planks.commit(mesh, _paint)
    _canvas.commit(mesh, _cloth)
    _planks = null
    _canvas = null
    return mesh

func trim(pitch: float, heel: float) -> void:
    _body.rotation = Vector3(pitch, 0, heel)

func set_night(amount: float) -> void:
    _paint.set_shader_parameter("night_amount", amount)
    _cloth.set_shader_parameter("night_amount", amount)
    sculls.paint.set_shader_parameter("night_amount", amount)

func set_low_detail(enabled: bool) -> void:
    _low = enabled
    var tier := int(enabled)
    if not _models[tier]:
        _models[tier] = _build()
    _body.mesh = _models[tier]
    _paint.set_shader_parameter("economy", enabled)
    _cloth.set_shader_parameter("economy", enabled)
    sculls.set_low_detail(enabled)

# 肋位 t=0 为艏，t=1 为艉。船底收窄，舷墙外张，首尾上翘。
func _rail(t: float, beam: float, level: float) -> Vector3:
    var width := 0.044 + 1.53 * pow(maxf(sin(t * PI), 0.0), 0.71) + 0.51 * pow(t, 4.0)
    var lift := 1.02 * pow(1.0 - t, 5.0) + 0.67 * pow(t, 5.0)
    return Vector3(beam * width, level + lift, lerpf(-5.8, 5.1, t))

# 随 28 段甲板逐段线性插值，供盘缆、篷柱和陶罐贴合船内地板。
func _deck(z: float) -> float:
    var rib := clampf(inverse_lerp(-5.8,5.1,z),0.,1.)*28.
    var i := mini(floori(rib),27)
    return lerpf(_rail(i/28.,0,.575).y,_rail((i+1)/28.,0,.575).y,rib-i)

func _hull() -> void:
    var section := SECTIONS
    var colors := STRAKES
    for i in 28:
        var a := i / 28.0
        var b := (i + 1) / 28.0
        for side in [-1.0, 1.0]:
            for j in colors.size():
                var u: Vector2 = section[j]
                var v: Vector2 = section[j + 1]
                var color: Color = colors[j]
                _planks.quad(_rail(a, side * u.x, u.y), _rail(b, side * u.x, u.y),
                    _rail(b, side * v.x, v.y), _rail(a, side * v.x, v.y), color,
                    Frame.TIMBER if j in [1,2,8,10] else Frame.PAINT)
                if (i == 27 or i == 0) and j < 10:
                    var t := b if i == 27 else a
                    if side > 0:
                        _planks.quad(_rail(t, -maxf(.001,u.x), u.y), _rail(t, maxf(.001,u.x), u.y),
                            _rail(t, v.x, v.y), _rail(t, -v.x, v.y), color)
            if not _low and i % 3 == 2:
                _planks.spar(_rail(a, side * .982, .19), _rail(a, side * 1.036, .79), .036, WOOD)
        var boards := 7 if _low else 13
        for j in boards:
            var l := -.922 + j * 1.844 / boards
            var r := l + 1.844 / boards
            var oak := Color("#cf9358").darkened(.044 * ((j * 7 + (i + j % 6) / 8) % 4))
            _planks.quad(_rail(a, l, .575), _rail(b, l, .575), _rail(b, r, .575), _rail(a, r, .575), oak, Frame.DECK)
    for side in [-1.,1.]:
        _gunwale(side)
    _planks.spar(Vector3(0, .33, -5.69), Vector3(0, 2.22, -6.14), .135, JADE, .74, 8)
    _planks.spar(Vector3(0, 2.18, -6.12), STEM, .125, GOLD, .42, 8, Frame.BRASS)
    for side in [-1.0, 1.0]:
        var eye := _rail(.085, side * 1.03, .35)
        var n := Vector3(side, 0, -.54).normalized()
        var facets := 8 if _low else 14
        _planks.spar(eye, eye + n * .05, .163, GOLD, 1., facets, Frame.BRASS)
        _planks.spar(eye + n * .05, eye + n * .066, .127, MILK, 1., facets)
        _planks.spar(eye + n * .066, eye + n * .09, .085, DARK, 1., facets)
        if not _low:
            var glint := eye + n * .09 + Vector3(0,.034,-.023)
            _planks.spar(glint, glint + n * .01, .023, MILK)
            var brow := PackedVector3Array()
            for i in 11:
                var t := i / 10.
                brow.append(_rail(.048 + t*.154, side*1.073, .5 + .158*sin(TAU*t) + .055*t))
            _planks.tube(brow, .039, GOLD, 5, .27, false, Frame.BRASS)
    _stern()

func _gunwale(side: float) -> void:
    var cap := PackedVector3Array()
    var rail := PackedVector3Array()
    for i in 29:
        var t := i / 28.
        cap.append(_rail(t,side,.86))
        if i < 2 or i > 26:
            continue
        var p := _rail(t, side*.966, 1.16 + .36*pow(absf(2.*t-1.),6.))
        if i % 3 == 2:
            _planks.spar(_rail(t,side*.97,.82), p + Vector3.UP*.076, .058, WOOD,.76,5)
            if not _low:
                _planks.band(p+Vector3.UP*.052,.066,.07,.75,GOLD,6,Frame.BRASS)
        rail.append(p)
    _planks.tube(cap,.055,DARK,4 if _low else 6,1.,true)
    _planks.tube(rail,.049,JADE,4 if _low else 6,1.,true)
    if not _low:
        for t in [.285,.498,.712]:
            var point := _rail(t,side*1.04,.35)
            var tangent := (_rail(t+.01,side*1.04,.35)-point).normalized()
            var ring := PackedVector3Array()
            for j in 13:
                var a := TAU*j/12.
                ring.append(point + tangent*.115*cos(a) + Vector3.UP*.115*sin(a))
            _planks.spar(_rail(t,side*.965,.465),point+Vector3.UP*.115,.036,DARK,1.,5)
            _planks.tube(ring,.021,GOLD,4,1.,false,Frame.BRASS)

func _stern() -> void:
    _planks.spar(Vector3(0, -.69, 5.36), Vector3(0, 1.73, 5.13), .086, WOOD)
    _planks.spar(Vector3(0, 1.66, 5.13), Vector3(0, 1.42, 3.69), .065, DARK, .61)
    var rudder := [Vector3(0,-.73,5.33),Vector3(0,-.64,6.01),Vector3(0,.6,5.72),Vector3(0,1,5.19)]
    var half := Vector3.RIGHT*.055
    for j in 4:
        var a: Vector3 = rudder[j]
        var b: Vector3 = rudder[(j+1)%4]
        _planks.quad(a-half,b-half,b+half,a+half,DARK)
    for side in [-1.,1.]:
        var offset: Vector3 = side*half
        _planks.quad(rudder[0]+offset,rudder[1]+offset,rudder[2]+offset,rudder[3]+offset,RED,Frame.TIMBER)
        _carving(side)
    for y in [.29,.79,1.17,1.67]:
        _planks.band(Vector3(0,y,5.29-.095*y),.109,.065,1.,GOLD,8,Frame.BRASS)

func _carving(s: float) -> void:
    var wing := PackedVector3Array([Vector3(.084*s,1.45,5.11),Vector3(.56*s,1.54,5.09),
        Vector3(.85*s,1.69,4.91),Vector3(1.*s,1.94,4.83)])
    _planks.tube(wing,.096,JADE,6,.58,true)
    _planks.band(wing[-1],.079,.115,.42,GOLD,6,Frame.BRASS)
    _planks.spar(wing[2],_rail(.93,s,.82),.055,DARK)
    _planks.spar(wing[1],_rail(1.,s,.58),.062,RED)
    var tail := PackedVector3Array()
    for j in 11:
        var t := j*.1
        tail.append(Vector3(s*(.09+.43*t),1.16+.069*sin(6.*t)+.079*t,5.13))
    _planks.tube(tail,.027,GOLD,4,.52)

# 竹骨与帆片同曲面；逐幅鼓起，收梢处保留扇形帆缘。
func _sail(u: float, h: float) -> Vector3:
    var belly := sin(PI*h)
    var luff := -1.42 - .22*belly + .4*h*h
    var leech := 2.176 + .29*belly - .54*h*h*h
    var x := lerpf(luff, leech, u)
    var y := 2.28 + 4.77*h + u*(.23 + .97*h) - .15*sin(PI*u)
    var fullness := sin(PI*u)*(.145 + .108*pow(sin(7.*PI*h),2.))
    return MAST + Vector3(x, y, .46*x - .14 - fullness)

func _rig() -> void:
    _planks.spar(STEP, TOP, .124, WOOD, .52, 10, Frame.TIMBER)
    for y in [.64, .89, 2.26, 3.89, 7.9, 8.095]:
        _planks.band(MAST + Vector3.UP * y, .146-.007*y, .065, 1., GOLD if y > 7 else DARK)
    _cloth_panels()
    _lines()

func _cloth_panels() -> void:
    var columns := 6 if _low else 14
    var folds := 2 if _low else 4
    for j in 7*folds+1:
        var h := float(j)/(7*folds)
        var batten := PackedVector3Array()
        for i in columns+1:
            var u := float(i)/columns
            var p := _sail(u,h)
            var du := _sail(u+.001,h) - _sail(u-.001,h)
            var dh := _sail(u,h+.001) - _sail(u,h-.001)
            var index := _canvas.vertex(p, dh.cross(du).normalized(), MILK, Vector2(u,h))
            if i and j:
                _canvas.panel(index-columns-2, index-columns-1, index, index-1)
            if j % folds == 0:
                batten.append(p)
        if batten.is_empty():
            continue
        var end_spar := j == 0 or j == 7*folds
        var radius := .054 if end_spar else .028
        batten[0] = _sail(-.022,h)
        batten[-1] = _sail(1.018,h)
        _planks.tube(batten,radius,WOOD,4 if _low else 6,.76,true)
        var u_mast := inverse_lerp(_sail(0,h).x,_sail(1,h).x,0.)
        var seat := _sail(u_mast,h)
        var parrel := PackedVector3Array([seat + Vector3.LEFT*.12,
            Vector3(-.126,seat.y,MAST.z+.03),Vector3(0,seat.y,MAST.z+.123),
            Vector3(.126,seat.y,MAST.z+.03),seat + Vector3.RIGHT*.12])
        _planks.tube(parrel,.021,HEMP,4)
        if not _low:
            for u in [0.,1.]:
                _planks.spar(_sail(u-.011,h),_sail(u+.011,h),radius+.012,HEMP,1.,6)

func _rope(a: Vector3,b: Vector3,sag: float,r: float,ink: Color) -> void:
    var count := 2 if _low else 5
    var points := PackedVector3Array()
    for j in count+1:
        var t := float(j)/count
        points.append(a.lerp(b,t) + Vector3.DOWN*(4.*t*(1.-t)*sag))
    _planks.tube(points,r,ink,4)

func _lines() -> void:
    var head := TOP - Vector3.UP*.16
    _rope(head, _sail(.08,1), .02, .019, HEMP)
    _rope(head, _sail(.68,1), .014, .019, HEMP)
    _rope(_sail(0,1), STEM - Vector3.UP*.131, .075, .019, HEMP)
    for side in [-1.,1.]:
        var foot := _rail(.55,side*.966,1.16)
        _rope(head, foot, .056, .019, Color("#a0734f"))
        if not _low:
            var deadeye := foot.lerp(head,.052) - Vector3.UP*.011
            var top := foot.lerp(head,.071) - Vector3.UP*.015
            _planks.spar(deadeye,top,.062,WOOD,.85)
            _planks.spar(deadeye.lerp(top,.42),deadeye.lerp(top,.65),.068,GOLD)
    # 帆脚和中上幅分别经双索眼引向舷侧，留出船尾舵手视线。
    for j in 2:
        var block := Vector3(1.94-.19*j,1.64+.81*j,.29+.42*j)
        _rope(_sail(1,(j*3)/7.),block,.057,.016,HEMP)
        _rope(_sail(1,(j*3+2)/7.),block,.086,.016,HEMP)
        _rope(block,_rail(.57+.11*j,.963,1.16),.022,.024,DARK)
        _planks.band(block-Vector3.UP*.064,.061,.124,.87,GOLD,6)
    for i in 9:
        var t := i/9.
        var u := (i+1)/9.
        var a := TOP + Vector3(.136*sin(t*6.),-.14*t,1.51*t)
        var b := TOP + Vector3(.136*sin(u*6.),-.14*u,1.51*u)
        for s in [0.,.72]:
            var bottom: float = s+.72 if s == 0. else 1.
            _planks.quad(a-Vector3.UP*s*(.31-.25*t),b-Vector3.UP*s*(.31-.25*u),
                b-Vector3.UP*bottom*(.31-.25*u),a-Vector3.UP*bottom*(.31-.25*t),
                RED if s == 0. else GOLD)

func _roof(u: float, v: float) -> Vector3:
    var angle := lerpf(-1.36, 1.36, u)
    var lip := pow(2.*v-1.,4.)
    return Vector3((1.16+.06*lip)*sin(angle),1.38+1.07*cos(angle)+.14*lip,.54+v*2.68)

func _awning() -> void:
    var n := 10 if _low else 20
    var m := 4 if _low else 8
    for j in m+1:
        var a := float(j)/m
        var hoop := PackedVector3Array()
        for i in n+1:
            var u := float(i)/n
            hoop.append(_roof(u,a))
            if i == n or j == m:
                continue
            var v := float(i+1)/n
            var b := float(j+1)/m
            var shade := Color("#217e7b").darkened(.034*(i%3))
            _planks.quad(_roof(u,a),_roof(v,a),_roof(v,b),_roof(u,b),shade,Frame.BAMBOO)
        if j == 0 or j == m:
            _planks.tube(hoop,.076,DARK,6)
            for i in hoop.size():
                hoop[i].z += .066 if j == m else -.066
            _planks.tube(hoop,.033,GOLD,5,1.,false,Frame.BRASS)
        elif j%2 == 0:
            _planks.tube(hoop,.033,HEMP,4)
    for edge in [0.,1.]:
        var eaves := PackedVector3Array()
        for j in m+1:
            var p := _roof(edge,float(j)/m)
            eaves.append(p)
            if j in [0,m/2,m]:
                _planks.spar(p,Vector3(p.x*.87,_deck(p.z)-.018,p.z),.063,WOOD)
        _planks.tube(eaves,.05,GOLD,5,1.,true)
        for y in [1.16,1.49]:
            _planks.spar(Vector3((2.*edge-1.)*1.08,y,.54),Vector3((2.*edge-1.)*1.08,y,3.22),
                .041,WOOD,1.,5)
        _lantern(_roof(edge,1)+Vector3(0,-.347,.094))
        _screen(2.*edge-1.)

func _screen(side: float) -> void:
    var lower := Vector3(.535*side,.67,3.19)
    var upper := Vector3(.535*side,2.48,3.19)
    _planks.spar(lower,upper,.057,RED,1.,6)
    _planks.band(lower+Vector3.UP*1.43,.073,.084,1.,GOLD)
    _planks.quad(lower,Vector3(1.05*side,.67,3.19),Vector3(1.08*side,1.89,3.19),
        Vector3(.535*side,2.26,3.19),Color("#be7232"))
    for y in [.77,1.12,1.89]:
        _planks.spar(Vector3(.53*side,y,3.21),Vector3(1.105*side,y,3.21),.038,DARK,1.,5)
    if not _low:
        for j in 4:
            var x := (.628+j*.119)*side
            _planks.spar(Vector3(x,1.13,3.215),Vector3(x,2.16-j*.085,3.215),.019,WOOD,1.,4)
        for y in [1.31,1.69]:
            _planks.spar(Vector3(.53*side,y,3.215),Vector3(1.09*side,y,3.215),.019,WOOD,1.,4)
    _planks.spar(upper-Vector3.UP*.22,Vector3(0,2.26,3.19),.086,JADE,1.,8)
    _planks.band(Vector3(.34*side,2.15,3.19),.04,.216,1.,HEMP)
    if not _low:
        var from := Vector3(side*.51,2.22,3.225)
        for i in 3:
            var delta := Vector3.DOWN*.041*i
            _planks.spar(from+delta,Vector3(0,2.22,3.225)+delta,.026,HEMP,1.,5)

func _lantern(p: Vector3, tassel := .26) -> void:
    _planks.band(p + Vector3.UP * .195, .084, .17, .24, DARK)
    _planks.band(p + Vector3.DOWN * .237, .102, .053, 1., RED)
    _planks.band(p + Vector3.DOWN * .19, .091, .19, 1.87, GOLD, 8, Frame.PAPER)
    _planks.band(p, .17, .195, .54, MILK, 8, Frame.PAPER)
    for i in (0 if _low else 6):
        var rib := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
        _planks.tube(PackedVector3Array([p+rib*.091+Vector3.UP*.19,p+rib*.17,
            p+rib*.091-Vector3.UP*.19]),.011,RED,4)
    _planks.band(p + Vector3.DOWN * (.23+tassel), .052, tassel, .36, RED)

func _fittings() -> void:
    _planks.spar(Vector3(0,2.175,-6.08),Vector3(0,2.175,-5.19),.053,WOOD)
    _lantern(Vector3(0, 1.83, -5.23), .17)
    if _low:
        return
    for side in [-1., 1.]:
        var jar := Vector3(side * .68, _deck(.93)-.008, .93)
        _planks.band(jar, .164, .34, 1.33, Color("#49797b"))
        _planks.band(jar + Vector3.UP * .34, .218, .106, .49, Color("#85bfb0"))
        _planks.band(jar + Vector3.UP * .446, .123, .055, 1., RED)
        var coil := PackedVector3Array()
        for j in 49:
            var a := j*TAU/12.
            var r := .109+j*.0044
            var z := -2.74+r*sin(a)
            coil.append(Vector3(.493*side+r*cos(a),_deck(z)+.025,z))
        _planks.tube(coil,.026,HEMP,4)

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
