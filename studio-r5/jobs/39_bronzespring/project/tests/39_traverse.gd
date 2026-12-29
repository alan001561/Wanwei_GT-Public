extends RefCounted

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const Play=preload("res://tests/39_guest.gd")
var run:Play
var area
var walk
var space:PhysicsDirectSpaceState3D
var probe:PhysicsShapeQueryParameters3D
var probes:=0
var step_count:=0
var measured:=0.
var unique_m:=0.
var oneway:=0.
var returning:=0.
var log_rows:=PackedStringArray()
var path_name:=""
var polarity:=""
var last_check:= -.2
var error_lines:=0
var yaw:=.0
var last_axis:=Vector2.ZERO
var _record_id:=0
var _peak_discrepancy:=.0
var _measure:=false
var ranges:Dictionary={}
var _actual_path:Dictionary={}
var _leg_i:=0
var _inner:=false
var plot_path:=""

func _init(test:Play) -> void:
	run=test

func prepare() -> void:
	area=run.app.part
	walk=run.app.walk
	space=run.app.get_world_3d().direct_space_state
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.31
	capsule.height=1.68
	probe=PhysicsShapeQueryParameters3D.new()
	probe.shape=capsule
	probe.margin=.009
	probe.collision_mask=2
	log_rows.append("实走路线,方向,采样,岛内X,岛内Y,岛内Z,累计米,物理地坪Y,阻挡数,加载横址,加载纵址")

func _check_contact(force:=false) -> bool:
	if not force and measured-last_check<1.102:return true
	last_check=measured
	var pos:Vector3=walk.position
	var floor_ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.612,pos-Vector3.UP*.47,1)
	var contact:=space.intersect_ray(floor_ray)
	probe.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*.865)
	var found:=space.intersect_shape(probe,1)
	probes+=1
	var a:=T.address(pos)
	var floor_y:float=contact.position.y if not contact.is_empty() else -INF
	_peak_discrepancy=maxf(_peak_discrepancy,absf(floor_y-pos.y))
	log_rows.append("%s,%s,%d,%.5f,%.5f,%.5f,%.4f,%.5f,%d,%d,%d"%[path_name,polarity,probes,pos.x,pos.y,pos.z,measured,floor_y,found.size(),a.x,a.y])
	if not contact.is_empty() and absf(pos.y-floor_y)<.009 and found.is_empty():return true
	error_lines+=1
	if error_lines<12:
		var source:String="无"
		if not found.is_empty():
			var body:StaticBody3D=found[0].collider
			var part_name:String=body.shape_owner_get_owner(body.shape_find_owner(found[0].shape)).name
			source=str(body.name)+"/"+part_name
		print("接触异常 ",path_name," ",polarity," 位置 ",pos," 碰撞层高 ",floor_y," 物体 ",source)
	return false

func _pad(value:Vector2) -> void:
	if value.distance_squared_to(last_axis)<.00000091:return
	run.analog(JOY_AXIS_LEFT_X,value.x)
	run.analog(JOY_AXIS_LEFT_Y,value.y)
	last_axis=value

func _settle() -> void:
	_pad(Vector2.ZERO)
	for i in 10:
		var step:float=walk.advance(.05)
		measured+=step
		step_count+=1
		if step==0.:break
	_check_contact(true)

func _approach(end:Vector3,finish:=false) -> bool:
	var max_steps:=ceili(walk.position.distance_to(end)*5.26)+72
	var stalled:=0
	for j in max_steps:
		var gap:Vector2=T.xz(end-walk.position)
		var d:=gap.length()
		if d<(.126 if finish else .215):return true
		var max_speed:=9.04
		var pace:=minf(max_speed,sqrt(maxf(.0,46.*(d-.035))))
		if d<.881:pace=minf(pace,5.*d)
		var set_axis:=gap.normalized()*(.19+.81*pace/max_speed)
		_pad(set_axis)
		var moved:float=walk.advance(.05)
		measured+=moved
		step_count+=1
		if moved<.0002:stalled+=1
		else:stalled=0
		_check_contact()
		if stalled>8:break
	print("实走阻塞 ",path_name," ",polarity," 从 ",walk.position," 到 ",end," 剩余 ",walk.position.distance_to(end))
	for item in area.topology.obstacles:
		if walk.position.distance_to(item.at)<4.:print("  附近 ",item.key," ",item.at," ",item.size)
	return false

