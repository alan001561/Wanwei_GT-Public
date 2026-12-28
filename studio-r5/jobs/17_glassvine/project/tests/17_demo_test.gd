extends SceneTree

# 只用独立主场景、游戏输入和固定 60 Hz 物理步。重进时释放整棵演示场景。
# 路线上不改位置、不直接调酿造命令、不打开边界，不使用普通试玩存档。
const PACK=preload("res://demo/17_guest.tscn")
const O:=Vector3(-4096,-228,-4096)
const DT:=1./60.
var game
var slot:=""
var checks:=0
var failures:Array=[]
var checkpoints:Array=[]
var distance:=0.
var ticks:=0
var restarts:=0
var out:Dictionary={}
var peak_floor_error:=0.
var largest_turn:=0.
var shortest_arm:=99.
var tallest_arm:=0.
var hints_checked:=0
var reader
var audio_calls:Dictionary={}
var base_buses:=0
var all_events:=0
var serial_tick:=0
var action_counts:Dictionary={}
var milestones:Array=[]
var last_gate:=""

func _initialize() -> void:
	_run.call_deferred()

func require17(cond:bool,message:String) -> bool:
	checks+=1
	if not cond:
		failures.append(message)
		if failures.size()<26:printerr("失败 ",message)
	return cond

func inputs(event:InputEvent) -> void:
	root.push_input(event,true)
	all_events+=1

func key(code:Key,down:bool,repeat:=false) -> void:
	var e:=InputEventKey.new()
	e.pressed=down
	e.physical_keycode=code
	e.keycode=code
	e.echo=repeat
	inputs(e)

func tap(code:Key) -> void:
	key(code,true)
	key(code,false)

func mouse(dx:float,dy:=0.) -> void:
	var drag:=InputEventMouseButton.new()
	drag.button_index=MOUSE_BUTTON_RIGHT
	drag.pressed=true
	inputs(drag)
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(dx,dy)
	inputs(motion)
	drag.pressed=false
	inputs(drag)

