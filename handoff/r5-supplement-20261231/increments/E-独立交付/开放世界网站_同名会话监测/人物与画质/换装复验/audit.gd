extends SceneTree
## 仅读脚本和候选。存档、音效及屏幕提示均使用内存替身。
const Neighbors=preload("res://voyage/neighbors.gd")
const T:=13
const FLAG:=1<<T
const Bones:=["spine","chest","neck","head"]
var checks:=0
var misses:Array[String]=[]
var group:Neighbors
var game:Port
var real:=false

class Port extends Node3D:
    const WALK=0
    const SAIL=1
    const VIEW=2
    var mode:=WALK
    var chart:Port
    var score:Port
    var island:Port
    var winter:=true
    var low:=true
    var running_time:=10.
    var met:=0
    var pos:=Vector3(-62,2.43,64.82)
    var yaw:=0.
    var pitch:=0.
    var traveling:=false
    var tracked:=13
    var messages:Array[String]=[]
    var cues:=0
    var saves:=0
    var accept:=true
    var saved:Dictionary={}
    func flash(msg:String) -> void:messages.append(msg)
    func cue(_fresh:=false) -> void:cues+=1
    func floor_height(post:Vector3) -> float:return post.y
    func blocked(_position:Vector3) -> bool:return false
    func save_game() -> bool:
        saves+=1
        if accept:saved={"winter":winter,"met":met}
        return accept

func _initialize() -> void:call_deferred("execute")
func expect(value:bool,label:String) -> void:
    checks+=1
    if not value:
        misses.append(label)
        print("OUTFIT_MISS ",label)

func generated(fault:String) -> PackedScene:
    if fault=="null":return null
    var node:Node=Node.new() if fault=="root" else Node3D.new()
    node.name="case"
    if fault=="hidden":node.visible=false
    var anim:=AnimationPlayer.new()
    anim.name="AnimationPlayer"
    node.add_child(anim)
    anim.owner=node
    var lib:=AnimationLibrary.new()
    for label in ["idle","greet"]:
        if fault==label:continue
        var clip:=Animation.new()
        clip.length=.7
        lib.add_animation(label,clip)
    anim.add_animation_library("",lib)
    if fault!="rig":
        for j in (2 if fault=="multiple" else 1):
            var rig:=Skeleton3D.new()
            rig.name="Rig"+str(j)
            node.add_child(rig)
            rig.owner=node
            for bone in Bones:
                if fault==bone:continue
                var n:=rig.add_bone(bone)
                if n>0:rig.set_bone_parent(n,n-1)
                rig.set_bone_rest(n,Transform3D(Basis.IDENTITY,Vector3(0,.35,0)))
            var mesh:=MeshInstance3D.new()
            if fault!="empty":mesh.mesh=BoxMesh.new()
            if fault=="hidden_mesh":mesh.visible=false
            rig.add_child(mesh)
            mesh.owner=node
    var pack:=PackedScene.new()
    var code:=pack.pack(node)
    node.free()
    if code!=OK:return null
    return pack

func real_model(suit:String) -> PackedScene:
    var dir:=ProjectSettings.globalize_path("res://").path_join("../双装核验/hawthorn-1227/studio/cast").simplify_path()
    var path:=dir.path_join("tanghulu_"+suit+".glb")
    var proof:=path.get_basename()+".verified"
    if not FileAccess.file_exists(proof) or not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=FileAccess.get_file_as_string(proof).strip_edges():return null
    var doc:=GLTFDocument.new()
    var state:=GLTFState.new()
    if doc.append_from_file(path,state)!=OK:return null
    var actor:=doc.generate_scene(state)
    if not actor:return null
    var player:=actor.get_node_or_null("AnimationPlayer") as AnimationPlayer
    if player and not player.has_animation("idle") and player.has_animation("idle-loop"):
        player.get_animation_library("").rename_animation("idle-loop","idle")
    var pack:=PackedScene.new()
    var rc:=pack.pack(actor)
    actor.free()
    return pack if rc==OK else null

func pending_off() -> void:
    group.set_process(false)
    group.pending.clear()

func swap_request() -> void:
    game.running_time+=2.
    group.current=T
    group.change_outfit()
    group.set_process(false)

func setup() -> void:
    game=Port.new()
    game.chart=game
    game.island=game
    game.score=game
    root.add_child(game)
    group=Neighbors.new()
    game.add_child(group)
    group.bind(game)
    pending_off()

