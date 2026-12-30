extends "res://threaded.gd"
## 真实角色场景与真实来客模块。地面、可见性、存档和提示使用原隔离场景的替身。
var peak_live:=0
var visited:Array[String]=[]
var no_model_frames:=0

func _visible_count() -> int:
    var shown:=0
    for obj in group.get_children():
        if is_instance_valid(obj) and obj is Node3D and obj.is_visible_in_tree():
            shown+=1
    return shown

func _swap_check() -> bool:
    var before:=game.winter
    var before_count:=game.saves
    request_outfit()
    request_outfit()
    for tick in 250:
        step()
        if not group.live.has(T) or not group.live[T].node.is_visible_in_tree():
            no_model_frames+=1
        if group.incoming.is_empty() and group.pending.is_empty():
            await process_frame
            break
        await process_frame
        OS.delay_msec(2)
    return game.winter!=before and game.saves==before_count+1 and not group.changing and group.incoming.is_empty() and group.pending.is_empty()

func verify() -> void:
    game=Port.new()
    game.chart=game
    game.island=game
    game.score=game
    root.add_child(game)
    group=Neighbors.new()
    game.add_child(group)
    game.pos=group.POSTS[0]
    group.bind(game)
    group.set_process(false)
    var book:=0
    for i in group.POSTS.size():
        var id:String=group.IDS[i]
        var f:float=group.FACING[i]
        var front:=Vector3.BACK.rotated(Vector3.UP,f)
        game.pos=group.feet[i]+front*1.92
        game.yaw=f+PI
        game.tracked=i
        game.running_time+=5.
        group.refresh()
        group.set_process(false)
        expect(await settle(),id+" 角色装载完成")
        expect(group.live.has(i),id+" 存在")
        if not group.live.has(i):break
        peak_live=maxi(peak_live,group.live.size())
        expect(_visible_count()==group.live.size(),id+" 只显示有效角色")
        var prev_saves:=game.saves
        var prior_cues:=game.cues
        step()
        group.greet()
        expect(group.current<0 and game.met==book and game.saves==prev_saves,id+" 背对时 Q 不登记")
        game.yaw=f
        game.traveling=true
        step()
        expect(group.current<0,id+" 转场期不显示问候")
        game.traveling=false
        step()
        expect(group.current==i and not group.blocked(game.pos),id+" 正面可接近")
        expect(group.blocked(group.feet[i]),id+" 防止与角色重合")
        if group.current!=i:break
        var node:Node3D=group.live[i].node
        var player:AnimationPlayer=group.live[i].anim
        expect(node.visible and node.position.distance_to(group.feet[i])<.0001,id+" 站位")
        expect(player.current_animation=="idle" and player.get_animation("idle").loop_mode==Animation.LOOP_LINEAR,id+" 初始待机")
        expect(group.live[i].attention.active,id+" 已启动近景追视")
        if i==T:
            group.change_outfit()
            expect(not group.changing and game.winter,"未相识不能切装")
        group.greet()
        book|=1<<i
        expect(game.met==book and group.count_met()==i+1 and game.saved.get("met",-1)==book,id+" 初次入册")
        expect(group.talking==i and group.spoken==group.SAY[i] and game.tracked==-1,id+" 首句与指引")
        var queued:=player.get_queue()
        expect(player.current_animation=="greet" and queued.size()==1 and queued[0]==&"idle",id+" 问候后接待机")
        group.greet()
        expect(game.cues==prior_cues+1 and game.saves==prev_saves+1 and group.spoken==group.SAY[i],id+" 连按 Q 无重复")
        game.running_time+=1.1
        group.greet()
        expect(game.met==book and game.saves==prev_saves+1 and game.cues==prior_cues+2,id+" 再问候不重复入册")
        expect(group.spoken==group.AGAIN[i] and group.spoken!=group.SAY[i],id+" 第二句")
        for frame in ceili(30.*player.get_animation("greet").length)+9:
            game.running_time+=1./30.
            group._process(1./30.)
            group.set_process(false)
            await process_frame
        expect(player.current_animation=="idle",id+" 问候实际播放完回到待机")
        expect(player.get_queue().is_empty(),id+" 没有积压的动作")
        visited.append(id)
        print("VISITED ",id," met=",book," live=",group.live.size()," saves=",game.saves)
    expect(visited.size()==14 and game.met==16383 and group.count_met()==14 and game.saves==14,"14 位相识完整")
    if visited.size()==14 and group.live.has(T):
        expect(await _swap_check(),"连续按 V 只换一次")
        expect(not game.winter and group.live[T].file.ends_with("_spring.glb") and not game.saved.get("winter",true),"保存双髻红裙")
        expect(no_model_frames==0 and _visible_count()==group.live.size(),"换装无空帧或重影")
        game.mode=game.SAIL
        expect(await settle() and group.live.is_empty() and _visible_count()==0 and group.current==-1,"启航移除全部来客")
        game.mode=game.WALK
        expect(await settle() and group.live.has(T) and group.current==T,"原地返港装回糖葫芦")
        if group.live.has(T):
            expect(group.live[T].file.ends_with("_spring.glb") and game.met==16383,"返港衣装和名册保留")
            game.running_time+=5.
            group.greet()
            expect(group.spoken==group.AGAIN[T] and game.saves==15,"红裙延续相识身份")
            expect(await _swap_check(),"问候中换回冬装")
            expect(game.winter and game.met==16383 and game.saved.met==16383 and game.saved.winter,"所有进度保留")
            expect(_visible_count()==group.live.size() and no_model_frames==0 and not group.changing and group._inflight==-1,"结束无空帧、无重影、无残留换装锁")
    var report:={"visits":visited,"checks":num,"misses":failed,"met":game.met,"peak_live":peak_live,"saves":game.saves,"mounts":group.loaded,"gap_frames":no_model_frames}
    print("VISIT_REPORT ",JSON.stringify(report))
    game.free()
    quit(0 if failed.is_empty() else 1)