func _leg(path:Array[Vector3],count_unique:bool) -> bool:
	run.key(KEY_SHIFT,true)
	var start_m:=measured
	_check_contact(true)
	for i in range(1,path.size()):
		var before:=measured
		if not _approach(path[i],i==path.size()-1):
			_settle()
			run.key(KEY_SHIFT,false)
			return false
		# 仅计三支互不重叠的跨院外路。排除 47 米核心圈与所有倒走，逐段上限为该段实际三维长度。
		if count_unique and path[i-1].distance_to(T.BASE)>47. and path[i].distance_to(T.BASE)>47.:
			var bucket:="%s/%04d"%[path_name,i]
			if not ranges.has(bucket):
				var delta:=minf(measured-before,path[i].distance_to(path[i-1]))
				ranges[bucket]=delta
				unique_m+=delta
	_settle()
	run.key(KEY_SHIFT,false)
	var actual:=measured-start_m
	if count_unique:oneway+=actual
	else:returning+=actual
	print("手柄轴实走 ",path_name," · ",polarity," %.2f 米，落点 "%actual,walk.position,"，距目标 %.4f 米"%walk.position.distance_to(path[-1]))
	return run.expect(walk.position.distance_to(path[-1])<.291,path_name+" "+polarity+" 止点")

func gates() -> bool:
	for id in T.GATES:
		var path:Array[Vector3]=area.topology.gate_path(id)
		path_name=id
		polarity="去"
		if not run.expect(_leg(path,true),id+" 循灯走到口内"):return false
		var target:Vector3=T.GATES[id][0]
		var dir:Vector3=T.GATES[id][1]
		run.expect(area.nearby()=="gate"+id,id+" 终点提示可用")
		run.joy(JOY_BUTTON_A)
		run.expect(run.app.guide.route.size()==path.size(),id+" 标出回程")
		_pad(T.xz(dir))
		for k in 11:measured+=walk.advance(.05)
		_settle()
		var inward:float=(target-walk.position).dot(dir)
		run.expect(inward>=10.28 and inward<10.61,id+" 触及 10 米界绳后安全停住")
		print("界绳掉头 ",id,"，脚心距边 %.3f 米，返程导向点 %d"%[inward,run.app.guide.route.size()])
		polarity="回"
		path.reverse()
		if not run.expect(_leg(path,false),id+" 逆向回到入口"):return false
		run.app.guide.stop()
	run.expect(error_lines==0,"实走胶囊接触与 Jolt 射线逐点一致")
	run.expect(unique_m>=6000.,"排除核心圈、折返、重复段和超调后不低于六公里")
	print("里程汇总 · 去程 %.2f 米，返程 %.2f 米，去重确认 %.2f 米，独立段 %d，采样 %d，接触异常 %d，最大地面差 %.5f 米"%[oneway,returning,unique_m,ranges.size(),probes,error_lines,_peak_discrepancy])
	return error_lines==0 and unique_m>=6000.

func _simple(path:Array[Vector3],label:String) -> bool:
	path_name=label
	polarity="支线"
	run.key(KEY_SHIFT,true)
	for pt in path:
		if not _approach(pt,true):
			_settle()
			run.key(KEY_SHIFT,false)
			run.expect(false,label+" 未抵达")
			return false
	_settle()
	run.key(KEY_SHIFT,false)
	return run.expect(walk.position.distance_to(path[-1])<.266,label+" 终点")

func _points(first:String,second:String) -> Array[Vector3]:
	var trail:Dictionary=area.topology.passages[first][second]
	var result:Array[Vector3]=trail.pts.duplicate()
	if trail.from!=first:result.reverse()
	result.append(area.topology.pads[second].p)
	return result

func _visit(key:String) -> bool:
	var c:Vector3=area.topology.pads[key].p
	var p:=c+Vector3(-11.3,0,0)
	var path:Array[Vector3]=[p,p+Vector3.FORWARD*5.418,p+Vector3.FORWARD*8.9,p+Vector3.FORWARD*11.612]
	if not _simple(path,"入院"+key):return false
	var i:int=T.YARDS[key][3]-1
	var id:="bath%d"%i
	if not run.act(id):return false
	run.app.part.run_moment(.01666)
	run.expect(bool(int(area.kitchen.state.courts)&(1<<i)),id+" 院内功能")
	var under:Vector3=walk.position
	var ceiling:=space.intersect_ray(PhysicsRayQueryParameters3D.create(under+Vector3.UP*1.541,under+Vector3.UP*5.3,2))
	run.expect(not ceiling.is_empty() and (ceiling.position-under).y>2.41,key+" 真实门内屋檐净空")
	var corridor:=p+Vector3.FORWARD*10.111
	var near_note:=corridor+Vector3.RIGHT*4.78
	if not _simple([corridor,near_note,near_note+Vector3.FORWARD*1.65],"借阅"+key):return false
	if not run.act("story%d"%i):return false
	run.expect(bool(int(area.kitchen.state.stories)&(1<<i)),key+" 读到独立手札")
	if not _simple([near_note,corridor,path[2],path[1],p,c],"出院"+key):return false
	print("院落 ",T.YARDS[key][1],"，穿门、",T.YARDS[key][2],"、读《",T.STORY[i][0],"》并原门退出")
	return true

