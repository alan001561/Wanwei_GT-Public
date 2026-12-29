extends "res://tests/43_walk.gd"

## 连走三间作坊。只发输入事件，等待真实物理帧，不借测试权限拨动轴速或工位。
const Store := preload("res://demo43/43_store.gd")

func _touch_pull(down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 5
	touch.position = root.get_final_transform()*guest.dial.touch_point("cord")
	touch.pressed = down
	send(touch)

func _pull(which: int,opened: bool) -> void:
	var old := guest.mill.snapshot()
	match which:
		0:
			key(KEY_F,true)
			key(KEY_F,true)
			key(KEY_F,false)
		1:
			button(JOY_BUTTON_LEFT_SHOULDER,true)
			button(JOY_BUTTON_LEFT_SHOULDER,true)
			button(JOY_BUTTON_LEFT_SHOULDER,false)
		2:
			_touch_pull(true)
			_touch_pull(true)
			_touch_pull(false)
	var now := guest.mill.snapshot()
	want(guest.last_result.ok and guest.last_result.key==old.work,"朱环必须响应本室")
	want(now.request==old.request+1 and now.sluice==opened,"长按仅一次且闸位正确")
	want(now.work==old.work and old.progress==now.progress and now.reserve==7,"闸柄不能重投")

func _cutoff(which: int,k: String,product: String) -> void:
	if bad:
		return
	var z: float = guest.mill.road.stops[k][0].z-O.z
	await walk(O+Vector3(0,0,z))
	await walk(O+Vector3(14.54,0,z))
	if bad:
		return
	var w := guest.mill.works
	var ring: Node3D = w.lanyards[k]
	var lifted := ring.position.y
	tap(KEY_E)
	await settle(18)
	if not want(guest.last_result.ok and guest.last_stop==k and guest.dial.cord=="停水","本地真实开工 "+k):
		return
	var start_cut := guest.mill.snapshot()
	_pull(which,false)
	await settle(111)
	var coast := guest.mill.snapshot()
	want(coast.speed[0]==0 and coast.speed[3]>.05,"上游已止而末轴仍转 "+k)
	want(start_cut.progress<coast.progress and coast.progress<1 and coast.work==k,"余力只带动余料 "+k)
	want(lifted-ring.position.y>.137 and guest.dial.cord=="复闸","朱环下降和按键提示 "+k)
	tap(KEY_F5)
	await settle(17)
	tap(KEY_F9)
	var loaded := guest.mill.snapshot()
	want(loaded.work==k and not loaded.sluice and absf(loaded.progress-coast.progress)<.000005,"工位关闸存读 "+k)
	await settle(1020)
	var stopped := guest.mill.snapshot()
	await settle(66)
	want(stopped.speed==[0.0,0.0,0.0,0.0] and stopped==guest.mill.snapshot(),"停稳不永动 "+k)
	want(w.feed.chain.size()==29 and not w.water_sheet.visible,"断流收水幕")
	_pull(which,true)
	await settle(580)
	var done := guest.mill.snapshot()
	want(done.work=="" and done.hand==product and done.reserve==7 and guest.mill.kitchen.mass(done)==16,"复闸只产一批 "+k)
	want(absf(lifted-ring.position.y)<.001 and guest.dial.cord.is_empty(),"料出环回位 "+k)
	print("43 朱环实操  ",k,"  ",["键盘 F","手柄左肩","触屏"][which],"  落闸 %.5f  停稳 %.5f  读回 %.5f  " % [start_cut.progress,stopped.progress,loaded.progress],"复闸产出 ",done.hand,"  守恒 ",guest.mill.kitchen.mass(done))
	await walk(O+Vector3(0,0,z))

func _run() -> void:
	if not await boot():
		quit(1)
		return
	guest.store = Store.new(true)
	guest.allow_save = true
	tap(KEY_F)
	want(not guest.last_result.ok and guest.mill.kitchen.state.request==0,"出生点不可隔空拉环")
	await walk(O+Vector3(-3.1,0,-6.65))
	tap(KEY_E)
	want(guest.last_result.ok and guest.mill.kitchen.state.sluice,"入口首次抬闸")
	await walk(O+Vector3(-3.1,0,-5))
	await _cutoff(0,"catch","rice")
	await _cutoff(1,"grind","meal")
	await _cutoff(2,"steam","cakes")
	report()
	print("43 中断实操结束  断言 ",checks,"  失败 ",bad)
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
