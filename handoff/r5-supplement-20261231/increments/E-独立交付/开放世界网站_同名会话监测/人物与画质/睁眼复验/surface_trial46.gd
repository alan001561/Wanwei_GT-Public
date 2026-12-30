extends SceneTree
## 在相同动画时刻对照原闭眼候选与加入角膜深度跟随的控制。
const Before=preload("res://blink_next.gd")
const After=preload("res://surface_next.gd")
var errors:=[]
var total:=0
func test(cond:bool,txt:String):
    if not cond and errors.size()<8:errors.append(txt)
func _initialize():call_deferred("bench")
func offset(rig:Skeleton3D,b:int,frame:Basis)->Vector3:
    return frame*(rig.get_bone_pose_position(b)-rig.get_bone_rest(b).origin)*1000.
func bench() -> void:
    var key:=OS.get_cmdline_user_args()[0]
    var pack:=ResourceLoader.load("res://voyage/characters/"+key+".glb","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
    var actor:=pack.instantiate() as Node3D
    root.add_child(actor)
    var player:=actor.get_node("AnimationPlayer") as AnimationPlayer
    var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
    var h:=rig.find_bone("head")
    var basis:=rig.get_bone_global_rest(h).basis.orthonormalized()
    var before:=Before.new()
    var after:=After.new()
    var excluded:=After.new()
    for ctrl in [before,after,excluded]:
        rig.add_child(ctrl)
        ctrl.active=false
        ctrl.setup(12 if ctrl==excluded else 13)
    var results:={}
    for clip:String in ["greet","idle"]:
        player.play(clip)
        var limit:=roundi(player.get_animation(clip).length*120.)
        var furthest:=0.
        var max_xy:=0.
        var max_shut:=0.
        var max_lip:=0.
        var max_depth_error:=0.
        var max_excluded:=0.
        var max_missing:=0.
        var open_count:=0
        var shut_count:=0
        var mid_count:=0
        var example:={}
        var mask:=rig.find_bone("lidMask")
        for tick in limit+1:
            player.seek(tick/120.,true)
            var drop:float=-offset(rig,mask,basis).z
            if drop<1.:open_count+=1
            if drop>=47.:shut_count+=1
            if drop>18. and drop<47.:mid_count+=1
            for name:String in ["iris.L","iris.R","lipUp","lipDown"]:
                var b:=rig.find_bone(name)
                var authored:=rig.get_bone_pose_position(b)
                var eye:=name.begins_with("iris")
                var inputs:=[Vector3(1.9,-1.2,0.),Vector3(-1.9,1.2,0.),Vector3(1.9,1.2,0.),Vector3(-1.9,-1.2,0.),Vector3(0.,1.2,0.),Vector3.ZERO,Vector3(2.2,1.7,0.),Vector3(-2.2,-1.7,0.)] if eye else [Vector3(0.,.9,.32) if name=="lipUp" else Vector3(0.,-3.9,.64)]
                for x:float in ([0.,.5,1.] if eye else [1.]):
                    for vector:Vector3 in inputs:
                        var changes:=[]
                        for ctrl in [before,after,excluded]:
                            rig.set_bone_pose_position(b,authored)
                            ctrl._engaged=x
                            ctrl._shift(rig,name,vector*.001)
                            changes.append(offset(rig,b,basis))
                        var a:Vector3=changes[0]
                        var c:Vector3=changes[1]
                        total+=1
                        max_excluded=maxf(max_excluded,a.distance_to(changes[2]))
                        if eye:
                            max_xy=maxf(max_xy,Vector2(a.x-c.x,a.y-c.y).length())
                            var sign_x:=1. if name=="iris.L" else -1.
                            max_depth_error=maxf(max_depth_error,absf(c.z-a.z+.47*sign_x*a.x))
                            furthest=maxf(furthest,absf(c.z-a.z))
                            if drop>=47.:max_shut=maxf(max_shut,c.distance_to(a))
                            if tick==0 and x==1. and vector==Vector3(1.9,-1.2,0.):example[name]=[c.x,c.y,c.z]
                            if tick==0 or drop>=47.:
                                before._map.erase("lidMask")
                                after._map.erase("lidMask")
                                rig.set_bone_pose_position(b,authored)
                                before._shift(rig,name,vector*.001)
                                var u:=offset(rig,b,basis)
                                rig.set_bone_pose_position(b,authored)
                                after._shift(rig,name,vector*.001)
                                max_missing=maxf(max_missing,u.distance_to(offset(rig,b,basis)))
                                before._map.lidMask=mask
                                after._map.lidMask=mask
                        else:max_lip=maxf(max_lip,c.distance_to(a))
                rig.set_bone_pose_position(b,authored)
        test(max_xy<.0001 and max_depth_error<.0001,clip+" 转向与深度")
        test(max_shut<.0001 and max_missing<.0001 and max_excluded<.0001 and max_lip<.0001,clip+" 闭眼、缺骨、其他人物或唇形差异")
        test(absf(furthest-.893)<.001 and open_count>0 and shut_count>0 and mid_count>0,clip+" 行程与覆盖")
        results[clip]={"frames":limit+1,"xy_diff_mm":max_xy,"z_error_mm":max_depth_error,"z_travel_mm":furthest,"closed_diff_mm":max_shut,"missing_diff_mm":max_missing,"other_diff_mm":max_excluded,"lip_diff_mm":max_lip,"sample":example,"open":open_count,"shut":shut_count,"transition":mid_count}
    actor.free()
    print("CURVE_RESULT ",JSON.stringify({"key":key,"samples":total,"clips":results,"errors":errors}))
    quit(0 if errors.is_empty() else 1)
