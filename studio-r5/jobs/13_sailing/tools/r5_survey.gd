extends SceneTree

# 仅由本组隔离测试副本加载原总装的已校验脚本。没有总装场景或用户档。
const Book = preload("res://voyage/logbook.gd")
const Chart = preload("res://voyage/soundings.gd")
const Nav = preload("res://voyage/navigation.gd")
const Pilot = preload("res://voyage/pilot.gd")
const Module = preload("res://districts/glass_tide/modules/13_sailing/module.tscn")
const Data = preload("res://districts/glass_tide/modules/13_sailing/route_data.gd")
const MOOR := Vector3(-120,0,64)
const STEP := 4.
var chart := Chart.new()
var s
var atlas: String
var directory: String
var segments: FileAccess
var faults: Array[String] = []
var manifest := Data.manifest()
var samples := 0
var addresses := {}
var peak_cache := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok and not faults.has(message):
        faults.append(message)
        push_error(message)

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    directory = args[0]
    atlas = args[2]
    if not chart.load_chart(atlas):
        push_error("未读到原总装海图")
        quit(1)
        return
    s = Module.instantiate()
    root.add_child(s)
    s.set_process(false)
    s.ocean_surface.bind_soundings(chart)
    wet.soundings = chart
    if args[1]!="survey":
        if args[1]=="turn":
            _turn()
        else:
            _resume()
        s.free()
        if faults.is_empty():
            print("R5 PASS ",args[1]," 独立海床/航记测试")
        quit(int(not faults.is_empty()))
        return
    print("GT-1.1 01_assembly 2.1.0，海床米；沿程≤4m、横向≤2m，另查±1.95m；设计缺口与1.20m拒航分列")
    segments = FileAccess.open(directory.path_join("sections.csv"),FileAccess.WRITE)
    segments.store_line("航线,段号,起点X,起点Z,终点X,终点Z,长度米,标宽,目标深度,采样,中心最浅,船宽内最浅,全宽最浅,全宽最浅X,全宽最浅Z,未知,不足设计,不足吃水,满足目标对称采样宽,满足吃水对称采样宽")
    _corridors()
    segments.close()
    print("廊道及水口合计采样 ",samples," 触及块 ",addresses.size()," 读盘 ",chart.reads," 失败 ",chart.failures.size())
    _passages()
    check(chart.failures.is_empty() and peak_cache<=9,"图块校验或缓存")
    s.free()
    if faults.is_empty():
        print("R5 PASS 采样完成，设计偏差见各行；非桥梁净空或结算验收")
    quit(int(not faults.is_empty()))

func _corridors() -> void:
    for r in manifest.routes:
        _line(r.id, PackedVector3Array(Data.route_points(r)), r.width_m, r.min_depth_m)
    for trip in manifest.excursions:
        var points := PackedVector3Array([Nav.point(trip.leave)])
        for pair in trip.approach:
            points.append(Nav.point(pair))
        _line("支/"+trip.id,points,trip.width_m,Pilot.DRAFT)
    _line("实际系泊",PackedVector3Array([Nav.point(manifest.harbor.slow_point),MOOR]),48.,3.)
    for g in manifest.gates:
        var p := Nav.point(g.position)
        # 与水口所属区界平行的横断面，不把西界以外算成测深缺失。
        var side := Vector3.BACK if absf(p.x) in [4096.,16384.] else Vector3.RIGHT
        var least := INF
        var deepest := -INF
        var unknown := 0
        for j in range(-64,65):
            var d := _depth(p+side*j)
            if is_finite(d):
                least = minf(least,d)
                deepest = maxf(deepest,d)
            else:
                unknown += 1
        print("口 ",g.id," 129点 min/max %.3f/%.3f 未知 %d" % [least, deepest, unknown])
        check(unknown==0 and absf(least+g.bed_y)<.001 and absf(deepest+g.bed_y)<.001,
            "水口设计高程 "+g.id)

func _depth(p: Vector3) -> float:
    samples += 1
    addresses[Chart.cell(p.x,p.z)] = true
    var d: float = -s.floor_height(p)
    peak_cache = maxi(peak_cache,chart.cache.size())
    return d