func execute() -> void:
    var mode:=OS.get_cmdline_user_args()[0]
    real=mode=="real"
    setup()
    var winter:=real_model("winter") if real else generated("ok")
    var spring:=real_model("spring") if real else generated("ok")
    if not winter or not spring:
        print("OUTFIT_MISSING 双装结构或导出证据不齐")
        quit(2)
        return
    expect(group.IDS.size()==14 and group.feet.size()==14,"十四位来客")
    expect(group.mount(T,winter),"初始装载冬装")
    if not group.live.has(T):
        print("OUTFIT_MISSING 冬装未成功挂载")
        quit(2)
        return
    var first:Node3D=group.live[T].node
    var original_file:String=group.live[T].file
    var original_name:=first.name
    var original_att:int=group.live[T].attention.get_instance_id()
    group.current=T
    group.change_outfit()
    expect(not group.changing and group.live[T].node==first,"未相识不能换装")
    group.greet()
    expect(game.met==FLAG and game.saved.get("met")==FLAG and group.talking==T and group.live[T].anim.current_animation=="greet","问候和相识记录")
    if mode=="baseline":
        swap_request()
        pending_off()
        var mounted=group.mount(T,generated("rig"))
        print("BASELINE_WITNESS accepted=",mounted," name=",first.name," children=",group.get_child_count()," live=",group.live[T].node==first)
        if not mounted and group.get_child_count()>1 and first.name!=original_name:print("BASELINE_REPRODUCED")
        game.free()
        quit(0)
        return
    var count:=game.saves
    var words:String=group.spoken
    for fault in ["null","root","idle","greet","rig","head","neck","spine","chest","multiple","empty","hidden_mesh","hidden"]:
        swap_request()
        var cues:=game.cues
        group.change_outfit()
        expect(group.changing and group.pending.has(T) and game.cues==cues,fault+" 重复 V 只取一次")
        pending_off()
        var valid=group.mount(T,generated(fault))
        expect(not group.changing,fault+" 失败时 mount 自行解锁")
        expect(not valid and first.visible and first.name==original_name and not first.is_queued_for_deletion(),fault+" 旧角色仍可见且名称未变")
        expect(group.get_child_count()==1 and group.live[T].node==first and group.live[T].file==original_file and group.live[T].attention.get_instance_id()==original_att,fault+" 无重影，追视保留")
        expect(game.saves==count and game.winter and not group.changing and game.met==FLAG,fault+" 失败解锁且保存不变")
        expect(group.talking==T and group.spoken==words,fault+" 原问候保留")
        if valid:break
    if not misses.is_empty():
        finish()
        return
    swap_request()
    game.pos=group.feet[T]+Vector3(18.9,0,0)
    group.refresh()
    group.set_process(false)
    group.pending.erase(T)
    group.pending[T]=18.9
    group._inflight=T
    group.incoming=group.asset(T)
    game.pos=group.feet[T]+Vector3(19.01,0,0)
    group.refresh()
    group.set_process(false)
    expect(group._inflight==-1 and group.incoming!="" and not group.changing,"取消旧请求装载资格并保留待回收路径")
    game.pos=group.feet[T]
    group.refresh()
    pending_off()
    swap_request()
    expect(group._inflight==-1 and group.pending.has(T) and group.asset(T)==group.incoming,"回到相同路径不能重获旧请求资格")
    group.incoming=""
    game.pos=group.feet[T]+Vector3(20.5,0,0)
    group.refresh()
    group.set_process(false)
    expect(not group.changing and group.live.has(T) and not group.pending.has(T),"走出装载距离、仍在卸载缓冲带时应允许重试")
    game.pos=group.feet[T]
    group.refresh()
    pending_off()
    swap_request()
    game.mode=game.SAIL
    group.refresh()
    pending_off()
    expect(not group.changing and group.live.is_empty() and game.met==FLAG and game.winter,"切到出海时清除切装状态")
    await process_frame
    game.mode=game.WALK
    group.refresh()
    pending_off()
    expect(group.mount(T,winter) and group.live[T].file==original_file and group.get_child_count()==1,"返港重建冬装")
    game.accept=false
    group.current=T
    group.greet()
    expect(group.spoken==group.AGAIN[T] and game.met==FLAG,"相识后走复访对白")
    swap_request()
    pending_off()
    expect(group.mount(T,spring),"问候中换装")
    expect(group.talking==-1,"切换成功后才收起对白")
    expect(not group.changing and not game.winter and game.saves==count+1 and game.saved.winter and game.met==FLAG,"保存失败仍保留换装和相识状态")
    expect(game.messages[-1].contains("F6"),"保存失败应明确提示重试")
    group.change_outfit()
    expect(not group.changing,"短时间重复 V 不重入")
    await process_frame
    expect(group.get_child_count()==1 and group.live[T].node.visible and group.live[T].file.ends_with("_spring.glb"),"红裙首帧无重影")
    game.accept=true
    expect(game.save_game() and not game.saved.winter and game.saved.met==FLAG,"内存存档重试成功")
    swap_request()
    pending_off()
    expect(group.mount(T,winter) and game.winter and game.saved.winter and game.saved.met==FLAG,"反向切回冬装")
    await process_frame
    expect(group.get_child_count()==1 and group.live[T].node.visible and group.live[T].file==original_file,"双向切换仅保留一人")
    finish()

func finish() -> void:
    print("OUTFIT_", "PASS " if misses.is_empty() else "FAIL ", "checks=",checks," misses=",misses.size()," real=",real)
    game.free()
    quit(0 if misses.is_empty() else 1)
