extends "22_runner.gd"

const Saves = preload("res://demo/22_saves.gd")
var store: Saves
var prior_meters := 0.0
var worst_slip := 0.0
var worst_foot := 0.0
var rider_frames := 0
var before_car := Vector2.ZERO

func trip(data: Array, why: String) -> void:
	await follow(PackedVector3Array(data),why,false,false)

func do_action(title: String, key := "") -> void:
	var tag := "22_bellarch/test_"+(title if key=="" else key)
	var p := controller.position
	var expected := {"捧起餐箱":"手提","挂好餐箱":"挂钩","解开锁钩":"手提","接过热饭":"手提","摆上共桌":"席间"}
	var revision := world.revision
	var success := world.act(title,p,tag)
	expect(success,title+" 实际提供 "+world.action(p)+" 位置 "+str(current()))
	expect(not world.act(title,p,tag),"重复事件 "+title)
	var count := world.region.find_children("22_唯一餐箱","Node3D",true,false).size()
	expect(world.holder==expected[title] and count==1 and world.revision==revision+1,"重复处理或餐箱归属异常 "+title)
	expect(world.lift.load_hit.disabled==(world.holder!="挂钩"),"锁钩实体碰撞未跟随 "+title)
	print("22_操作 ",title," 位置 ",current()," 箱 ",world.holder," 热 ",world.hot," 逻辑副本 ",count)

func ride_one() -> void:
	await idle_tick()
	var loc := current()
	var xy := Vector2(loc.x,loc.z)
	worst_slip = maxf(worst_slip,xy.distance_to(before_car))
	worst_foot = maxf(worst_foot,absf(loc.y-world.lift.center_y))
	rider_frames += 1
	if world.lift.center_y>24.0002 or world.lift.center_y< -12.0002:
		expect(false,"台越界")

func reach(slot: int, riding: bool) -> void:
	for i in 1350:
		if world.lift.dock()==slot and world.lift.prelude<=0:
			break
		if riding:
			await ride_one()
		else:
			await idle_tick()
	expect(world.lift.dock()==slot,"未到层 "+str(slot)+" "+str(world.lift.state())+" "+world.lift.brake_for)
	print("22_到层 ",slot," 脚 ",current()," 台 ",world.lift.center_y," 箱 ",world.box.position)

func reload_scene(title: String) -> void:
	var snapshot := world.snapshot()
	var ok := store.commit(snapshot)
	expect(ok,"存盘失败 "+store.problem)
	var recovered := store.recover()
	expect(not recovered.is_empty(),"无法重开隔离档 "+store.problem)
	if recovered.is_empty():
		stalled = true
		return
	var distance := controller.travel
	var checks_before := controller.recoveries
	var old_pos := controller.position
	var old_velocity := world.lift.speed
	var was := world.holder
	controller.free()
	world.free()
	await physics_frame
	world = Stage.instantiate()
	world.manual_step = true
	root.add_child(world)
	world.audio.mute(true)
	expect(world.restore(recovered),"重进失败 "+world.last_error)
	controller = Pilot.new()
	root.add_child(controller)
	controller.setup(world)
	controller.travel = distance
	controller.recoveries = checks_before
	expect(absf(world.lift.speed-old_velocity)<.0001,"重进惯性不连续")
	expect(controller.position.distance_to(old_pos)<.014,"重进脚点改变 "+str(controller.position-old_pos))
	expect(world.holder==was and world.region.find_children("22_唯一餐箱","Node3D",true,false).size()==1,"重进箱数错误")
	print("22_真卸载重实例 ",title," 档 ",store.picked," 速度 ",world.lift.speed," 脚点差米 ",controller.position.distance_to(old_pos)," 箱 ",world.holder)

