extends SceneTree
# 保留主场景默认的物理、时间、绘制回调。只投递输入事件，不设置落点、朝向或工序。
const InputDriver=preload("41_input_walk.gd")
const Stay=preload("res://districts/glass_deep/41_cedarpiazza/41_stay.gd")
var driver:=InputDriver.new()
var demo
var body
var city
var start_frame:=0
var travel:=[]
var cooking_frames:=0
var recipe:=["trace_seed","trace_bath","trace_pair"]

func _initialize() -> void:call_deferred("_run")

func _frames(count:int) -> void:
	for i in count:await physics_frame

func _ok(valid:bool,what:String) -> bool:
	return driver.check(valid,what)

func _push(mode:String) -> void:
	match mode:
		"动手键":driver.press(KEY_E)
		"手柄":driver.button(JOY_BUTTON_A)
		"触屏":
			var p:Vector2=demo.guide.interact.get_center()
			driver._touch(2,p,true)
			driver._touch(2,p,false)

func _pick(id:String) -> bool:
	driver.button(JOY_BUTTON_BACK)
	if not _ok(demo.menu=="book","未翻开手记"):return false
	for i in 16:
		if demo.options[demo.cursor]==id:break
		driver.button(JOY_BUTTON_DPAD_DOWN)
	driver.button(JOY_BUTTON_A)
	return _ok(demo.menu=="" and demo.way.cue==id,"未能从手记选中 "+id)

func _walk(id:String) -> bool:
	if not _ok(demo.menu=="" and demo.way.cue==id,"路标不符 "+id+" "+demo.way.cue):return false
	var begin:float=body.step_total
	var frame:=Engine.get_physics_frames()
	var limit:=ceili((demo.way.meters*1.38+14.)*60./body.WALK)
	var last:Vector3=body.position
	var stopped:=0
	var turns:=0
	# 只使用当前朝向提示和剩余距离。按住前进，沿途按 R 跟随下一道弯。
	for i in limit:
		if demo.raw_prompt==id and demo.way.meters<.93:break
		if i%12==0:
			driver.press(KEY_R)
			turns+=1
		if i==0:driver.key(KEY_W,true)
		await physics_frame
		if body.position==last:stopped+=1
		else:stopped=0
		if stopped>24:break
		last=body.position
	driver.key(KEY_W,false)
	await _frames(10)
	var distance:float=body.step_total-begin
	if not _ok(not body.moving and demo.raw_prompt==id and demo.way.meters<1.54 and not city.blocked(body.position),
		"按住前进未能到达 "+id+"，落脚 "+str(body.position-city.ORIGIN)+"，路标 "+str(demo.way.next)+"，余程 "+str(demo.way.meters)+"，"+body.stop_reason):return false
	driver.press(KEY_R)
	await _frames(4)
	travel.append({"target":id,"meters":distance,"physics":Engine.get_physics_frames()-frame,"turns":turns,"prompt":demo.action_name()})
	print("自然帧抵达 ",id,"  距离 ",snappedf(distance,.001)," 米  当场提示 ",demo.action_name())
	return true

func _note(id:String,mode:String) -> bool:
	if not _pick(id) or not await _walk(id):return false
	var old:int=city.journey.step
	_push(mode)
	await _frames(24)
	if not _ok(city.journey.last_event=="story" and city.view.crafts.enabled[id] and city.journey.step==old,"支线动手没有留下痕迹 "+id):return false
	travel[-1].input=mode
	_push("手柄")
	if not _ok(city.journey.last_event=="recall" and city.journey.step==old and city.journey.seen.count(id)==1,"回访影响了赴席 "+id):return false
	driver.press(KEY_J)
	driver.press(KEY_ENTER)
	await _frames(2)
	return _ok(demo.way.pinned=="" and demo.way.cue==city.journey.target(),"取消手记时丢了原路线 "+id)

func _step(id:String,mode:String,expected:int) -> bool:
	if not await _walk(id):return false
	_push(mode)
	travel[-1].input=mode
	if not _ok(city.journey.step==expected and city.journey.last_event=="step","操作失败 "+id+" "+mode):return false
	if expected==3:
		var frame:=Engine.get_physics_frames()
		_push("动手键")
		if not _ok(city.journey.step==3 and city.journey.remaining>3.95,"刚入窑就能拿取"):return false
		while city.journey.remaining>0. and Engine.get_physics_frames()-frame<250:await physics_frame
		cooking_frames=Engine.get_physics_frames()-frame
		if not _ok(cooking_frames in [240,241] and city.journey.remaining==0. and demo.music.triggers.get("baked",0)==1,"烘烤物理帧或出炉提醒异常 "+str(cooking_frames)):return false
		_push("手柄")
		if not _ok(city.journey.step==4 and not city.view.food.visible,"出炉未生效"):return false
		print("引擎计时  入窑到出炉 ",cooking_frames," 个物理帧，拒绝抢取，出炉提醒一次")
	await _frames(4)
	return true

