extends "res://tests/17_demo_test.gd"

# 只按路引朝向前进。全程不知道转角或目标坐标，遇到操作提示才停步。
var history:Array=[]
var camera_checks:=0
var collisions:=0
var choice:=0

func follow(role:String,limit:int) -> bool:
	var last_title:=""
	var last:=spot()
	var idle:=0
	for n in limit:
		var title:String=game.hud.state.goal
		if last_title!=title:
			last_title=title
			history.append([title,spot().x,spot().y])
			print("按路引 ",title,"　行至 ",spot())
		if game.current.get("kind","")==role:
			key(KEY_W,false)
			step(14)
			break
		if n%10==0:
			tap(KEY_R)
			if n==0:key(KEY_W,true)
			if (spot()-last).length()<.002:idle+=1
			else:idle=0
			if idle>5:break
			last=spot()
		step(1)
	key(KEY_W,false)
	return require17(game.current.get("kind","")==role,"只跟随路引找不到 %s，停于 %s，指向 %s，碰到 %s"%[role,spot(),game.hud.state.goal,game.district.walk.last_hit])

func orbit() -> void:
	# 镜头依次从叶后、正面、绳结与脚下经过。验算相机近裁剪球与实际动态网格的包围。
	var body:=spot()
	var prev:float=game.yaw
	for n in 108:
		mouse(TAU/108./.0041,.53*(sin((n+1)*TAU/54.)-sin(n*TAU/54.))/.0041)
		step(1)
		var p:Vector3=game.lens.position-O
		for item in game.guard.shapes:
			if not item.node.visible or item.pivot.distance_squared_to(p)>10.:continue
			var box:AABB=game.guard.updated_box(item).grow(game.lens.near)
			camera_checks+=1
			if box.has_point(p):
				collisions+=1
				require17(false,"镜头近裁剪进入 "+str(item.id))
	require17(absf(wrapf(game.yaw-prev,-PI,PI))<.001 and spot().distance_to(body)<.002,"原地转身一周")

func _run() -> void:
	base_buses=AudioServer.bus_count
	if OS.get_cmdline_user_args().has("--lower"):choice=1
	if OS.get_cmdline_user_args().has("--loft"):choice=2
	slot="17_route_check_nav_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	if not await boot():
		quit(1)
		return
	var okay:=follow("pick",495)
	if okay:
		tap(KEY_R)
		key(KEY_W,true)
		step(36)
		key(KEY_W,false)
		step(16)
		orbit()
		require17(game.guard.path_clip_count>0 and camera_checks>0,"实际执行近果镜头避让")
		require17(game.current.get("kind","")=="pick","贴藤后可剪")
		tap(KEY_E)
		step(2)
		okay=follow("press",2000)
	if okay:
		tap(KEY_E)
		step(175)
		if choice==0:
			tap(KEY_E)
			step(1)
			require17(game.district.brew.s.stage=="fresh","路引完成鲜饮")
		else:
			for unused in choice:tap(KEY_TAB)
			step(1)
			okay=follow("vat",1450)
			if okay:
				require17(game.current.index==choice-1,"沿路引到指定的窖")
				tap(KEY_E)
				step(150)
				require17(game.district.brew.s.stage=="rest","原地到封坛结束")
				var limit:=2800
				while game.district.brew.s.stage=="rest" and limit>0:
					step(10)
					limit-=10
				require17(game.district.brew.s.stage=="ready","路引所在窖达到开坛条件")
				tap(KEY_E)
				step(1)
				require17(game.district.brew.s.stage=="vinegar","顺利开坛")
		if okay:okay=follow("serve",2450)
	if okay:
		tap(KEY_E)
		step(92)
		okay=follow("return",490)
	if okay:
		tap(KEY_E)
		step(1)
	require17(game.district.brew.s.served==1 and game.ended and game.paused,"纯路引分杯存退")
	out={"mode":"headless","test":"17_guided_walk","choice":choice,"input_events":all_events,"simulated_steps":ticks,
		"actual_planar_m":distance,"hints":history,"closeup_checks":camera_checks,"near_clip_contacts":collisions,
		"camera_avoidances":game.guard.path_clip_count,"peak_floor_error_m":peak_floor_error}
	await _unmount()
	out["assertions"]=checks
	out["failures"]=failures
	var file:=FileAccess.open("res://isolated_17/17_guided_"+str(choice)+".json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(out,"\t",true,true)+"\n")
		file.close()
	else:require17(false,"存储路引测试报告")
	print("贴藤球面抽查 ",camera_checks,"　进入近裁剪包围 ",collisions,"　镜头避让 ",out.camera_avoidances)
	print("纯路引步行 %.3f 米　断言 %s　失败 %s"%[distance,checks,failures.size()])
	if failures.is_empty():print("17_GUIDED_OK")
	quit(0 if failures.is_empty() else 1)
