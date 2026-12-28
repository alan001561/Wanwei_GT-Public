extends "res://tests/16_route_test.gd"

# 用引擎的自动帧走一趟。只经视口输入，场景所有处理开关都由演示自己管理。
const Slot := "res://.cloudwell16/test_live/"
var callbacks := 0

func press(code: Key) -> void:
	key(code,true)
	key(code,false)

func tick_real(n: int) -> void:
	for i in n:
		var p: Vector3 = g.pivot.position
		await physics_frame
		var now: Vector3 = g.pivot.position
		var dx:=p.distance_to(now)
		largest=maxf(largest,dx)
		frames+=1
		check(dx<.22,"自动帧越步")
		check(not g.district.blocked(now) and absf(g.district.floor_height(now)-now.y)<.013,"自动帧落脚")
		check(g.camera.current and g.camera.global_position.is_finite(),"自动帧镜头")

func enter() -> void:
	g=Main.instantiate()
	g.logbook.folder=Slot
	root.add_child(g)
	w=g.district.water
	await tick_real(4)
	check(g.logbook.folder==Slot and g.logbook.folder!=g.logbook.LIVE,"隔离卷")
	check(g.pivot.position==Plan.SPAWN and g.mode=="play","自动帧开局")
	check(g.is_physics_processing() and g.is_processing() and g.district.is_processing(),"场景正常处理")

func leave() -> void:
	note_resources()
	callbacks+=int(g.hud.draw_calls)
	await release_scene()

func aim_to(v: Vector3) -> void:
	v.y=0
	var input:=v.normalized().rotated(Vector3.UP,-g.yaw)*clampf(v.length()*.66,.12,1.0)
	axis(JOY_AXIS_LEFT_X,analog(input.x))
	axis(JOY_AXIS_LEFT_Y,analog(input.z))

func approach(id: String) -> bool:
	await tick_real(8)
	check(g.guide.id==id,"路线目标 "+id)
	for i in 1900:
		if g.nearest.get("id")==id and g.guide.distance<1.22:
			axis(JOY_AXIS_LEFT_X,0)
			axis(JOY_AXIS_LEFT_Y,0)
			await tick_real(14)
			check(g.nearest.get("id")==id,"松杆后仍可交互")
			print("自动帧 · ",where(),"，水序 ",w.tier(),"，谷 ",w.grain,"，饭 ",w.meal)
			return true
		aim_to(g.guide.p-g.pivot.position)
		await tick_real(1)
	check(false,"找不到交互点 "+id)
	return false

func operate(event: String) -> void:
	press(KEY_E)
	check(g.last_reply.get("event","?")==event and g.last_reply.get("ok")==not event.is_empty(),"交互 "+event)
	if not event.is_empty():
		visits.append(event)

func suspend_check() -> void:
	key(KEY_W,true)
	await tick_real(5)
	g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var at: Vector3=g.pivot.position
	var elapsed: int=w.elapsed_ms
	await tick_real(10)
	check(at==g.pivot.position and elapsed==w.elapsed_ms and g.controls.motion().is_zero_approx(),"失焦停步停水")
	g.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tick_real(10)
	check(at==g.pivot.position and w.elapsed_ms>elapsed,"复焦清键、恢复时间")
	for page in [KEY_ESCAPE,KEY_TAB]:
		press(page)
		await tick_real(2)
		elapsed=w.elapsed_ms
		key(KEY_D,true)
		await tick_real(14)
		check(w.elapsed_ms==elapsed and at==g.pivot.position,"手记和路图停步停水")
		press(page)
		await tick_real(6)
		check(w.elapsed_ms>elapsed and at==g.pivot.position and g.controls.motion().is_zero_approx(),"关页恢复，松开残留键")
		key(KEY_D,false)
	key(KEY_W,false)
	print("失焦、复焦、手记、路图 · 原位 ",at-Plan.SPAWN,"，再开水序 ",w.elapsed_ms," 毫秒")

