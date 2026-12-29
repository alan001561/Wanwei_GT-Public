extends RefCounted

const Game=preload("res://demo39/39_main.tscn")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
var tree:SceneTree
var app
var errors:Array[String]=[]
var checks:=0
var events:=0
var samples:=0
var sequence:=0
var key_steps:=0
var time_simulated:=0.
var distances:Array[float]=[]
var frames:=0
var channel:=""
var original_buses:=0
var long_trace:Array=[]

func _init(t:SceneTree) -> void:
	tree=t
	channel="v"+str(Time.get_ticks_usec())+"_"+str(randi())
	original_buses=AudioServer.bus_count

func expect(ok:bool,caption:String) -> bool:
	checks+=1
	if not ok:
		if errors.size()<24:print("失败 · ",caption)
		errors.append(caption)
	return ok

func start() -> void:
	app=Game.instantiate()
	app.test_channel=channel
	tree.root.add_child(app)
	app.set_physics_process(false)
	await tree.physics_frame
	await tree.physics_frame
	app.simulate(1./60.)
	expect(app.session_ready,"独立演示层可用")
	expect(AudioServer.bus_count==original_buses+3,"环境、动作与弦声分路")

func close() -> void:
	if is_instance_valid(app):
		var clean:bool=await app.sounds.shutdown()
		expect(clean,"混音器已释放正在播放的全部弱引用")
		app.free()
	await tree.process_frame
	await tree.process_frame
	expect(AudioServer.bus_count==original_buses,"卸载后移除本演示新增的音频总线")