func _line(id: String, points: PackedVector3Array, width: float, required: float) -> void:
    var center := INF
    var beam := INF
    var all := INF
    var missing := 0
    var shallow := 0
    var dry := 0
    var length := 0.
    var verified := width
    var navigable := width
    var sides: Array[float] = [0.,Pilot.BEAM]
    for i in range(1,ceili(width/4.)+1):
        sides.append(minf(width*.5,2.*i))
    var first := samples
    for j in range(1, points.size()):
        var a := points[j-1]
        var b := points[j]
        var n := ceili(a.distance_to(b)/STEP)
        var side := (b-a).normalized().cross(Vector3.UP)
        length += a.distance_to(b)
        var min_d := INF
        var min_center := INF
        var min_beam := INF
        var where := Vector3.ZERO
        var good := width
        var safe := width
        var holes := 0
        var low := 0
        var blocked := 0
        var start := samples
        for i in n+1:
            var p := a.lerp(b,float(i)/n)
            for k in sides.size():
                var r := sides[k]
                for sign_index in (1 if k==0 else 2):
                    var q := p+side*(r if sign_index==0 else -r)
                    var d := _depth(q)
                    if not is_finite(d):
                        holes += 1
                    else:
                        if d<min_d:
                            min_d = d
                            where = q
                        if k==0:
                            min_center = minf(min_center,d)
                        if k<=1:
                            min_beam = minf(min_beam,d)
                        low += int(d+.00001<required)
                        blocked += int(d<Pilot.DRAFT)
                    var previous := 2.*sides[maxi(0,k-1)]
                    if not is_finite(d) or d+.00001<required:
                        good = minf(good,previous)
                    if not is_finite(d) or d<Pilot.DRAFT:
                        safe = minf(safe,previous)
        segments.store_csv_line(PackedStringArray([id,str(j),str(a.x),str(a.z),str(b.x),str(b.z),
            str(a.distance_to(b)),str(width),str(required),str(samples-start),str(min_center),
            str(min_beam),str(min_d),str(where.x),str(where.z),str(holes),str(low),str(blocked),str(good),str(safe)]))
        center = minf(center,min_center)
        beam = minf(beam,min_beam)
        all = minf(all,min_d)
        verified = minf(verified,good)
        navigable = minf(navigable,safe)
        missing += holes
        shallow += low
        dry += blocked
    print("%s %.1fm %d点 中心/船宽/全幅 %.3f/%.3f/%.3f 未知/欠标/不足吃水 %d/%d/%d 达标/可航采样宽 %.2f/%.2f" %
        [id,length,samples-first,center,beam,all,missing,shallow,dry,verified,navigable])
    check(missing==0,"未知 "+id)
    check(dry==0 and shallow==0,"航幅深度 "+id)

var wet := Pilot.new()
var pos := MOOR
var heading := PI/2.
var target := PI/2.
var speed := 0.
var elapsed := 0.
var path_length := 0.
var peak_speed := 0.
var changes := 0
var cell := Vector2i.ZERO

func _hull_ok(p: Vector3, yaw: float) -> bool:
    var fore := Vector3.FORWARD.rotated(Vector3.UP,yaw)
    var side := fore.cross(Vector3.UP)
    for station: Vector2 in Pilot.STATIONS:
        var keel := p + fore*station.x
        if not wet.wet(keel) or not wet.wet(keel+side*station.y) or not wet.wet(keel-side*station.y):
            return false
    return true

func _passages() -> void:
    wet.soundings = chart
    print("原 helm + 总控 2.1.0 sail 参数回放，逐子步九断面×3点；只调用真实 pilot.wet，不调用其它组碰撞和桥梁。")
    for i in manifest.excursions.size():
        var id: String = manifest.excursions[i].id
        pos = MOOR
        heading = PI/2.
        target = heading
        speed = 0.
        cell = Chart.cell(pos.x,pos.z)
        var go := Nav.outbound(manifest,i,MOOR)
        var back := Nav.outbound(manifest,i,MOOR,false)
        back.reverse()
        check(go[-1]==back[0] and back[-1]==MOOR,"回程衔接 "+id)
        if id=="ring":
            check(go.size()-back.size()==41,"回程不可重复走外环")
        if not _follow(go,id+"/出"):
            continue
        _follow(back,id+"/返")
        check(pos.distance_to(MOOR)<1.5,"回到泊位 "+id)
    print("回放海床点 ",wet.samples," 未知 ",wet.unknown_count," 图块累计读盘 ",chart.reads)

