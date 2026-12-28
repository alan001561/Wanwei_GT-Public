extends "res://tests/17_demo_test.gd"

# 对同一个主场景投递输入。尺寸检查只验算虚拟画布上的热区，不代替设备实拍。
var layouts:Array=[]

func pad(which:JoyButton) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=which
		e.pressed=down
		inputs(e)

func touch_once(p:Vector2) -> void:
	pointer(2,p,true)
	pointer(2,p,false)
	step(1)

func press_button(id:String) -> bool:
	var hud=game.hud
	hud._layout_controls(hud.size)
	if not require17(hud.buttons.has(id),"按钮可见 "+id):return false
	var p:Vector2=hud.buttons[id][0]*hud.scale17
	require17(hud.pick_button(p)==id,"按钮中心与点击一致 "+id)
	touch_once(p)
	return true

func inspect_layouts() -> void:
	var hud=game.hud
	hud.touch=true
	for canvas in [Vector2(320,180),Vector2(640,360),Vector2(844,390),Vector2(360,640),Vector2(1024,768),Vector2(1440,810),Vector2(1920,1080)]:
		hud._layout_controls(canvas)
		var view:=Rect2(Vector2.ZERO,hud.view_size)
		var keys:Array=hud.buttons.keys()
		var issue:="虚拟画布 %s 歇脚 %s "%[canvas,game.paused]
		require17(keys.size()==(7 if game.paused else 6),issue+"按钮数量")
		for i in keys.size():
			var a:Array=hud.buttons[keys[i]]
			var r:float=a[1]+4.
			require17(view.grow(-r).has_point(a[0]),issue+keys[i]+" 越界")
			for j in range(i):
				var b:Array=hud.buttons[keys[j]]
				require17(a[0].distance_to(b[0])>r+b[1]+4.,issue+keys[i]+" 与 "+keys[j]+" 热区重叠")
			if hud.prompt_box.has_area():
				require17(not hud.prompt_box.grow(r).has_point(a[0]),issue+keys[i]+" 遮住动作提示")
		layouts.append({"canvas":[canvas.x,canvas.y],"paused":game.paused,"buttons":keys.size(),"scale":hud.scale17})
	hud._layout_controls(hud.size)

func _touch() -> void:
	var hud=game.hud
	hud.touch=false
	hud._layout_controls(hud.size)
	var p:Vector2=Vector2(hud.view_size.x-214.,hud.view_size.y-82.)*hud.scale17
	touch_once(p)
	require17(game.district.brew.s.spice==1 and game.touch_eye<0,"第一次触屏就能调味")
	press_button("run")
	require17(game.touch_run,"触控切换快步")
	press_button("run")
	press_button("route")
	require17(game.guide.chosen==1,"触控切换到长案")
	press_button("face")
	require17(absf(game.yaw)>.3,"触控面向长案")
	pointer(6,Vector2(140,445),true)
	slide(6,Vector2(140,354),Vector2(0,-91))
	pointer(8,Vector2(843,342),true)
	slide(8,Vector2(854,336),Vector2(11,-6))
	require17(game.touch_move==6 and game.touch_eye==8,"双指分工")
	press_button("pause")
	require17(game.paused and game.touch_move==-1 and game.touch_eye==-1 and game.touch_dir.is_zero_approx(),"第三指暂停释放双指")
	inspect_layouts()
	press_button("night")
	press_button("detail")
	press_button("mute")
	require17(game.district.low and game.district.night==1 and game.audio17.muted,"歇脚菜单昼夜、细节、静音")
	press_button("save")
	var gen:int=game.storage.generation
	require17(gen==1,"触屏手存")
	press_button("resume")
	press_button("season")
	require17(game.district.brew.s.spice==2,"改成薄盐")
	press_button("pause")
	press_button("load")
	require17(not game.paused and game.district.brew.s.spice==1 and game.storage.generation==gen and game.guide.chosen==1,"触屏读回岩蜜和长案路引")
	if not go(-1.2,-12.,"触控试剪"):return
	inspect_layouts()
	var rect:Rect2=hud.prompt_box
	require17(rect.has_area() and game.current.get("id","")=="17_glassvine/vine_01","第一架可点击")
	touch_once(rect.get_center()*hud.scale17)
	require17(game.district.brew.s.grade==1 and game.district.brew.s.batch==1,"直接点动作笺剪下霞转")
	press_button("use")
	require17(game.district.brew.s.batch==1,"再次动手不重复剪果")
	game.guide.restore_view(game.district,{"goal":-1.7,"side":false,"port":"未知","juice":"2"})
	require17(game.guide.chosen==0 and game.guide.juice_path==0 and game.guide.backtrack=="" and game.guide.basket_side==-1,"异常路引数据沿用持果线")

