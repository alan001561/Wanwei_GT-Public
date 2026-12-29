extends SceneTree

const Demo=preload("res://demo/42_guest.tscn")
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const Walker=preload("42_traverse.gd")
var guest
var d
var chart
var errors:=[]
var passed:=0

func _initialize() -> void:
	call_deferred("run")

func ok(val:bool,title:String) -> void:
	if not val: errors.append(title)
	else: passed+=1
	print(("通过　" if val else "失败　")+title)

func _frames(n:int) -> void:
	for i in n: await physics_frame

func _key(code:int,on:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=on
	root.push_input(event,true)

func _tap(code:int) -> void:
	_key(code,true)
	_key(code,false)
	await _frames(2)

func _button(code:int) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=code
	for state in [true,false]:
		event.pressed=state
		root.push_input(event,true)
		await physics_frame

func _mouse(code:int,at:Vector2,on:bool=true) -> void:
	var event:=InputEventMouseButton.new()
	event.position=at
	event.button_index=code
	event.pressed=on
	root.push_input(event,true)

func _move(delta:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.relative=delta
	event.position=Vector2(521,400)
	root.push_input(event,true)

func _touch(id:int,pos:Vector2,down:bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.pressed=down
	event.position=pos
	event.index=id
	root.push_input(event,true)

func _drag(id:int,pos:Vector2,delta:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.relative=delta
	event.position=pos
	event.index=id
	root.push_input(event,true)

func _chart() -> void:
	_key(KEY_D,true)
	_mouse(MOUSE_BUTTON_RIGHT,Vector2(434,224))
	await _tap(KEY_TAB)
	ok(chart.visible and chart.has_focus() and not guest.rotate_mouse and guest.keys.is_empty(),"打开地图清理按键与看向")
	var q:Vector3=guest.body.position
	await _button(JOY_BUTTON_Y)
	chart.arrange()
	var marks:=[]
	for c in chart.cards: marks.append(c.key)
	ok(marks.has("end_D41_42") and marks.has("end_D42_43") and marks.has("end_D37_42") and marks.has("look"),"全景有三关与回望奇观 "+str(marks))
	ok(chart.traces.size()==15 and chart.basin_lines.size()==6,"地图取十五段实路与六条百段池岸")
	for key in L.KEYS:
		var pair:Array=chart.returning[key]
		var pts:PackedVector3Array=pair[0]
		var gap:=0.
		var invalid:=0
		for j in range(1,pts.size()):
			var edge:=pts[j-1].distance_to(pts[j])
			for k in ceili(edge):
				var a:=pts[j-1].lerp(pts[j],k/edge)
				if d.blocked(a) and (j!=1 or k>0): invalid+=1
				gap=maxf(gap,absf(d.floor_height(a)-a.y))
		ok(pts[-1]==L.S and gap<.085 and invalid==0,key+" 返程线逐米采样 %.1f 米，受阻 %d，贴地差 %.5f 米"%[pair[1][-1],invalid,gap])
	await _button(JOY_BUTTON_X)
	var before:float=chart.zoom
	await _button(JOY_BUTTON_DPAD_UP)
	ok(chart.zoom>before and d.rain==0.,"地图内十字键只缩放")
	var anchor:=Vector2(540.,373.)
	var fixed:Vector2=chart.center+(anchor-chart.size*.5)/chart.zoom
	_mouse(MOUSE_BUTTON_WHEEL_UP,anchor)
	ok(fixed.distance_to(chart.center+(anchor-chart.size*.5)/chart.zoom)<.0001,"滚轮缩放锚点不漂移")
	var old_center:Vector2=chart.center
	_mouse(MOUSE_BUTTON_LEFT,anchor)
	_move(Vector2(27,5))
	_mouse(MOUSE_BUTTON_LEFT,anchor+Vector2(27,5),false)
	ok(old_center.distance_to(chart.center)>.5,"鼠标拖动平移")
	_touch(2,Vector2(400,410),true)
	_touch(3,Vector2(700,410),true)
	before=chart.zoom
	_drag(2,Vector2(300,410),Vector2(-100,0))
	_touch(2,Vector2(300,410),false)
	_touch(3,Vector2(700,410),false)
	ok(chart.zoom>before and chart.pointers.is_empty(),"双指缩放与触点回收")
	var reached:={}
	var overlaps:=0
	var visible_story:=0
	for i in chart.focus_list.size():
		await _button(JOY_BUTTON_DPAD_RIGHT)
		chart.arrange()
		reached[chart.pick]=true
		for b in chart.cards.size():
			var entry:Dictionary=chart.cards[b]
			if entry.key==chart.pick and d.layout.places[chart.pick].kind=="story": visible_story+=1
			for j in b:
				if entry.box.intersects(chart.cards[j].box): overlaps+=1
	ok(reached.size()==chart.focus_list.size() and visible_story==12 and overlaps==0,"手柄可聚焦 %d 点，近景覆盖 %d 处叙事，文字互叠 %d"%[reached.size(),visible_story,overlaps])
	await _button(JOY_BUTTON_A)
	ok(not chart.pin.is_empty() and not guest.request_use and guest.last_event.is_empty(),"手柄地图标记不误触交互")
	await _button(JOY_BUTTON_B)
	ok(not chart.visible and not chart.has_focus() and guest.body.position.distance_to(q)<.034,"切图时角色没继续走，关闭释放焦点")
	await _tap(KEY_F)
	await _tap(KEY_H)
	ok(guest.hud.large and guest.hud.help,"反馈文字放大与帮助")
	await _tap(KEY_ESCAPE)
	ok(not guest.hud.help and not guest.request_use,"退出提示不触发取用")
	for col:Color in [guest.hud.rice,guest.hud.teal,guest.hud.honey]:
		var contrast:float=(col.srgb_to_linear().get_luminance()+.05)/(guest.hud.ink.srgb_to_linear().get_luminance()+.05)
		ok(contrast>=4.5,"HUD 字与实色描边的设计对比 %.2f"%contrast)
	for tint:Color in [chart.INK,chart.JADE,chart.RED]:
		var contrast:float=(chart.PAPER.srgb_to_linear().get_luminance()+.05)/(tint.srgb_to_linear().get_luminance()+.05)
		ok(contrast>=4.5,"潮图纸面与字的设计对比 %.2f"%contrast)
	print("无窗口画布逻辑尺寸 ",chart.size,"，无实屏像素采样")

func _touches() -> void:
	var start:Vector3=guest.body.position
	var original:float=guest.yaw
	_touch(4,Vector2(179,452),true)
	_touch(5,Vector2(921,452),true)
	_touch(6,Vector2(120,540),true)
	_drag(4,Vector2(179,369),Vector2(0,-83))
	_drag(5,Vector2(1028,440),Vector2(107,-12))
	_touch(6,Vector2(120,540),false)
	await _frames(11)
	ok(guest.movement_finger==4 and guest.touch_move.length()>.9 and absf(guest.yaw-original)>.36 and guest.body.position.distance_to(start)>.2,"左指行走、右指转向，第三指不抢占")
	_drag(5,Vector2(921,452),Vector2(-107,12))
	_touch(5,Vector2(921,452),false)
	ok(not guest.request_use,"拖回起点不当作轻触")
	_key(KEY_W,true)
	_mouse(MOUSE_BUTTON_RIGHT,Vector2(520,305))
	var stick:=InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_LEFT_X
	stick.axis_value=.82
	root.push_input(stick,true)
	guest.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(20)
	ok(guest.touch_move==Vector2.ZERO and guest.movement_finger<0 and guest.keys.is_empty() and guest.sticks.is_empty() and guest.drags.is_empty() and not guest.rotate_mouse and guest.body.velocity.length()<.02,"失焦清理所有设备，惯性结束后静止")
	_touch(8,Vector2(92,61),true)
	_touch(8,Vector2(92,61),false)
	ok(chart.visible,"触屏地名打开潮图")
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	ok(not chart.visible and not guest.request_use,"手柄收图不泄漏到行走层")

func _under() -> void:
	var walk:=Walker.new(self,guest)
	walk._joy(JOY_BUTTON_LEFT_SHOULDER,true)
	await walk._path([L.S,L.p(0,-8.4),L.p(-2.59,-8.4)])
	walk._joy(JOY_BUTTON_LEFT_SHOULDER,false)
	ok(walk.failures.is_empty() and guest.body.position.distance_to(L.p(-2.59,-8.4))<.42,"镜头受验点由输入实走到达")
	for i in 8: _mouse(MOUSE_BUTTON_WHEEL_DOWN,Vector2(412,315))
	_mouse(MOUSE_BUTTON_RIGHT,Vector2(559,350))
	_move(Vector2(PI/.008,-245.))
	var maximum:=0.
	var delta:=0.
	var min_eye:=INF
	for i in 84:
		var old:float=guest.immersion
		await physics_frame
		maximum=maxf(maximum,guest.immersion)
		delta=maxf(delta,absf(guest.immersion-old))
		min_eye=minf(min_eye,guest.eye_distance)
	var submerged_y:float=guest.camera.position.y
	_move(Vector2(42.,284.))
	_mouse(MOUSE_BUTTON_RIGHT,Vector2(559,350),false)
	for i in 90:
		var old:float=guest.immersion
		await physics_frame
		delta=maxf(delta,absf(guest.immersion-old))
	ok(maximum>.94 and guest.immersion<.01 and delta<.105 and min_eye>.21,"镜头跨水线并退回，最高混合 %.3f，最大帧差 %.4f，最低眼位附近 Y %.3f"%[maximum,delta,submerged_y])
	await _tap(KEY_R)
	await _tap(KEY_N)
	await _tap(KEY_L)
	await _tap(KEY_M)
	var synced:bool=guest.sound.muted and d.lite and d.palette.night==1. and d.palette.rain==1. and not d.pools.upper.visible
	for m in d.palette.water:
		synced=synced and m.get_shader_parameter("simple") and m.get_shader_parameter("rain")==1. and absf(m.get_shader_parameter("swell")-L.phase(d.seconds))<.0002
	for m in d.palette.mats.values():
		synced=synced and absf(m.get_shader_parameter("swell")-L.phase(d.seconds))<.0002
	ok(synced,"低档六水面、局部湿痕、扇动和焦散共潮，雨暮、静音同步")
	await _tap(KEY_R)
	await _tap(KEY_N)
	await _tap(KEY_L)
	await _tap(KEY_M)
	ok(not guest.sound.muted and not d.lite and d.palette.night==.0 and d.palette.rain==.0,"键盘恢复昼晴、细作和声音")

func run() -> void:
	guest=Demo.instantiate()
	guest.storage.test_mode=true
	guest.storage.suffix=str(OS.get_process_id())
	root.add_child(guest)
	current_scene=guest
	await _frames(9)
	d=guest.district
	chart=guest.chart
	await _chart()
	await _touches()
	await _under()
	print("42 操作汇总　",JSON.stringify({"passed":passed,"errors":errors,"screen":"输入模拟，无物理设备和 GPU"}))
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
