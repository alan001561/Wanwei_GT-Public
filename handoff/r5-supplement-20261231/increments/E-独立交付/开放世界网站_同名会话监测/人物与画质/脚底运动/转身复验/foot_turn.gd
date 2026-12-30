extends SceneTree
## 两个隔离宿主同帧接收相同的位置、角度与问候。使用编辑器导入的网格逐点做鞋底蒙皮。
const Normal=preload("res://voyage/neighbors.gd")
const Stable=preload("res://turning/neighbors.gd")
const Fixture=preload("res://threaded.gd")
var pairs:Array[Dictionary]=[]
var who:=""
var index:=-1
var frame_no:=-1
var error:=""
const DT=1./30.

func _initialize() -> void:
    call_deferred("test")

func snapshot(actor:Node3D) -> Dictionary:
    var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
    var point_data:Array=[]
    var meshes:=actor.find_children("*","MeshInstance3D",true,false)
    var binds:Dictionary={}
    var rest_error:=0.
    var sides:Dictionary={}
    for part:MeshInstance3D in meshes:
        var skin:Skin=part.skin
        if skin==null:continue
        for layer in part.mesh.get_surface_count():
            var arrays:Array=part.mesh.surface_get_arrays(layer)
            var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
            var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
            var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
            if joints.is_empty():continue
            @warning_ignore("integer_division")
            var stride:=joints.size()/verts.size()
            for i in verts.size():
                var xyz:=verts[i]
                if xyz.y>.002:continue
                var influences:Array=[]
                var total:=0.
                var reconstructed:=Vector3.ZERO
                for j in stride:
                    var off:=stride*i+j
                    var w:=weights[off]
                    if w<=0.:continue
                    var bind:=joints[off]
                    var bone:=skin.get_bind_bone(bind)
                    if skin.get_bind_name(bind)!=&"":
                        bone=rig.find_bone(skin.get_bind_name(bind))
                    if bone<0:
                        error="足底存在未知骨骼"
                        return {}
                    var name:=String(rig.get_bone_name(bone))
                    if name in ["foot.L","foot.R"]:sides[name]=true
                    var local:=skin.get_bind_pose(bind)*xyz
                    reconstructed+=(rig.get_bone_global_rest(bone)*local)*w
                    total+=w
                    binds[bone]=Transform3D.IDENTITY
                    influences.append([bone,local,w])
                if absf(total-1.)>.001:
                    error="足底权重和异常"
                    return {}
                rest_error=maxf(rest_error,reconstructed.distance_to(xyz))
                point_data.append(influences)
    if sides.size()!=2 or rest_error>.00015 or point_data.size()<6:
        error="缺少双脚采样或静止还原误差过大 "+str([sides,rest_error,point_data.size()])
        return {}
    var head:=rig.find_bone("head")
    return {"rig":rig,"head":head,"head_inv":rig.get_bone_global_rest(head).basis.inverse(),
        "points":point_data,"bones":binds,"first":[],"seen":-1,"samples":0,"angle":0.,
        "peak":0.,"peak_y":0.,"at":0,"lo":10.,"hi":-10.,"residual":rest_error}

func build(candidate:bool) -> Dictionary:
    var port:=Fixture.Port.new()
    port.chart=port
    port.score=port
    port.island=port
    port.winter=who!="tanghulu_spring"
    root.add_child(port)
    var group=Stable.new() if candidate else Normal.new()
    port.add_child(group)
    port.yaw=group.FACING[index]
    port.pos=group.POSTS[index]+Vector3.BACK.rotated(Vector3.UP,port.yaw)*1.65
    group.bind(port)
    for j in group.feet.size():
        if j!=index:group.feet[j]+=Vector3(500.,0.,0.)
    group.refresh()
    group.set_process(false)
    var path:String=group.asset(index)
    if not path.ends_with("/"+who+".glb") or not ResourceLoader.exists(path):
        error="未能定位已导入的当前造型"
        return {}
    var model:=ResourceLoader.load(path,"PackedScene") as PackedScene
    if not group.mount(index,model):
        error="角色挂载失败"
        return {}
    var s:=snapshot(group.live[index].node)
    if not error.is_empty():return {}
    s.port=port
    s.group=group
    s.rig.skeleton_updated.connect(read_pose.bind(s))
    return s