func _save() -> bool:
	driver.press(KEY_E)
	if not _ok(demo.menu=="rest","未进入歇脚菜单"):return false
	driver.press(KEY_ENTER)
	await _frames(2)
	return _ok(demo.menu=="" and demo.stay.version>0,"现场存档失败 "+demo.stay.report)

func _journey() -> bool:
	if not await _note("trace_seed","触屏"):return false
	driver.press(KEY_TAB)
	if not await _walk("return") or not await _save():return false
	if not _ok(demo.stay.version==1 and city.snapshot().coins==3 and city.journey.step==0,"提前归程破坏了赴席"):return false
	travel[-1].input="歇脚存下并继续"
	for i in 7:
		if demo.way.cue=="buy":break
		driver.press(KEY_TAB)
	if not await _step("buy","动手键",1):return false
	if not await _step("mill","手柄",2):return false
	if not await _step("oven","触屏",3):return false
	if not await _note("trace_bath","手柄"):return false
	if not _ok(travel[-1].meters<70.,"厨房到浴庐绕行西廊"):return false
	if not await _step("side","动手键",5):return false
	if not _ok(travel[-1].meters<65.,"浴庐到开席钟绕行西廊"):return false
	if not await _step("table","触屏",6):return false
	if not await _note("trace_pair","动手键"):return false
	if not await _step("return","手柄",7):return false
	for j in 5:driver.press(KEY_T)
	driver.press(KEY_L)
	driver.press(KEY_V)
	driver.press(KEY_LEFT)
	driver.press(KEY_ESCAPE)
	if not await _save():return false
	var saved:Dictionary=city.snapshot()
	var prefs:Dictionary=demo.atmosphere()
	if not _ok(saved.notes==recipe and saved.coins==2 and saved.returned and demo.stay.version==2,"主支线没有合并存下"):return false
	driver.press(KEY_T)
	driver.press(KEY_L)
	driver.press(KEY_V)
	driver.press(KEY_RIGHT)
	driver.press(KEY_ESCAPE)
	if not _ok(demo.atmosphere()!=prefs,"载入前没有更改天色和音量"):return false
	driver.press(KEY_F9)
	driver.press(KEY_DOWN)
	driver.press(KEY_ENTER)
	await _frames(4)
	return _ok(demo.atmosphere()==prefs and demo.stay.version==2 and not demo.stay.recovered and saved==city.snapshot() and
		body.position==city.get_node("Return").position and city.view.crafts.returning.visible and city.view.crafts.light.visible and
		recipe.all(func(id):return city.view.crafts.enabled[id]),"混合存档的物件、进度或天气未还原")

func _run() -> void:
	if DisplayServer.get_name()!="headless" or "--guest" not in OS.get_cmdline_user_args() or Engine.physics_ticks_per_second!=60:
		quit(2)
		return
	root.size=Vector2i(1280,720)
	demo=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(demo)
	current_scene=demo
	body=demo.pawn
	city=demo.city
	driver.attach(demo)
	demo.stay.setup(true)
	if not demo.stay.directory.contains("/scratch/41_checks/") or DirAccess.dir_exists_absolute(demo.stay.directory):
		quit(3)
		return
	await _frames(5)
	start_frame=Engine.get_physics_frames()
	var valid:=await _journey()
	var frames:=Engine.get_physics_frames()-start_frame
	var result:={"mode":"无窗口固定步长，标准输入事件，引擎推进物理和炉时。未测硬件。","physics_frames":frames,
		"cook_frames":cooking_frames,"ticks_per_second":Engine.physics_ticks_per_second,"input_events":driver.events,
		"meters":body.step_total,"stops":travel,"error":driver.failure,"step":city.journey.step,"notes":city.journey.seen,
		"saved_revision":demo.stay.version,"scene":demo.atmosphere(),"checks":driver.checks}
	var folder:=Stay.workspace().path_join("scratch/reports")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:valid=false
	var file:=FileAccess.open(folder.path_join("41_现场按键.json"),FileAccess.WRITE)
	if file==null:valid=false
	else:
		file.store_string(JSON.stringify(result,"\t",true,true)+"\n")
		file.close()
	await demo.stop_scene()
	if valid and driver.failure.is_empty():
		print("41_KEYS_OK  主线配合三次手记走访，物理帧 ",frames,"  输入事件 ",driver.events,"  共走 ",snappedf(body.step_total,.001)," 米  记录 ",demo.stay.version)
		quit(0)
	else:quit(4)
