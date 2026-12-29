extends SceneTree
## 不暂停物理回调，不设置脚底坐标，不手动推进蜂场。只向根视口发送按键。
const Main=preload("res://demo/30_journey.tscn")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const P:=Map.NS
const B:=Map.BASE
var game
var checks:=0
var failures:=0
var start_time:=0
var first_frame:=0

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, what: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("连贯操控失败 · ",what,"  脚底相对入口 ",game.walker.position-B,"  提示 ",game.hud.note)
	return ok

func _key(code: Key, down: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	root.push_input(event,true)

func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func _stride(code: Key, target: float, keep_held:=false) -> bool:
	var axis:=0 if code in [KEY_A,KEY_D] else 2
	var direction:float=-1. if code in [KEY_W,KEY_A] else 1.
	var braking:=0.19 if game.region.sim.s.carrying!="" else 0.27
	_key(code,true)
	for j in 220:
		await physics_frame
		var distance:float=(target-(game.walker.position[axis]-B[axis]))*direction
		if distance<(.06 if keep_held else braking): break
	if not keep_held:
		_key(code,false)
		for j in 11: await physics_frame
	var diff:float=absf(target-(game.walker.position[axis]-B[axis]))
	return _check(diff<.165 and game.walker.is_on_floor(),"行走到 "+str(target))

func _nearest(id: String) -> bool:
	return _check(game.region.nearest(game.walker.position)==P+id,"走近 "+id)

func _exercise() -> void:
	var sim=game.region.sim
	if not _check(game.startup=="新档" and game.is_physics_processing() and game.region.is_physics_processing(),"主场景自主运行"): return
	if not await _stride(KEY_W,-5.97) or not _nearest("first"): return
	_tap(KEY_E)
	if not _check(sim.s.bed[P+"first"].plant==0,"种花"): return
	if not await _stride(KEY_W,-12.54): return
	if not await _stride(KEY_D,3.59) or not _nearest("marten"): return
	_tap(KEY_E)
	if not _check(sim.s.soothed,"安抚小獾"): return
	if not await _stride(KEY_A,1.22) or not _nearest("arch"): return
	for j in 420:
		if sim.resident(P+"arch").stage==2: break
		await physics_frame
	if not _check(sim.resident(P+"arch").pending==3 and sim.resident(P+"arch").stock==4,"自动访花后待封三份"): return
	_tap(KEY_R)
	if not _check(sim.s.carrying==P+"colony_00","按 R 搬巢"): return
	var family:Dictionary=sim.in_hand().duplicate(true)
	if not await _stride(KEY_A,-4.36,true): return
	if not _check(game.pace.length()>3. and game.key_state.has(KEY_A),"正在携箱行走"): return
	var spot:Vector3=game.walker.position
	var before:Dictionary=sim.snapshot()
	_tap(KEY_F5)
	if not _check(game.journal.opened!="" and sim.s==before,"边走边存"): return
	for j in 17: await physics_frame
	if not _check(game.walker.position.distance_to(spot)>.85 and sim.in_hand()==family,"保存后继续移动，未封蜜保持"): return
	_tap(KEY_F9)
	if not _check(game.walker.position.distance_to(spot)<.01 and before==sim.s,"行进中读回现场"): return
	if not _check(game.key_state.is_empty() and game.pace.is_zero_approx(),"读档清除持续按键和惯性"): return
	for j in 13: await physics_frame
	_key(KEY_A,false)
	var drift:Vector3=game.walker.position-spot
	var horizontal:=Vector2(drift.x,drift.z).length()
	if not _check(horizontal<.001 and absf(drift.y)<.01 and sim.in_hand()==family,"重载后松手不漂移"): return
	print("按键存读  ",game.journal.opened,"  脚底 ",spot,"  持箱 ",family.uid,"  待封 ",family.pending,"  水平偏移 %.5f 米  贴地校正 %.5f 米"%[horizontal,absf(drift.y)])
	if not await _stride(KEY_S,-9.42): return
	if not await _stride(KEY_A,-7.53) or not _nearest("lean"): return
	_tap(KEY_E)
	if not _check(sim.s.carrying=="" and sim.s.migrations==1,"按 E 入台"): return
	_tap(KEY_E)
	if not _check(sim.s.honey==0,"未封不可收"): return
	for j in 143:
		if sim.resident(P+"lean").pending==0: break
		await physics_frame
	if not _check(sim.resident(P+"lean").stock==7,"物理时钟自主封盖"): return
	_tap(KEY_E)
	_tap(KEY_E)
	var actual:Dictionary=sim.resident(P+"lean")
	_check(sim.s.gathered==3 and sim.s.honey==3 and actual.stock==4 and actual.pending==0 and actual.uid==family.uid,"连收只拿三份，保底四份")
	print("按键安放  ",actual.site,"  收取 ",sim.s.gathered,"  留粮 ",actual.stock,"  待封 ",actual.pending)

func run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	game=Main.instantiate()
	game.test_id="t%d_%d_live"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.can_quit=false
	root.add_child(game)
	start_time=Time.get_ticks_msec()
	first_frame=Engine.get_physics_frames()
	await physics_frame
	await physics_frame
	await _exercise()
	var ticks:=Engine.get_physics_frames()-first_frame
	var duration:=Time.get_ticks_msec()-start_time
	_check(ticks>500 and checks>=23 and game.is_physics_processing() and game.region.is_physics_processing(),"完整物理时钟与按键序列")
	game.queue_free()
	await process_frame
	await process_frame
	print("30_连贯操控结束  物理帧 ",ticks,"  毫秒 ",duration,"  检查 ",checks,"  失败 ",failures)
	quit(1 if failures else 0)