func deliver_event(e:InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	events+=1

func key(code:int,pressed:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=pressed
	deliver_event(e)

func tap(code:int) -> void:
	key(code,true)
	key(code,false)

func joy(code:int) -> void:
	for value in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=code
		e.pressed=value
		deliver_event(e)

func analog(axis:int,value:float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	deliver_event(e)

func touch(id:int,p:Vector2,active:bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=p
	e.pressed=active
	deliver_event(e)

func drag(id:int,p:Vector2,relative:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=p
	e.relative=relative
	deliver_event(e)

func tick(n:int,dt:=1./60.) -> void:
	for j in n:
		app.simulate(dt)
		time_simulated+=dt
		frames+=1

func go_axis(axis:int,destination:float) -> bool:
	var delta:float=destination-app.walk.position[axis]
	if absf(delta)<.064:return true
	var dir:=signf(delta)
	var code:int=(KEY_D if delta>0. else KEY_A) if axis==0 else (KEY_S if delta>0. else KEY_W)
	var count:=ceili(absf(delta)/4.32*60.)+68
	key(code,true)
	var stagnant:=0
	for it in count:
		var before:Vector3=app.walk.position
		tick(1)
		key_steps+=1
		var current:Vector3=app.walk.position
		var remaining:float=dir*(destination-current[axis])
		var speed:float=absf(app.walk.velocity[axis])
		if remaining<=maxf(.036,speed*speed/72.-speed*.005):break
		if current.distance_to(before)<.0005:stagnant+=1
		else:stagnant=0
		if stagnant>5:break
	key(code,false)
	tick(11)
	var finish:Vector3=app.walk.position
	var target:float=absf(finish[axis]-destination)
	var valid:=expect(target<.173,"实走被挡 轴 %d，目标 %.3f，实际 %s，差 %.3f"%[axis,destination,finish,target])
	if not valid:
		for entry in app.part.topology.obstacles:
			if finish.distance_to(entry.at)<2.04:print("  附近实物 ",entry.key,entry.at,entry.size)
	return valid

func go(x:float,z:float,z_first:=false) -> bool:
	if z_first:return go_axis(2,T.BASE.z+z) and go_axis(0,T.BASE.x+x)
	return go_axis(0,T.BASE.x+x) and go_axis(2,T.BASE.z+z)

func act(id:String,code:=KEY_E) -> bool:
	var nearest:String=app.part.nearby()
	if not expect(nearest==id,"输入目标 %s，实际 %s，脚下 %s"%[id,nearest,app.walk.position]):return false
	var before:int=app._input_counts.get("accept",0)
	tap(code)
	sequence+=1
	return expect(int(app._input_counts.get("accept",0))==before+1,"按键进入真实演示输入处理 "+id)

func story_walk() -> bool:
	var module=app.part
	var k=module.kitchen
	expect(app.store._entries().is_empty() and module.snapshot()==K.fresh(),"隔离通道缺档时从新档开始")
	tap(KEY_F9)
	expect(app.walk.position==T.BASE and not k.carried(),"缺档重读无污染")
	if not go(-1.612,-7.742) or not act("mix"):return false
	tick(33)
	expect(k.temp()==42. and k.rate()==0. and not module.palace.jet.visible,"先调温，水量仍为零")
	if not go(1.593,-7.752) or not act("flow"):return false
	tick(36)
	expect(k.temp()==42. and k.rate()==132. and module.palace.jet.visible,"右轮独立开泉")
	expect(module.palace.wheels.mix.rotation.z<-.95 and module.palace.wheels.flow.rotation.z< -1.63,"两轮缓动到对应角度")
	expect(module.palace.station_cloud.visible and module.palace.wet.visible,"水痕与蒸汽出现")
	if not go(1.593,-6.158) or not go(4.677,-6.674):return false
	for i in 12:
		if i>0:tap(KEY_R)
		if not act("shelf"):return false
		tick(1)
		expect(k.state.vessel==i and module.palace.holder.visible,"可捧持第 %d 只盏"%i)
		expect(module.palace.vessel.mesh.resource_name=="39_bowl%02d"%i and not module.palace.vessels[i].visible,"手边与架上互斥 %d"%i)
		expect(module.palace.vessels.filter(func(v):return v.visible).size()==11,"架上保留十一只")
	joy(JOY_BUTTON_X)
	joy(JOY_BUTTON_A)
	tick(1)
	expect(k.state.vessel==10,"手柄切换并借盏")
	tap(KEY_Q)
	tap(KEY_E)
	expect(k.state.vessel==9,"键盘反向换器")
	if not go(.0,-7.379) or not act("pour"):return false
	tick(42)
	var half:float=k.state.water_ml
	expect(half>85. and half<104. and k.active=="fill","接泉有耗时且可中断")
	expect(module.palace.short_jet.visible and not module.palace.jet.visible,"短水流只落入器内")
	expect(module.palace.holder.position.distance_to(module.palace.fill_position)<.001,"碗底落在托座上")
	tap(KEY_E)
	expect(k.state.water_ml==half and k.active=="fill","连按不叠加注水")
	if not go(.0,-4.261):return false
	var stop_at:float=k.state.water_ml
	tick(25)
	expect(k.active=="" and k.state.water_ml==stop_at and stop_at<K.CAPACITY and stop_at>half,"离泉断流，已接水留在盏内")
	tap(KEY_F5)
	expect(app.store.generation==1 and app.store.last_problem=="","半盏存档回读成功 "+app.store.last_problem)
	if not go(-1.612,-7.665):return false
	tap(KEY_Q)
	expect(k.temp()==29. and k.rate()>0. and not module.palace.station_cloud.visible,"低温减汽，流量保持")
	if not go(.0,-7.385) or not act("pour"):return false
	tick(16)
	expect(k.state.water_ml==stop_at and k.active=="","泉温不合适时拒绝继续注水")
	tap(KEY_F9)
	expect(k.temp()==42. and is_equal_approx(k.state.water_ml,stop_at) and app.walk.position.distance_to(T.BASE+Vector3(0,0,-4.261))<.162,"恢复半盏与取水前的安全位置")
	if not go(.0,-7.369) or not act("pour"):return false
	tick(171)
	expect(k.state.water_ml==320. and absf(k.state.water_c-42.)<.01 and k.active=="","继续注水至限额")
	expect(module.palace.jet.visible and not module.palace.short_jet.visible and module.palace.bowl_surface.visible,"接满后主水流与汤面")
	print("实输 · 双阀、十二器、低温拒绝、离开断流及半盏续档，停于 %.2f 毫升，续至 %.2f 毫升"%[stop_at,k.state.water_ml])
	if not go(-5.864,-7.359) or not go(-8.317,-8.724,true) or not go(-8.483,-10.258):return false
	var points:=[
		[],[[-8.44,-8.79],[-14.67,-8.79],[-14.67,-18.13],[-13.116,-18.13]],
		[[-13.892,-18.13],[-13.892,-26.671],[-12.777,-26.671]],
		[[-13.913,-26.67],[-13.913,-34.427],[-9.436,-34.427]],
		[[-9.436,-37.321],[.0,-37.321]],[[8.104,-37.321],[8.104,-35.831]],
		[[13.763,-35.831],[13.763,-26.7],[12.851,-26.7]],
		[[13.837,-26.7],[13.837,-18.046],[13.113,-18.046]],
		[[13.733,-18.046],[13.733,-10.656],[11.351,-10.656]]]
	for j in 9:
		for target in points[j]:
			if not go(target[0],target[1]):return false
		if not act("cook%d"%j):return false
		tick(28)
		expect(k.hot_index==j and k.state.fires[j]>42. and k.taste_count()==j,"灶 %d 独立温升、入料未早结算"%j)
		expect(module.palace.holder.position==module.palace.cookers[j].pot,"实物落灶 %d"%j)
		if j==0:
			expect(k.state.fires[1]==22.,"未用灶没有借温")
			if not go(-8.41,-8.06):return false
			expect(k.active=="" and k.taste_count()==0,"首灶走开可重来")
			if not go(-8.483,-10.258) or not act("cook0"):return false
			tick(28)
		tap(KEY_E)
		tick(71)
		expect(k.taste_count()==j+1 and k.hot_index<0 and module.palace.cookers[j].taken.visible,"灶 %d 完成并亮灯"%j)
		var repeat_before:int=k.state.flavors
		tap(KEY_E)
		expect(k.state.flavors==repeat_before and k.hot_index<0,"已添不重算 %d"%j)
		print("实输 · %s灶，实到 %s，灶 %.1f ℃，汤 %.1f ℃，累计 %d 味"%[K.HERBS[j],app.walk.position,k.state.fires[j],k.state.water_c,k.taste_count()])
	if not go(12.417,-.04) or not go(-6.953,-2.687) or not act("seat"):return false
	tick(2)
	expect(k.state.servings==1 and k.state.delivered and not k.carried(),"一份成品送至旅人席")
	expect(module.palace.dining.visible and module.palace.holder.position==module.palace.seat_position,"入席灯和席上实物")
	tap(KEY_E)
	tap(KEY_E)
	expect(k.state.servings==1 and app.sounds.calls.get("serve",0)==1,"重复交付不多发一份或重播收礼声")
	tap(KEY_F5)
	expect(app.store.generation==2,"席位存档第二代 "+app.store.last_problem)
	if not go(-6.92,.359) or not go(.0,8.) or not act("home"):return false
	expect(app.hud.mode=="return" and not app.walk.enabled,"归灯有焦点且移动暂停")
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	expect(app.hud.modal_index==2,"手柄能聚焦存档并结束")
	joy(JOY_BUTTON_A)
	expect(app.hud.mode=="finish" and app.store.generation==3,"从归灯保存并结束本程 "+app.store.last_problem)
	var actual:float=app.walk.total
	print("实输 · 旅人席交付 %d 次，归灯存退第 %d 代，累计走动 %.2f 米，键鼠与手柄事件 %d，固定步 %d"%[k.state.servings,app.store.generation,actual,events,frames])
	return true

func reentry() -> void:
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_A)
	var limit:=Time.get_ticks_msec()+2200
	while not app.departed and Time.get_ticks_msec()<limit:await tree.process_frame
	expect(app.closing and app.departed and not app.session_ready,"结束菜单可退出独立试玩并释放声音")
	expect(app.store.generation==3,"结束不偷偷多写一代档")
	print("存退 · 手柄选离开，关输入 ",not app.session_ready,"，混音器已释放 ",app.departed,"，隔离测试重建场景")
	await close()
	await start()
	var s:Dictionary=app.part.snapshot()
	expect(s.servings==1 and s.delivered and s.flavors==511 and s.water_ml==320.,"销毁场景后从真实文件恢复")
	expect(app.walk.position.distance_to(T.BASE+T.RETURN_POS)<.178 and app.store.generation==3,"归灯坐标与档号一致")
	expect(app.part.palace.dining.visible and app.part.palace.wet.visible and app.part.palace.holder.position==app.part.palace.seat_position,"重进后保留食案、沉积水痕与实物")
	expect(not app.part.palace.vessels[9].visible and app.part.palace.cookers.all(func(c):return c.taken.visible),"重进后架上缺相应盏，九灶点灯")
	print("重进 · 归灯位置 ",app.walk.position,"，交付 ",s.servings,"，保留盏 ",K.VESSELS[int(s.vessel)] if s.vessel>=0 else "无")

func bad_save() -> void:
	var store=app.store
	var data:Dictionary=store.load_latest(app.part)
	if not expect(not data.is_empty(),"坏档用例的良好前置档"):return
	var leaf:="39_progress_000000004.json"
	var broken:Dictionary=data.duplicate(true)
	broken.progress.erase("water_ml")
	var text:=JSON.stringify(broken,"",true,true)
	var file:=FileAccess.open(store.directory.path_join(leaf),FileAccess.WRITE)
	if not expect(file!=null,"独立测试通道可写"):return
	file.store_string(JSON.stringify({"payload":text,"sha256":text.sha256_text()}))
	file.close()
	var before:Dictionary=app.part.snapshot()
	var on_disk=K.new()
	expect(on_disk.restore(data.progress),"旧代校验后的可恢复值")
	var cooling:=0.
	for j in 9:
		cooling=maxf(cooling,absf(on_disk.state.fires[j]-before.fires[j]))
	print("坏档注入前 · 旧档至当前最大灶温变化 %.6f ℃，开场已推进一固定步"%cooling)
	var accept:bool=app.part.restore(broken.progress)
	expect(not accept and app.part.last_restore_error.contains("water_ml") and app.part.snapshot()==before,"缺字段原子拒绝")
	tap(KEY_F9)
	expect(store.last_problem.contains(leaf) and store.last_problem.contains("water_ml"),"读档反例定位到档名与字段")
	expect(store.generation==3 and app.part.snapshot()==on_disk.snapshot(),"坏代跳过，精确恢复旧代文件值")
	print("反例 · ",store.last_problem,"，恢复 ",store.last_file,"，席上仍为一份")
	tap(KEY_F5)
	expect(store.generation==5 and store._entries().size()==5,"不覆盖坏代及旧档，提交第五代")
	print("39_RECOVERY_CHANNEL ",channel)

func run() -> bool:
	await start()
	var completed:=story_walk()
	if completed:
		await reentry()
		bad_save()
	await close()
	print("独立应用输入回放 · 检查 %d，失败 %d，事件 %d，达成 %s"%[checks,errors.size(),events,"是" if completed and errors.is_empty() else "否"])
	return errors.is_empty() and completed
