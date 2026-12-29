extends Node3D
## 每处关节沿用 Blender 母件的局部原点。两段呼吸经 AnimationTree 连续混合。
var species: String
var rig: Node3D
var joints:={}
var pivots:={}
var tree: AnimationTree
var clock:=0.
var alert:=0.
var nod:=0.
var last_yaw:=0.
var scale_m:=1.
var last_pos:=Vector3.ZERO
var gait:=0.
var walk:=0.
var frozen:=false
var lower:=0.
var blink_seed:=0.
var keeper:=false

func breath_clip(length: float, amp: float) -> Animation:
	var anim:=Animation.new();anim.length=length;anim.loop_mode=Animation.LOOP_LINEAR
	var index:=anim.add_track(Animation.TYPE_SCALE_3D)
	anim.track_set_path(index,NodePath("33_呼吸"))
	anim.track_set_interpolation_type(index,Animation.INTERPOLATION_CUBIC)
	for i in range(9):
		var ratio:=i/8.
		var swell:=.5-.5*cos(TAU*ratio)
		anim.scale_track_insert_key(index,ratio*length,Vector3(1.+amp*.46*swell,1.+amp*swell,1.+amp*.26*swell))
	return anim

func make(lib: RefCounted, key: String, size: float, yaw: float) -> void:
	species=key;scale_m=size;keeper=key=="ram";last_yaw=yaw;rotation.y=yaw
	blink_seed=float(["ram","tapir","fox","bird"].find(key))*.632
	rig=Node3D.new();rig.name="33_呼吸";add_child(rig)
	var anims:=AnimationLibrary.new()
	anims.add_animation("33_slow",breath_clip(3.34+blink_seed*.2,.038))
	anims.add_animation("33_charge",breath_clip(.656,.106))
	var player:=AnimationPlayer.new();player.name="33_呼吸谱";add_child(player)
	player.add_animation_library("",anims)
	var blend:=AnimationNodeBlendSpace1D.new();blend.min_space=0.;blend.max_space=1.;blend.sync=true
	var calm:=AnimationNodeAnimation.new();calm.animation="33_slow"
	var fast:=AnimationNodeAnimation.new();fast.animation="33_charge"
	if blend.get_method_argument_count("add_blend_point")>=4:
		blend.call("add_blend_point",calm,0.,-1,&"33_sleep");blend.call("add_blend_point",fast,1.,-1,&"33_alert")
	else:
		blend.add_blend_point(calm,0.);blend.add_blend_point(fast,1.)
	tree=AnimationTree.new();tree.name="33_温度";add_child(tree)
	tree.anim_player=tree.get_path_to(player);tree.tree_root=blend
	tree.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active=true;tree.set("parameters/blend_position",0.)
	for label in lib.book:
		if not label.begins_with(key+"_"):continue
		var part: String=label.substr(key.length()+1)
		var where: Vector3=lib.book[label][3]
		pivots[part]=where
		var piece: Node3D=lib.put(rig,label,where)
		joints[part]=piece
	for part in ["doze","eyes","signal","ear_l","ear_r"]:
		if not joints.has(part):continue
		var piece: Node3D=joints[part]
		piece.reparent(joints.head,false);piece.position=pivots[part]-pivots.head
	joints.doze.visible=false
	if keeper:joints.signal.visible=false
	tree.advance(blink_seed)

func look(dir: Vector3, dt: float, speed:=6.) -> void:
	if dir.length_squared()<.001:return
	var yaw:=atan2(dir.x,dir.z)
	last_yaw=lerp_angle(last_yaw,yaw,1.-exp(-speed*dt))
	rotation.y=last_yaw

