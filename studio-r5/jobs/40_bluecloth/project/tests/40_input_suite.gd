extends RefCounted
var host:SceneTree
## 玩家路线回归。只通过 Input.parse_input_event 投递操作，未改写任务阶段或行走位置。
const Guest=preload("res://demo/40_guest.tscn")
var demo
var errors:=PackedStringArray()
var events:=0
var steps:=0
var stage_evidence:=[]
var transmitted:=[]
var device_log:={}
var renderer_samples:=[]
var grip_samples:=0
var grip_peak:=0.
var cup_peak:=0.
var hand_clearance:=INF

func _send(ev:InputEvent) -> void:
	events+=1
	var device:=ev.get_class()
	device_log[device]=int(device_log.get(device,0))+1
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _keyboard(code:Key,down:bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	_send(event)

func _tap(code:Key) -> void:
	_keyboard(code,true)
	_keyboard(code,false)

func _pad(button:JoyButton,active:bool) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=button
	event.pressed=active
	_send(event)

func _touch(which:int,p:Vector2,on:bool) -> void:
	var tap:=InputEventScreenTouch.new()
	tap.index=which
	tap.position=host.root.get_final_transform()*p
	tap.pressed=on
	_send(tap)

func _drag(which:int,start:Vector2,finish:Vector2) -> void:
	var slide:=InputEventScreenDrag.new()
	slide.index=which
	slide.position=host.root.get_final_transform()*finish
	slide.relative=host.root.get_final_transform().basis_xform(finish-start)
	_send(slide)

func _check(ok:bool,where:String) -> void:
	if not ok:
		print("输入失败 ",where," | ",demo.walker.position," 可操作 ",demo.current_prompt()," 现阶段 ",demo.district.life.state.stage)
		errors.append(where)

func _advance(n:int) -> void:
	for i in n:
		steps+=1
		demo.drive_frame(1./60.)
		demo.district.advance(1./60.)
		if demo.district.life.state.stage in [3,5] and steps%5==0:_hands()

func _hands() -> void:
	var ward=demo.district
	var handle:Marker3D=ward.town.fabrics[1].get_node("40_握处")
	var lid:Marker3D=ward.town.caddy.get_node("40_握处")
	var right:Marker3D=ward.holder.get_node("40_伞柄")
	var left:Marker3D=ward.holder.get_node("40_提梁")
	grip_peak=maxf(grip_peak,handle.global_position.distance_to(right.global_position))
	cup_peak=maxf(cup_peak,lid.global_position.distance_to(left.global_position))
	grip_samples+=1
	var eye:Vector3=demo.walker.eye.global_position
	var relative:Vector3=ward.holder.global_transform.basis.inverse()*(handle.global_position-eye)
	hand_clearance=minf(hand_clearance,absf(relative.x))

func _along(axis:int,value:float) -> bool:
	var start:float=demo.walker.position[axis]
	var delta:=value-start
	if absf(delta)<.09:return true
	var key:Key=(KEY_D if delta>0. else KEY_A) if axis==0 else (KEY_S if delta>0. else KEY_W)
	var limit:=ceili(absf(delta)*16.)+96
	_keyboard(key,true)
	for i in limit:
		_advance(1)
		var remaining:float=(value-demo.walker.position[axis])*signf(delta)
		var speed:float=demo.walker.speed.length()
		if remaining<=maxf(.038,speed*speed/53.6):break
	_keyboard(key,false)
	_advance(14)
	var diff:=absf(value-demo.walker.position[axis])
	_check(diff<.162,"移动轴%d 至 %.3f，误差 %.3f"%[axis,value,diff])
	return diff<.162

func _go(x:float,z:float,x_first:=false) -> bool:
	if x_first:return _along(0,x) and _along(2,z)
	return _along(2,z) and _along(0,x)

func _use(expected:int,identifier:String,pad:=false) -> bool:
	var label:String=demo.current_prompt()
	if pad:
		_pad(JOY_BUTTON_A,true)
		_pad(JOY_BUTTON_A,false)
	else:_tap(KEY_E)
	_advance(23)
	var actual:int=demo.district.life.state.stage
	var code:String=demo.last_signal.get("id","")
	print("操作 ",label," @",demo.walker.position," → ",code," 阶段 ",actual)
	stage_evidence.append([label,str(demo.walker.position),actual,code])
	_check(actual==expected and code==identifier,"应触发 "+identifier)
	return actual==expected and code==identifier

func _setup() -> void:
	demo=Guest.instantiate()
	demo.testing=true
	host.root.add_child(demo)
	demo.set_physics_process(false)
	demo.district.set_process(false)
	await host.physics_frame
	await host.physics_frame
	_advance(3)

func run(tree:SceneTree) -> bool:
	host=tree
	if DisplayServer.get_name()=="headless":host.root.size=Vector2i(1440,900)
	await _setup()
	var began:=Time.get_ticks_msec()
	_check(demo.ready_for_play,"主场景启动")
	_check(demo.archive.files().is_empty(),"测试目录隔离")
	_tap(KEY_F9)
	_check(demo.archive.last_error=="本组尚无归程记录" and demo.walker.position.is_zero_approx(),"缺档保留入口")
	_keyboard(KEY_W,true)
	_tap(KEY_M)
	_check(demo.hud.map_open and not demo.pressed.get(KEY_W,false),"开图清理方向键")
	var zoom:float=demo.hud.ppm
	_tap(KEY_EQUAL)
	_check(demo.hud.ppm>zoom,"放大地图")
	var wheel:=InputEventMouseButton.new()
	wheel.position=Vector2(520,391)
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	_send(wheel)
	_check(demo.hud.ppm>zoom and demo.hud.ppm<zoom*1.31,"鼠标地图缩放")
	_tap(KEY_F)
	_tap(KEY_G)
	_check(demo.guide.target==1 and demo.guide.remaining>2150.,"西口真实导航")
	_tap(KEY_G)
	_check(demo.guide.target==2 and demo.guide.remaining>2140.,"南口真实导航")
	for i in 3:_tap(KEY_G)
	await host.process_frame
	_tap(KEY_M)
	_keyboard(KEY_W,false)
	_check(not demo.hud.map_open,"收图")
	_tap(KEY_C)
	_check(demo.walker.user_view and demo.walker.spring.spring_length>3.,"肩后避墙臂")
	_tap(KEY_C)
	_tap(KEY_C)
	_tap(KEY_ESCAPE)
	await host.process_frame
	_check(demo.hud.menu.visible and demo.hud.menu_buttons[0].has_focus(),"行囊焦点")
	_tap(KEY_ESCAPE)
	_tap(KEY_V)
	_check(demo.hud.full_contrast,"高对比开关")
	_tap(KEY_B)
	_check(demo.mixer.silent,"静音")
	for tag in demo.mixer.ROUTES:
		_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(tag)),"通路静音 "+tag)
	_tap(KEY_B)
	_check(demo.mixer.streams.size()==11 and not demo.mixer.silent,"十一段音频就绪")
	for channel:String in ["music","canal","rain"]:
		var track:AudioStreamWAV=demo.mixer.streams[channel]
		_check(track.loop_mode==AudioStreamWAV.LOOP_FORWARD and track.loop_end>140000 and not track.stereo,"连续单声道 "+channel)
	_touch(2,Vector2(132.,671.),true)
	_touch(7,Vector2(959.,401.),true)
	_drag(2,Vector2(132,671),Vector2(132,599))
	_drag(7,Vector2(959,401),Vector2(959,416))
	print("双指信号 左 ",demo.walk_finger," 右 ",demo.view_finger," 轴 ",demo.touch_axis," 俯仰 ",demo.walker.pitch," 画布 ",demo.hud.size)
	_check(demo.touch_axis.y< -.9 and demo.view_finger==7 and demo.walker.pitch< -.1,"双指操控")
	# 真实焦点信号触发同一清理入口，避免测试切走任何可见的系统窗口。
	demo.get_window().focus_exited.emit()
	_check(demo.touch_axis.is_zero_approx() and demo.walk_finger==-1 and demo.view_finger==-1,"失焦释放所有指针")
	_touch(2,Vector2(132.,599.),false)
	_touch(7,Vector2(959.,416.),false)
	if not await _story():
		print("核心操作在失效点中止")
	print("40 投递 ",events," 个真实输入事件 ",device_log," 驱动 ",steps," 步，耗时 ",Time.get_ticks_msec()-began,"ms")
	print("40 输入缺陷 ",errors)
	demo.queue_free()
	await host.process_frame
	await host.process_frame
	return errors.is_empty()