func _follow(points: PackedVector3Array, label: String) -> bool:
    wet.under_keel = INF
    elapsed = 0.
    path_length = 0.
    changes = 0
    peak_speed = 0.
    # 30Hz 输入，推进按原总控上限每子步 0.65 米再细分。
    var dt := 1./30.
    for k in range(1,points.size()):
        var remaining := pos.distance_to(points[k])/8.+30.
        while pos.distance_to(points[k])>1.5:
            var helm := Nav.helm(pos,target,points[k],dt)
            if not _sail(helm,dt,true) or remaining < 0.:
                check(false,label+" 第%d段 %s %s" % [k,pos,wet.reason])
                return false
            remaining -= dt
            elapsed += dt
    print("%s %d段 %.1fm %.2fs 峰%.2fm/s 换块%d 最少余水%.3fm 终点误差%.3fm" % [
        label,points.size()-1,path_length,elapsed,peak_speed,changes,wet.under_keel,pos.distance_to(points[-1])])
    return true

func _sail(helm: Vector2, dt: float, full: bool) -> bool:
    var desired := clampf(helm.y,-1.,1.)*(30. if full and helm.y>0. else 14.)
    var steps := maxi(1,ceili(dt*maxf(absf(speed),absf(desired))/.65))
    var tick := dt/steps
    for i in steps:
        target = wrapf(target-clampf(helm.x,-1.,1.)*tick*1.16,-PI,PI)
        var yaw := lerp_angle(heading,target,1.-exp(-tick*16.))
        speed = lerpf(speed,desired,1.-exp(-tick*1.6))
        var next := pos + Vector3.FORWARD.rotated(Vector3.UP,yaw)*speed*tick
        if not _hull_ok(next,yaw):
            speed = 0.
            target = heading
            return false
        var block := Chart.cell(next.x,next.z)
        if block!=cell:
            changes += 1
            cell = block
            peak_cache = maxi(peak_cache,chart.cache.size())
        peak_speed = maxf(peak_speed,absf(speed))
        path_length += pos.distance_to(next)
        heading = yaw
        pos = next
    return true

class PassageRecord:
    extends Node
    const SAIL := 1
    var mode := SAIL
    var site := 0
    var phase := 1
    var weather := 2
    var meals := 0
    var seen := 1
    var logbook := 1
    var gate_marks := 1
    var course_id := 0
    var course_index := 1
    var inbound := true
    var guided := true
    var harbor_departure := true
    var pos: Vector3
    var yaw: float
    var target_pitch := -.24
    var target_yaw: float

const RECORD := "res://test_save/return.cfg"

func _show() -> void:
    s.set_focus(pos)
    s.set_boat_pose(pos,heading,speed)
    s._process(1./30.)
    check(s.boat.position.x==pos.x and s.boat.position.z==pos.z,"控制权")

func _turn() -> void:
    _reload_chart()
    pos = Nav.outbound(manifest,0,MOOR)[-1]
    _show()
    var stopped := false
    wet.under_keel = INF
    for i in 180:
        var old := pos
        stopped = not _sail(Vector2(0.,1.),1./30.,false)
        _show()
        if stopped:
            check(speed==0. and old==pos and pos.x>=-16384.+Pilot.STEM-.002,"海界拒航不越界")
            break
    print("西界临界船心 ",pos," 拒航点 ",wet.first_obstacle," 原因 ",wet.reason)
    check(stopped and wet.reason.contains("海界"),"西界临界触发")
    for i in 39:
        check(_sail(Vector2(0.,-1.),1./30.,false),"退船重试")
        _show()
    check(s.wake._direction==-1.,"倒船换端")
    for i in 84:
        check(_sail(Vector2.RIGHT,1./30.,false),"原地转向")
        s.set_low_detail(i%2==0)
        _show()
    check(absf(angle_difference(heading,-PI/2.))<.1,"掉头朝东")
    check(_hull_ok(pos,heading),"掉头船底")
    print("倒船掉头后 ",pos," 朝向 ",heading," 余水 ",wet.under_keel," 缓存峰 ",peak_cache)
    var record := PassageRecord.new()
    record.pos = pos
    record.yaw = heading
    record.target_yaw = target
    var text := Book.encode(record)
    record.free()
    for dest: String in [RECORD,RECORD+".truncated"]:
        var file := FileAccess.open(dest,FileAccess.WRITE)
        file.store_string(text if dest==RECORD else text.left(32))
        file.close()
    check(not Book.read(RECORD).is_empty(),"隔离航记写回")
    print("航记 SHA256 ",FileAccess.get_sha256(RECORD)," 仅隔离样本；未调用正式写档入口")

