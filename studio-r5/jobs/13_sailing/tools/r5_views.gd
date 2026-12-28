extends SceneTree

# 默认只做无窗口数学投影；不生成代用图。总控显式调度真实 GL 渲染后才可取屏。
const Stage = preload("res://demo/demo.tscn")
const SHOTS := [
    ["01-系船",0.,1,0,false,false],
    ["02-起橹",14.,10,0,false,false],
    ["03-右舷浸水",14.,16,1,false,false],
    ["04-右舷出水",14.,37,1,false,false],
    ["05-逆向左舷",-14.,20,-1,false,true],
    ["06-夜航驾驶",3.,20,0,true,true],
    ["07-逆光低配",3.,22,1,true,false],
    ["08-满帆尾迹",30.,96,2,false,false],
    ["09-回港急停",14.,72,2,true,true]
]
var stage
var s
var lens: Camera3D
var failed := false
var render := false
var after := false
var directory: String
var run_id: String

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    directory = args[0]
    run_id = args[1]
    after = run_id.ends_with("after")
    render = run_id.begins_with("render-")
    if render == (DisplayServer.get_name()=="headless"):
        push_error("运行形态与委托不符")
        quit(1)
        return
    stage = Stage.instantiate()
    root.add_child(stage)
    stage.process_mode = Node.PROCESS_MODE_DISABLED
    stage.get_node("DemoHUD").visible = false
    s = stage.get_node("SailingModule")
    lens = stage.get_node("Camera3D")
    for shot in SHOTS:
        _prepare(shot)
        if after and shot[1]!=0. and shot[3]!=2:
            _project(shot[3])
        if render:
            await process_frame
            await process_frame
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            if image==null or image.is_empty() or image.save_png(
                    directory.path_join(run_id+"-"+shot[0]+".png"))!=OK:
                failed = true
    stage.free()
    if not failed:
        print("R5 PASS ",SHOTS.size()," 组", "真实取屏，仍待目检" if render else "镜头数学检查，未渲染")
    quit(int(failed))

func _prepare(shot: Array) -> void:
    var p := Vector3(-120,0,64)
    var yaw := PI*.5
    if shot[3]==2:
        p = Vector3(-1430,0,-372)
    s.set_ocean_enabled(false)
    s.ocean_surface._clock = 0.
    s.set_boat_pose(p,yaw,0.)
    s.set_low_detail(shot[4])
    stage._set_night(shot[5])
    stage.sun.rotation_degrees = Vector3(-29.,90.,0.) if shot[4] and not shot[5] else Vector3(-48.,-36.,0.)
    s.set_ocean_enabled(true)
    var speed := 0.
    for k in shot[2]:
        speed = lerpf(speed,shot[1],1.-exp(-1.6/60.))
        if shot[0].begins_with("09-") and k>=60:
            speed = 0.
        p.x -= speed/60.
        s.set_boat_pose(p,yaw,speed)
        s.set_focus(p)
        s._process(1./60.)
    var side: int = shot[3]
    lens.fov = 69. if side==0 else 48.
    if side==0:
        lens.position = p+Vector3(0,5.5,13.8).rotated(Vector3.UP,yaw)
        lens.rotation = Vector3(-.24,yaw,0)
    elif side==2:
        lens.position = p+Vector3(7.,8.4,18.).rotated(Vector3.UP,yaw)
        lens.look_at(p+Vector3(4.,1.35,0.))
    else:
        lens.position = p+Vector3(4.9*side,1.24,2.).rotated(Vector3.UP,yaw)
        lens.look_at(p+Vector3(1.7*side,.65,.96).rotated(Vector3.UP,yaw))
    print("镜头 ",shot[0]," ",p," ",lens.transform," FOV ",lens.fov," 浪时 ",s.ocean_surface._clock)

func _pixel(p: Vector3) -> Vector2:
    var eye := lens.transform.affine_inverse()*p
    if eye.z>=-.02:
        return Vector2.INF
    return Vector2(640,360) + Vector2(eye.x,-eye.y)*360./(-eye.z*tan(deg_to_rad(lens.fov*.5)))

func _project(side: int) -> void:
    var hull: Transform3D = s.boat.transform*s.boat._body.transform
    var eye := hull.affine_inverse()*lens.position
    var mesh: ArrayMesh = s.boat._body.mesh
    var faces := mesh.get_faces()
    for i in 2:
        if side!=0 and i!=(1 if side>0 else 0):
            continue
        var scull = s.boat.sculls
        var pose: Transform3D = scull.poses[i]
        var contact: Vector3 = scull.contacts[i]
        var end := 1.38
        if contact.is_finite():
            end = (pose.affine_inverse()*(hull.affine_inverse()*contact)).z-.055
        var point := pose*(Vector3.BACK*end)
        var a := _pixel(hull*point)
        var b := _pixel(hull*(pose*Vector3.ZERO))
        var blocked := false
        for j in range(0,faces.size(),3):
            var hit = Geometry3D.segment_intersects_triangle(eye,point,faces[j],faces[j+1],faces[j+2])
            if hit!=null:
                print("遮挡点 ",hit," 三角序 ",j/3," 目标 ",point)
                blocked = true
                break
        print("桨",i," 投影 ",a," 水上轴长 %.1fpx / 640宽折算 %.1fpx 浸水 %s 船身遮挡 %s" %
            [a.distance_to(b),a.distance_to(b)/2.,contact.is_finite(),blocked])
        if blocked or not Rect2(0,0,1280,720).has_point(a) or a.distance_to(b)<8.:
            failed = true
