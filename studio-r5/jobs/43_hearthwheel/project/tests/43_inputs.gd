extends SceneTree

## 只向独立主场景注入键鼠与手柄事件。移动不设置坐标，工位不调用账本内部方法。
const Guest := preload("res://demo43/43_guest.gd")
const Store := preload("res://demo43/43_store.gd")
const O := Vector3(0,-228,-8192)
var guest: Guest
var bad := 0
var count := 0
var steps := 0
var crossed := 0.0
var highest := -INF
var feet := O
var started := 0
var manual := false

func _initialize() -> void:
	started = Time.get_ticks_msec()
	call_deferred("_run")

func expect(ok: bool,msg: String) -> bool:
	count += 1
	if not ok:
		bad += 1
		printerr("输入验收失败  ",msg,"  相对落脚 ",guest.walker.position-O,"  就近 ",guest.last_stop)
	return ok

func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key(k: Key,held: bool,echo:=false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = held
	ev.echo = echo
	_send(ev)

func _tap(k: Key) -> void:
	_key(k,true)
	_key(k,false)

func _button(k: JoyButton,on: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = k
	ev.pressed = on
	_send(ev)

func _camera_drag(dx: float) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	_send(press)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(dx,0)
	drag.screen_relative = drag.relative
	_send(drag)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_RIGHT
	release.pressed = false
	_send(release)

func _walk_frames(n: int) -> void:
	for j in n:
		await physics_frame
		var p := guest.walker.position
		var step := p.distance_to(feet)
		if step>.17:
			expect(false,"出现跳步 %.3f" % step)
			return
		if step>.0001:
			crossed += step
			steps += 1
		highest = maxf(highest,p.y)
		feet = p

func _axis(axis: int,goal: float) -> void:
	if bad:
		return
	var delta := goal-(guest.walker.position-O)[axis]
	if absf(delta)<.43:
		return
	var way := signf(delta)
	var k := (KEY_D if delta>0 else KEY_A) if axis==0 else (KEY_S if delta>0 else KEY_W)
	_key(k,true)
	var patience := ceili(absf(delta)*20)+72
	while patience>0 and way*(goal-(guest.walker.position-O)[axis])>.352 and not bad:
		await _walk_frames(1)
		patience -= 1
	_key(k,false)
	await _walk_frames(13)
	expect(absf(goal-(guest.walker.position-O)[axis])<.6,"轴 %d 目标 %.2f 受阻" % [axis,goal])

func _use(who: String,pad:=false) -> void:
	if bad:
		return
	if not expect(guest.last_stop==who,"应提示 "+who):
		return
	var serial := int(guest.mill.kitchen.state.request)
	if pad:
		_button(JOY_BUTTON_A,true)
		_button(JOY_BUTTON_A,true)
		_button(JOY_BUTTON_A,false)
	else:
		_key(KEY_E,true)
		_key(KEY_E,true,true)
		_key(KEY_E,false)
	await _walk_frames(2)
	expect(guest.last_result.get("key","")==who and guest.last_result.get("ok",false),who+" 事件 "+str(guest.last_result))
	expect(int(guest.mill.kitchen.state.request)==serial+1,who+" 重复输入只允许一次")
	print("43 输入事件  ",who,"  ",guest.walker.position,"  ",guest.mill.kitchen.status(),"  ",("手柄 A" if pad else "键盘 E"))

func _wait_hand(product: String) -> void:
	if bad:
		return
	var timeout := 450
	while guest.mill.kitchen.state.hand!=product and timeout>0:
		await _walk_frames(2)
		timeout -= 2
	expect(guest.mill.kitchen.state.hand==product,"工位未产出 "+product)

func _room(z: float,op: String,product: String) -> void:
	if bad:
		return
	await _axis(2,z)
	await _axis(0,-14.41 if manual else 14.41)
	await _use(op,op in ["grind","stone"])
	if op in ["catch","foot"] and not bad:
		await _walk_frames(22)
		_tap(KEY_F5)
		var stored: float = guest.mill.kitchen.state.progress
		await _walk_frames(40)
		expect(guest.mill.kitchen.state.progress>stored,"存档后生产继续")
		_tap(KEY_F9)
		expect(absf(guest.mill.kitchen.state.progress-stored)<.0001,"F9 读回同一批料")
		print("43 演示层 F5/F9  ",op,"  进度 ",snappedf(stored,.0001),"  恢复 ",snappedf(guest.mill.kitchen.state.progress,.0001))
	if product!="":
		await _wait_hand(product)
	await _axis(0,0)

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("必须无窗口运行输入回归")
		quit(1)
		return
	manual = OS.get_cmdline_user_args().has("--manual43")
	print("43 独立场景输入回归  ","断流手作与西索" if manual else "抬闸水力与东索")
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed = load(path)
	if not packed is PackedScene:
		quit(1)
		return
	guest = packed.instantiate()
	if guest==null:
		quit(1)
		return
	root.add_child(guest)
	await physics_frame
	await physics_frame
	if not expect(guest.first_ready and not guest.allow_save,"启动须隔离"):
		quit(1)
		return
	guest.store = Store.new(true)
	var expected := Store.work_root()
	var restart := OS.get_cmdline_user_args().has("--reopen43")
	var run_name := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test43="):
			run_name = arg.trim_prefix("--test43=")
	if restart or run_name!="":
		if not expect(run_name.length()==32 and run_name.is_valid_hex_number(false) and run_name.is_valid_filename(),"复跑档名须为独立编号"):
			quit(1)
			return
		guest.store.folder = expected.path_join("43_test_readback_"+run_name)
		if not restart and DirAccess.dir_exists_absolute(guest.store.folder):
			printerr("该批测试档已存在，不覆盖。")
			quit(1)
			return
	if not expect(guest.store.folder.get_base_dir().simplify_path()==expected and guest.store.folder.get_file().begins_with("43_test_readback_"),"隔离测试目录"):
		quit(1)
		return
	guest.allow_save = true
	if restart:
		expect(guest.mill.snapshot().taken==0 and guest.walker.position.distance_to(O)<.02,"独立进程应从无档开场")
		_tap(KEY_F9)
		await physics_frame
		await physics_frame
		var readback := guest.mill.snapshot()
		expect(guest.store.sequence==2 and readback.shared==1 and readback.taken==1,"新进程读取已存代次")
		expect(guest.mill.works.returned.visible and guest.mill.works.shared.visible,"新进程保留双份环境改变")
		expect(guest.mill.nearby(guest.walker.position)=="return" and guest.walker.is_on_floor(),"新进程应在返回点贴地")
		expect(readback.sluice==not manual and readback.reserve==7 and guest.mill.kitchen.mass(readback)==16,"新进程工位与余额")
		print("43 独立进程重开  代次 ",guest.store.sequence,"  位置 ",guest.walker.position,"  带回 ",readback.taken,"  断言 ",count,"  失败 ",bad)
		guest.queue_free()
		await process_frame
		quit(1 if bad else 0)
		return
	_camera_drag(32)
	await _walk_frames(2)
	expect(absf(guest.camera.rotation.y+.128)<.001,"右键拖动视角 期望 -0.128 实测 %.4f" % guest.camera.rotation.y)
	_camera_drag(-32)
	await _walk_frames(2)
	expect(absf(guest.camera.rotation.y)<.001 and not guest.dragging,"释放并还原朝向")
	_tap(KEY_E)
	expect(not guest.last_result.ok and not guest.mill.kitchen.state.sluice,"出生点不能隔空抬闸")
	_key(KEY_A,true)
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _walk_frames(3)
	expect(guest.keys.is_empty() and guest.walker.position.distance_to(O)<.02,"失焦清理")
	_tap(KEY_L)
	expect(guest.mill.low,"键盘低档")
	_tap(KEY_L)
	_tap(KEY_N)
	expect(not guest.mill.low and guest.mill.darkness==1,"键盘恢复细节并点灯")
	_tap(KEY_N)
	if not manual:
		await _axis(0,-3.1)
		await _axis(2,-6.65)
		await _use("sluice")
		await _walk_frames(95)
		if not bad:
			expect(guest.mill.works.gear.shutter.position.y>guest.mill.works.sluice_y+.92 and guest.mill.works.gear.wheel.rotation.z>.21,"门板和水轮应响应")
			expect(guest.mill.works.water_sheet.visible,"闸起泄水")
	await _room(-5,"foot" if manual else "catch","rice")
	await _room(-17,"stone" if manual else "grind","meal")
	await _room(-29,"fire" if manual else "steam","cakes")
	await _room(-41,"send1" if manual else "send0","")
	await _axis(2,-119.52)
	if not bad:
		expect(guest.mill.kitchen.state.travel==1 and guest.mill.works.suspended[int(manual)][4].visible,"实际到达饭铺的挂篮")
		if manual:
			expect(guest.mill.kitchen.state.speed==[0.0,0.0,0.0,0.0] and not guest.mill.works.water_sheet.visible,"手作不启动水轮")
	await _use("inn")
	await _axis(2,6.72)
	await _use("return")
	if not bad:
		var s := guest.mill.snapshot()
		expect(guest.finished and s.shared==1 and s.taken==1 and s.reserve==7 and guest.mill.kitchen.mass(s)==16,"正逆向材料守恒")
		expect(guest.mill.works.shared.visible and guest.mill.works.returned.visible,"分食与带回留痕")
		expect(absf(highest-O.y-7.36)<.04,"斜桥上行")
		_tap(KEY_ENTER)
		expect(not guest.finished,"可继续")
		_tap(KEY_F9)
		expect(guest.mill.snapshot().taken==1 and guest.mill.works.returned.visible,"退出点读回留痕")
	if not bad:
		# 将上一个主场景连同模块、相机和账本完全释放，再从新实例按 F9 读取磁盘。
		var folder := guest.store.folder
		var last := guest.walker.position
		guest.queue_free()
		await process_frame
		await process_frame
		guest = packed.instantiate()
		root.add_child(guest)
		await physics_frame
		await physics_frame
		expect(guest.mill.snapshot().taken==0 and not guest.mill.works.returned.visible,"新实例不能继承旧内存")
		guest.store = Store.new(true)
		guest.store.folder = folder
		guest.allow_save = true
		_tap(KEY_F9)
		await physics_frame
		await physics_frame
		expect(guest.walker.position.distance_to(last)<.02 and guest.mill.snapshot().taken==1,"重建场景后读盘")
		expect(guest.mill.works.returned.visible and guest.mill.works.shared.visible,"重建场景保留两处实物")
		print("43 释放并重建  读回位置 ",guest.walker.position,"  共席 ",guest.mill.snapshot().shared,"  带回 ",guest.mill.snapshot().taken)
	print("43 入口实走完成  断言 ",count,"  失败 ",bad,"  移动帧 ",steps,"  含回头路 %.2f 米  最大上升 %.3f 米" % [crossed,highest-O.y],"  无窗口耗时 ",Time.get_ticks_msec()-started," 毫秒")
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
