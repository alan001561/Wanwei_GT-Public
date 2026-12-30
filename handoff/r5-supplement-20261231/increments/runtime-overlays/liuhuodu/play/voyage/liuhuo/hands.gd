extends SkeletonModifier3D
## 街坊沿用原来的装束和手持物，在待机动作上叠加一段俯身、托盘和翻腕。
var kind:="order"
var clock:=0.
var index:=-1
var weight:=0.
var enabled:=false
var joints:Dictionary={}

func bind(sk:Skeleton3D,i:int,what:String) -> void:
	index=i
	kind=what
	name="KitchenHands"
	sk.add_child(self)
	for key in ["spine","chest","head","arm.R","forearm.R","upper.R","elbow.R","arm.L","forearm.L","upper.L","elbow.L"]:
		var bone:=sk.find_bone(key)
		if bone>=0:joints[key]=bone
	start()

func start() -> void:
	enabled=true
	active=true
	clock=0.

func lean(sk:Skeleton3D,joint:String,turn:Vector3) -> void:
	if not joints.has(joint):return
	var idx:int=joints[joint]
	var pose:=sk.get_bone_global_pose(idx)
	pose.basis=Basis.from_euler(turn*(PI/180.))*pose.basis
	sk.set_bone_global_pose(idx,pose)

func _process_modification() -> void:
	var sk:=get_skeleton()
	if not sk:return
	var dt:=minf(.072,get_process_delta_time())
	clock+=dt
	weight=move_toward(weight,1. if enabled else 0.,dt*3.4)
	if weight<=.0001 and not enabled:
		active=false
		return
	var pace:=1.21 if kind in ["press","pound"] else 1.
	var wave:=clock*2.16*pace
	var reach:=weight*(.58-.42*cos(wave))
	var stir:=weight*sin(wave*1.8)
	lean(sk,"spine",Vector3(5.3*reach,1.22*stir,1.06*stir))
	lean(sk,"chest",Vector3(1.8*reach,4.73*stir,2.27*stir))
	lean(sk,"head",Vector3(6.1*reach,-2.37*stir,-2.11*reach))
	# 在双手共持器具的几套骨架上保持原有握距。
	if index in [4,5,6,7,13]:return
	for s in [-1,1]:
		var side:=".R" if s<0 else ".L"
		var strength:=1. if s<0 else (.82 if kind in ["fill","press"] else .43)
		var upper:="arm" if joints.has("arm"+side) else "upper"
		var fore:="forearm" if joints.has("forearm"+side) else "elbow"
		lean(sk,upper+side,Vector3(-12.*reach*strength,-3.2*s*reach,1.47*stir))
		lean(sk,fore+side,Vector3(-6.*reach*strength,3.8*s*stir,3.12*stir))
