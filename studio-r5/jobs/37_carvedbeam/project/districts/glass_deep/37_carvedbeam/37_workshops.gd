extends RefCounted
## 台架由建筑页管理。活动件由本区推进，读档直接恢复稳定姿态。
const Walk:=preload("37_walk.gd")
const PREFIX:="37_carvedbeam_bench_"
const LABELS:={"tea":"第三盏泉茶","chime":"铜钟余音","thread":"米粒归绦","paper":"叠月足样","plum":"开封梅瓮","stamp":"家书回执"}
var pieces:={}
var worked:Array=[]
var active:={}
var scene
var focus:=Vector3.ZERO

func build(fixed:Node3D,renderer,records:Array) -> void:
	scene=renderer
	for row in records:
		var key:String=row[0]
		var origin:=Node3D.new()
		origin.name="37_Work_"+key
		origin.position=Walk.vec(row[2])
		fixed.add_child(origin)
		var pivot:=Walk.vec(row[3])
		var hand:MeshInstance3D=scene.single(origin,"act_"+key,pivot)
		var result:MeshInstance3D=scene.single(origin,"end_"+key,Vector3.ZERO)
		var rig:={"root":origin,"key":key,"pivot":pivot,"hand":hand,"result":result,"time":0.0}
		if key=="tea":rig.stream=scene.single(origin,"pour",Vector3.ZERO)
		pieces[PREFIX+key]=rig
		_pose(rig,0.0)

func set_focus(p:Vector3) -> void:
	focus=p
	for rig in pieces.values():rig.root.visible=rig.root.position.distance_squared_to(p)<93025.0

func quality(low:bool) -> void:
	for rig in pieces.values():
		rig.hand.mesh=scene.get_form("act_"+rig.key,int(low))
		rig.result.mesh=scene.get_form("end_"+rig.key,int(low))

func restore(ids:Array) -> void:
	active.clear()
	worked=ids.duplicate()
	for id in pieces:
		var t:=1.0 if id in worked else 0.0
		pieces[id].time=t
		_pose(pieces[id],t)

func operate(id:String) -> String:
	if not pieces.has(id) or active.has(id):return "wait"
	var first:=not worked.has(id)
	var rig:Dictionary=pieces[id]
	if not first and rig.key not in ["chime","stamp"]:return "done"
	if first:worked.append(id)
	active[id]=true
	rig.time=0.0
	_pose(rig,0.0)
	return rig.key

func advance(dt:float) -> void:
	if active.is_empty():return
	for id in active.keys():
		var rig:Dictionary=pieces[id]
		var duration:float={"chime":2.77,"thread":1.08,"paper":.71,"plum":.676,"stamp":.452}.get(rig.key,1.229)
		rig.time=minf(1,rig.time+dt/duration)
		_pose(rig,rig.time)
		if rig.time>=1.0:active.erase(id)

func _pose(rig:Dictionary,t:float) -> void:
	var obj:MeshInstance3D=rig.hand
	var result:MeshInstance3D=rig.result
	var origin:Vector3=rig.pivot
	obj.position=origin
	result.visible=t>.001
	match rig.key:
		"tea":
			var up:=smoothstep(0,.211,t)*(1.0-smoothstep(.806,1,t))
			var pour:=smoothstep(.153,.331,t)*(1.0-smoothstep(.631,.812,t))
			obj.position+=Vector3(-.162*up,.53*up,0)
			obj.rotation.z=.779*pour
			var fill:=smoothstep(.33,.672,t)
			result.position=Vector3(-.565,.979+fill*.062,.094)
			result.scale=Vector3(.76+.24*fill,1,.76+.24*fill)
			result.visible=fill>.001
			var stream:MeshInstance3D=rig.stream
			stream.visible=t>.328 and t<.65
			if stream.visible:
				var tip:=obj.transform*Vector3(-.497,.398,0)
				var length_m:=tip.y-result.position.y
				stream.position=tip-Vector3.UP*length_m
				stream.scale=Vector3(1,length_m,1)
		"chime":
			obj.rotation.z=sin(t*TAU*3.193)*.377*exp(-3.1*t)*(1-smoothstep(.86,1,t))
			result.position=obj.transform*Vector3(0,-.998,0)
			result.rotation.z=obj.rotation.z*.672
			result.scale.y=maxf(.001,smoothstep(0,.119,t))
		"thread":
			var w:=smoothstep(0,1,t)
			obj.position.x+=1.562*(.5-.5*cos(3*PI*w))
			result.position=Vector3(0,1.079,.483)
			result.scale.y=maxf(.001,w)
		"paper":
			var h:=smoothstep(0,1,t)
			obj.position.y-=1.12*h
			obj.rotation.x=-18.33*h
			result.position=origin
			result.scale.y=maxf(.001,h)
		"plum":
			var slide:=smoothstep(.205,.728,t)
			obj.position+=Vector3(-.649*slide,.348*sin(t*PI)-.701*smoothstep(.68,1,t),.396*slide)
			obj.rotation.y=slide*.518
			result.position=Vector3(.338,.771,.422)
			result.visible=t>.275
		"stamp":
			obj.position.y-=.213*smoothstep(0,.335,t)*(1.0-smoothstep(.419,1,t))
			result.position=Vector3(.063,.871,.114)
			result.visible=t>=.324