func _reload_chart() -> void:
    var ocean = s.ocean_surface
    var harbor_cell := Chart.cell(MOOR.x,MOOR.z)
    var initial: float = s.floor_height(MOOR)
    check(is_finite(initial) and initial<=-Pilot.DRAFT,"泊位海床")
    var grid := chart.tile(harbor_cell)
    check(grid.size()==257*257,"港块海图")
    if grid.is_empty():
        return
    var patch := Image.create_from_data(257,257,false,Image.FORMAT_RF,
        PackedFloat32Array(Array(grid)).to_byte_array())
    s.set_depth_map(patch,Rect2(-256.5,-.5,257,257))
    check(ocean._depth_texture!=null and s.floor_height(MOOR)==initial,"毫米局部图不重复换算")
    # 故障注入只动本进程中的副本。完整性失效不得把缺页退回预览深水。
    chart.cache.clear()
    chart.hashes.erase(Chart.tile_path(harbor_cell))
    check(s.blocked(MOOR) and chart.failures.size()==1,"缺页拒航")
    check(not chart.load_chart("res://test_save"),"模拟整图缺失")
    ocean.bind_soundings(chart)
    check(ocean._depth_texture==null and ocean._depth==null and s.blocked(MOOR),"重载失败回卸")
    check(chart.load_chart(atlas),"F5恢复")
    ocean.bind_soundings(chart)
    check(not s.blocked(MOOR) and s.floor_height(MOOR)==initial,"F5恢复测深")
    for gate in manifest.gates:
        var q := Nav.point(gate.position)
        check(not s.blocked(q),"水口跨块")
        peak_cache = maxi(peak_cache,chart.cache.size())
    print("缺页/无图注入后恢复；泊位床高 ",initial," 换页缓存峰 ",peak_cache," 读取 ",chart.reads)
    check(peak_cache<=9 and chart.failures.is_empty() and s.floor_height(MOOR)==initial,"跨块回读")
    ocean.bind_soundings(null)
    check(s.floor_height(MOOR)==-INF and ocean._depth==null,"显式解除")
    ocean.bind_soundings(chart)

func _resume() -> void:
    check(Book.read(RECORD+".truncated").is_empty(),"截断档应拒读")
    var data := Book.read(RECORD)
    check(not data.is_empty(),"退出后重载")
    if data.is_empty():
        return
    print("新进程读取 SHA256 ",FileAccess.get_sha256(RECORD))
    check(data.inbound and data.guided and data.harbor_departure and data.course_index==1,"返航标记")
    var path := Nav.outbound(manifest,data.course_id,MOOR,not data.inbound)
    path.reverse()
    pos = data.pos
    heading = data.target_yaw
    target = heading
    cell = Chart.cell(pos.x,pos.z)
    check(_hull_ok(pos,heading),"重载船底")
    _show()
    check(s.wake._history.is_empty() and s.boat.sculls._blend==0.,"重载不继承旧浪")
    if not _follow(path,"退出续返"):
        return
    _show()
    # 只复查总控系泊前置条件；不替代 F 键、上下船、任务状态机与宴席结算。
    check(pos.distance_to(MOOR)<1.5 and pos.distance_to(MOOR)<34.,"可交总控系船")
    for i in 111:
        check(_sail(Vector2(0.,-1.),1./30.,false),"取消系船")
        _show()
    print("取消系泊距离 ",pos.distance_to(MOOR))
    check(pos.distance_to(MOOR)>34.,"退出可系船范围")
    check(_follow(PackedVector3Array([pos,MOOR]),"取消后重靠"),"重靠")
    _show()
    s.set_boat_pose(MOOR,PI/2.,0.)
    s._process(1./30.)
    check(s.wake._history.is_empty() and s.boat.sculls.contacts[0]==Vector3.INF,"系船复位")
    check(wet.unknown_count==0 and chart.failures.is_empty(),"无未知")
    print("交接泊位 ",MOOR," 航记状态未写回；仅核对系泊范围和复位")
