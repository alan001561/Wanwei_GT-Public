extends SceneTree
const Neighbors=preload("res://voyage/neighbors.gd")
const T=13
const FLAG=1<<T
var game:Port
var group:Neighbors
var num:=0
var failed:Array[String]=[]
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

func _initialize() -> void:call_deferred("verify")
func expect(ok:bool,label:String) -> void:
    num+=1
    if not ok:
        failed.append(label)
        print("STREAM_MISS ",label)
func step() -> void:
    game.running_time+=.016
    group._process(.016)
    group.set_process(false)
func request_outfit() -> void:
    game.running_time+=1.1
    group.change_outfit()
    group.set_process(false)
func settle() -> bool:
    for frame in 200:
        step()
        if group.incoming.is_empty() and group.pending.is_empty():
            await process_frame
            return true
        await process_frame
        OS.delay_msec(2)
    return false
func verify() -> void:
    game=Port.new()
    game.chart=game
    game.island=game
    game.score=game
    root.add_child(game)
    group=Neighbors.new()
    game.add_child(group)
    var front:Vector3=Vector3.BACK.rotated(Vector3.UP,group.FACING[T])
    var start:Vector3=group.POSTS[T]+front*1.92
    game.pos=start
    game.yaw=group.FACING[T]
    group.bind(game)
    group.set_process(false)
    for i in T:group.feet[i]+=Vector3.RIGHT*500.
    group.refresh()
    group.set_process(false)
    expect(await settle(),"首轮队列收束")
    expect(group.live.size()==1 and group.live.has(T) and group.current==T,"返港正常识别冬装")
    if not group.live.has(T):
        finish()
        return
    var first:Node3D=group.live[T].node
    group.greet()
    expect(game.met==FLAG and group.talking==T,"原问候动作")
    request_outfit()
    request_outfit()
    step()
    var previous:=group.incoming
    expect(previous.ends_with("_spring.glb") and group._inflight==T and group.changing and group.live[T].node==first,"快速 V 仅形成一项真实请求")
    game.pos=group.feet[T]+front*18.9
    group.refresh()
    group.set_process(false)
    expect(group._inflight==T and group.incoming==previous and group.changing,"18.90 米仍有资格")
    game.pos=group.feet[T]+front*19.01
    group.refresh()
    group.set_process(false)
    expect(group._inflight==-1 and group.incoming==previous and not group.changing and group.live[T].node==first,"19.01 米取消旧资格，保留本人")
    var prior_loads:=group.loaded
    game.pos=start
    group.refresh()
    group.set_process(false)
    request_outfit()
    expect(group._inflight==-1 and group.incoming==previous and group.pending.has(T),"同路径重试等待旧请求回收")
    expect(await settle(),"跨边界后异步重试完成")
    expect(group.loaded==prior_loads+1 and not game.winter and group.live[T].file.ends_with("_spring.glb"),"过期结果未重复提交")
    expect(group.get_child_count()==1 and group.live[T].node.visible and game.met==FLAG,"旧模型已回收")
    request_outfit()
    step()
    expect(group.changing and group.incoming.ends_with("_winter.glb"),"返换冬装待处理")
    game.mode=game.SAIL
    step()
    expect(group.live.is_empty() and not group.changing and group.pending.is_empty(),"只变航行模式也能清场")
    expect(await settle() and group.live.is_empty() and not game.winter,"海上处理旧请求不覆盖红裙")
    game.mode=game.WALK
    expect(await settle(),"原地返港重挂")
    expect(group.live.size()==1 and group.current==T and group.live[T].file.ends_with("_spring.glb") and game.met==FLAG,"红裙和进度保留")
    game.accept=false
    request_outfit()
    expect(await settle() and game.winter and not game.saved.winter,"保存失败保留现装和旧记录")
    game.accept=true
    expect(game.save_game() and game.saved.winter and game.saved.met==FLAG,"内存重试成功")
    expect(group.get_child_count()==1 and group.live[T].node.visible and group._inflight==-1 and group.incoming=="","仅保留最后的冬装与空队列")
    finish()
func finish() -> void:
    print("STREAM_", "PASS " if failed.is_empty() else "FAIL ","checks=", num," misses=",failed.size()," mounts=",group.loaded," saves=",game.saves)
    game.free()
    quit(0 if failed.is_empty() else 1)
