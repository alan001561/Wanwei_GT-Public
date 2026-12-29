extends "45_pilot.gd"
## 不使用通行测试的转向控制器。只按下 H、W、奔跑，实测收速、转弯、停站及原路导回。
var came:={}
var drift:=0.
var changes:=0
var expected_rescues:=0
var kitchens:={}
var cooked:=0

func mouse(code:int,p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=code as MouseButton
		e.position=tree.root.get_final_transform()*p
		e.pressed=down
		post(e)

func menus():
	mark="切图清键"
	key(KEY_H,true)
	key(KEY_W,true)
	joy_axis(JOY_AXIS_RIGHT_X,.68)
	tap(KEY_J)
	check(guest.map_open and guest.controls.is_empty() and guest.axes.is_empty() and not guest.auto_bearing,"开图后仍在转向")
	var p:Vector3=here()
	mouse(MOUSE_BUTTON_WHEEL_UP,Vector2(703,362))
	check(guest.map_zoom==1,"滚轮放大")
	mouse(MOUSE_BUTTON_WHEEL_DOWN,Vector2(703,362))
	check(guest.map_zoom==0,"滚轮缩小")
	var h=guest.hud
	var size:Vector2=h.size
	for k in guest.compass.DEST.size():
		var pos:=Vector2(114,74.+(k+.5)*((size.y-167.)/15.))
		mouse(MOUSE_BUTTON_LEFT,pos)
		check(guest.compass.choice==k,"地图点击 "+str(k))
		check(h.map_hit(pos)==k,"标签焦点 "+str(k))
	await wait(6)
	check(p.distance_to(here())<.02,"舆图内误行走")
	key(KEY_H,false)
	key(KEY_W,false)
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(guest.hud.pad and guest.compass.choice==0,"手柄循环到跟随菜品")
	pad(JOY_BUTTON_A)
	check(not guest.map_open and guest.compass.goal()=="A_board","手柄确定选路")
	touch_at(7,h.control_center("sheet"),true)
	touch_at(5,h.control_center("move")+Vector2(0,-74),true)
	touch("map")
	check(guest.map_open and guest.finger_move<0 and not guest.auto_bearing and guest.lamp_finger<0,"触屏切图清指")
	touch_at(7,h.control_center("sheet"),false)
	touch_at(5,h.control_center("move"),false)
	tap(KEY_ESCAPE)
	tap(KEY_TAB)
	key(KEY_W,true)
	joy_axis(JOY_AXIS_LEFT_X,1.)
	await wait(4)
	key(KEY_W,false)
	tap(KEY_ESCAPE)
	check(guest.controls.is_empty() and guest.axes.is_empty() and not guest.hud.help,"说明页吞键")
	key(KEY_H,true)
	joy_axis(JOY_AXIS_LEFT_Y,-.83)
	guest.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(guest.axes.is_empty() and not guest.auto_bearing,"失焦仍在循灯")
	key(KEY_H,false)
	print("45_FOCUS | 鼠标滚轮与 15 项点选、手柄焦点、双指循灯切图、说明页与应用失焦")

func preferences():
	mark="行程偏好"
	tap(KEY_TAB)
	tap(KEY_LEFT)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_LEFT)
	var rect:Rect2=guest.hud.option_rect(2)
	mouse(MOUSE_BUTTON_LEFT,rect.get_center()-Vector2(122,0))
	var hit:Vector2=guest.hud.option_rect(3).get_center()+Vector2(128,0)
	touch_at(2,hit,true)
	touch_at(2,hit,false)
	check(guest.hud.contrast and guest.hud.pref_index==3,"衬底没有开启")
	for k in guest.sound.LANES:
		check(is_equal_approx(guest.sound.volume[k],.9),"分路调整 "+k)
	for i in 11:
		tap(KEY_UP if i==0 else KEY_LEFT)
	check(guest.sound.volume.music==0.,"乐句静音")
	tap(KEY_RIGHT)
	tap(KEY_ESCAPE)
	tap(KEY_M)
	tap(KEY_V)
	tap(KEY_J)
	tap(KEY_F)
	tap(KEY_R)
	tap(KEY_E)
	tap(KEY_F5)
	var data:Dictionary=guest.slots.read(mod)
	check(not data.is_empty() and data.has("options"),"未保存行程偏好")
	if failed:return
	for key0 in ["room","muted","tilt","choice","zoom","story"]:
		var wrong:=data.duplicate(true)
		wrong.options[key0]=99
		check(guest.slots.validate(wrong,mod).contains("options."),"偏好反例 "+key0)
	var legacy:Dictionary=mod.snapshot()
	legacy.schema=1
	legacy.banquet=false
	var saved:Dictionary=mod.snapshot()
	mod.restore(legacy)
	check("banquet" in mod.last_issue and saved==mod.snapshot(),"旧档混入错误新字段")
	mod.restore(saved)
	tap(KEY_M)
	tap(KEY_V)
	tap(KEY_HOME)
	tap(KEY_TAB)
	tap(KEY_DOWN)
	tap(KEY_LEFT)
	tap(KEY_TAB)
	tap(KEY_F9)
	await wait(4)
	check(guest.sound.muted and guest.hud.contrast and guest.reverse_light and guest.map_zoom==1 and
			guest.compass.story==0 and is_equal_approx(guest.sound.volume.music,.1),"行程偏好重载")
	tap(KEY_M)
	tap(KEY_V)
	tap(KEY_J)
	tap(KEY_RIGHT)
	tap(KEY_LEFT)
	tap(KEY_E)
	for name in guest.sound.LANES:
		check(guest.sound.volume[name]>0.,"音轨未恢复")
	check(guest.sound.level_at(Vector3(-216,-8,-211))>guest.sound.level_at(Vector3.ZERO)+.45,
		"近水时水声没有增大")
	print("45_OPTIONS | 环境、动作、乐句、文字衬底、舆图目的地、逆光、静音随档恢复 | 6 项偏好反例及旧版字段混入均拒绝")

