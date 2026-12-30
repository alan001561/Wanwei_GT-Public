extends SceneTree
## Freeze the existing guest's pose for each capture. The main game provides every light, prop and character.
const HEAD = [1.62,1.50,1.67,1.57,1.38,1.34,1.31,1.41,1.27,1.48,1.44,1.25,1.46,1.35]
const AXES = {"front":0.,"three":PI/4.,"side":PI/2.,"back":PI}
var game
var guests
var dest:String
var rows:Array=[]
var bad:=0
var sentinel:=false
var scope:="all"

func _initialize() -> void:
    start.call_deferred()

func require(value:bool,context:String) -> bool:
    if not value:
        push_error(context)
        bad+=1
    return value

func wait_for_frame(n:int) -> void:
    for k in n:
        await RenderingServer.frame_post_draw

func save_frame(guest_id:String,view_name:String,player:AnimationPlayer) -> void:
    await wait_for_frame(3)
    var image:=root.get_texture().get_image()
    var filename:=guest_id+"-"+view_name+".jpg"
    if not require(image!=null and image.get_width()>=960 and image.get_height()>=540,filename+" 输出尺寸无效"):
        return
    if not require(image.save_jpg(dest.path_join(filename),.97)==OK,"保存失败 "+filename):
        return
    var camera:Camera3D=game.eye
    var row:={"id":guest_id,"view":view_name,"image":filename,"pose":player.current_animation,"time":snappedf(player.current_animation_position,.0001),"camera":str(camera.global_transform),"fov":camera.fov,"weather":game.weather,"size":str(image.get_size()),"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"draws":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}
    rows.append(row)
    print("SHOT ",filename," ",row.pose,"@",row.time," draws=",row.draws," prim=",row.primitives)

func examine(j:int) -> void:
    var i:=mini(j,13)
    game.winter=j!=14
    game._apply_sky(0)
    game.eye.fov=69.
    var stem:String=guests.asset(i).get_file().get_basename()
    var origin:Vector3=guests.feet[i]
    var heading:float=guests.FACING[i]
    var forward:=Vector3.BACK.rotated(Vector3.UP,heading)
    var mark:=origin+forward*2.04
    mark.y=game.island.floor_height(mark)
    game.set_process(true)
    game._place(mark,game.WALK,heading,-.13)
    game._update_camera(1.0)
    for tick in 410:
        if guests.live.has(i) and guests.live[i].file==guests.asset(i) and guests.current==i:
            break
        await process_frame
    if not require(guests.live.has(i) and guests.live[i].file==guests.asset(i) and guests.current==i,stem+" 未正常接近"):
        return
    await wait_for_frame(6)
    game.set_process(false)
    var entry=guests.live[i]
    var actor:Node3D=entry.node
    var player:AnimationPlayer=entry.anim
    require(player.has_animation("idle") and player.has_animation("greet") and actor.is_visible_in_tree(),stem+" 缺少动作或模型")
    player.play("idle",0.0)
    player.speed_scale=0.
    player.seek(.37,true)
    actor.rotation.y=heading
    game.running_time=12.
    var camera:Camera3D=game.eye
    var head:float=HEAD[i]
    var face:Vector3=origin+Vector3.UP*head
    var hero:=i==3 or i==7 or j>=13
    if scope!="smoke":
        await save_frame(stem,"street",player)
    if hero and scope!="smoke":
        for label:String in AXES:
            var angle:float=heading+AXES[label]
            var radius:=2.52
            camera.fov=50.
            if label=="back" and i==3:
                radius=1.38
                camera.fov=81.
            camera.position=origin+Vector3.BACK.rotated(Vector3.UP,angle)*radius+Vector3.UP*1.04
            camera.look_at(origin+Vector3.UP*.95)
            await save_frame(stem,label,player)
    camera.fov=44.
    camera.position=face+Vector3.BACK.rotated(Vector3.UP,heading+.25)*1.015+Vector3.UP*.045
    camera.look_at(face)
    game._apply_sky(0)
    await save_frame(stem,"day",player)
    if hero and scope!="smoke":
        camera.position=face+Vector3.BACK.rotated(Vector3.UP,heading+1.20)*1.04+Vector3.UP*.035
        camera.look_at(face)
        await save_frame(stem,"profile",player)
        camera.position=face+Vector3.BACK.rotated(Vector3.UP,heading+.25)*1.015+Vector3.UP*.045
        camera.look_at(face)
    game._apply_sky(2)
    await wait_for_frame(2)
    await save_frame(stem,"night",player)
    if hero and scope!="smoke":
        game._apply_sky(0)
        camera.fov=49.
        camera.position=face+Vector3.BACK.rotated(Vector3.UP,heading-.32)*1.48-Vector3.UP*.025
        camera.look_at(face-Vector3.UP*.12)
        player.play("greet",0.0)
        player.seek(player.current_animation_length*.45,true)
        await save_frame(stem,"greet",player)
    player.speed_scale=1.
    player.play("idle",0.)
    if scope=="smoke": return
    if i==3 or i==7:
        game._apply_sky(0)
        await wait_for_frame(4)
        var series:Array=[]
        var last:=Time.get_ticks_usec()
        for f in 12:
            await RenderingServer.frame_post_draw
            var now:=Time.get_ticks_usec()
            series.append(snappedf((now-last)/1000.0,.01))
            last=now
        print("FRAME_SAMPLE ",stem," ",JSON.stringify(series))

func start() -> void:
    var args:=OS.get_cmdline_user_args()
    if args.is_empty() or DisplayServer.get_name()=="headless":
        quit(2)
        return
    dest=args[0]
    if args.size()>1: scope=args[1]
    if not DirAccess.dir_exists_absolute(dest) or not OS.get_user_data_dir().replace("\\","/").contains("/万味山海-人物精修-试玩/qa/"):
        push_error("验收输出或存档位置不符")
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-8000,-8000)
    seed(721317)
    set_meta("voyage_test_save","user://journey_test_character.cfg")
    game=load("res://voyage/harbor.tscn").instantiate()
    root.add_child(game)
    guests=game.neighbors
    game.chart.hidden_hud=true
    game.chart.help=false
    game.chart.toast=""
    game.set_physics_process(false)
    await physics_frame
    if not require(game.automated and game.soundings.active,"实际港口地图与测试模式"):
        quit(3)
        return
    var targets:Array=[3] if scope=="smoke" else ([3,7,13,14] if scope=="hero" else [3,7,13,14,0,1,2,4,5,6,8,9,10,11,12])
    if scope.begins_with("set_"):
        targets=[]
        for part in scope.trim_prefix("set_").split("_"): targets.append(int(part))
    for j:int in targets:
        await examine(j)
        var out:=FileAccess.open(dest.path_join("frames-"+scope+".json"),FileAccess.WRITE)
        out.store_string(JSON.stringify(rows,"  "))
        out.close()
    game.queue_free()
    await create_timer(.34).timeout
    var expected:=0
    for j:int in targets: expected+=2 if scope=="smoke" else (9 if j in [3,7,13,14] else 3)
    require(rows.size()==expected,"画面数量 "+str(rows.size())+"/"+str(expected))
    print("HARBOR_REVIEW ","PASS" if not bad else "FAIL"," shots=",rows.size()," errors=",bad)
    quit(int(bad!=0))
