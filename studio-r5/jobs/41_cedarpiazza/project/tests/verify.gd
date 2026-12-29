extends SceneTree
const Driver = preload("41_input_walk.gd")
const Stay=preload("res://districts/glass_deep/41_cedarpiazza/41_stay.gd")
const Boundary = preload("41_edges.gd")
const Roads = preload("41_traversal.gd")
const Lens = preload("41_camera.gd")
const Views = preload("41_views.gd")
const Corridors = preload("41_corridors.gd")
const EXPECTED = "res://districts/glass_deep/41_cedarpiazza/41_walk.tscn"
var errors: Array[String]=[]
var checks:=0
var boot: PackedScene
var game
var report_dir: String
var layout:=[]
var time_begin:=0
var results:={}

func _initialize() -> void:
	time_begin=Time.get_ticks_msec()
	call_deferred("_run")

func _check(value: bool, reason: String) -> bool:
	checks+=1
	if not value:
		errors.append(reason)
		print("【复验失败】",reason)
	return value

func _stage() -> bool:
	game=boot.instantiate()
	root.add_child(game)
	current_scene=game
	if not _check("booted" in game and game.booted,"未完成主场景初始化"):return false
	game.stay.setup(true)
	if not _check(game.pawn.lens.current and game.city.ready_to_walk,"主相机或区块未就绪"):return false
	return _check(game.city.view.library.failures.is_empty(),"存在加载失败的网格")

func _write(name: String, data: String) -> void:
	var file:=FileAccess.open(report_dir.path_join(name),FileAccess.WRITE)
	if file==null:
		errors.append("不能保存证据 "+name)
		return
	file.store_string(data)
	file.close()

func _mounted() -> Array:
	var wanted:=["bread","grinder","hall","oven","portico","stall","theater","wheel"]
	var actual:=[]
	for batch in game.city.view.batches:
		if not batch.asset in wanted or batch.asset in actual:continue
		if is_instance_valid(batch.node) and batch.node.is_inside_tree() and batch.detail.trim_suffix("_lo")==batch.asset:
			actual.append(batch.asset)
	for prop in [game.city.view.wheel,game.city.view.food]:
		if prop.is_inside_tree() and prop.visible and prop.mesh!=null:
			actual.append(prop.mesh.resource_name.trim_prefix("41_"))
	actual.sort()
	_check(actual==wanted,"已实例化近景母件不全 "+str(actual))
	print("场景树实际装载母件  去重 ",actual.size(),"  ",actual)
	return actual

