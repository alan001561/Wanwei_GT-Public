extends MultiMeshInstance3D

# 两支贴舷短橹。桨轴沿本地 +Z，X 为叶宽；姿势以船体为父，测水只用岛内变换。
const Frame = preload("ship_mesh.gd")
const Finish = preload("shaders/scull.gdshader")
const PIN := Vector3(1.774, 1.035, .96)
const TIP := 1.46
const REST := .245
const STOW := 1.46
const OAK := Color("#a65c35")
const JADE := Color("#13736b")
const RED := Color("#be4324")
const BRASS := Color("#edb763")
const CORD := Color("#d9ab77")
const DRY := Color(0., 0., 0., 1.)
var paint := ShaderMaterial.new()
var _models: Array[ArrayMesh] = [null, null]
var _phase := 0.
var _blend := 0.
var _rate := 0.
var _first_pull := 0.
var _wet := Vector2.ONE * 2.
var _last_yaw := 0.
var _active := false
var poses: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var planes: Array[Color] = [DRY, DRY]
var contacts: Array[Vector3] = [Vector3.INF, Vector3.INF]

func _init() -> void:
    name = "Sculls"
    paint.shader = Finish
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data = true
    multimesh.instance_count = 2
    multimesh.custom_aabb = AABB(Vector3(-1.93, -.5, -.55), Vector3(3.86, 2.9, 3.1))
    reset()

static func pin(i: int) -> Vector3:
    return Vector3(-PIN.x if i == 0 else PIN.x, PIN.y, PIN.z)

# 两耳铜轴座直接进原有漆木批次；中间留出可抽提的木柄槽。
static func fit_sockets(f: Frame, low: bool) -> void:
    for i in 2:
        var a := pin(i)
        var out := Vector3.LEFT if i == 0 else Vector3.RIGHT
        var root := a - out*.209
        f.spar(root-Vector3.UP*.157, a-out*.094, .069, OAK, .8, 5, Frame.TIMBER)
        f.spar(root, a-out*.052, .064, JADE, 1., 5)
        for side: float in [-1.,1.]:
            var ear := a + out * (.052*side)
            f.spar(ear,ear+out*(.044*side),.074,BRASS,.74,6 if low else 9,Frame.BRASS)
        # 绕过木柄的摆动扇区，从内耳托住外耳；不用横销钉死可抽提的橹柄。
        var toe := Vector3(0.,-.039,-.119)
        var yoke := PackedVector3Array([a-out*.074+toe*.48,a-out*.076+toe,
            a+out*.076+toe,a+out*.074+toe*.48])
        f.tube(yoke,.018,BRASS,4 if low else 6,1.,false,Frame.BRASS)
        if not low:
            f.spar(a+out*.093,a+out*.11,.036,RED,.7,6)
            f.spar(root-Vector3.UP*.155,root+Vector3.UP*.104,.042,JADE,.8,6)
            f.band(root+Vector3.UP*.071,.044,.04,.86,BRASS,6,Frame.BRASS)

func set_low_detail(low: bool) -> void:
    var tier := int(low)
    if not _models[tier]:
        _models[tier] = _carve(low)
    multimesh.mesh = _models[tier]
    paint.set_shader_parameter("economy", low)

func _carve(low: bool) -> ArrayMesh:
    var f := Frame.new()
    var n := 6 if low else 10
    f.spar(Vector3.FORWARD*.47, Vector3.BACK*.874, .031, OAK, 1.18, n, Frame.TIMBER)
    for start: float in [-.474, -.294, .772]:
        f.spar(Vector3.BACK*start, Vector3.BACK*(start+.038), .042, BRASS, .95, n, Frame.BRASS)
    f.spar(Vector3.FORWARD*.44,Vector3.FORWARD*.291,.039,JADE,.97,n)
    if not low:
        for i in 4:
            var a := Vector3.FORWARD*(.323+.031*i)
            f.spar(a,a+Vector3.BACK*.014,.041,CORD,1.,7)
    # 拱脊、薄刃、圆弧收口。截面为 (轴向、半宽、半厚)，环间共顶点。
    var ribs := [Vector3(.815,.031,.032), Vector3(.94,.068,.028),
        Vector3(1.14,.101,.023),Vector3(1.32,.105,.018),
        Vector3(1.402,.089,.015),Vector3(1.449,.052,.012),Vector3(TIP,.022,.009)]
    if low:
        ribs.remove_at(4)
        ribs.remove_at(2)
    var first := f._p.size()
    for k in ribs.size():
        var r: Vector3 = ribs[k]
        var d: Vector3 = ribs[mini(k+1,ribs.size()-1)] - ribs[maxi(0,k-1)]
        for j in n:
            var t := TAU*j/n
            var p := Vector3(cos(t)*r.y,sin(t)*r.z,r.x)
            var along := Vector3(cos(t)*d.y,sin(t)*d.z,d.x)
            var across := Vector3(-sin(t)*r.y,cos(t)*r.z,0)
            var idx := f.vertex(p,across.cross(along).normalized(),RED,Vector2(0,r.y))
            if k:
                var b := idx+1 if j<n-1 else idx+1-n
                f.panel(idx-n,idx,b,b-n)
    var last := first+n*(ribs.size()-1)
    for j in range(1,n-1):
        f.face(first,first+j,first+j+1)
        f.face(last,last+j+1,last+j)
    var mesh := ArrayMesh.new()
    f.commit(mesh,paint)
    return mesh

