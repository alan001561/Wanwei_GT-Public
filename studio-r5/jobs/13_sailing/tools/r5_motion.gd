extends SceneTree

const Module = preload("res://districts/glass_tide/modules/13_sailing/module.tscn")
const MOOR := Vector3(-120,0,64)
var s
var w
var o
var blades
var faults: Array[String] = []
var checks := 0
var body_tree := TriangleMesh.new()
var blade_tree := TriangleMesh.new()
var rail_edges: Array[PackedVector3Array] = []
var blade_edges := PackedVector3Array()
var sight_tests := 0

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok and not faults.has(label):
        faults.append(label)
        push_error(label)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    s = Module.instantiate()
    root.add_child(s)
    s.set_process(false)
    w = s.wake
    o = s.ocean_surface
    blades = s.boat.sculls
    for low in [false,true]:
        s.set_low_detail(low)
        _geometry()
        _stroke()
    for fps in [30,60,120]:
        for desired in [3.,14.,30.,-14.]:
            _launch(fps,desired)
    _fast_forward()
    _shore()
    _swap()
    print("验证数 ",checks," 错误项 ",faults)
    s.free()
    if faults.is_empty():
        print("R5 PASS 动作与网格无窗口复验")
    quit(int(not faults.is_empty()))

func _start(p: Vector3) -> void:
    s.set_ocean_enabled(false)
    s.set_boat_pose(p,PI/2.,0.)
    s.set_focus(p)
    s.set_ocean_enabled(true)
    o._clock = 0.

func _launch(fps: int, desired: float) -> void:
    _start(MOOR)
    var p := MOOR
    var dt := 1./fps
    var v := 0.
    var first := -1.
    var last := -1.
    var top := 0.
    var half := 0.
    for f in fps*2:
        v = lerpf(v,desired,1.-exp(-dt*1.6))
        p.x -= v*dt
        s.set_boat_pose(p,PI/2.,v)
        s._process(dt)
        check(s.boat.position.x==p.x and s._speed==v,"外部驾驶无延迟")
        if blades.contacts[0].is_finite() or blades.contacts[1].is_finite():
            if first<0.:
                first = float(f+1)/fps
            last = float(f+1)/fps
        if f==fps/2-1:
            half = w._drive
        top = maxf(top,blades._blend)
    print("启航 %dHz 目标%.1f 首触%.3f 末触%.3f 最大展开%.3f 半秒尾浪%.3f" % [fps,desired,first,last,top,half])
    check(first>0. and first<.55,"起航漏划 %.0f" % desired)
    check(half>=.83 and half<1.,"启航过渡")
    if absf(desired)>9.:
        check(last<1. and blades._blend<.01,"高速收桨")
    s.set_boat_pose(p,PI/2.,0.)
    s._process(dt)
    check(w._drive>.6 and w._drive<1.,"急停保留衰减")
    s._process(3.3)
    check(w._history.is_empty() and not w.mesh.get_surface_count(),"停船无残浪")

func _geometry() -> void:
    var ship: ArrayMesh = s.boat._body.mesh
    var blade: ArrayMesh = blades.multimesh.mesh
    var faces := ship.get_faces()
    check(body_tree.create_from_faces(faces) and blade_tree.create_from_faces(blade.get_faces()),"三角面树")
    rail_edges.clear()
    for side in 2:
        var sector: AABB = blades.multimesh.custom_aabb
        sector.position.x = -1.93 if side==0 else 1.65
        sector.size.x = .28
        rail_edges.append(_edges(faces,sector))
    blade_edges = _edges(blade.get_faces(),blade.get_aabb().grow(.01))
    var triangles := 0
    for i in ship.get_surface_count():
        triangles += ship.surface_get_array_index_len(i)/3
    var single := blade.surface_get_array_index_len(0)/3
    var a := blade.surface_get_arrays(0)
    var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    for i in range(0,index.size(),3):
        var u := p[index[i+1]]-p[index[i]]
        var v := p[index[i+2]]-p[index[i]]
        check(u.cross(v).length()>1.e-7,"退化桨面")
    for i in p.size():
        check(p[i].is_finite() and a[Mesh.ARRAY_NORMAL][i].is_normalized()
            and a[Mesh.ARRAY_TEX_UV][i].is_finite(),"桨顶点/法线/UV")
    var hull := AABB()
    var shell: PackedVector3Array = ship.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    # 按原船壳索引走，跳过封头、肋骨与分档铺板；不能直接取前 N 个顶点。
    var offset := 0
    for rib in 28:
        for side in 2:
            for section in 12:
                for k in 4:
                    hull = hull.expand(shell[offset+k])
                offset += 4
                if side==1 and rib in [0,27] and section<10:
                    offset += 4
            if not s._low_detail and rib%3==2:
                offset += 12
        offset += 4*(7 if s._low_detail else 13)
    check(absf(hull.size.x-3.314887)<.0001 and absf(hull.size.z-10.9)<.0001 and
        absf(hull.position.y+.798432)<.0001 and absf(ship.get_aabb().position.z+6.241268)<.0001,
        "裸壳/吃水/艏偏移")
    print("低配=",s._low_detail," 船壳 ",hull," 整船静态 ",ship.get_aabb(),
        " 桅杆长 ",s.boat.TOP.y-s.boat.STEP.y," 顶 ",s.boat.TOP.y,
        " 船帆三角 ",triangles," 每桨 ",single," 总 ",triangles+single*2)
    check(ship.get_surface_count()==2 and blade.get_surface_count()==1,"船帆及双橹表面预算")
    check(triangles+2*single< (7900 if s._low_detail else 15800),"船面数预算")

