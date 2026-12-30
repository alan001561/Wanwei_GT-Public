extends SkeletonModifier3D
## Applied after animated idle / greet. All orientations below are in the actor's rest axes.
## The root, pelvis, feet, wrists, and finger joints retain the authored animation.
var acting:=preload("res://voyage/acting.gd").new()
var body:=0.0
var neck:=0.0
var look:=0.0
var tilt:=0.0
var interest:=0.0
var phase:=0.0
var clock:=0.0
var reply:=0.0
var wind:=0.0
var chains:Dictionary={}
var first:=true
var skirt:=-1
var upper:=-1
var tresses:Array[int]=[]
var hair_motion:=0.0
var amplitude:=1.0
var locked:=false
var reach:=0.0

func setup(rig:Skeleton3D,who:String) -> void:
    name="Poise"
    acting.setup(rig,who)
    phase=float(posmod(who.hash(),191))*.037
    amplitude=.78+float(posmod(who.hash(),29))*.012
    for label in ["spine","chest","neck","head"]:
        chains[label]=rig.find_bone(label)
    for label in ["tail.R","tail.L","ponytail","hair.R","hair.L","braid.R","braid.L"]:
        var i:=rig.find_bone(label)
        if i>=0: tresses.append(i)
    skirt=rig.find_bone("skirt")
    if skirt<0: skirt=rig.find_bone("hem")
    upper=rig.find_bone("mantle")
    active=false

func transfer(prev:SkeletonModifier3D) -> void:
    body=prev.body
    neck=prev.neck
    look=prev.look
    tilt=prev.tilt
    hair_motion=prev.hair_motion
    interest=prev.interest
    reach=prev.reach
    clock=prev.clock
    active=prev.active
    acting.seen_at=prev.acting.seen_at
    acting.engaged=prev.acting.engaged
    acting.grin=prev.acting.grin
    first=false

func facing() -> float:
    return body+neck+look+acting.turn

func follow(dt:float,yaw:float,dy:float,dist:float,elapsed:float,speaking:float,interactive:bool,line:="") -> void:
    if locked: return
    clock=elapsed
    reach=1.-smoothstep(5.7,8.5,dist)
    if reach<=0.:
        if active:
            acting.engaged=false
            acting.word=0.
            acting.action=0.
        active=false
        body=0.
        neck=0.
        look=0.
        tilt=0.
        reply=0.
        interest=0.
        hair_motion=0.
        first=true
        return
    active=true
    var visible:float=(1.-smoothstep(1.19,1.91,absf(yaw)))*(1.-smoothstep(1.84,4.46,dist)) if interactive else 0.
    var target:=clampf(yaw,-1.3,1.3)*visible
    var before:=facing()
    acting.update(dt,elapsed,visible,speaking,line)
    interest=lerpf(interest,visible,1.-exp(-dt*7.2))
    # Let the head catch up first, followed by the upper body. Never yaw the whole guest.
    look=lerpf(look,.30*target,1.-exp(-dt*9.3))
    neck=lerpf(neck,.179*target,1.-exp(-dt*6.65))
    body=lerpf(body,.258*target,1.-exp(-dt*4.65))
    tilt=lerpf(tilt,clampf(-atan2(dy,maxf(dist,.71)),-.118,.118)*visible,1.-exp(-dt*7.))
    var speed:=clampf((facing()-before)/maxf(.001,dt),-1.42,1.42) if not first else 0.
    hair_motion=lerpf(hair_motion,-speed*.048,1.-exp(-dt*5.70))
    reply=(smoothstep(.05,.38,speaking)*(1.-smoothstep(1.48,2.22,speaking))) if speaking>=0. else 0.
    wind=sin(elapsed*1.31+phase)+.39*sin(elapsed*2.61+.55*phase)
    first=false

func rotate_joint(rig:Skeleton3D,idx:int,rx:float,ry:float,rz:float) -> void:
    if idx<0: return
    var parent:=rig.get_bone_parent(idx)
    var basis:=rig.get_bone_global_pose(parent).basis.orthonormalized() if parent>=0 else Basis.IDENTITY
    var change:=Basis.from_euler(Vector3(rx,ry,rz)*reach)
    var local:=basis.transposed()*change*basis
    rig.set_bone_pose_rotation(idx,(local.get_rotation_quaternion()*rig.get_bone_pose_rotation(idx)).normalized())

func _process_modification_with_delta(_delta:float) -> void:
    var rig:=get_skeleton()
    if not rig or not active or chains.is_empty(): return
    var breath:=amplitude*sin(clock*1.92+phase)
    var settle:=amplitude*sin(clock*.77+phase)*.0086*(1.-interest*.63)
    var incline:float=.021*reply+.011*breath+acting.lean
    var tip:float=sin(phase+clock*1.042)*.016*(1.-interest*.73)+.035*reply*cos(phase)+acting.tip
    rotate_joint(rig,chains.spine,incline,.48*body,settle)
    rotate_joint(rig,chains.chest,-.54*incline,.52*body,-.44*settle)
    rotate_joint(rig,chains.neck,.39*tilt-.37*incline+.27*acting.nod,neck+acting.turn*.26,-.17*settle)
    rotate_joint(rig,chains.head,.61*tilt-.006*breath+.73*acting.nod,look+acting.turn*.74,tip)
    if absf(acting.wave)>.00001: rotate_joint(rig,acting.wrist,0.,.22*acting.wave,acting.wave)
    acting.face(rig,reach)
    rotate_joint(rig,skirt,.004*wind,.008*wind+.065*body,.003*breath)
    rotate_joint(rig,upper,.005*wind,-.05*body,.007*wind)
    for k in tresses.size():
        var delay:=sin(1.53*clock+phase+.64*k)
        rotate_joint(rig,tresses[k],.008*delay,hair_motion+.022*wind-.18*acting.turn,.013*delay+.009*wind)