func select_goal(n:int):
	if failed:return
	tap(KEY_J)
	var steps:int=posmod(n-guest.compass.choice,guest.compass.DEST.size())
	for j in steps:
		tap(KEY_RIGHT)
	tap(KEY_E)
	check(guest.compass.choice==n and not guest.map_open,"键盘选路 "+str(n))

func bearing(down:bool,mode:int):
	if mode==1:
		joy_button(JOY_BUTTON_LEFT_STICK,down)
		joy_button(JOY_BUTTON_RIGHT_SHOULDER,down)
		joy_axis(JOY_AXIS_LEFT_Y,-1. if down else 0.)
	elif mode==2:
		touch_at(2,guest.hud.control_center("sheet"),down)
		touch_at(4,guest.hud.control_center("move")-Vector2(0,80),down)
	else:
		key(KEY_SHIFT,down)
		key(KEY_H,down)
		key(KEY_W,down)

func ride(id:String,mode:=0):
	if failed:return
	mark="循灯 "+id
	check(guest.compass.goal()==id,"目标不符 "+guest.compass.goal())
	var dest:Vector3=mod.routes.coords[id]
	var previous:=here()
	bearing(true,mode)
	var left_ticks:=ceili(float(guest.compass.remaining)*16.)+96
	var previous_cursor:int=guest.compass.cursor
	var still:=0
	var captured:PackedVector3Array=[]
	var begin:float=guest.travel
	while left_ticks>0 and not failed:
		await tree.physics_frame
		ticks+=1
		route_ticks+=1
		var p:=here()
		if guest.compass.cursor!=previous_cursor:
			changes+=1
			previous_cursor=guest.compass.cursor
		var step:=p.distance_to(previous)
		worst_step=maxf(worst_step,step)
		highest_gap=maxf(highest_gap,absf(guest.walker.position.y-mod.floor_height(guest.walker.position)))
		if step>.42 or highest_gap>.18 or guest.rescues!=expected_rescues:
			check(false,"失足或跳步 "+str(p))
		if p.distance_to(dest)<.24 or not captured.is_empty():
			captured.append(p)
			if captured.size()>=13:
				break
		still=still+1 if step<.0003 and captured.is_empty() else 0
		if still>16:
			check(false,"滞留 "+str(p)+" 指向 "+str(guest.compass.next)+" 还差 %.2f 米"%guest.compass.remaining)
		previous=p
		left_ticks-=1
	bearing(false,mode)
	await wait(5)
	if failed:return
	var final_error:=here().distance_to(dest)
	var hold:=0.
	for p in captured:
		hold=maxf(hold,p.distance_to(dest))
	drift=maxf(drift,hold)
	check(captured.size()==13 and hold<=.272 and final_error<.22 and not mod.blocked(guest.walker.position),
		"到站过冲或落点不符，实到 %s 目标 %s 长按漂移 %.3f 米"%[here(),dest,hold])
	check(not guest.auto_bearing and guest.finger_move==-1,"松开后未停")
	came[id]=true
	if not "_" in id or "_turn" in id or "_rest" in id:
		print("45_GUIDE | ",id," | ",["键盘","手柄","触控"][mode]," | 行进 %.1f 米，到站差 %.3f 米"%[guest.travel-begin,final_error])

func finish_table(k:int):
	if failed:return
	var tag:String="ABCDEF"[k]
	for dish in range(k*4,k*4+4):
		if service.is_seated(dish):continue
		tap(KEY_1+dish%4)
		check(service.index==dish and service.stage==0,"循灯院内换菜 "+str(dish))
		for act in 4:
			if failed:return
			var station:String=["board","hearth","plate","plate"][act]
			if act!=3:
				await ride(tag+"_"+station,(dish+act)%3)
			if failed:return
			check(guest.current_point==station,"到站无法动手 "+station)
			tap(KEY_E)
			await wait([21,39,30,4][act])
			check(service.stage==act+1,"未完成 "+station+" 的操作，实际阶段 "+str(service.stage))
		if failed:return
		await ride("table_"+str(dish),dish%3)
		tap(KEY_E)
		check(service.is_seated(dish) and service.served(),"长按循灯送错席 "+str(dish))
		cooked+=1
	if failed:return
	kitchens[tag]=true
	print("45_AUTO_STOPS | ",tag," 灶循灯分送完成，累计 ",service.banquet.size()," 席")

