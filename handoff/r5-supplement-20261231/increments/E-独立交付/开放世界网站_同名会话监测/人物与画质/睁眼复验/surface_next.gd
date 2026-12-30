extends SkeletonModifier3D
## 只在原动画之后加上看人、说话和重心。先眼、再颈、最后躯干；
## 不改脚底、肩下关节和握把。骨架的初始轴来自各自的 Blender 绑定。
var yaw:=0.
var tilt:=0.
var weight:=0.
var eyes:=Vector2.ZERO
var reply:=-1.
var phase:=0.
var watched:=false
var _map:Dictionary={}
var _time:=0.
var _spine:=0.
var _neck:=0.
var _lead:=0.
var _pitch:=0.
var _lean:=0.
var _respond:=0.
var _gaze:=Vector2.ZERO
var _has_lips:=false
var _has_iris:=false
var _hawthorn_eyes:=false
var _rest_height:=1.45

func setup(identity:int) -> void:
	var rig:=get_skeleton()
	phase=fposmod(identity*2.39996+.71,TAU)
	for bone in rig.get_bone_count():
		_map[String(rig.get_bone_name(bone))]=bone
	_has_lips=_map.has("lipDown") and _map.has("lipUp")
	_has_iris=_map.has("iris.L") and _map.has("iris.R")
	_hawthorn_eyes=identity==13 and _has_iris and _map.has("lidMask")
	_rest_height=rig.get_bone_global_rest(_map.head).origin.y+.073

func attend(diff:float,delta:Vector3,root_turn:float,time:float,speaking:float) -> void:
	_time=time
	var d:=Vector2(delta.x,delta.z).length()
	# 背后经过时先自然松开，避免越过 ±PI 时突然回头。
	weight=(1.-smoothstep(2.05,4.9,d))*(1.-smoothstep(1.2,1.88,absf(diff)))
	weight*=1.-smoothstep(.55,1.15,absf(delta.y))
	watched=weight>.1
	reply=speaking
	var target:=clampf(angle_difference(root_turn,diff),-.85,.85)
	var rise:=-atan2(delta.y+1.66-_rest_height,maxf(.65,d))
	yaw=target*weight
	tilt=clampf(rise,-.31,.22)*weight
	eyes=Vector2(yaw,tilt)

func _joint(rig:Skeleton3D,key:String,pitch:float,turn:float,roll:float) -> void:
	var bone:int=_map[key]
	var basis:=rig.get_bone_global_pose(bone).basis.orthonormalized()
	var swing:=Basis.from_euler(Vector3(pitch,turn,roll))
	var extra:=(basis.inverse()*swing*basis).get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone,(rig.get_bone_pose_rotation(bone)*extra).normalized())

var _engaged:=0.

# 在角色静止时的头部坐标中叠加表情。这样随头转身时，眼睛不会向眼窝内侧滑动。
func _shift(rig:Skeleton3D,key:String,offset:Vector3) -> void:
	var bone:int=_map[key]
	var parent:=rig.get_bone_parent(bone)
	if parent<0:return
	var basis:=rig.get_bone_global_rest(parent).basis.orthonormalized()
	var rest:=rig.get_bone_rest(bone).origin
	var authored:=basis*(rig.get_bone_pose_position(bone)-rest)
	var target:=authored
	if key=="iris.L" or key=="iris.R":
		# 糖葫芦空闲时看糖串。玩家走近时逐渐把视线交给目标。
		target=authored*(1.-_engaged)+offset
		target.x=clampf(target.x,-.0019,.0019)
		target.y=clampf(target.y,-.0012,.0012)
		# 闭眼时把动态眼位送回原点。只在眼罩和虹膜都由同一头骨带动时采用。
		var mask:int=_map.get("lidMask",-1)
		if mask>=0 and rig.get_bone_parent(mask)==parent:
			var shift:=basis*(rig.get_bone_pose_position(mask)-rig.get_bone_rest(mask).origin)
			var keep:=1.-smoothstep(.018,.047,-shift.z)
			target.x*=keep
			target.y*=keep
			# 糖葫芦双装的眼白向两侧弯曲。沿眼白切线追视，闭眼回中后深度补偿也归零。
			if _hawthorn_eyes:
				var side:=1. if key=="iris.L" else -1.
				target.z-=side*.47*target.x
	else:
		# 保留已烘焙的微笑，让口型使用余下的行程，避免微笑与元音相加后张口过大。
		var span:=.0009 if key=="lipUp" else .0039
		var spare:=clampf(1.-absf(authored.y)/span,0.,1.)
		target+=offset*spare
		target.y=clampf(target.y,-span,span)
	rig.set_bone_pose_position(bone,rest+basis.inverse()*target)

func _process_modification_with_delta(delta:float) -> void:
	if _map.is_empty() or delta<=0.:
		return
	var rig:=get_skeleton()
	var dt:=minf(delta,.045)
	_engaged=lerpf(_engaged,smoothstep(.12,.82,weight),1.-exp(-dt*12.))
	var t:=_time
	var breath:=sin(t*1.54+phase+.14*sin(.74*t+phase))
	var aside:=sin(.83*t+phase+.22*sin(1.43*t))
	var shoulder:=.026*sin(phase*3.3+1.5)+.022*aside+.009*breath
	var listen:=smoothstep(.04,.31,reply)*(1.-smoothstep(2.51,3.86,reply)) if reply>=0. else 0.
	_respond=lerpf(_respond,listen,1.-exp(-dt*9.))
	_gaze=_gaze.lerp(eyes,1.-exp(-dt*21.))
	# 双级跟随使换边时的角速度从零爬升；肩膀追随颈部，不抢先扭身。
	_lead=lerpf(_lead,yaw+(1.-weight)*.153*aside,1.-exp(-dt*9.8))
	_neck=lerpf(_neck,_lead,1.-exp(-dt*8.4))
	_pitch=lerpf(_pitch,tilt+(1.-weight)*(.068+.045*breath),1.-exp(-dt*7.7))
	_spine=lerpf(_spine,_neck,1.-exp(-dt*4.5))
	_lean=lerpf(_lean,shoulder+.036*_neck,1.-exp(-dt*4.4))
	_joint(rig,"spine",.014*breath+.037*_respond,_spine*.12,_lean)
	_joint(rig,"chest",-.011*breath-.013*_respond,_spine*.13,-.34*_lean+.01*aside)
	_joint(rig,"neck",.29*_pitch,.33*_neck,-.25*_lean)
	var cock:=.037*sin(phase+1.16*t)+.048*_respond*cos(phase)
	_joint(rig,"head",.61*_pitch-.019*_respond,.57*_neck, cock-.31*_lean)
	if _has_iris:
		var aim:=_gaze-Vector2(.9*_neck+.25*_spine,.9*_pitch)
		var dart:=.00057*sin(t*4.2+phase)*smoothstep(.55,.94,sin(t*1.69+phase))
		var shift:=Vector3(clampf(aim.x*.016+dart,-.0019,.0019),clampf(-aim.y*.014,-.0012,.0012),0.)
		_shift(rig,"iris.L",shift)
		_shift(rig,"iris.R",shift)
	if _has_lips and _respond>.001:
		var pause:=1.-smoothstep(.87,.98,sin(4.8*reply+phase))
		var vowel:=.5+.5*sin(22.4*reply+phase+.57*sin(7.4*reply+phase))
		var opening:=_respond*pause*(.23+.77*vowel)
		_shift(rig,"lipUp",Vector3(0,.0009,.00032)*opening)
		_shift(rig,"lipDown",Vector3(0,-.0039,.00064)*opening)