func courts() -> bool:
	var west:Array[Vector3]=[T.BASE+Vector3(0,0,1.78),T.BASE+Vector3(-16.12,0,1.78),T.BASE+Vector3(-16.12,0,-23)]
	var east:Array[Vector3]=[T.BASE+Vector3(15.5,0,-23),T.BASE+Vector3(15.5,0,0),T.BASE]
	var to_north:Array[Vector3]=[T.BASE+Vector3(-16.12,0,-39.897),T.BASE+Vector3(0,0,-39.897)]
	for k in _points("H","W1"):west.append(k)
	if not _simple(west,"西街出发"):return false
	if not _visit("W1"):return false
	if not _simple(_points("W1","W2"),"梅莲巷") or not _visit("W2"):return false
	if not _simple(_points("W2","W1"),"回梅烟"):return false
	if not _simple(_points("W1","E1"),"梁下听水"):return false
	if not _visit("E1") or not _simple(_points("E1","E2"),"赴桂露") or not _visit("E2"):return false
	if not _simple(_points("E2","E1"),"回松风"):return false
	if not _simple(_points("E1","SE"),"东灯径"):return false
	if not _view_story("SE",11):return false
	if not _simple(_points("SE","S1"),"回潮径") or not _visit("S1"):return false
	if not _simple(_points("S1","S2"),"归帆湾") or not _visit("S2"):return false
	if not _simple(_points("S2","S1"),"回归帆"):return false
	if not _simple(_points("S1","SW"),"盐香径") or not _view_story("SW",10):return false
	if not _simple(_points("SW","W1"),"西灯径"):return false
	var west_in:=_points("W1","H")
	west_in.pop_back()
	west_in.append(T.BASE+Vector3(-16.12,0,-23))
	west_in.append_array(to_north)
	west_in.append_array(_points("H","N"))
	if not _simple(west_in,"望鼎飞梁") or not _view_story("N",9):return false
	var north_in:=_points("N","H")
	north_in.pop_back()
	north_in.append(T.BASE+Vector3(0,0,-39.897))
	north_in.append(T.BASE+Vector3(15.5,0,-39.897))
	north_in.append_array(east)
	if not _simple(north_in,"上梁回宫"):return false
	var hub:Array[Vector3]=[]
	for off in [Vector3(0,0,1.85),Vector3(-9.73,0,1.85)]:
		hub.append(T.BASE+off)
	if not _simple(hub,"空出的席") or not run.act("story7"):return false
	var mid:Array[Vector3]=[]
	for off in [Vector3(-16.24,0,1.85),Vector3(-16.24,0,-29.),Vector3(-14.41,0,-31.93),Vector3(-5.431,0,-31.93),Vector3(-5.431,0,-30.793)]:
		mid.append(T.BASE+off)
	if not _simple(mid,"补过三遍的鼎耳") or not run.act("story6"):return false
	var far:Array[Vector3]=[]
	for off in [Vector3(-5.43,0,-38.952),Vector3(14.716,0,-38.952),Vector3(14.716,0,-4.942),Vector3(7.081,0,-4.942)]:
		far.append(T.BASE+off)
	if not _simple(far,"随身的碗") or not run.act("story8"):return false
	if not _simple([T.BASE+Vector3(6.991,0,1.784),T.BASE+Vector3(0,0,1.784),T.BASE],"手札回程"):return false
	run.expect(int(area.kitchen.state.courts)==63,"六个功能空间无前置条件")
	run.expect(int(area.kitchen.state.stories)==4095,"十二处叙事以实走输入全部读到")
	print("六院足迹掩码 ",area.kitchen.state.courts,"，手札掩码 ",area.kitchen.state.stories)
	run.expect(error_lines==0,"跨院回路无遮挡和失足")
	print("独立回路追加走动 %.2f 米，不计入三口去重。接触抽查累计 %d，异常 %d"%[measured-oneway-returning,probes,error_lines])
	return true

func _view_story(key:String,index:int) -> bool:
	var c:Vector3=area.topology.pads[key].p
	var path:Array[Vector3]=[c+Vector3(-9.721,0,0),c+Vector3(-9.721,0,-6.553)]
	if not _simple(path,"手札"+key) or not run.act("story%d"%index):return false
	if not _simple([path[0],c],"回望"+key):return false
	return true

func save_trace() -> void:
	var folder:="res://.guest39/39_traces"
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		run.expect(false,"实走证据目录不可写")
		return
	plot_path=folder.path_join("39_routes_"+run.channel+".csv")
	var f:=FileAccess.open(plot_path,FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_rows)+"\n")
		f.close()
		print("实走采样 ",plot_path)
	else:run.expect(false,"实走证据不可写")