func edge_case(n:int):
	if failed:return
	select_goal(n)
	var id:String=guest.compass.DEST[n].trim_suffix("_turn")
	await ride(id+"_turn")
	if failed:return
	check(guest.current_point==id and not mod.gate_open[id],"端屏没有闭合")
	tap(KEY_E)
	await wait(3)
	check(guest.local_gate==id and mod.gate_open[id],"未开屏")
	# 只持续前行到边外，不写位置、视角或回退计数。真实越界保护应吞掉这次前进键。
	key(KEY_W,true)
	var budget:=118
	while guest.rescues==expected_rescues and budget:
		await wait(1)
		budget-=1
	expected_rescues+=1
	var edge:Vector3=guest.walker.position
	var dist:=edge.distance_to(mod.get_node(id).position)
	check(budget>0 and guest.rescues==expected_rescues and not guest.controls.has(KEY_W) and
			dist<.39 and not mod.blocked(edge) and edge.distance_to(guest.recent_good)<.001,"边界退回失效 "+str(edge))
	key(KEY_W,false)
	if failed:return
	await wait(5)
	check(guest.rescues==expected_rescues and mod.routes.address(guest.walker.position).x>=88,"连续越界")
	var slot:int=guest.slots.revision
	tap(KEY_F5)
	check(guest.slots.revision==slot and "foot" in guest.save_error,"越界后误写")
	print("45_INTENTIONAL_EDGE | ",id," 手动越界反例，拦回距边 %.3f 米，已松键，未改变档位"%dist)
	select_goal(10 if n==12 else 11)
	await ride("P_rest" if n==12 else "N_rest")
	check(guest.local_gate=="" and not mod.gate_open[id],"屏障未复位")

func deferred_work():
	# 转向途中反选，检验指路会重新计算且不把上次转折留在开场点。
	select_goal(2)
	bearing(true,0)
	await wait(93)
	bearing(false,0)
	check(here().x < -20,"没有离开听汤灶")
	tap(KEY_HOME)
	await ride("return",1)
	if failed:return
	tap(KEY_R)
	await ride("story_0",2)
	tap(KEY_E)
	check(guest.hud.story_count()==1 and guest.compass.story<0,"旧物未解读")
	select_goal(0)
	await ride("A_board")
	if failed:return
	tap(KEY_E)
	await wait(21)
	await ride("A_hearth",2)
	tap(KEY_E)
	await wait(40)
	await ride("A_plate",1)
	tap(KEY_E)
	await wait(29)
	tap(KEY_E)
	await ride("table_0")
	if failed:return
	tap(KEY_E)
	check(service.served(),"首席未点灯")
	cooked=1
	await finish_table(0)
	# 端盘后按舆图走不同的灶和中途站，每次只给输入设备一个前进方向。
	for n in [3,9,7,4,6,11,10,5,8,2,1,14]:
		if failed:return
		select_goal(n)
		await ride(guest.compass.DEST[n],1 if n in [7,9,5] else 0)
		if failed:return
		if n in [2,3,4,5,6]:
			tap(KEY_E)
			check(guest.compass.goal()==guest.compass.DEST[n]+"_board" and service.stage==0,"灶牌未接回备料线")
			await finish_table(n-1)
		if n in [8,9,10,11]:
			check(guest.current_point.begins_with("rest_"),"没有到达驿亭读点")
			tap(KEY_E)
			check(" · " in guest.hud.note,"亭中无提示")
			if n==11 or n==10:
				await edge_case(13 if n==11 else 12)
	check(cooked==24 and service.banquet.size()==24 and kitchens.size()==6,"循灯未完成全席")
	check(changes>150 and guest.rescues==2 and expected_rescues==2,"循灯未跨足够多转折或发生退回")
	check(guest.sound.notes>0,"音乐时序未工作")
	print("45_GUIDED | 经过 ",changes," 个转折，实际抵达 ",came.size()," 种目的地，误回退 ",guest.rescues-expected_rescues,
		" | 到站续按 13 帧最大离目标 %.4f 米"%drift)

func prove()->bool:
	await start()
	await menus()
	await preferences()
	var saved:=[Engine.physics_ticks_per_second,Engine.time_scale,Engine.max_physics_steps_per_frame,Engine.max_fps]
	Engine.physics_ticks_per_second=480
	Engine.time_scale=32.
	Engine.max_physics_steps_per_frame=12
	Engine.max_fps=0
	await wait(3)
	if not failed:
		await deferred_work()
	Engine.physics_ticks_per_second=saved[0]
	Engine.time_scale=saved[1]
	Engine.max_physics_steps_per_frame=saved[2]
	Engine.max_fps=saved[3]
	stats()
	await release()
	return not failed
