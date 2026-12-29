extends RefCounted
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
const Store=preload("res://demo/28_store.gd")
var demo
var module
var errors:Array=[]
var checks:=0
var length:=0.
var actions:=[]
var saved:Dictionary

func check(result:bool,label:String) -> bool:
	checks+=1
	if not result:
		errors.append(label)
		printerr("28 旅程失败 · ",label)
	return result

func go(x:float,z:float) -> bool:
	var target:=Routes.local(x,z)
	var init:Vector3=demo.feet
	var aim:=Vector3(x-init.x,0,z+4096.-init.z)
	var n:=maxi(1,ceili(aim.length()/.131))
	demo.yaw=atan2(-aim.x,-aim.z)
	for i in n:
		var p:Vector3=demo.feet
		var d:Vector3=(target-p)/(n-i)
		d.y=0.
		var q:Vector3=module.walk(p,d,false)
		if Vector2(q.x-p.x-d.x,q.z-p.z-d.z).length()>.005:
			check(false,"从 %s 走到 %s 受阻于 %s 碰撞 %s"%( [init,target,p,module.contact.obstacle(p+d)] ))
			return false
		demo.feet=q
		module.set_focus(q)
		length+=p.distance_to(q)
	demo.safe_point=demo.feet
	demo._update_targets()
	return check(not module.blocked(demo.feet),"抵达点无可达层 "+str(demo.feet))

func press(id:String,phase:int) -> bool:
	var actual:String=demo.target.get("id","")
	if not check(actual==id,"候选目标 "+actual+" 应为 "+id+" 脚下 "+str(demo.feet)):return false
	demo.command("interact")
	actions.append(id)
	print("28 实物 ",id," → ",module.recipe.NAMES[module.recipe.phase],"   ",demo.notice)
	return check(module.recipe.phase==phase,"预期工序 "+str(phase)+" 实际 "+str(module.recipe.phase))

func run(app) -> void:
	demo=app
	module=demo.zone
	demo.set_physics_process(false)
	test_begin()
	print("28 入口实走 ",snappedf(length,.001)," 米，实物交互 ",actions.size()," 次，断言 ",checks,"，问题 ",errors.size())

