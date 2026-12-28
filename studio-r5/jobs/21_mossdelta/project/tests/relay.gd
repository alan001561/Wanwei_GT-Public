extends "res://tests/game.gd"
## 四个互相退出后才启动的 Godot 进程，共用一次性测试档。
## 使用演示的输入、交互、镜头、读写和正常退出流程。禁止预设任务阶段和写脚底坐标。

func check(ok:bool,why:String) -> bool:
	if not ok:
		fails+=1
		print("断点失败 | ",why)
	return ok

func count_food(group:Node3D,kind:String) -> int:
	var n:=0
	for part in group.get_children():
		if part is MeshInstance3D and part.mesh.resource_name=="21_"+kind:n+=1
	return n

func entry_leg() -> void:
	tap(KEY_F9)
	check(scene.save.generation==0 and scene.feet.position==Land.O and scene.zone.catch.stage==0,"新档必须从入口开始")
	tap(KEY_N)
	for pair in [["drop",1],["watch",2],["lift",3],["cook",4]]:
		if not walk_to(pair[0]):return
		tap(KEY_E)
		if not check(scene.zone.catch.stage==pair[1],"实物交互 "+pair[0]):return
		for j in range(72):frame()
		if pair[0]=="watch":
			var caged:Node3D=scene.zone.court.caged
			check(caged.is_visible_in_tree() and count_food(caged,"shrimp")==3,"辨虾时笼中应有三尾")
			print("笼中活虾 ",count_food(caged,"shrimp")," 尾")
		if pair[0]=="lift":
			tap(KEY_E)
			check(scene.zone.snapshot().harvests==1,"二次起笼不能加虾")
	tap(KEY_F5)
	check(scene.save.generation==1 and absf(scene.zone.catch.elapsed-1.2)<.001,"候汽中途没有保存")

func from_stove() -> void:
	tap(KEY_F9)
	if not check(scene.save.generation==1 and scene.zone.catch.stage==4 and absf(scene.zone.catch.elapsed-1.2)<.001,"蒸时丢失"):return
	check(scene.zone.context(scene.feet.position).get("verb")=="cook" and scene.day_amt==1.,"灶前落点、夜色没有恢复")
	for j in range(141):frame()
	check(scene.zone.catch.stage==4 and not scene.zone.court.hot.visible,"热菜提前出锅")
	for j in range(57):frame()
	var hot:Node3D=scene.zone.court.hot
	if not check(scene.zone.catch.stage==5 and not scene.zone.catch.packed and hot.is_visible_in_tree(),"热菜没有留在甑上"):return
	print("荷叶盘熟虾 ",count_food(hot,"prawn")," 尾")
	check(count_food(hot,"prawn")==3,"甑上盘中虾数与笼中不一致")
	tap(KEY_E)
	tap(KEY_E)
	check(scene.zone.catch.packed and not hot.visible and scene.zone.snapshot().plates==0,"取菜重复或凭空上席")
	tap(KEY_L)
	tap(KEY_R)
	key(KEY_W,true)
	while steps<2200:
		if steps%4==0:tap(KEY_R)
		frame()
		var p:Vector3=scene.feet.position
		if scene.zone.foot_info(p).bridge and p.x-Land.O.x<9.:break
	key(KEY_W,false)
	for j in range(14):frame()
	var point:Vector3=scene.feet.position
	check(scene.zone.foot_info(point).bridge and point.x-Land.O.x>6. and scene.marker.x<point.x,"未从东向西走上北桥")
	print("存前北桥 | 脚下 ",point-Land.O," 下一点 ",scene.marker-Land.O)
	tap(KEY_F5)
	check(scene.save.generation==2,"桥上存档")

