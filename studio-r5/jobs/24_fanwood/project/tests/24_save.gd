extends SceneTree
## 中断工况固定起点，切场景前走真实 F5 和两页读写。此项不产生任何道路里程。
const Walk=preload("res://demo/24_walk.gd")
const Pantry=Walk.Area24.Pantry
const P=Walk.P
const A=Walk.A
const Slot=Walk.Slot
var began:=0
var checks:=0
var failures:=0
var label:=""
var scene:PackedScene
var game:Walk
var notices:=PackedStringArray()
var boots:=0

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if began and Time.get_ticks_msec()-began>90000:
		printerr("失败  存档专项未在时限内结束")
		quit(3)
	return false

func _check(ok:bool,msg:String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("失败  ",msg)
	return ok

func _open() -> bool:
	game=scene.instantiate()
	game.use_test_slot(label)
	root.add_child(game)
	current_scene=game
	game.zone.set_physics_process(false)
	game.zone.feedback.connect(func(id:String,_message:String,_p:Vector3):notices.append(id))
	await physics_frame
	await physics_frame
	boots+=1
	return _check(game.booted and game.slot!=null and game.slot.root.get_file()==label and game.zone.actor==null,"仅挂入空白隔离槽，保留无角色入口")

func _close() -> void:
	if game!=null:
		game.zone.sound.cut()
		current_scene=null
		game.queue_free()
		game=null
		await process_frame
		await process_frame

func _key(code:Key,down:bool,echo:=false) -> void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.pressed=down
	key.echo=echo
	root.push_input(key,true)

func _tap(code:Key) -> void:
	_key(code,true)
	await physics_frame
	_key(code,true,true)
	_key(code,true)
	await physics_frame
	_key(code,false)
	await physics_frame

func _reopen(tag:String) -> bool:
	var seq:=game.slot.epoch
	var data:=game.zone.snapshot()
	var place:=game.zone.bag.safe
	await _tap(KEY_F5)
	if not _check(game.save_status==OK and game.save_count==1 and game.slot.epoch==seq+1 and not game.finished,"F5 只存一次，继续试玩"): return false
	await _close()
	if not await _open(): return false
	var b:=game.zone.bag
	if not _check(game.loaded and game.slot.epoch==seq+1 and game._read_notices.is_empty() and game.motor.feet.distance_to(place)<.001,"重进恢复上一安全地面"): return false
	for field:String in data:
		if field in ["turn","wheel","heat","clock"]: _check(absf(data[field]-game.zone.snapshot()[field])<.000001,tag+" "+field+" 实数回读")
		elif field=="safe": _check(game.motor.feet.distance_to(place)<.001,"安全点保持")
		else: _check(data[field]==game.zone.snapshot()[field],tag+" "+field+" 回读")
	print("隔离存退  ",tag,"  页序 ",game.slot.epoch,"  脚点 ",game.motor.feet,"  扇穗 ",b.grain,"  粉 ",b.flour,"  饼 ",b.buns,"  磨弧 %.6f  蒸秒 %.6f"%[b.turn,b.heat])
	return true

func _at(id:String) -> bool:
	var p:=P.point(id)
	var target:=p+p.direction_to(A.at(P.STOPS[id][0]))*(2.7 if id=="bench" else 2.1)
	game.motor.reseat(target)
	return _check(game.zone.near(game.motor.feet)==id and not game.zone.blocked(target),"隔离起点有效 "+id)

func _fault_pages(state:Dictionary) -> void:
	var clean:=Slot.new(label+"_pages")
	if not _check(not DirAccess.dir_exists_absolute(clean.root) and clean.store(state)==OK,"故障页另存独立槽"): return
	var bad:=state.duplicate(true)
	bad.erase("flour")
	var missing:=Slot.envelope(bad,2)
	var invalid:=JSON.parse_string(Slot.envelope(state,2)) as Dictionary
	invalid.hash="000"
	var cases:={
		"外层格式有误":"{",
		"摘要不符":JSON.stringify(invalid),
		"序号与页位不符":Slot.envelope(state,3),
		"24_fanwood.flour 缺字段":missing
	}
	for message:String in cases:
		var file:=FileAccess.open(clean.file(2),FileAccess.WRITE)
		if not _check(file!=null,"写仅用于当前工况的临时坏页"): return
		file.store_string(cases[message])
		file.close()
		var newer:=Slot.new(label+"_pages")
		var old:=newer.load_page()
		_check(newer.epoch==1 and old.get("buns")==state.buns and newer.report.size()==1 and newer.report[0].contains(message),"精确指出损坏原因并回退 "+message)
		print("副页注入  ",newer.report,"  有效页 ",newer.epoch)
	_check(clean.store(state)==OK and clean.epoch==2 and clean.load_page().get("buns")==state.buns and clean.report.is_empty(),"重写并重读破损试验页")
	var huge:=state.duplicate(true)
	huge.requests=[]
	for j in 192: huge.requests.append("风".repeat(132)+str(j))
	_check(clean.store(huge)==ERR_INVALID_DATA and clean.epoch==2 and clean.load_page().get("buns")==state.buns,"超页禁止覆盖原页")

func _invalid_inputs(state:Dictionary) -> void:
	var zone:=game.zone
	var corrupt:={
		"grain":-1,"flour":32,"buns":.5,"owner":14,"schema":false,"clock":INF,
		"requests":["same","same"],"turn":Pantry.GRIND,"heat":1.5,"read":["mill"],
		"picked":["other"],"safe":[1,"x",3],"served":1
	}
	var before:=JSON.stringify(zone.snapshot())
	for key:String in corrupt:
		var invalid:=state.duplicate(true)
		invalid[key]=corrupt[key]
		zone.restore(invalid)
		_check(not zone.last_report.is_empty() and JSON.stringify(zone.snapshot())==before,"坏字段拒绝且内存不变 "+key)
	for bad:Vector3 in [Vector3(6144,-300,160),A.START+Vector3.UP*6.,A.end_of_trip("D24_29"),P.point("steam")+Vector3.RIGHT*.63]:
		var page:=state.duplicate(true)
		page.safe=[bad.x,bad.y,bad.z]
		zone.restore(page)
		_check(zone.last_report.size()==1 and zone.last_report[0].contains("24_fanwood.safe") and zone.bag.safe==A.START and zone.bag.buns==1,"越界、悬空或堵塞时仅回安全地坪 "+str(bad))
		print("异常落点  ",bad,"  ",zone.last_report)
	var levels:=zone.land.levels(Vector3(4076,-228,-126))
	for h:float in levels:
		var page:=state.duplicate(true)
		page.safe=[4076,h,-126]
		zone.restore(page)
		_check(zone.last_report.is_empty() and absf(zone.bag.safe.y-h)<.002,"重进保持原层 "+str(h))
		print("分层重进  ",zone.bag.safe)
	zone.restore(state)

func _play() -> bool:
	if not await _open(): return false
	var b:=game.zone.bag
	var craft:=game.zone.craft
	_check(game.started_empty and not game.loaded and game.slot.epoch==0 and game.slot.report[0].begins_with("缺档"),"空档从出生点开始")
	for j in 22: game.zone.advance_mill(.63)
	_check(b.wheel!=0. and b.ground==0 and b.flour==0 and not craft.powder.visible,"空磨无粉")
	if not _at("mill"): return false
	await _tap(KEY_E)
	_check(not b.grinding and game.last_action.contains("空着"),"没有穗时不能开磨")
	if not _at("steam"): return false
	await _tap(KEY_E)
	_check(not b.steaming and game.last_action.contains("实磨"),"没有粉时不能蒸饼")
	if not _at("grain"): return false
	var first:=game.zone.interact(game.motor.feet,"trial_1")
	_check(b.grain==2 and first==P.STOPS.grain[5],"首穗真实入袋")
	if not _at("mill"): return false
	_check(game.zone.interact(game.motor.feet,"trial_1").contains("已记下") and b.grain==2,"跨物件重放凭条不结算")
	_check(game.zone.interact(game.motor.feet,"穗".repeat(141)).contains("太长") and b.grain==2,"过长凭条不能污染存档")
	game.zone.interact(game.motor.feet,"scoop")
	_check(b.grinding and b.grain==1 and not craft.powder.visible and craft.meal.visible,"斗里有料但转角为零时不显示粉")
	var angle:=b.wheel
	for drive:float in [0.,-1.,0.,-2.]:
		game.zone.advance_mill(.9,drive)
	_check(b.wheel==angle and b.turn==0. and b.flour==0 and not craft.powder.visible,"停轮和反向信号不出粉")
	for n in 15: game.zone.advance_mill(.17,.67)
	var partial:=b.turn
	var height:=craft.powder.position.y
	if not _check(partial>0. and partial<Pantry.GRIND and b.flour==0 and craft.powder.visible and craft.meal.visible,"磨到半途的实物状态"): return false
	if not await _reopen("投穗后"): return false
	b=game.zone.bag
	craft=game.zone.craft
	_check(absf(b.turn-partial)<.000001 and b.grinding and absf(craft.powder.position.y-height)<.000001 and b.grain==1,"供料进度及粉丘还原")
	_check(game.zone.interact(game.motor.feet,"scoop").contains("已记下") and b.grain==1,"存退后同一投穗请求不重复扣料")
	game.zone.advance_mill(.93,0.)
	_check(b.turn==partial and b.flour==0,"恢复后停轮不追算断开时长")
	var integrated:=partial
	var old:=b.wheel
	for i in 900:
		game.zone.advance_mill(1./60.)
		integrated+=wrapf(b.wheel-old,0.,TAU)*3.8
		old=b.wheel
		if not b.grinding: break
		if b.flour>0 or absf(integrated-b.turn)>.00001: return _check(false,"实磨转角与粉量脱节")
	_check(integrated>=Pantry.GRIND-1.e-6 and integrated<Pantry.GRIND+.05 and notices.count("powder")==1 and b.ground==1 and b.flour==1,"实测两圈后只结一碗")
	print("积分  由水轮相邻角独立复算 %.7f 圈  完成事件 %d  成粉 %d"%[integrated/TAU,notices.count("powder"),b.flour])
	if not _at("steam"): return false
	await _tap(KEY_E)
	for i in 11: game.zone.advance_mill(.15)
	if not await _reopen("笼内有汽"): return false
	b=game.zone.bag
	craft=game.zone.craft
	_check(b.steaming and craft.smoke[0].visible and craft.hearth.visible and not craft.fresh.visible and is_equal_approx(b.heat,1.65),"中断恢复炉火和蒸汽")
	await _tap(KEY_E)
	for i in 21: game.zone.advance_mill(.1)
	_check(b.steaming and b.buns==0 and not craft.fresh.visible,"开笼前 0.05 秒无饼")
	game.zone.advance_mill(.05)
	for i in 15: game.zone.advance_mill(.51)
	_check(not b.steaming and b.cooked==1 and b.buns==2 and notices.count("cooked")==1 and craft.fresh.visible,"足时仅出一笼，载入不追发事件")
	if not _at("bench"): return false
	await _tap(KEY_E)
	await _tap(KEY_E)
	_check(b.served and b.buns==1 and notices.count("bench")==1,"留席幂等")
	_fault_pages(game.zone.snapshot())
	_invalid_inputs(game.zone.snapshot())
	var wind:Dictionary=game.zone.land.winds[1]
	var p:Vector3=game.zone.land.sample(wind.road,lerpf(wind.f,wind.t,.23)).p
	game.motor.reseat(p)
	var safe:=game.motor.feet
	_key(KEY_SPACE,true)
	for j in 40: await physics_frame
	if not _check(game.motor.sailing and game.motor.lift>2. and b.safe.distance_to(safe)<.001,"按键借风，未覆盖安全地面"): return false
	print("空中手存  身位 ",game.motor.feet,"  最近安全点 ",safe)
	if not await _reopen("空中按 F5"): return false
	_check(game.motor.feet.distance_to(safe)<.001 and game.motor.lift==0. and not game.motor.sailing and game.zone.craft.supper.visible and game.zone.craft.hearth.visible,"空中中断落地且留席与炉火仍在")
	return true

func _exercise() -> void:
	began=Time.get_ticks_msec()
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	label="verify24_save_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(Slot.new(label).root):
		quit(2)
		return
	print("隔离中断测试  工序时钟逐步驱动  工位间设置测试起点  按键存档后销毁再实例化  不计里程")
	scene=load(ProjectSettings.get_setting("application/run/main_scene"))
	var ok:=await _play()
	await _close()
	print("存档汇总  断言 ",checks,"  失败 ",failures,"  独立入口实例 ",boots,"  引擎静态峰值字节 ",OS.get_static_memory_peak_usage())
	if ok and failures==0: print("24_fanwood 中断恢复通过")
	quit(0 if ok and failures==0 else 1)