func _edges(faces: PackedVector3Array, sector: AABB) -> PackedVector3Array:
    var unique := {}
    var points := PackedVector3Array()
    for i in range(0,faces.size(),3):
        for j in 3:
            var a := faces[i+j]
            var b := faces[i+(j+1)%3]
            if not sector.has_point(a) and not sector.has_point(b) and sector.intersects_segment(a,b)==null:
                continue
            var key := [a,b] if a<b else [b,a]
            if not unique.has(key):
                unique[key] = true
                points.append(a)
                points.append(b)
    return points

func _clear(i: int, pose: Transform3D) -> bool:
    for direction in 2:
        var edges := blade_edges if direction==0 else rail_edges[i]
        var tree := body_tree if direction==0 else blade_tree
        var xform := pose if direction==0 else pose.affine_inverse()
        for j in range(0,edges.size(),2):
            sight_tests += 1
            var hit := tree.intersect_segment(xform*edges[j],xform*edges[j+1])
            if not hit.is_empty():
                if not faults.has("桨与船身或索具相交"):
                    print("干涉侧 ",i," 相交点 ",hit.position if direction==0 else pose*hit.position)
                return false
    return true

func _stroke() -> void:
    var p := Vector3(-12830.,0.,-1441.)
    _start(p)
    s.set_weather(Vector2(.3,.85),Vector2(.12,.21),Color("#165563"),Color("#a5aebc"))
    var wet := Vector2i.ZERO
    var enters := Vector2i.ZERO
    var above := [true,true]
    var max_error := 0.
    var max_offset := 0.
    var min_clear := INF
    var max_depth := 0.
    var over := 0
    var outside := 0
    var max_wake := 0
    sight_tests = 0
    var vertices: PackedVector3Array = blades.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    var bounds: AABB = blades.multimesh.custom_aabb
    for f in 540:
        var yaw := float(f)*.019
        var v := 3. if f<270 else -3.
        p += Vector3.FORWARD.rotated(Vector3.UP,yaw)*v/60.
        s.set_boat_pose(p,yaw,v)
        s._process(1./60.)
        max_wake = maxi(max_wake,w._count)
        var trim: Transform3D = s.boat._body.transform
        for i in 2:
            var pose: Transform3D = blades.poses[i]
            if f<150 or f%4==0:
                check(_clear(i,pose),"桨与船身或索具相交")
            var contact: Vector3 = blades.contacts[i]
            var ripple: Dictionary = w._touch[i]
            if not ripple.is_empty():
                check(w._timer-ripple.born<.34 and w.mesh.get_surface_count()==1,"接触纹消散/合批")
            if contact.is_finite():
                enters[i] += int(above[i])
                if above[i]:
                    check(not ripple.is_empty() and Vector2(ripple.p.x,ripple.p.z).distance_to(
                        Vector2(contact.x,contact.z))<.001,"接触纹起点")
                wet[i] += 1
                max_error = maxf(max_error,absf(contact.y-o.height_at(contact)))
            above[i] = not contact.is_finite()
            for point in vertices:
                var local := pose*point
                var moved := trim*local
                outside += int(not bounds.has_point(local))
                max_offset = maxf(max_offset,absf(moved.x))
                max_depth = maxf(max_depth,-moved.y)
                if local.y<=.93:
                    min_clear = minf(min_clear,absf(local.x)-1.658)
                var limit := lerpf(1.95,1.94,clampf(moved.z/1.5,0.,1.))
                if moved.z>1.5:
                    limit = lerpf(1.94,1.81,(moved.z-1.5)/1.5)
                over += int(absf(moved.x)>limit)
    print("540帧 湿帧 ",wet," 入水 ",enters," 局部水线最大误差 %.6fm 横摇后半宽 %.5fm 桨深 %.5fm 舷边下界 %.4fm 超宽/越包围 %d/%d 最大浪顶点%d" %
        [max_error,max_offset,max_depth,min_clear,over,outside,max_wake])
    check(over==0 and outside==0 and min_clear>0.,"实摆验船包围")
    print("双向边面相交查询 ",sight_tests)
    check(enters.x>=4 and enters.y>=4 and max_error<.004,"双桨水线")