func run_tests() -> void:
	name_of_test = "22_催饭到归铃"
	ticking = true
	store = Saves.new("test_ride_%d_%d"%[Time.get_unix_time_from_system(),OS.get_process_id()])
	expect(store.recover().is_empty(),"新档意外已有记录")
	var arrival := Route.access("D22_23")
	arrival[-1] = Vector3(84,0,0)
	await follow(arrival,"过听驳桥",false,false)
	if stalled: return
	await trip([Vector3(84,0,7),Vector3(94.725,0,7),Vector3(94.725,0,10),
		Vector3(94.725,-6,24.2),Vector3(94.725,-6,27.8),Vector3(94.725,-12,42),
		Vector3(94.725,-12,45),Vector3(84,-12,45),Vector3(68,-12,45),Vector3(68,-12,26),Vector3(69,-12,23.55)],"独走下行外梯到提食架")
	if stalled: return
	do_action("捧起餐箱")
	await trip([Vector3(69,-12,26),Vector3(76,-12,26)],"捧箱登台")
	if stalled: return
	do_action("挂好餐箱")
	do_action("解开锁钩")
	do_action("挂好餐箱","重挂")
	before_car = Vector2(current().x,current().z)
	expect(world.call_stop(3,controller.position),"载货启程失败")
	for i in 181:
		await ride_one()
	var up_speed := world.lift.speed
	expect(up_speed>1.9,"载货未上行")
	expect(world.call_stop(0,controller.position),"反转指令失败")
	await ride_one()
	expect(world.lift.speed>0 and world.lift.speed<up_speed,"突然反向未制动")
	print("22_请求反向 ",up_speed," 下一帧 ",world.lift.speed," 高 ",world.lift.center_y)
	for i in 22:
		await ride_one()
	expect(world.transfer(controller.position),"临停失败")
	await reach(1,true)
	if world.lift.dock()!=1: return
	await trip([Vector3(84,-6,26)],"半途下车经东侧栈板")
	if stalled: return
	expect(not controller.on_car,"未下车")
	await trip([Vector3(81.34,-6,26)],"从栈板呼台")
	expect(world.call_stop(1,controller.position),"空人送台失败")
	await reach(2,false)
	expect(world.transfer(controller.position),"半层召回失败")
	await reach(1,false)
	await trip([Vector3(76,-6,26)],"半途上车")
	if stalled: return
	before_car = Vector2(current().x,current().z)
	expect(world.call_stop(2,controller.position),"选热饭层")
	for i in 170:
		await ride_one()
	await reload_scene("运动中")
	if stalled: return
	await reach(4,true)
	for i in 78:
		await ride_one()
	expect(world.hot,"未完成加热")
	do_action("接过热饭")
	await trip([Vector3(68,12,26),Vector3(68,12,10),Vector3(76,12,10),Vector3(76,12,-1.8)],"入热饭廊")
	if stalled: return
	expect(world.closest_story(controller.position)==4,"未读到热饭廊")
	world.read_story(controller.position)
	await trip([Vector3(76,12,7),Vector3(84,12,7),Vector3(84,12,45),
		Vector3(97.275,12,45),Vector3(97.275,12,42),
		Vector3(97.275,6,27.8),Vector3(97.275,6,24.2),Vector3(97.275,0,10),Vector3(97.275,0,7),
		Vector3(84,0,7),Vector3(84,0,62),Vector3(64,0,62)],"手提热饭经独立外梯到南索")
	if stalled: return
	var south := PackedVector3Array()
	for i in 55:
		south.push_back(Vector3(64-i,Route.bridge_y(64-i),62))
	south.append_array(PackedVector3Array([Vector3(5,0,62),Vector3(5,0,0),Vector3(0,0,0),Vector3(0,0,-5.28),Vector3(-4.6,0,-5.28)]))
	await follow(south,"归驳桥返席",false,false)
	if stalled: return
	do_action("摆上共桌")
	expect(world.city.tableware.visible and world.seat_count==1,"未留下碗筷和席灯")
	await trip([Vector3(-4.6,0,2),Vector3(-7,0,3)],"归铃")
	if stalled: return
	expect(world.action(controller.position)=="归铃存退","返回点失效")
	await reload_scene("存退后")
	if stalled: return
	expect(world.holder=="席间" and world.seat_count==1 and world.city.tableware.visible,"席面未保留")
	expect(world.marks.has(4),"近景记忆丢失")
	expect(air_frames==0 and rider_frames>600,"未稳定完成乘台或离地")
	expect(not world.act("摆上共桌",controller.position,"22_bellarch/test_摆上共桌") and world.seat_count==1,"重进后重复交付")
	expect(worst_slip<.013 and worst_foot<.016,"轿厢相对位置漂移")
	print("22_乘台帧 ",rider_frames," 最大相对水平漂移米 ",worst_slip," 脚底相差峰值米 ",worst_foot," 席次 ",world.seat_count," 记忆 ",world.marks)