func pose(delta: float, p: Vector3, facing: Vector3, active: float, nap: bool, crouch: float, jump: float, tilt: float, freeze: bool) -> void:
	var diff:=p-last_pos
	diff.y=0.
	if diff.length_squared()>=2500.:diff=Vector3.ZERO
	last_pos=p;position=p;position.y+=jump
	if freeze:return
	var ratio:=clampf(delta*9.,0.,1.)
	gait+=diff.length()*3.467
	walk=lerpf(walk,clampf(diff.length()/maxf(.0001,delta*1.952),0.,1.),ratio)
	look(facing,delta,9.76 if keeper else 5.22)
	clock+=delta
	alert=move_toward(alert,active,delta*3.91)
	lower=move_toward(lower,.318 if nap else 0.,delta*1.861)
	var squash:=clampf(lower+crouch,0.,.483)
	scale=Vector3(1.+squash*.224,1.-squash,1.+squash*.179)*scale_m
	tree.set("parameters/blend_position",alert)
	tree.advance(delta)
	var pulse:=clock*2.014+blink_seed
	var ears:=sin(4.51*pulse+blink_seed)*(.034+.117*alert)
	var sleeping:=nap or fposmod(clock+blink_seed,3.786)<.146
	joints.doze.visible=sleeping;joints.eyes.visible=not sleeping
	joints.head.rotation=Vector3(tilt+lower*.913+sin(pulse)*.062-.174*nod,.127*sin(pulse*.634),.031*cos(pulse)+nod*.061)
	joints.body.rotation.z=.047*sin(gait)*walk
	joints.tail.rotation=Vector3(sin(pulse*1.331)*.119,.338*sin(pulse*1.428),.048*cos(pulse))
	if joints.has("ear_l"):
		joints.ear_l.rotation.z=ears+.121*nod
		joints.ear_r.rotation.z=-ears-.102*nod
	for k in ["foot_lf","foot_rf","foot_lb","foot_rb"]:
		if not joints.has(k):continue
		var foot: Node3D=joints[k]
		var signf33:=1. if k in ["foot_lf","foot_rb"] else -1.
		foot.rotation.x=sin(gait)*.47*walk*signf33+.21*crouch
		foot.position.y=pivots[k].y+.14*maxf(0.,cos(gait)*signf33)*walk
	nod=move_toward(nod,0.,delta*1.63)

func pose_guardian(delta: float, duel, p: Vector3) -> void:
	var forward: Vector3=duel.heading
	var charge:=0.;var dip:=0.;var leap:=0.;var tilt:=-.027
	if duel.mode=="wind":
		charge=duel.warning()
		var t:=charge
		match duel.move_id:
			0:dip=.231*(1.-smoothstep(.24,.53,t));leap=1.44*sin(PI*smoothstep(.322,1.,t));tilt=-.28*leap
			1:dip=.222*t;tilt=.49*t;leap=.26*absf(sin(PI*3.*t))
			2:tilt=-.26;leap=.61*sin(PI*t);forward=forward.rotated(Vector3.UP,TAU*t)
			3:tilt=-.54*sin(PI*t);leap=.522*absf(sin(PI*2.*t))
			4:tilt=.136;forward=forward.rotated(Vector3.UP,sin(TAU*t)*.71);dip=.174*sin(PI*t)
			5:dip=.183*absf(sin(PI*3.*t));leap=.416*absf(sin(PI*3.*t));tilt=-.31
	elif duel.mode=="hit":charge=1.;dip=.139;tilt=.22
	elif duel.mode=="open":dip=.273;tilt=.32
	elif duel.mode=="molt":leap=.98*sin(PI*duel.timer/81.);tilt=-.198
	elif not duel.active and duel.gap()<10.:forward=duel.pos-duel.boss
	var asleep:bool=not duel.active and (not duel.ready_to_fight or duel.gap()>12. or not duel.resolved.is_empty())
	pose(delta,p,forward,charge,asleep,dip,leap,tilt,duel.pause_pose>0)
	joints.signal.visible=charge>.05 or duel.mode=="open"
	for i in 3:
		var k:="plate_%d"%i
		var remaining:int=ceili(duel.shells/100.) if duel.resolved.is_empty() else 0
		joints[k].visible=i<remaining
		joints[k].position.y=pivots[k].y+.146*charge*(.5+.5*sin(clock*12.2+i*.767))