func read_pose(s:Dictionary) -> void:
    if frame_no<0 or s.seen==frame_no:return
    var rig:Skeleton3D=s.rig
    s.seen=frame_no
    s.samples+=1
    var base:Transform3D=rig.global_transform
    var basis:Basis=base.basis*rig.get_bone_global_pose(s.head).basis*s.head_inv
    var direction:=basis*Vector3.BACK
    s.angle=angle_difference(s.group.FACING[index],atan2(direction.x,direction.z))
    s.lo=minf(s.lo,s.angle)
    s.hi=maxf(s.hi,s.angle)
    for bone:int in s.bones:s.bones[bone]=base*rig.get_bone_global_pose(bone)
    var pivot:Vector3=s.group.feet[index]
    for i in s.points.size():
        var now:=Vector3.ZERO
        for link:Array in s.points[i]:
            var tr:Transform3D=s.bones[link[0]]
            now+=((tr*Vector3(link[1]))-pivot)*float(link[2])
        if frame_no==0:s.first.append(now)
        if s.first.size()<=i:
            error="首帧骨架采样缺失"
            return
        var delta:Vector3=now-s.first[i]
        s.peak_y=maxf(s.peak_y,absf(delta.y))
        var drift:=Vector2(delta.x,delta.z).length()
        if drift>s.peak:
            s.peak=drift
            s.at=frame_no

func compact(s:Dictionary) -> Dictionary:
    return {"vertices":s.points.size(),"frames":s.samples,"peak_mm":s.peak*1000.,"peak_at":s.at,
        "vertical_mm":s.peak_y*1000.,"bind_error_mm":s.residual*1000.,"head_span":s.hi-s.lo}

func test() -> void:
    who=OS.get_cmdline_user_args()[0]
    index=13 if who.begins_with("tanghulu_") else Normal.IDS.find(who)
    if index<0:
        print("TURN_FAIL 未知角色")
        quit(1)
        return
    for mode in [false,true]:
        var cap:=build(mode)
        if not error.is_empty():
            print("TURN_FAIL ",error)
            quit(1)
            return
        pairs.append(cap)
    for tick in 4:await process_frame
    var maximum:=0.
    var count:=0
    for i in 270:
        frame_no=i
        var fraction:=clampf((i-15.)/240.,0.,1.)
        var deviation:=1.15*sin(TAU*fraction)
        for s in pairs:
            var face:float=s.group.FACING[index]+deviation
            s.port.yaw=face
            s.port.pos=s.group.feet[index]+Vector3.BACK.rotated(Vector3.UP,face)*1.65
            s.port.running_time+=DT
            s.group._process(DT)
            s.group.set_process(false)
            if i in [30,160]:
                s.group.greet()
                if s.group.talking!=index:error="未收到问候"
        await process_frame
        if pairs[0].seen!=i or pairs[1].seen!=i:error="未收到同帧骨架结果 "+str(i)
        if not error.is_empty():break
        maximum=maxf(maximum,absf(angle_difference(pairs[0].angle,pairs[1].angle)))
        count+=1
    frame_no=-1
    if error.is_empty():
        print("TURN_DATA ",JSON.stringify({"actor":who,"frames":count,"base":compact(pairs[0]),
            "candidate":compact(pairs[1]),"max_yaw_diff":maximum}))
    else:print("TURN_FAIL ",error)
    for s in pairs:
        s.rig.skeleton_updated.disconnect(read_pose.bind(s))
        s.port.free()
        s.clear()
    quit(0 if error.is_empty() else 1)
