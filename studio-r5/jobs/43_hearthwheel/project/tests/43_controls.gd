extends "res://tests/43_walk.gd"

const Store := preload("res://demo43/43_store.gd")

func _btn(code: JoyButton) -> void:
	button(code,true)
	button(code,false)

func _scale(v: Vector2) -> Vector2:
	return root.get_final_transform()*v

func _touch(index: int,p: Vector2,down:=true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _scale(p)
	event.pressed = down
	send(event)

func _drag(index: int,p: Vector2,d: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _scale(p)
	event.relative = _scale(d)-_scale(Vector2.ZERO)
	send(event)

func _mouse(p: Vector2,k: MouseButton,down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = k
	event.position = _scale(p)
	event.pressed = down
	send(event)

func _luminance(c: Color) -> float:
	var v := c.srgb_to_linear()
	return .2126*v.r+.7152*v.g+.0722*v.b

func _contrast(a: Color,b: Color) -> float:
	var x := _luminance(a)
	var y := _luminance(b)
	return (maxf(x,y)+.05)/(minf(x,y)+.05)

func _run() -> void:
	if not await boot():
		quit(1)
		return
	var atlas := guest.atlas
	var dial := guest.dial
	guest.store = Store.new(true)
	guest.allow_save = true
	for pair in [[dial.PAPER,dial.INK],[dial.GOLD,dial.INK],[dial.TEAL,dial.INK],[atlas.INK,atlas.PAPER],[atlas.MOSS,atlas.PAPER],[atlas.RUST,atlas.PAPER]]:
		var ratio := _contrast(pair[0],pair[1])
		want(ratio>=7.0,"文字和描边颜色")
		print("43 颜色对照  ",pair[0].to_html(false),"/",pair[1].to_html(false),"  %.2f 比 1" % ratio)
	key(KEY_W,true)
	tap(KEY_M)
	await process_frame
	await process_frame
	want(atlas.visible and atlas.has_focus(),"展开行旅图并获取焦点")
	want(guest.walker.position.distance_to(O)<.01 and not guest.keys.has(KEY_W),"开图清理行走")
	key(KEY_W,false)
	want(atlas.lines.size()>=12 and atlas.annotations.size()==9,"路线及歇脚点")
	for i in 4:
		await process_frame
		await process_frame
		want(atlas.zoom==i and atlas.scale_px>0,"地图级别 "+str(i))
		want(atlas.rect.has_point(atlas.at(O)),"当前位置必须可见")
		for j in atlas.occupied.size():
			for n in j:
				want(not atlas.occupied[j].intersects(atlas.occupied[n]),"地名避让")
		print("43 地图  级别 ",i,"  每米 %.3f 像素  画布 " % atlas.scale_px,atlas.size,"  参与排布 ",atlas.active_names)
		if i==0:
			_mouse(atlas.origin,MOUSE_BUTTON_WHEEL_UP,true)
		elif i==1:
			_btn(JOY_BUTTON_RIGHT_SHOULDER)
		elif i==2:
			tap(KEY_EQUAL)
	_btn(JOY_BUTTON_DPAD_DOWN)
	_btn(JOY_BUTTON_DPAD_DOWN)
	want(atlas.cursor==2,"手柄选择西缆")
	_btn(JOY_BUTTON_A)
	want(not atlas.visible and guest.chosen=="D42_43" and not atlas.has_focus(),"手柄确认后回到行走")
	tap(KEY_L)
	tap(KEY_N)
	tap(KEY_T)
	tap(KEY_F5)
	tap(KEY_L)
	tap(KEY_N)
	tap(KEY_T)
	tap(KEY_M)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	want(guest.chosen=="D43_44","键盘改向")
	tap(KEY_F9)
	want(guest.chosen=="D42_43" and guest.mill.low and guest.mill.rainfall==1 and guest.mill.darkness==1,"保存引导、夜雨和细节")
	_btn(JOY_BUTTON_BACK)
	var middle := atlas.origin
	_touch(3,middle-Vector2(102,0))
	_touch(7,middle+Vector2(102,0))
	_drag(3,middle-Vector2(102,0),Vector2.ZERO)
	_drag(7,middle+Vector2(26,0),Vector2(-76,0))
	want(atlas.zoom==2 and guest.fingers.size()==2,"双指缩小")
	_touch(7,middle,false)
	_drag(3,middle,Vector2(57,18))
	want(atlas.pan.length()>1.0,"单指移图")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	want(guest.fingers.is_empty() and guest.pinch_span==0,"图内失焦")
	_touch(4,atlas.row_rects[1].get_center())
	_touch(4,atlas.row_rects[1].get_center(),false)
	want(not atlas.visible and guest.chosen=="return","触屏选路")
	_touch(6,Vector2(142,712))
	_touch(7,Vector2(909,391))
	var angle := guest.yaw
	_drag(6,Vector2(142,638),Vector2(0,-74))
	_drag(7,Vector2(976,393),Vector2(67,2))
	for j in 18:
		await frame()
	want(guest.fingers.size()==2 and guest.touch_move.length()>.49 and guest.yaw!=angle and foot.distance_to(O)>.44,"多指同时移动和转头")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var still := foot
	await settle(8)
	want(guest.fingers.is_empty() and guest.touch_move==Vector2.ZERO and guest.sticks.is_empty() and foot.distance_to(still)<.02,"失焦清理多指及手柄")
	if not bad:
		await walk(O+Vector3(-3.1,0,-6.64))
		_touch(9,dial.touch_point("act"))
		_touch(9,dial.touch_point("act"),false)
		want(guest.mill.kitchen.state.sluice,"触屏动手抬闸")
		_touch(10,dial.touch_point("map"))
		want(atlas.visible,"触屏地图")
		_touch(10,dial.touch_point("map"),false)
		_btn(JOY_BUTTON_B)
		want(not atlas.visible and guest.fingers.is_empty(),"关闭地图")
	print("43 操控完成  断言 ",checks,"  失败 ",bad,"  无窗口事件模拟，未接触摸设备")
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