func reset() -> void:
    _phase = 0.
    _blend = 0.
    _rate = 0.
    _first_pull = 0.
    _active = false
    _wet = Vector2.ONE*2.
    paint.set_shader_parameter("wet_ends", _wet)
    for i in 2:
        _publish(i, Transform3D(Basis(Vector3.RIGHT, REST)*Basis(Vector3.BACK,STOW),pin(i)), DRY)
        contacts[i] = Vector3.INF

func _publish(i: int, pose: Transform3D, plane: Color) -> void:
    poses[i] = pose
    planes[i] = plane
    multimesh.set_instance_transform(i, pose)
    multimesh.set_instance_custom_data(i, plane)

func advance(dt: float, hull: Transform3D, speed: float, yaw: float, ocean) -> void:
    var v := absf(speed)
    if _active and absf(angle_difference(_last_yaw,yaw)) > PI/3.:
        reset()
    _last_yaw = yaw
    var drive := smoothstep(.06, .72, v)*(1.-smoothstep(4.6, 8.4, v))
    if not _active and drive <= .001:
        return
    if not ocean.has_water(hull.origin, ocean.bed_at(hull.origin)):
        reset()
        return
    if not _active:
        _phase = PI if speed < 0. else 0.
        _first_pull = .52 if v < 4. else 0.
    _active = true
    # 满帆时也把第一桨推完。临界阻尼从零角速放下，停车可随时收回。
    if _first_pull > 0.:
        drive = maxf(drive,smoothstep(.06,.72,v))
        _first_pull = maxf(0.,_first_pull-dt) if v>.06 else 0.
    var residual := _blend-drive
    var change := (_rate+10.*residual)*dt
    var decay := exp(-10.*dt)
    _blend = drive + (residual+change)*decay
    _rate = (_rate-10.*change)*decay
    if _blend < .001 and drive < .001 and _wet.x > TIP and _wet.y > TIP:
        reset()
        return
    _phase = fposmod(_phase + dt*TAU*signf(speed)*(.57+.42*smoothstep(0.,5.,v)),TAU)
    for i in 2:
        _row(i,dt,hull,ocean)
    paint.set_shader_parameter("wet_ends", _wet)

func _row(i: int, dt: float, hull: Transform3D, ocean) -> void:
    var t := _phase + (.073 if i else -.073)
    # 受力程沿舷后推；回程抽柄并侧翻叶片。反向同一条轨迹倒放，不跳姿。
    var lift := (1.-smoothstep(-.75, .45, sin(t)))*_blend
    var angle := lerpf(REST,PI*.5+.69*cos(t),_blend)
    var roll := STOW*(1.-_blend)+1.24*lift
    var basis := Basis(Vector3.RIGHT,angle)*Basis(Vector3.BACK,roll)
    var pose := Transform3D(basis,pin(i)-basis.z*(.645*lift))
    var island := hull*pose
    contacts[i] = Vector3.INF
    var plane := DRY
    _wet[i] = minf(2.,_wet[i]+dt*.41)
    if island.origin.y + island.basis.z.y*TIP < .38:
        plane = _waterline(island, ocean)
        if plane.b < -.1:
            var cut := -plane.a/plane.b
            if cut < TIP:
                _wet[i] = minf(_wet[i],cut)
                contacts[i] = island * (Vector3.BACK * cut)
    _publish(i,pose,plane)

func _waterline(island: Transform3D, ocean) -> Color:
    # 以叶片水线为切点，差分求浪面在桨局部的平面。实例数据不承载大世界坐标。
    var axis := island.basis.z
    if axis.y >= -.1:
        return DRY
    var cut := clampf(-island.origin.y/axis.y,.65,TIP)
    var p := island.origin + axis*cut
    var bed: float = ocean.bed_at(p)
    if not ocean.has_water(p,bed):
        return DRY
    var level: float = ocean.height_over(p,bed)
    cut = clampf(cut+(level-p.y)/axis.y,.65,TIP)
    p = island.origin + axis*cut
    bed = ocean.bed_at(p)
    if not ocean.has_water(p,bed):
        return DRY
    level = ocean.height_over(p,bed)
    var dx: float = (ocean.height_at(p+Vector3.RIGHT*.125)-level)*8.
    var dz: float = (ocean.height_at(p+Vector3.BACK*.125)-level)*8.
    var n := island.basis.transposed()*Vector3(-dx,1.,-dz)
    return Color(n.x,n.y,n.z,p.y-level-cut*n.z)