func _fast_forward() -> void:
    for rate in [1,6,24]:
        for low in [false,true]:
            s.set_low_detail(low)
            _start(MOOR)
            var p := MOOR
            var gap := 0.
            for frame in 60:
                for sub in rate:
                    p.x -= .5
                    s.set_boat_pose(p,PI/2.,30.)
                s._process(1./60.)
                for k in range(1,w._history.size()):
                    gap = maxf(gap,w._history[k-1].p.distance_to(w._history[k].p))
            print("航时×",rate," 低配 ",low," 尾迹样本 ",w._history.size()," 最大段 ",gap," 强度 ",w._drive)
            check(w._history.size()>=12 and w._history.size()<=(40 if low else 84)
                and gap<=2.1 and w._drive>.95,"连续快航×%d" % rate)
            s.set_boat_pose(p+Vector3.BACK*12.,PI/2.,30.)
            s._process(1./60.)
            check(w._history.size()==1,"单次跳位不拉尾迹")

func _shore() -> void:
    _start(MOOR)
    var chart := Image.create(32,32,false,Image.FORMAT_RF)
    var area := Rect2(MOOR.x-16.,MOOR.z-16.,32.,32.)
    chart.fill(Color(7.,0.,0.))
    chart.fill_rect(Rect2i(17,0,15,32),Color(-.2,0.,0.))
    s.set_depth_map(chart,area)
    var texture = o._depth_texture
    var left := 0
    var right := 0
    for i in 100:
        s.set_boat_pose(MOOR,0.,2.)
        s._process(1./60.)
        left += int(blades.contacts[0].is_finite())
        right += int(blades.contacts[1].is_finite())
        check(w._touch[1].is_empty(),"岸侧不生水纹")
    print("合成岸线 左/右桨有效接触帧 ",left,"/",right)
    check(left>30 and right==0,"单侧岸线")
    for depth: float in [1.2,1.199,0.,-.2,NAN]:
        chart.fill(Color(depth,0.,0.))
        s.set_depth_map(chart,area)
        s._process(1./60.)
        check(o._depth_texture==texture,"同尺寸贴图复用")
        check(s.blocked(MOOR)==(is_nan(depth) or depth<1.2),"临界吃水")
        if is_nan(depth) or depth<=0.:
            check(not blades._active and w.mesh.get_surface_count()==0,"岸上和缺页复位")
    s.set_depth_map(null,Rect2())
    check(o._depth_texture==null and o._depth==null,"局部图卸载")
    print("合成水深 1.200/1.199/0/负值/NaN；卸载后床高 ",s.floor_height(MOOR))

func _swap() -> void:
    var p := Vector3(-4096.,0.,-768.)
    _start(p)
    var models := {}
    for i in 120:
        var yaw := .24+i*.015
        p += Vector3.FORWARD.rotated(Vector3.UP,yaw)*.06
        s.set_boat_pose(p,yaw,3.6)
        s._process(1./60.)
        var old: Transform3D = blades.poses[1]
        var plane: Color = blades.planes[1]
        var phase: float = o.height_at(p)
        s.position = Vector3(8192.,37.,-12288.) if i%2==1 else Vector3.ZERO
        s.set_focus(p)
        s.set_night(float(i%2))
        s.set_low_detail(i%2==1)
        models[blades.multimesh.mesh.get_instance_id()] = true
        check(plane==blades.planes[1] and old==blades.poses[1] and phase==o.height_at(p),
            "换档及外部偏移不改桨相")
        check(not s._guides and w.mesh.get_surface_count()<=1,"无辅助线/尾流合批")
    check(models.size()==2,"双档缓存")
    var saved: Vector3 = s.boat.position
    s.set_boat_pose(Vector3.INF,0.,0.)
    s.set_boat_pose(MOOR,NAN,1.)
    s.set_boat_pose(MOOR,0.,INF)
    check(saved==s.boat.position,"异常位姿拒绝")
    s.set_boat_pose(p,PI+2.,2.)
    s._process(1./60.)
    check(w._history.size()==1 and not blades.contacts[0].is_finite(),"原地掉头复位")
    s.set_ocean_enabled(false)
    check(w._history.is_empty() and w._touch[0].is_empty() and w._touch[1].is_empty()
        and blades._wet.x>blades.TIP and not blades._active,"关海回收")
    print("120次换档/外部偏移，桨母件缓存 ",models.size()," 关海残迹 ",w._history.size())
