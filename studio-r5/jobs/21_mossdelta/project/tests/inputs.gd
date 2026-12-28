extends SceneTree
const Demo=preload("res://demo/21_guest.tscn")
const Land=preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const Court=preload("res://districts/glass_deep/21_mossdelta/21_court.gd")
var fails:=0
var g
func _initialize() -> void:
	call_deferred("run")

func expect(ok:bool,why:String) -> void:
	if not ok:
		fails+=1
		print("失败 ",why)

func touch(i:int,p:Vector2,down:bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=down
	g._input(e)

func swipe(i:int,p:Vector2,v:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=i
	e.position=p
	e.relative=v
	g._input(e)

func run() -> void:
	g=Demo.instantiate()
	g.test_mode=true
	g.get_node("Audio").voices_enabled=false
	g.save.testing("input_%d"%Time.get_ticks_usec())
	root.add_child(g)
	g.set_physics_process(false)
	g.zone.set_physics_process(false)
	g.has_focus=true
	await physics_frame
	await physics_frame
	touch(2,Vector2(114,330),true)
	touch(8,Vector2(960,321),true)
	swipe(2,Vector2(118,276),Vector2(4,-54))
	swipe(8,Vector2(999,322),Vector2(39,1))
	for j in range(32):g._physics_process(.016)
	expect(g.touch.size()==2 and g.feet.position.distance_to(Land.O)>.6 and absf(g.yaw)>.1,"双指同时行走环视")
	g._command(KEY_M)
	expect(g.touch.is_empty() and g.joystick==Vector2.ZERO and g.velocity==Vector3.ZERO,"切图取消双指")
	touch(8,Vector2(999,322),false)
	touch(2,Vector2(118,276),false)
	g._command(KEY_ESCAPE)
	g.new_trip()
	var stick:=InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_LEFT_Y
	stick.axis_value=-.79
	g._input(stick)
	var look:=InputEventJoypadMotion.new()
	look.axis=JOY_AXIS_RIGHT_X
	look.axis_value=.33
	g._input(look)
	for i in range(14):g._physics_process(.016)
	expect(g.feet.position.distance_to(Land.O)>.15 and absf(g.yaw)>.05,"手柄双摇杆")
	var button:=InputEventJoypadButton.new()
	button.button_index=JOY_BUTTON_Y
	button.pressed=true
	g._input(button)
	expect(g.guide==1,"手柄切换路线")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(g.axes.is_empty() and g.wish.is_zero_approx() and not g.mouse,"失焦后手柄输入未清空")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	g.new_trip()
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_RIGHT
	mouse.pressed=true
	g._input(mouse)
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(50,-8)
	g._input(motion)
	expect(absf(g.yaw)>.19 and g.mouse,"鼠标环视")
	g._command(KEY_H)
	expect(g.hud.help_open and not g.mouse,"展开帮助清除鼠标拖动")
	g._command(KEY_ESCAPE)
	for key in ["weave","tea","tide","oil","echo"]:
		var pos:Vector3=Land.O+g.zone.sites[key].point+Vector3.BACK*1.26
		var info:Dictionary=g.zone.act(pos,key)
		expect(info.ok,"独立空间动作 "+key)
		if key=="tide":expect(g.zone.catch.wet and g.zone.land.wet,"丰水传播")
		if key=="oil":expect(g.day_amt==1. and g.zone.catch.night==1.,"守灯屋调灯")
	for i in range(12):
		var t:Array=Court.TRACES[i]
		var point:=Vector3(t[1],g.zone.land.grid(t[1],t[2]),t[2])+Land.O
		var seen:=false
		for angle in range(12):
			var q:=point+Vector3.RIGHT.rotated(Vector3.UP,angle*TAU/12.)*1.23
			q.y=g.zone.floor_height(q)
			if not g.zone.blocked(q) and g.zone.nearby_note(q)==i:
				var note:String=g.zone.read_note(q)
				seen=note.contains(t[0]) and note.contains(t[3])
				break
		expect(seen,"手记附近缺少能落脚的阅读点 "+str(i))
	expect(g.zone.catch.notes.size()==12,"手记去重")
	var ok:bool=g.store()
	g.new_trip()
	expect(ok and g.load_saved() and g.zone.catch.notes.size()==12 and g.zone.catch.wet and g.day_amt==1.,"手记、季节和灯色存退")
	print("模拟输入 | 触摸双指、切图、双摇杆、鼠标拖动、帮助与失焦清理。手记 ",g.zone.catch.notes.size(),"，五个旁支空间，异常 ",fails,"。无实体手柄或移动设备。")
	g.queue_free()
	await process_frame
	quit(0 if fails==0 else 1)