func test_begin() -> void:
	check(demo.feet==Routes.START,"出生坐标")
	check(demo.store.folder.begins_with("res://.28_tests/"),"测试隔离")
	var missing:Dictionary=demo.store.load_best(module)
	check(not missing.ok and missing.missing,"缺档不清空场景")
	check(not module.use("28_oldoven_cart",demo.feet).ok,"远程材料领取被拒绝")
	if not go(0,-6.14) or not go(1.618,-6.14):return
	if not press("28_oldoven_cart",1):return
	var budget:Vector3i=module.frame.inventory()
	check(not module.use("28_oldoven_cart",demo.feet).ok and module.frame.inventory()==budget,"双重领料")
	if not go(-4.461,-9.427) or not go(-4.461,-14.31):return
	if not press("28_oldoven_site_0",1):return
	if not check(demo.builder.active,"晒场弹出图样"):return
	for kind in [0,2,14,18]:
		var preview:Dictionary=demo.builder.plan
		if not check(preview.ok and preview.record.kind==kind,"四步落件 "+str(kind)+"  "+preview.get("message","")):return
		demo.command("interact")
		check(not module.build_plan(preview,demo.feet).ok,"重复请求不落件 "+str(kind))
	check(not demo.builder.active,"建成自动收起")
	var oven:Dictionary=module.frame.ready_oven()
	if not check(not oven.is_empty(),"落地的第一座炉"):return
	print("28 烤房实体 ",module.frame.records.size()," 件，首炉 ",oven.at," 余料 ",module.frame.inventory())
	var oven_id:="28_oldoven_frame_"+str(oven.uid)
	if not go(-4.461,-12.54):return
	if not press("28_oldoven_mill",2):return
	check(module.village.dust.emitting and module.village.dust.position.distance_to(module.sites["28_oldoven_mill"].position)<1.31,"粉尘应在磨盘")
	check(module.village.dust.lifetime<=.4 and module.village.dust.lifetime>=.2,"粉尘寿命")
	module.advance(2.58)
	check(not module.village.dust.emitting,"磨停粉散")
	if not go(-4.461,-17.734) or not press("28_oldoven_knead",3):return
	check(module.village.kneaded.visible,"揉好的面坯出现")
	module.advance(.47)
	if not go(-4.461,-22.61) or not press("28_oldoven_proof",4):return
	module.advance(6.625)
	var waiting:float=module.recipe.time_left
	check(not module.use("28_oldoven_proof",demo.feet).ok,"重复醒发不重置")
	check(demo.write_game(),"实际写入醒面存档")
	module.advance(12.0)
	check(module.recipe.phase==5,"发酵到时")
	check(demo.read_game() and module.recipe.phase==4 and absf(module.recipe.time_left-waiting)<.00002,"重进还原醒发进度")
	module.advance(waiting+.138)
	check(module.village.risen.visible,"醒成实物")
	if not go(-4.461,-17.734) or not press("28_oldoven_knead",6):return
	module.advance(.46)
	check(module.village.cut.visible,"刀口模型")
	if not go(-6.91,-17.7) or not go(-6.91,-10.874) or not go(-10.429,-10.874) or not go(-10.429,-13.21):return
	if not press(oven_id,7):return
	check(not module.salvage(oven.uid,demo.feet).ok,"带火拆炉")
	check(not module.salvage(3,demo.feet).ok,"带火拆顶")
	module.advance(3.82)
	check(demo.write_game(),"炉中存档")
	var old:Dictionary=module.snapshot()
	var corrupt:Dictionary=old.duplicate(true)
	corrupt.bake.erase("time_left")
	module.restore(corrupt)
	var diagnosis:String=module.last_restore_error
	print("28 注错存档 · ",diagnosis)
	check(diagnosis.contains("state.bake.time_left") and module.snapshot()==old,"缺字段定位且保留原状态")
	var disk:Dictionary=demo.store.append_generation({"slot":Store.FORMAT,"district":corrupt,"feet":[demo.feet.x,demo.feet.y,demo.feet.z],"look":[0.,0.]})
	check(disk.ok,"写入仅供测试的缺字段档")
	check(demo.read_game() and not demo.store.diagnostics.is_empty() and demo.store.diagnostics[0].contains("bake.time_left"),"坏档找到上一代")
	print("28 磁盘回退 · ",demo.store.diagnostics," → ",demo.store.last_name)
	check(module.recipe.phase==7 and module.recipe.oven==oven.uid and absf(module.recipe.time_left-14.18)<.002,"炉火、序号和计时恢复")
	module.advance(module.recipe.time_left+.137)
	check(module.recipe.phase==8 and module.construct.stage_ovens[oven.uid][1].visible,"炉中成品可见")
	if not press(oven_id,9):return
	check(demo.carrier.visible and demo.carrier.get_child(2).visible,"带两份成品")
	if not go(-10.429,-10.873) or not go(-5.875,-8.946) or not go(9.,-8.946) or not go(9.,-13.683):return
	if not press("28_oldoven_room_0",10):return
	check(module.recipe.served==1 and module.village.served.visible and module.village.heat.visible,"长桌添席与邻灶起火")
	check(not module.use("28_oldoven_room_0",demo.feet).ok and module.recipe.served==1,"重复送达防双结")
	check(demo.carrier.visible and not demo.carrier.get_child(2).visible,"只带回余饼")
	if not go(9.,-8.946) or not go(0.,-8.946) or not go(0.,8.):return
	if not press("28_oldoven_return",11):return
	check(demo.menu=="end" and module.village.returned.visible,"归门可结束，余饼落盘")
	saved=module.snapshot().duplicate(true)
	demo.command("finish")
	check(demo._safe_close,"实际经过保存退出分支")
	demo.command("continue")
	check(demo.read_game() and module.recipe.homecoming and module.recipe.served==1 and module.frame.records.size()==4,"完整存退重进")
	check(module.village.returned.visible and module.village.heat.visible,"分食后环境恢复")
	check(module.frame.inventory()==budget-Frame.COST[0]-Frame.COST[2]-Frame.COST[14]-Frame.COST[18],"最终材料守恒")
	check(is_equal_approx(demo.feet.z,4104.) and not module.blocked(demo.feet),"归门脚下无阻塞")
	demo._camera(.017,true)
	check(demo.cam.transform.is_finite(),"重进后相机")