func _story() -> bool:
	if not _go(-4.03,-5.):return false
	if not _use(1,"furl"):return false
	if not _go(3.32,-5.49,true):return false
	if not _use(2,"borrow",true):return false
	_pad(JOY_BUTTON_B,true)
	_pad(JOY_BUTTON_B,false)
	_advance(36)
	_check(not demo.district.life.state.cloth[1] and demo.district.cloth[1]<.01,"手柄收伞")
	_tap(KEY_U)
	_advance(35)
	_check(demo.district.cloth[1]>.99,"键盘重新开伞")
	if not _go(.0,-16.82,true) or not _along(0,-2.938):return false
	if not _use(3,"carry"):return false
	# 用演示层已有挂点走一次宿主绑定路径，仍然没有人形、骨架或替代演员。
	demo.district.bind_hands(demo.district.holder.get_node("40_提梁"),demo.district.holder.get_node("40_伞柄"))
	_advance(6)
	if not _use(3,"hint"):return false
	_tap(KEY_F5)
	var saved:Vector3=demo.walker.position
	_check(demo.archive.files().size()==1,"第一次隔离保存 "+demo.archive.last_error)
	if not _along(0,0.):return false
	_tap(KEY_F9)
	_advance(3)
	_check(demo.walker.position.distance_to(saved)<.014 and demo.district.life.state.stage==3,"持盒读回 "+demo.archive.last_error)
	if not _go(0.,-36.,true) or not _along(0,9.126):return false
	if not _use(4,"served"):return false
	demo.district.bind_hands()
	_check(demo.district.town.fabrics[1].position.distance_to(demo.district.life.RACK+Vector3.UP*1.211)<.001,"东街挂伞")
	_tap(KEY_U)
	_check(demo.last_signal.id=="hint","架上伞不可遥控")
	if not _use(4,"hint"):return false
	_check(demo.district.life.state.servings==1 and demo.district.town.supper.visible,"只摆一桌，两碗同席")
	_tap(KEY_F5)
	_check(demo.archive.files().size()==2,"保留旧版本")
	if not _go(0.,-48.,true) or not _go(25.84,-42.34,true):return false
	_advance(354)
	_check(demo.district.life.state.dry==1. and demo.district.life.state.rain==0.,"雨停且伞干")
	for mat:ShaderMaterial in demo.district.works.silks[1]:
		_check(mat.get_shader_parameter("silk_damp")==0.,"长伞独立晾干")
	if not _use(5,"collected"):return false
	if not _go(0.,4.) or not _along(2,7.):return false
	if not _use(6,"finished"):return false
	_check(grip_samples>60 and grip_peak<.0016 and cup_peak<.0016 and hand_clearance>.35,"持物挂点或横向视线")
	print("40 仅挂点 ",grip_samples," 帧样本，伞柄偏差峰 %.6f 米，提梁偏差峰 %.6f 米，视准至伞柄最小横距 %.4f 米"%[grip_peak,cup_peak,hand_clearance])
	_check(demo.district.town.parcel.visible and demo.district.life.state.gifts==1,"回礼持久落位")
	_check(demo.district.rainwork.step_kinds.wet>0 and demo.district.rainwork.step_kinds.dry>0,"干湿脚印")
	print("脚印 ",demo.district.rainwork.step_kinds," 声音事件 ",demo.mixer.action_count," 实际物理位移 %.3f 米"%demo.walker.distance)
	if not _use(6,"exit"):return false
	await host.process_frame
	_check(demo.hud.menu_mode=="end" and demo.hud.menu_buttons[0].has_focus(),"归程确认焦点")
	_tap(KEY_ENTER)
	await host.process_frame
	_check(demo.finished,"按 Enter 存退")
	var slot:String=demo.archive.directory
	demo.queue_free()
	await host.process_frame
	await _setup()
	demo.archive.directory=slot
	_tap(KEY_F9)
	_advance(5)
	_check(demo.district.life.state.stage==6 and demo.district.life.state.servings==1 and demo.district.life.state.gifts==1,"新场景重新读档 "+demo.archive.last_error)
	_check(demo.district.town.supper.visible and demo.district.town.parcel.visible,"重进现场保留")
	print("新场景读回 ",demo.archive.last_good," 回礼 ",demo.district.life.state.gifts," 同席 ",demo.district.life.state.servings)
	return true
