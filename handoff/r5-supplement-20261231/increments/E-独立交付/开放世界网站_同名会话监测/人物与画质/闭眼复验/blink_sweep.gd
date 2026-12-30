extends SceneTree
## 直接对游戏导入后的骨架调用两种表情控制，逐时刻复位。无玩家存档与视口渲染。
const Current=preload("res://blink_ref.gd")
const Candidate=preload("res://blink_next.gd")
var reasons:Array=[]
var sample_count:=0
func _initialize() -> void:
    call_deferred("run")

func check(ok:bool,key:String):
    if not ok and reasons.size()<12:reasons.append(key)

func relative(rig:Skeleton3D,b:int) -> Vector3:
    var parent:=rig.get_bone_parent(b)
    var base:=rig.get_bone_global_rest(parent).basis.orthonormalized()
    return base*(rig.get_bone_pose_position(b)-rig.get_bone_rest(b).origin)

func run() -> void:
    var label:=OS.get_cmdline_user_args()[0]
    var pack:=ResourceLoader.load("res://voyage/characters/"+label+".glb","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
    if pack==null:
        print("BLINK_FAIL missing ",label)
        quit(2)
        return
    var actor:=pack.instantiate() as Node3D
    root.add_child(actor)
    var player:=actor.get_node("AnimationPlayer") as AnimationPlayer
    var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
    var old:=Current.new()
    var fresh:=Candidate.new()
    var lid:=rig.find_bone("lidMask")
    check(lid>=0 and rig.get_bone_parent(lid)==rig.find_bone("head"),"眼罩装配")
    rig.add_child(old)
    rig.add_child(fresh)
    old.active=false
    fresh.active=false
    old.setup(13)
    fresh.setup(13)
    var ret:={}
    for clip in ["idle","greet"]:
        var anim:=player.get_animation(clip)
        var duration:=anim.length
        var peak:=0.
        var at:=0.
        var revealed:=[]
        # 24、30、60 帧时间栅格均是 120 帧栅格的子集。
        var path_frames:int=roundi(duration*120.)
        var src_at:=1.75 if clip=="idle" else .75
        var source_drop:=0.
        var peak_pose:={}
        var source_pose:={}
        var source_after:=0.
        var steps:={24:0.,30:0.,60:0.,120:0.}
        player.play(clip)
        for frame in path_frames+1:
            var t:=minf(duration,frame/120.)
            player.seek(t,true)
            var drop:float=-relative(rig,lid).z
            var pose:={}
            if drop>peak or absf(t-src_at)<.00001:
                for face_key in ["lidRise","lidFall","lidDepth","lidMask","iris.L","iris.R"]:
                    var xyz:=relative(rig,rig.find_bone(face_key))*1000.
                    pose[face_key]=[xyz.x,xyz.y,xyz.z]
            if absf(t-src_at)<.00001:
                source_drop=drop
                source_pose=pose
            if drop>peak:
                peak=drop
                at=t
                peak_pose=pose
            revealed.append([t,drop])
        check(peak>.05,clip+" 缺少闭眼位移")
        var open_count:=0
        var half_count:=0
        var shut_count:=0
        var max_shut:=0.
        var old_shut:=0.
        var max_mouth:=0.
        var max_open:=0.
        var max_jump:=0.
        var last:Dictionary={}
        var offsets:=[Vector3(.0019,.0012,0),Vector3(.0019,-.0012,0),Vector3(-.0019,.0012,0),Vector3(-.0019,-.0012,0),Vector3.ZERO]
        var missing_diff:=0.
        var max_error:=0.
        var samples_at_peak:=[]
        for pt:Array in revealed:
            player.seek(float(pt[0]),true)
            var drop:float=pt[1]
            check(absf(-relative(rig,lid).z-drop)<.000002,"回放位置漂移")
            var closed:=drop>=peak-.0001
            if closed:shut_count+=1
            if drop<.001:open_count+=1
            if drop>.01 and drop<.045:half_count+=1
            for name in ["iris.L","iris.R","lipUp","lipDown"]:
                var bone:=rig.find_bone(name)
                var authored:=rig.get_bone_pose_position(bone)
                var eye:bool=name.begins_with("iris")
                var samples:Array=offsets if eye else [Vector3(0,.0009,.00032) if name=="lipUp" else Vector3(0,-.0039,.00064)]
                for index in samples.size():
                    var v:Vector3=samples[index]
                    old._engaged=1.
                    fresh._engaged=1.
                    rig.set_bone_pose_position(bone,authored)
                    old._shift(rig,name,v)
                    var before:=relative(rig,bone)
                    rig.set_bone_pose_position(bone,authored)
                    fresh._shift(rig,name,v)
                    var after:=relative(rig,bone)
                    sample_count+=1
                    if eye:
                        if closed:
                            max_shut=maxf(max_shut,after.length())
                            old_shut=maxf(old_shut,before.length())
                            samples_at_peak.append([name,index,before.x*1000.,before.y*1000.,after.x*1000.,after.y*1000.])
                            fresh._map.erase("lidMask")
                            rig.set_bone_pose_position(bone,authored)
                            fresh._shift(rig,name,v)
                            missing_diff=maxf(missing_diff,relative(rig,bone).distance_to(before))
                            fresh._map.lidMask=lid
                        if drop<=.001:max_open=maxf(max_open,(before-after).length())
                        check(absf(after.x)<=.001902 and absf(after.y)<=.001202,"虹膜超界")
                        if absf(float(pt[0])-src_at)<.00001:source_after=maxf(source_after,after.length())
                        var scale:=1.-smoothstep(.018,.047,drop)
                        max_error=maxf(max_error,after.distance_to(Vector3(before.x*scale,before.y*scale,before.z)))
                        var k:String=name+str(index)
                        if last.has(k):max_jump=maxf(max_jump,(after-Vector3(last[k])).length())
                        last[k]=after
                        if index==0:
                            for rate:int in [24,30,60,120]:
                                if roundi(float(pt[0])*120.)%roundi(120./rate)!=0:continue
                                var key:=k+"_"+str(rate)
                                if last.has(key):steps[rate]=maxf(steps[rate],after.distance_to(last[key])*1000.)
                                last[key]=after
                    else:
                        max_mouth=maxf(max_mouth,after.distance_to(before))
                    rig.set_bone_pose_position(bone,authored)
        check(open_count>=4 and half_count>=1 and shut_count>=1,clip+" 缺少对照帧")
        check(old_shut>.002 and max_shut<.000002,clip+" 闭眼时未回中")
        check(max_open<.000002 and max_mouth<.000002,clip+" 睁眼或嘴型发生变化")
        check(missing_diff<.000002 and max_error<.000002,clip+" 兼容性或半睁过渡")
        check(source_after<.000002 and source_drop>.047,clip+" 原闭眼时刻残余")
        ret[clip]={"frames":revealed.size(),"time":at,"max_mask_mm":peak*1000.,"open":open_count,"half":half_count,"closed":shut_count,"original_at_peak_mm":old_shut*1000.,"corrected_at_peak_mm":max_shut*1000.,"max_open_diff_mm":max_open*1000.,"max_lips_diff_mm":max_mouth*1000.,"max_step_mm":max_jump*1000.,"missing_mask_diff_mm":missing_diff*1000.,"transition_error_mm":max_error*1000.,"eyes":samples_at_peak}
        ret[clip].merge({"source_time":src_at,"source_mask_mm":source_drop*1000.,"source_after_mm":source_after*1000.,"peak_pose":peak_pose,"source_pose":source_pose,"steps_mm":steps})
    actor.free()
    print("BLINK_RESULT ",JSON.stringify({"actor":label,"samples":sample_count,"errors":reasons,"clips":ret}))
    quit(0 if reasons.is_empty() else 1)