func from_bridge() -> void:
	tap(KEY_F9)
	var p:Vector3=scene.feet.position
	var after:Dictionary=scene.zone.snapshot()
	if not check(scene.save.generation==2 and scene.zone.foot_info(p).bridge and after.stage==5 and after.packed and after.harvests==1,"桥面携菜读回"):return
	print("读后北桥 | 脚下 ",p-Land.O," 下一点 ",scene.marker-Land.O)
	check(scene.marker.x<p.x and absf(scene.marker.z+78.)<.02,"桥中续行却被引回东桥头")
	tap(KEY_R)
	check(Vector3.FORWARD.rotated(Vector3.UP,scene.yaw).dot(Vector3.LEFT)>.99,"按 R 应接着向西过北桥")
	if not walk_to("serve"):return
	tap(KEY_E)
	for j in range(63):frame()
	tap(KEY_E)
	tap(KEY_F)
	var dish:Node3D=scene.zone.court.dish
	print("食案熟虾 ",count_food(dish,"prawn")," 尾，桌灯 ",scene.zone.court.table_lamp.visible)
	check(count_food(dish,"prawn")==3,"食案上多出或少了虾")
	check(dish.is_visible_in_tree() and not scene.zone.court.hot.visible and scene.zone.snapshot().plates==1,"盛上桌后甑里还剩一盘")
	if not walk_to("return"):return
	tap(KEY_E)
	tap(KEY_E)
	check(scene.save.generation==3 and scene._confirmed_quit,"二次确认存退")

func after_meal() -> void:
	tap(KEY_F9)
	var state:Dictionary=scene.zone.snapshot()
	check(scene.save.generation==3 and state.stage==6 and state.harvests==1 and state.plates==1 and state.night==1.,"上席或夜色在跨进程后丢失")
	check(scene.zone.context(scene.feet.position).get("verb")=="return" and state.notes.has("0"),"终档渡口与双碗手记")
	check(scene.zone.court.dish.is_visible_in_tree() and scene.zone.court.table_lamp.is_visible_in_tree() and not scene.zone.court.hot.visible,"归席终档的陈设")
	tap(KEY_HOME)
	tap(KEY_HOME)
	check(scene.feet.position==Land.O and scene.zone.catch.stage==0 and not scene.zone.court.dish.visible,"新旅程残留上一席")
	tap(KEY_F9)
	tap(KEY_F9)
	check(scene.zone.snapshot()==state and scene.save.generation==3,"连续续行重复结算或重开覆盖旧档")
	print("终档 | 收获 ",state.harvests," · 上席 ",state.plates," · 手记 ",state.notes," · 归席灯 ",scene.zone.court.table_lamp.visible)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or args.size()!=2 or not args[0].begins_with("relay_") or not args[0].is_valid_identifier() or args[0].length()!=38 or not args[1] in ["1","2","3","4"]:
		print("请用本组 21_relay.ps1 分四次启动独立测试。")
		quit(2)
		return
	scene=Demo.instantiate()
	scene.test_mode=true
	scene.save.testing(args[0])
	if scene.save.mode!="test":
		scene.free()
		quit(2)
		return
	root.add_child(scene)
	scene.zone.set_physics_process(false)
	scene.set_physics_process(false)
	scene.has_focus=true
	await physics_frame
	await physics_frame
	var leg:=int(args[1])
	print("独立进程 ",leg," / 4 · 初始脚下 ",scene.feet.position," · 输入驱动")
	check(scene.feet.position==Land.O and scene.zone.catch.stage==0,"启动自动读入旧档")
	match leg:
		1:entry_leg()
		2:from_stove()
		3:from_bridge()
		4:after_meal()
	check(clips==0,"镜头过近 "+str(clips)+" 帧")
	print("第 %d 段 | 行走 %.3f m，脚底射线 %d，存档第 %d 代，进度 %d，蒸时 %.3f s，异常 %d"%[leg,walked,rays,scene.save.generation,scene.zone.catch.stage,scene.zone.catch.elapsed,fails])
	print("21_RELAY_LEG_OK" if fails==0 else "21_RELAY_LEG_FAILED")
	await scene._quit_local()