func _interface(driver) -> void:
	for window in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(640,360),Vector2i(720,1280)]:
		root.size=window
		await process_frame
		await process_frame
		driver.press(KEY_M)
		var counts:=[]
		for z in 4:
			if z>0:driver.press(KEY_UP)
			await process_frame
			await process_frame
			var guide=game.guide
			counts.append(guide.map_names)
			_check(guide.zoom_step==z and guide.map_names>0,"路线图缩放或文字缺失 "+str(window))
			var clear:=true
			for r in guide.avoid.size():
				for j in r:
					if guide.avoid[r].intersects(guide.avoid[j]):clear=false
			_check(clear,"地图标签重叠 "+str(window))
			_check(Rect2(Vector2.ZERO,guide.size).encloses(guide.map_box),"地图范围越界")
		driver.press(KEY_ESCAPE)
		driver.press(KEY_ESCAPE)
		await process_frame
		await process_frame
		_check(game.menu=="pause" and game.guide.hits.size()==8,"菜单没有八个可选焦点")
		var bounds:=Rect2(Vector2.ZERO,game.guide.size)
		for button in game.guide.hits:_check(bounds.encloses(button),"菜单落到可视范围外")
		driver.press(KEY_ESCAPE)
		driver.press(KEY_M)
		for j in 3:driver.press(KEY_DOWN)
		driver.press(KEY_M)
		_check(game.menu=="" and game.guide.zoom_step==0,"合起地图后没有恢复输入")
		layout.append({"window":[window.x,window.y],"labels":counts})
	root.size=Vector2i(1280,720)
	await process_frame
	await physics_frame
	print("界面布局  ",layout,"  仅检查排版逻辑")

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		print("本脚本只在无窗口自测中运行")
		quit(2)
		return
	var job:=Stay.workspace()
	report_dir=job.path_join("scratch/reports")
	if DirAccess.make_dir_recursive_absolute(report_dir)!=OK:
		print("测试输出目录不可用")
		quit(2)
		return
	var path: String=ProjectSettings.get_setting("application/run/main_scene","")
	if not _check(path==EXPECTED and ResourceLoader.exists(path),"配置主场景不存在或入口错误"):
		quit(2)
		return
	boot=load(path)
	root.size=Vector2i(1280,720)
	if boot==null or not _stage():
		quit(2)
		return
	await physics_frame
	await physics_frame
	print("41 复验起点  ",path,"  ",Engine.get_version_info().string,"  ",DisplayServer.get_name())
	var edge:=Boundary.new()
	edge.audit(game)
	errors.append_array(edge.problems)
	var front:=Views.new()
	front.survey(game)
	checks+=front.tests
	errors.append_array(front.issues)
	_write("41_前向视线.json",JSON.stringify(front.records,"\t",true,true)+"\n")
	var spans:=Corridors.new()
	spans.survey(game)
	checks+=spans.front.tests
	errors.append_array(spans.front.issues)
	_write("41_双向净空.json",JSON.stringify({"columns":["场所","横移米","离地米","局部起点","局部终点","网格命中"],"rays":spans.records,"east_joint_m":spans.bank_joint})+"\n")
	var driver:=Driver.new()
	driver.attach(game)
	await _interface(driver)
	driver.controls()
	var longwalk:=Roads.new()
	longwalk.attach(game,driver)
	var walked:=longwalk.run()
	_check(walked,"连续去程与回程未走完")
	errors.append_array(longwalk.faults)
	_write("41_走线.csv","\n".join(longwalk.trace)+"\n")
	# 保持同一行走体、同一姿态，直接由键鼠与手柄事件从出生点接入旅程。
	game.way.choose(0)
	if walked and driver.pilgrimage():driver.save_checks()
	_check(driver.engaged and game.city.journey.step==7,"七次工序没有完成")
	var mounted:=_mounted()
	errors.append_array(driver.failure)
	var saved: Dictionary=game.city.snapshot()
	var directory: String=game.stay.directory
	var stats={"event_count":driver.main_events,"ticks":driver.main_ticks,"meters":driver.run_meters,"stops":driver.stage_stops,"audio":game.music.triggers.duplicate(),"views":driver.work_views}
	var movement={"meters":longwalk.travel,"unique":longwalk.unique_m,"edges":longwalk.walked.size(),"samples":longwalk.samples,
		"loops":longwalk.closed_loops,"both":longwalk.directions.values().count(3),"landings":longwalk.intersections,"legs":longwalk.legs}
	checks+=driver.checks+edge.tests+longwalk.checks
	_check(game.city.view.library.failures.is_empty(),"长路线存在加载失败的网格")
	await game.stop_scene()
	game.queue_free()
	await process_frame
	await process_frame
	if not _stage():
		quit(2)
		return
	game.stay.directory=directory
	var resume:=Driver.new()
	resume.attach(game)
	await physics_frame
	_check(game.city.journey.step==0 and game.pawn.position==game.city.ORIGIN,"新实例不能从出生点独立开场")
	resume.press(KEY_F9)
	resume.press(KEY_DOWN)
	resume.press(KEY_ENTER)
	await physics_frame
	await physics_frame
	_check(game.city.snapshot()==saved and game.pawn.position==game.city.get_node("Return").position and game.city.view.food.visible and game.city.journey.visited.size()==2,
		"销毁后重新实例化未能从测试档恢复摆席与行旅记录")
	_check(game.city.view.crafts.returning.visible and game.city.view.crafts.light.visible and not game.city.view.bowl.visible,"重开时归处灯盘或市摊物件错误")
	print("重开主场景  步骤 ",game.city.journey.step,"  落点 ",game.pawn.position,"  摆席 ",game.city.snapshot().set_table,"  见过的旅途终点 ",game.city.journey.visited)
	var camera:=Lens.new()
	camera.survey(game,false)
	camera.survey(game,true)
	var sight=camera.sight
	errors.append_array(sight.issues)
	_check(sight.samples==3456 and sight.tightened>0 and sight.checked_models>0 and sight.release_cases>0,"机位样本未完整执行")
	print("遮挡  共 ",sight.samples," 个姿态，最短镜臂 ",sight.shortest,"  异常 ",sight.issues.size())
	_write("41_机位.json",JSON.stringify(sight.coverage,"\t",true,true)+"\n")
	results={
		"contract":"GT-D1.1-N","scope":"主场景、输入、反向返程与无窗口几何遮挡",
		"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"entry":path,"mounted_masters":mounted,"edge_checks":edge.tests,"counterexample":edge.counterexample,"movement":movement,
		"interaction":stats,"layout":layout,"camera":{"poses":camera.counts,"probes_per_pose":9,
		"nearest":sight.shortest,"contracted":sight.tightened,"faults":sight.issues.size(),
		"forward_views":front.records.size(),"forward_faults":front.issues.size(),
		"corridor_rays":spans.rays,"shoulder_leaves":spans.plants,"corridor_faults":spans.front.issues.size(),
		"release_cases":sight.release_cases,"release_max_step_m":sight.worst_release},
		"checks":checks,"errors":errors,"elapsed_ms":Time.get_ticks_msec()-time_begin,
		"static_peak_bytes":OS.get_static_memory_peak_usage(),
		"not_measured":["GPU 像素画面与帧耗","真实输入设备","人物接触","真机","总装"]
	}
	_write("41_入口复验.json",JSON.stringify(results,"\t",true,true)+"\n")
	if errors.size()>0:
		for message in errors.slice(0,20):print("未通过  ",message)
	else:
		print("41_ENTRY_VERIFIED  路网、上下返程、机位、输入与隔离档全部执行完毕")
	print("检查 ",checks,"  异常 ",errors.size(),"  无窗口运行毫秒 ",Time.get_ticks_msec()-time_begin,"  引擎静态分配峰值字节 ",OS.get_static_memory_peak_usage())
	await game.stop_scene()
	quit(0 if errors.is_empty() else 1)
