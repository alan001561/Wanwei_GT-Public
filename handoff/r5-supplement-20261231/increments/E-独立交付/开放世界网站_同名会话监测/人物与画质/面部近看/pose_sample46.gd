extends SceneTree
## 把已导入的眼睑及口型位置保存在局部头部坐标内，便于在离线检查器中观察动作。
const TRACKS=["lidRise","lidFall","lidDepth","lidMask","iris.R","iris.L","lipUp","lipDown"]
func _initialize() -> void:
    call_deferred("take")

func take() -> void:
    var key:=OS.get_cmdline_user_args()[0]
    var pack:=ResourceLoader.load("res://voyage/characters/"+key+".glb","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
    var actor:=pack.instantiate() as Node3D
    root.add_child(actor)
    var player:=actor.get_node("AnimationPlayer") as AnimationPlayer
    var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
    var h:=rig.find_bone("head")
    var b:=rig.get_bone_global_rest(h).basis.orthonormalized()
    for label:String in TRACKS:
        var ix:=rig.find_bone(label)
        if ix<0 or rig.get_bone_parent(ix)!=h:
            quit(2)
            return
    var clips:={}
    for name:String in ["greet","idle"]:
        var start:=60 if name=="greet" else 180
        var curve:=[]
        player.play(name)
        for idx in 61:
            player.seek((start+idx)/120.,true)
            var xyz:=[]
            for label:String in TRACKS:
                var bone:=rig.find_bone(label)
                var p:=b*(rig.get_bone_pose_position(bone)-rig.get_bone_rest(bone).origin)*1000.
                xyz.append_array([p.x,p.y,p.z])
            curve.append(xyz)
        clips[name]={"start":start,"curve":curve}
    print("POSE_SAMPLE ",JSON.stringify({"key":key,"rate":120,"names":TRACKS,"clips":clips}))
    actor.free()
    quit(0)
