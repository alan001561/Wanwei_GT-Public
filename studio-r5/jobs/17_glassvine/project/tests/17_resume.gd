extends "res://tests/17_wayfinder_test.gd"

# 同一次复测用一个全新探针，四个进程只通过正式双槽存档衔接。
var phase:=0

func state_now() -> Dictionary:
	var s:Dictionary=game.district.brew.s
	var p:=spot()
	var normalized=JSON.parse_string(JSON.stringify(s,"",true,true))
	return {"cellar_sha256":JSON.stringify(normalized,"",true,true).sha256_text(),
		"sequence":game.storage.generation,"stage":s.stage,"age":s.age,"served":s.served,
		"spice":s.spice,"grade":s.grade,"vat":s.vat,"location_xz":[p.x,p.y],
		"guide":game.guide.save_view(),"speech":game.hud.state.goal}

func _to_press() -> bool:
	if not require17(game.storage.generation==0 and game.district.brew.s.stage=="empty" and spot().is_zero_approx(),"首进使用空白探针"):return false
	if not go(1.24,-12.,"首桥右架"):return false
	if not use("vine_02","fruit"):return false
	require17(game.guide.basket_side==1 and game.district.brew.s.grade==2,"右架紫蜜")
	if not go(-1.12,-19.8,"横穿桥中线"):return false
	require17(game.guide.basket_side==1 and game.goal.detail=="月返醋楼","横穿不跳向左岸")
	if not follow("press",1900):return false
	if not use("press_1","pressing"):return false
	step(174)
	tap(KEY_TAB)
	tap(KEY_TAB)
	tap(KEY_Q)
	step(1)
	require17(game.district.brew.s.stage=="juice" and game.guide.juice_path==2,"选择晚照风台")
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	return require17(game.ended and game.paused,"压坊存退")

func _to_vat() -> bool:
	if not require17(game.storage.generation>0 and game.district.brew.s.stage=="juice" and game.district.brew.s.spice==1 and game.guide.juice_path==2 and game.guide.basket_side==1,"新进程恢复上廊路引与岩蜜"):return false
	if not follow("vat",1600):return false
	if not use("vat_3","sealing"):return false
	step(251)
	var age:float=game.district.brew.s.age
	require17(game.district.brew.s.stage=="rest" and age>1. and age<2.,"未成熟存退")
	tap(KEY_ESCAPE)
	step(180)
	require17(game.district.brew.s.age==age,"窖中歇脚停时")
	tap(KEY_ENTER)
	return require17(game.ended and game.paused,"上廊存退")

func _to_feast() -> bool:
	var s:Dictionary=game.district.brew.s
	if not require17(s.stage=="rest" and s.vat==3 and s.age>1. and s.age<2. and s.grade==2,"跨进程仍为晚照风台未熟紫蜜"):return false
	var age:float=s.age
	for i in 3:tap(KEY_F9)
	require17(game.district.brew.s.age==age and game.district.brew.s.stage=="rest","连读不催熟")
	tap(KEY_E)
	require17(game.district.brew.s.stage=="rest","未熟重试不开坛")
	var limit:=2750
	while game.district.brew.s.stage=="rest" and limit>0:
		step(10)
		limit-=10
	if not require17(game.district.brew.s.stage=="ready","开坛时机"):return false
	if not use("vat_3","vinegar"):return false
	if not follow("serve",2500):return false
	if not use("feast","serving"):return false
	step(90)
	if not require17(game.district.brew.s.cups==[19],"席间只有一杯岩蜜紫蜜醋"):return false
	if not follow("return",480):return false
	if not use("return","empty"):return false
	return require17(game.ended and game.paused,"归途石保存")

func _at_home() -> bool:
	var s:Dictionary=game.district.brew.s
	require17(s.stage=="empty" and s.served==1 and s.cups==[19],"跨进程成品保留且只结算一次")
	require17(game.district.craft.banners.visible and game.district.craft.cups[0].visible and not game.district.craft.cups[1].visible,"桌旗和单杯实物恢复")
	return require17(game.current.get("kind","")=="return" and spot().distance_to(Vector2(0,7))<2.56,"停在归途石")

func _run() -> void:
	var key17:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--17-journey="):key17=arg.trim_prefix("--17-journey=")
		if arg.begins_with("--part="):phase=arg.trim_prefix("--part=").to_int()
	if key17.length()!=32 or not key17.is_valid_hex_number(false) or phase not in [1,2,3,4]:
		printerr("需要本组新建的跨进程探针号和阶段")
		quit(1)
		return
	base_buses=AudioServer.bus_count
	slot="17_route_check_trip_"+key17
	if not await boot():
		quit(1)
		return
	var before:=state_now()
	var ok:=false
	match phase:
		1:ok=_to_press()
		2:ok=_to_vat()
		3:ok=_to_feast()
		4:ok=_at_home()
	require17(ok,"第 %d 段闭环"%phase)
	var after:=state_now()
	print("进程 ",OS.get_process_id(),"　段 ",phase,"　",before.stage," → ",after.stage,"　存档序号 ",before.sequence," → ",after.sequence,"　窖龄 %.6f → %.6f"%[before.age,after.age])
	await _unmount()
	out={"mode":"headless","part":phase,"pid":OS.get_process_id(),"begin":before,"end":after,"inputs":all_events,
		"walk_m":distance,"ticks":ticks,"hints":history,"assertions":checks,"failures":failures}
	var file:=FileAccess.open("res://isolated_17/17_resume_"+str(phase)+".json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(out,"\t",true,true)+"\n")
		file.close()
	else:require17(false,"写跨进程记录")
	if failures.is_empty():print("17_RESUME_OK_",phase)
	quit(0 if failures.is_empty() else 1)
