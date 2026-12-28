extends "res://tests/16_route_test.gd"

func touch(finger: int, p: Vector2, down: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=finger
	e.position=p
	e.pressed=down
	send(e)

func drag(finger: int, p: Vector2, change: Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=finger
	e.position=p
	e.relative=change
	send(e)

func mouse(by: Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.relative=by
	send(e)

func click(code: MouseButton, p: Vector2, down: bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=code
	e.pressed=down
	send(e)

func test() -> void:
	before_visitor=fingerprint()
	await spawn()
	var v: Vector2=root.get_visible_rect().size
	print("试玩界面逻辑尺寸 ",v,"，相机初始 ",g.arm.rotation,"，跟随距离 ",g.arm.spring_length)
	key(KEY_W,true)
	axis(JOY_AXIS_LEFT_X,1)
	touch(1,Vector2(110,462),true)
	drag(1,Vector2(100,403),Vector2(-10,-59))
	touch(2,Vector2(736,457),true)
	drag(2,Vector2(747,537),Vector2(11,80))
	step(7)
	check(g.controls.look_finger==2 and g.controls.move_finger==1 and g.pitch<-.3,"移动、观察双指独立")
	g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var stand: Vector3=g.pivot.position
	key(KEY_W,true)
	step(24)
	check(g.pivot.position==stand and g.velocity.is_zero_approx() and g.controls.motion().is_zero_approx(),"失焦立即驻足")
	check(g.controls.move_finger<0 and g.controls.look_finger<0 and g.controls.pad==-1,"释放多点和手柄")
	g.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	g.district.set_process(false)
	step(16)
	check(stand==g.pivot.position,"恢复不漂移")
	axis(JOY_AXIS_LEFT_X,.12)
	axis(JOY_AXIS_RIGHT_Y,.13)
	step(8)
	check(g.controls.motion().is_zero_approx() and g.controls.pad_look.is_zero_approx(),"手柄死区")
	axis(JOY_AXIS_LEFT_X,.9)
	step(4)
	g.pad_change(0,false)
	check(g.velocity.is_zero_approx() and g.controls.pad_move.is_zero_approx(),"拔出手柄清键")
	click(MOUSE_BUTTON_RIGHT,Vector2(635,450),true)
	var initial: float=g.yaw
	mouse(Vector2(980,912))
	step(34)
	check(absf(angle_difference(initial,g.yaw))>3 and g.pitch>=-1.18 and g.pitch< -1.16,"急转与向下限位")
	mouse(Vector2(-980,-1688))
	step(34)
	check(g.pitch<=1.415 and g.pitch>1.41,"仰视限位，井底可对准天光")
	click(MOUSE_BUTTON_RIGHT,Vector2.ZERO,false)
	for i in 13:
		click(MOUSE_BUTTON_WHEEL_UP,Vector2.ZERO,true)
	step(35)
	check(absf(g.radius-.71)<.001 and g.arm.spring_length<.72,"近镜滚轮")
	for i in 19:
		click(MOUSE_BUTTON_WHEEL_DOWN,Vector2.ZERO,true)
	step(35)
	check(absf(g.radius-6.3)<.001 and g.arm.spring_length>6.29,"远镜滚轮")
	tap(KEY_C)
	step(38)
	check(absf(g.pitch+.16)<.01,"镜头重新对准指引")
	var aligned: Vector3=Vector3.FORWARD.rotated(Vector3.UP,g.yaw)
	var guide_vector: Vector3=g.guide.p-g.pivot.position
	guide_vector.y=0
	check(aligned.dot(guide_vector.normalized())>.997,"指引方向")
	tap(KEY_N)
	step(90)
	check(g.district.night==1.0 and g.darkness==1.0,"昼转夜")
	tap(KEY_N)
	step(90)
	check(g.district.night==0.0 and g.darkness==0.0,"夜转昼")
	tap(KEY_L)
	check(g.district.low and not g.sun.shadow_enabled,"低配")
	tap(KEY_L)
	check(not g.district.low and g.sun.shadow_enabled,"高配")
	tap(KEY_M)
	check(g.district.sound.muted,"静音")
	tap(KEY_M)
	tap(KEY_H)
	check(not g.hud.visible,"隐去提示")
	tap(KEY_H)
	tap(KEY_R)
	check(g.guide.id=="16_cloudwell/return","主动返程")
	tap(KEY_R)
	check(g.guide.id=="16_cloudwell/story/00","回到原来提示")
	tap(KEY_ESCAPE)
	check(g.mode=="pause","键盘开手记")
	for i in g.hud.menu_entries().size():
		var r: Rect2=g.hud.menu_rect(i)
		check(g.hud.menu_at(r.get_center())==g.hud.menu_entries()[i][0] and Rect2(Vector2.ZERO,v).encloses(r),"手记按钮 "+str(i))
	var target: Vector2=g.hud.menu_rect(1).get_center()
	touch(0,target,true)
	touch(0,target,false)
	check(g.mode=="map","手记触碰转路图")
	touch(0,Vector2(62,47),true)
	touch(0,Vector2(62,47),false)
	check(g.mode=="play" and g.controls.move_finger<0,"触碰返回")
	key(KEY_W,true)
	step(10)
	tap(KEY_TAB)
	stand=g.pivot.position
	step(35)
	tap(KEY_TAB)
	step(35)
	check(g.mode=="play" and g.pivot.position==stand,"切图清键")
	# 实际 draw 通知由无窗口视口投递。这里不把界面函数检查记为实绘。
	await process_frame
	await process_frame
	print("输入 · 双指、键鼠与模拟手柄，失焦、菜单、地图、档位、昼夜、对准和缩放")
	print("输入事件 ",injections,"，检查 ",checks,"，失败 ",errors,"，访客卷不变 ",before_visitor==fingerprint())
	await release_scene()
	quit(0 if errors==0 else 1)