func run_live() -> void:
	await enter()
	key(KEY_W,true)
	await tick_real(22)
	key(KEY_W,false)
	await tick_real(12)
	check(g.travel>1 and g.clock>.5,"引擎自动驱动移动")
	if not await approach("16_cloudwell/story/00"):
		return
	operate("join")
	operate("")
	await suspend_check()
	if not await approach("16_cloudwell/field/00"):
		return
	await tick_real(1)
	for i in 520:
		if w.elapsed_ms>=8210:
			break
		await tick_real(1)
	check(w.tier()==2 and w.wet[5]>0 and w.wet[6]==0,"第二级等待水到")
	operate("harvest")
	press(KEY_ESCAPE)
	press(KEY_F5)
	var old: Dictionary=g.district.snapshot()
	var old_pos: Vector3=g.pivot.position
	check(g.logbook.records().size()>0 and old.grain==1,"暂停页保存一束谷")
	await leave()
	await enter()
	press(KEY_F9)
	check(old==g.district.snapshot() and g.pivot.position.distance_to(old_pos)<.002,"自动帧存退后重建，首帧精确还原")
	print("自动帧读回 · ",old.elapsed_ms," 毫秒，湿度 ",old.wet,"，脚下位差 ",g.pivot.position.distance_to(old_pos))
	operate("")
	if not await approach("16_cloudwell/story/05"):
		return
	operate("cook")
	await tick_real(120)
	operate("")
	press(KEY_F5)
	var steam: int=w.steam_ms
	await tick_real(19)
	press(KEY_F9)
	check(w.meal==W.Meal.COOKING and w.steam_ms==steam and w.grain==0,"蒸制中继续，谷不再扣")
	await tick_real(145)
	operate("take")
	await tick_real(2)
	press(KEY_F5)
	await leave()
	await enter()
	press(KEY_F9)
	await tick_real(2)
	check(w.meal==W.Meal.CARRIED and g.district.land.visible_items.rice_tray.visible,"携饭重进，托盘复原")
	operate("")
	if not await approach("16_cloudwell/story/01"):
		return
	operate("share")
	operate("")
	if not await approach("16_cloudwell/return"):
		return
	operate("finish")
	await tick_real(3)
	check(g.mode=="end" and not g.district.is_processing() and g.hud.visible,"回程结页")
	var done: Dictionary=g.district.snapshot()
	press(KEY_E)
	check(g.mode=="play" and g.pivot.position==Plan.SPAWN and not w.joined and not g.district.land.visible_items.second_setting.visible,"结束页重新出发")
	await tick_real(3)
	press(KEY_F9)
	check(done==g.district.snapshot() and w.meal==W.Meal.SHARED and w.grain==0 and w.clipped==1,"重开不覆盖上卷")
	check(g.district.land.visible_items.second_setting.visible and g.district.land.gardens[0].cut,"同席与短茬")
	print("结束页回读 · ",where(),"，同席 ",w.meal==W.Meal.SHARED,"，首田留茬 ",g.district.land.gardens[0].cut)

func test() -> void:
	before_visitor=fingerprint()
	var start:=Time.get_ticks_msec()
	await run_live()
	if is_instance_valid(g):
		await leave()
	check(before_visitor==fingerprint(),"访客卷不变")
	check(visits==["join","harvest","cook","take","share","finish"],"完整旅程")
	report_resources()
	print("引擎自动帧 ",frames,"，输入 ",injections,"，移动 %.2f 米，最大单步 %.4f 米"%[walked,largest],"，界面绘制通知 ",callbacks,"（无窗口，无像素结论）")
	print("经过 ",visits,"，检查 ",checks,"，失败 ",errors,"，用时 ",Time.get_ticks_msec()-start," 毫秒，访客卷不变 ",before_visitor==fingerprint())
	quit(1 if errors else 0)