func pointer(i:int,p:Vector2,pressed:bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=i
	event.position=p
	event.pressed=pressed
	inputs(event)

func slide(i:int,p:Vector2,delta:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=i
	event.position=p
	event.relative=delta
	inputs(event)

func axis(control:JoyAxis,v:float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=control
	e.axis_value=v
	inputs(e)

func step(count:int) -> void:
	for j in count:
		var before:Vector3=game.traveller.position
		game._tick(DT)
		ticks+=1
		var p:Vector3=game.traveller.position
		var d:float=game.district.floor_height(p)
		var planar:=Vector2(p.x-before.x,p.z-before.z).length()
		distance+=planar
		peak_floor_error=maxf(peak_floor_error,absf(d-p.y))
		shortest_arm=minf(shortest_arm,game.spring)
		tallest_arm=maxf(tallest_arm,game.spring)
		if absf(p.y-before.y)>.1 or planar>.14 or not is_finite(d) or absf(d-p.y)>.002:
			require17(false,"步行不连续 %s → %s 地面 %.4f"%[before,p,d])
		if ticks%30==0:
			require17(game.lens.position.is_finite() and game.spring>=game.NEAR_LIMIT and game.spring<=6.1,"相机范围")
			require17(not game.district.blocked(p),"脚下无障碍 "+str(p))
			require17(not game.goal.is_empty() and game.goal.at.is_finite() and not game.hud.state.goal.is_empty(),"路引有目标")
			hints_checked+=1

func spot() -> Vector2:
	var p:Vector3=game.traveller.position-O
	return Vector2(p.x,p.z)

func mark(title:String) -> void:
	var p:Vector3=game.traveller.position-O
	var s:Dictionary=game.district.brew.s
	var id:String=game.current.get("id","")
	var row:Dictionary={"label":title,"site":[p.x,p.y,p.z],"near":id,"stage":s.stage,"grade":s.grade,
		"servings":s.served,"test_second":ticks*DT,"distance_m":distance,"goal":game.hud.state.goal}
	milestones.append(row)
	print("节点 ",title,"　位置 ",p,"　",s.stage,"　长案 ",s.served," 杯　行走 %.2f 米"%distance)

func face(target:Vector2) -> void:
	var diff:=target-spot()
	if diff.length()<.01:return
	var angle:=atan2(-diff.x,-diff.y)
	mouse(wrapf(float(game.yaw)-angle,-PI,PI)/.0041)

func go(x:float,z:float,name17:String) -> bool:
	var target:=Vector2(x,z)
	var start:=spot()
	var remaining:=target.distance_to(start)
	var attempts:=0
	while remaining>.35 and attempts<3:
		face(target)
		key(KEY_W,true)
		var limit:=ceili(remaining/.065)+58
		for k in limit:
			var speed:float=game.speed.length()
			if remaining<=maxf(.086,speed*speed/47.):break
			step(1)
			var current:=spot().distance_to(target)
			if k>20 and current>remaining+.012:break
			if k>1 and absf(current-remaining)<.00002:break
			remaining=current
		key(KEY_W,false)
		step(14)
		remaining=spot().distance_to(target)
		attempts+=1
	checkpoints.append([name17,start.x,start.y,spot().x,spot().y,ticks])
	return require17(remaining<.4,"%s 无法步行到达 实际 %s 目标 %s 触及 %s"%[name17,spot(),target,game.district.walk.last_hit])

func use(id:String,expected:String) -> bool:
	var actual:String=game.current.get("id","")
	if not require17(actual=="17_glassvine/"+id,"交互对象 "+id+" 当前 "+actual):return false
	var seq:int=game.district.brew.s.serial
	key(KEY_E,true)
	key(KEY_E,true,true)
	key(KEY_E,true)
	key(KEY_E,false)
	step(1)
	action_counts[id]=action_counts.get(id,0)+1
	require17(game.district.brew.s.serial==seq+1,"按住与回声只结算一次 "+id)
	return require17(game.district.brew.s.stage==expected,"%s 期望 %s 实际 %s"%[id,expected,game.district.brew.s.stage])

func _unmount() -> void:
	for id in game.audio17.routes:
		audio_calls[id]=int(audio_calls.get(id,0))+int(game.audio17.routes[id])
	game.queue_free()
	await process_frame
	await process_frame
	require17(AudioServer.bus_count==base_buses,"退出释放三条声路")

func boot(renew:=false) -> bool:
	if renew:
		restarts+=1
		await _unmount()
	game=PACK.instantiate()
	if not require17(game.get("test_slot")!=null,"主场景控制脚本存在"):
		game.free()
		return false
	game.test_slot=slot
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	if not require17(game.loaded and game.probe and game.storage.slot==slot,"独立入口完成准备"):return false
	require17(game.district.prepared and game.district.get_node("Spawn").position==O,"原点与出生")
	require17(game.lens.current and game.sky.environment!=null,"演示层镜头和环境")
	require17(game.audio17.silent_driver and game.audio17.streams.size()==13 and AudioServer.bus_count==base_buses+3,"无窗口音频资源分路")
	require17(game.hud.font_ok,"中文字形可用")
	require17(game.traveller.get_child_count()==0 and not is_instance_valid(game.actor),"缺角色时只保留接入口")
	require17(game.storage._file(0).begins_with("res://isolated_17/17_route_check_"),"隔离路径")
	return true

func controls() -> void:
	tap(KEY_L)
	tap(KEY_N)
	tap(KEY_M)
	step(1)
	require17(game.district.low and game.district.night==1 and game.audio17.muted and not game.get_node("Key").shadow_enabled,"夜色、静音与低配生效")
	for title in game.audio17.CHANNELS:
		require17(AudioServer.is_bus_mute(AudioServer.get_bus_index(title)),"静音 "+title)
	tap(KEY_M)
	tap(KEY_L)
	tap(KEY_N)
	tap(KEY_H)
	require17(game.hud.hide_hud,"收起路引")
	tap(KEY_H)
	for n in 8:
		tap(KEY_TAB)
		require17(game.guide.chosen==(n+1)%8,"八个路引目标")
		serial_tick=game.district.brew.s.serial
		tap(KEY_R)
		require17(game.district.brew.s.serial==serial_tick,"朝向路引不结算")
	axis(JOY_AXIS_LEFT_X,.068)
	require17(game.input_gamepad==Vector2.ZERO,"手柄漂移死区")
	axis(JOY_AXIS_LEFT_X,.77)
	axis(JOY_AXIS_RIGHT_X,.73)
	step(9)
	require17(game.input_gamepad.x>.55 and game.input_eye.x>.33,"手柄双摇杆")
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_RIGHT_X,0.)
	pointer(7,Vector2(140,560),true)
	pointer(9,Vector2(1080,462),true)
	slide(7,Vector2(140,488),Vector2(0,-72))
	slide(9,Vector2(1022,446),Vector2(-58,-16))
	step(8)
	require17(game.touch_move==7 and game.touch_eye==9 and game.touch_dir.y<-.8,"独立双指")
	pointer(7,Vector2(140,488),false)
	require17(game.touch_dir==Vector2.ZERO and game.touch_eye==9,"单指释放保留视角")
	pointer(9,Vector2(1022,446),false)
	key(KEY_W,true)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var when_lost:=spot()
	step(18)
	require17(game.paused and game.input_keys.is_empty() and game.touch_move==-1 and game.touch_eye==-1 and spot()==when_lost,"失焦清输入且暂停")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	tap(KEY_ESCAPE)
	require17(not game.paused,"恢复焦点后手动继续")
	game.hud.touch=false
	go(0.,0.,"演示输入回正")

func route_fresh() -> bool:
	if not go(-1.24,-12.,"第一架"):return false
	if not use("vine_01","fruit"):return false
	require17(game.district.brew.s.grade==1 and not game.district.span.fruit[0].visible,"半熟与空梗")
	mark("剪下一串霞转")
	tap(KEY_F5)
	var p:Vector3=game.traveller.position
	if not await boot(true):return false
	require17(game.district.brew.s.grade==1 and game.district.brew.s.batch==1 and p.distance_to(game.traveller.position)<.25 and not game.district.span.fruit[0].visible,"整场景重进保留果和位置")
	if not go(0.,-20.3,"荷重桥正中"):return false
	var empty:float=game.traveller.position.y
	step(72)
	require17(absf(game.district.floor_height(game.traveller.position)-game.traveller.position.y)<.0001,"停步时脚跟随桥")
	var turn_y:float=game.traveller.position.y
	for i in 26:
		mouse(PI/(.0041*13.))
		step(1)
		largest_turn=maxf(largest_turn,absf(turn_y-game.traveller.position.y))
		turn_y=game.traveller.position.y
	require17(largest_turn<.031 and turn_y<empty+.04,"桥上转身高差")
	if not go(0.,-66.4,"过双峡"):return false
	if not go(-17.65,-69.,"压坊门前"):return false
	if not go(-16.25,-79.41,"琥日木榨"):return false
	mark("从南门走进压坊")
	if not use("press_0","pressing"):return false
	step(49)
	var elapsed:float=game.district.brew.s.elapsed
	tap(KEY_ESCAPE)
	step(120)
	require17(game.paused and game.district.brew.s.elapsed==elapsed,"暂停不推进压榨")
	tap(KEY_ESCAPE)
	tap(KEY_F5)
	if not await boot(true):return false
	require17(game.district.brew.s.stage=="pressing" and absf(game.district.brew.s.elapsed-elapsed)<.00001,"压榨中重进")
	mark("压盘中途保存后继续")
	step(130)
	require17(game.district.brew.s.stage=="juice" and game.district.craft.presses[0].juice.visible,"新汁出现")
	if not use("press_0","fresh"):return false
	tap(KEY_Q)
	require17(game.district.brew.s.spice==1,"调整成岩蜜")
	if not go(-18.,-69.,"出压坊"):return false
	if not go(0.,-65.,"北岸回程"):return false
	if not go(0.,-4.08,"带回饮子"):return false
	if not go(-6.18,-2.138,"长案前"):return false
	if not use("feast","serving"):return false
	step(38)
	tap(KEY_F5)
	if not await boot(true):return false
	step(61)
	require17(game.district.brew.s.served==1 and game.district.craft.cups[0].visible and game.district.craft.banners.visible,"分杯中途重进只结算一杯")
	require17(game.district.brew.s.cups==[10] and game.district.brew.s.picked[0]>0.,"霞转岩蜜鲜饮与空梗保留")
	mark("长案添第一杯")
	return true

func route_vinegar() -> bool:
	if not go(0.,-4.,"重新上桥"):return false
	if not go(1.13,-12.,"第二架"):return false
	if not use("vine_02","fruit"):return false
	if not go(0.,-66.,"东边酿楼"):return false
	if not go(17.82,-69.1,"月返门前"):return false
	if not go(16.3,-79.36,"月返木榨"):return false
	if not use("press_1","pressing"):return false
	step(175)
	if not go(22.7,-79.6,"避开承重柱"):return false
	if not go(22.9,-88.04,"泉眼瓮房"):return false
	if not use("vat_2","sealing"):return false
	step(96)
	tap(KEY_F5)
	if not await boot(true):return false
	require17(game.district.brew.s.stage=="sealing" and game.district.craft.jars[2].lid.visible,"封坛中途恢复")
	step(158)
	var age:float=game.district.brew.s.age
	tap(KEY_F5)
	for i in 3:tap(KEY_F9)
	require17(game.district.brew.s.age==age and game.district.brew.s.stage=="rest","连续读档不催熟")
	tap(KEY_ESCAPE)
	step(75)
	require17(game.district.brew.s.age==age,"暂停不增加窖龄")
	tap(KEY_ESCAPE)
	mark("泉眼瓮房封坛")
	var limit:=4000
	while game.district.brew.s.stage=="rest" and limit>0:
		step(10)
		limit-=10
	if not require17(game.district.brew.s.stage=="ready","等待实游窖温积分成熟"):return false
	mark("达到开坛条件")
	if not use("vat_2","vinegar"):return false
	if not go(22.9,-75.7,"绕开压机"):return false
	if not go(18.,-73.42,"南门里面"):return false
	if not go(18.,-68.3,"酿楼外"):return false
	if not go(0.,-65.2,"北岸"):return false
	if not go(0.,-4.11,"醋回桥"):return false
	if not go(-6.18,-2.1,"长案再分杯"):return false
	if not use("feast","serving"):return false
	step(97)
	require17(game.district.brew.s.served==2 and game.district.brew.s.cups==[10,19],"两种成品各一杯")
	mark("熟果醋回到长案")
	return true

func close_trip() -> bool:
	if not go(0.,7.,"归途石"):return false
	if not use("return","empty"):return false
	require17(game.ended and game.paused,"归途石存退")
	mark("归途石存好")
	if not await boot(true):return false
	require17(game.district.brew.s.served==2 and spot().distance_to(Vector2(0,7))<.42,"归途石重进并保留两杯")
	require17(game.district.craft.cups[0].visible and game.district.craft.cups[1].visible and not game.district.craft.cups[2].visible,"杯数视觉恢复")
	tap(KEY_F5)
	var path:String=game.storage._file(game.storage.generation%2)
	if not require17(path.begins_with("res://isolated_17/17_route_check_"),"故障仅限本次独立探针"):return false
	var payload:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	payload.snapshot.cellar.erase("grade")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(payload,"",true,true))
	f.close()
	if not await boot(true):return false
	require17(game.storage.recovered and game.storage.info.contains("cellar.grade") and game.district.brew.s.served==2,"新槽缺熟度恢复")
	print("故障恢复 ",game.storage.info.replace(slot,"独立探针"))
	out["save_diagnostic"]=game.storage.info.replace(slot,"独立探针")
	tap(KEY_F5)
	tap(KEY_F9)
	require17(not game.storage.recovered and game.district.brew.s.served==2,"保存后修复故障槽")
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	require17(game.ended,"暂停菜单存退")
	return true

func _run() -> void:
	var start:=Time.get_ticks_msec()
	base_buses=AudioServer.bus_count
	slot="17_route_check_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	if not await boot():
		quit(1)
		return
	require17(game.storage.generation==0 and spot()==Vector2.ZERO,"缺档从指定出生点开始")
	mark("出生")
	controls()
	var ok:bool=await route_fresh()
	if ok:ok=await route_vinegar()
	if ok:ok=await close_trip()
	require17(ok,"桥头往返首圈")
	await _unmount()
	for k in ["snip","stone","plank","crank","pour","seal","pat","pop","shared","taste"]:
		require17(audio_calls.get(k,0)>0,"动作声路 "+k)
	out.merge({"engine":Engine.get_version_info().string,"mode":"headless","step_seconds":DT,"assertions":checks,
		"failures":failures,"input_events":all_events,"action_counts":action_counts,"audio_routes":audio_calls,
		"fixed_ticks":ticks,"actual_planar_m":distance,"scene_restarts":restarts,"max_foot_gap":peak_floor_error,
		"max_turn_step_m":largest_turn,"spring_m":[shortest_arm,tallest_arm],"guide_checks":hints_checked,
		"ms":Time.get_ticks_msec()-start,"static_peak":OS.get_static_memory_peak_usage(),"nodes":milestones,"waypoints":checkpoints})
	var file:=FileAccess.open("res://isolated_17/17_loop_report.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(out,"\t",true,true)+"\n")
		file.close()
	else:require17(false,"写入本次隔离报告")
	print("输入事件 ",all_events,"　物理步 ",ticks,"　整场重进 ",restarts,"　累计行走 %.3f 米　脚底最大误差 %.7f 米"%[distance,peak_floor_error])
	print("独立首圈 ",checks," 项断言　失败 ",failures.size(),"　耗时 ",out.ms," 毫秒")
	if failures.is_empty():print("17_LOOP_OK")
	quit(0 if failures.is_empty() else 1)