func _controller() -> void:
	axis(JOY_AXIS_LEFT_Y,-1.)
	axis(JOY_AXIS_RIGHT_X,.81)
	step(4)
	require17(game.input_eye.x>.6 and game.input_gamepad.y<-.9 and game.hud.controller,"接入摇杆")
	game._pad_changed(game.active_pad,false)
	var p:=spot()
	var y:float=game.yaw
	axis(JOY_AXIS_LEFT_Y,-1.)
	axis(JOY_AXIS_RIGHT_X,.86)
	step(25)
	require17(game.paused and game.input_eye.is_zero_approx() and game.input_gamepad.is_zero_approx() and game.yaw==y and p==spot(),"拔下手柄和暂停期间偏转都不能移动")
	pad(JOY_BUTTON_Y)
	pad(JOY_BUTTON_X)
	pad(JOY_BUTTON_DPAD_LEFT)
	require17(not game.district.low and game.district.night==0. and not game.audio17.muted,"手柄菜单切换")
	pad(JOY_BUTTON_A)
	step(20)
	require17(not game.paused and spot()==p and game.yaw==y,"手柄继续后无残留输入")
	pad(JOY_BUTTON_X)
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_Y)
	require17(game.district.brew.s.spice==2 and game.guide.chosen==1,"手柄行走时可调味和切路引")
	pad(JOY_BUTTON_START)
	pad(JOY_BUTTON_DPAD_UP)
	require17(not game.paused and game.guide.chosen==0 and game.district.brew.s.spice==2,"手柄读档")
	pad(JOY_BUTTON_START)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	require17(game.paused and game.ended,"手柄存退")
	pad(JOY_BUTTON_B)
	var old:Dictionary=game.goal
	game.goal={}
	game._refresh_ui(0.)
	require17(game.hud.state.goal=="自由走走" and game.hud.state.distance=="","目标丢失时不留假指针")
	game.goal=old
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var serial:int=game.district.brew.s.serial
	key(KEY_W,true)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_X)
	step(19)
	require17(game.paused and game.district.brew.s.serial==serial and game.input_keys.is_empty(),"失焦屏蔽动作和移动")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	tap(KEY_ESCAPE)
	require17(not game.paused and game.input_keys.is_empty(),"从键盘恢复")

func _run() -> void:
	base_buses=AudioServer.bus_count
	slot="17_route_check_input_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	if not await boot():
		quit(1)
		return
	_touch()
	_controller()
	await _unmount()
	out={"mode":"headless","layouts":layouts,"events":all_events,"assertions":checks,"failures":failures}
	var file:=FileAccess.open("res://isolated_17/17_inputs.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(out,"\t",true,true)+"\n")
		file.close()
	else:require17(false,"写入模拟操作报告")
	print("模拟触控、手柄和键鼠　",all_events," 事件　",layouts.size()," 组热区　",checks," 项断言，失败 ",failures.size())
	if failures.is_empty():print("17_INPUTS_OK")
	quit(0 if failures.is_empty() else 1)
