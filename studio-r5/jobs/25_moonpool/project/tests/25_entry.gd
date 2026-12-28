extends RefCounted

## 项目入口回归。配置出错时不会绕过入口、退回裸模块。
const A=preload("res://districts/glass_deep/25_moonpool/25_atlas.gd")
const F=preload("res://districts/glass_deep/25_moonpool/25_fishery.gd")
const ENTRY:="res://demo/25_guest.tscn"
const MOD:="res://districts/glass_deep/25_moonpool/module.tscn"
var tree: SceneTree
var check25: Callable
var guest
var slot: String
var stage_marks: Array=[]
var steps:=0
var meter:=0.
var examined:=0
var failed:=0

func _ok(condition: bool,label: String) -> bool:
	check25.call(condition,"独立入口  "+label)
	examined+=1
	if not condition: failed+=1
	return condition

func run(t: SceneTree,test: Callable) -> bool:
	tree=t
	check25=test
	if not _ok(DisplayServer.get_name()=="headless","只允许隔离无窗口测试"): return false
	var config: String=ProjectSettings.get_setting("application/run/main_scene","")
	if not _ok(config==ENTRY and FileAccess.file_exists(config),"入口缺失或配置错位 "+config): return false
	var packed:=ResourceLoader.load(config,"PackedScene") as PackedScene
	if not _ok(packed!=null and packed.can_instantiate(),"主场景可实例化"): return false
	guest=packed.instantiate()
	if not _ok(guest.has_method("simulate"),"演示脚本缺失"):
		guest.free()
		return false
	tree.root.add_child(guest)
	# 让首轮启动与真实入口走同一条建档路径，重进才复用它的隔离标识。
	slot=guest.test_slot
	for j in 7: await tree.physics_frame
	if not _ok(guest.booted and guest.ticks>=5,"独立入口未进入第五个物理帧"):
		guest.queue_free()
		await tree.process_frame
		return false
	if not _ok(slot.is_valid_identifier() and slot.begins_with("entry_") and guest.store.root=="res://.25_test/"+slot+"/","写档前确认隔离路径"):
		guest.queue_free()
		await tree.process_frame
		return false
	guest.set_physics_process(false)
	guest.basin.milestone.connect(func(value):stage_marks.append(value))
	_basics()
	_controls()
	var journey:=_journey()
	var final_point: Vector3=guest.walker.position
	var saved: int=guest.store.revision
	guest.queue_free()
	await tree.process_frame
	await tree.process_frame
	if journey:
		guest=packed.instantiate()
		guest.test_slot=slot
		tree.root.add_child(guest)
		for j in 7: await tree.physics_frame
		_ok(guest.booted and guest.ticks>=5 and guest.eye.is_current(),"重进后仍由当前场景持有相机")
		_ok(guest.started_from_save and guest.store.revision==saved,"重新创建主场景后自动续档")
		_ok(guest.walker.position.distance_to(final_point)<.001,"重进归点位置")
		_ok(guest.basin.fish.level==3 and guest.basin.fish.phase==F.WALK,"重进进度与行走状态")
		_ok(guest.basin.houses.lamplit.visible and guest.basin.houses.serving.visible,"重进保留荷灯与双碗鱼羹")
		_ok(guest.basin.fish.store().released==1 and guest.basin.fish.store().served==1,"重进不能重复结算")
		_ok(guest.store.root=="res://.25_test/"+slot+"/","重进仍使用隔离槽")
		_ok(guest.nearby.get("id","")=="back" and guest.guide.destination=="back","重进后仍可操作回灯石")
		var loaded: Dictionary=guest.store.read_slot(guest.store.selected)
		_ok(loaded.get("revision",0)==saved and loaded.get("state",{}).get("owner","")==A.OWNER,"重进记录的归属与回读校验")
		print("入口续档  归点 ",guest.walker.position,"  版本序号 ",guest.store.revision,"  进度 ",guest.basin.fish.level,"  结算 ",stage_marks)
		print("入口隔离槽  ",slot)
		guest.queue_free()
		await tree.process_frame
		await tree.process_frame
	print("独立入口结果  检查 ",examined," 项  失败 ",failed," 项  操作模拟 ",steps," 步  不计入路网里程的引导行走 ",snappedf(meter,.01)," 米")
	return failed==0 and journey

func _basics() -> void:
	var d=guest.basin
	for invalid in ["entry_","entry_0_0","entry_0_1_a","entry_0_1_-2","entry_0_1_2/","entry_../.25_guest","res://.25_guest/"]:
		_ok(not guest._is_test_slot(invalid),"隔离档拒绝非数字标识 "+invalid)
	_ok(guest.scene_file_path==ENTRY and d.scene_file_path==MOD,"实际模块实例")
	_ok(guest.store.root=="res://.25_test/"+slot+"/" and not guest.started_from_save,"新建隔离旅程")
	_ok(guest.walker.position==A.SPAWN and d.focus==A.SPAWN,"新档出生点")
	_ok(not d.blocked(guest.walker.position) and absf(d.floor_height(A.SPAWN)-A.SPAWN.y)<.001,"站立面")
	_ok(guest.walker.get_child(0).shape is CapsuleShape3D,"行走胶囊")
	_ok(guest.eye.is_current() and tree.root.get_camera_3d()==guest.eye and guest.eye.position.is_finite(),"当前相机")
	_ok(guest.air.environment!=null and guest.get_node("Skylight").light_energy>0,"环境与主光")
	_ok(guest.eye.is_position_in_frustum(d.cave.moon_center),"出生时盐月中心位于镜头视锥内")
	_ok(not d.auto_advance and d.fish.clock>0 and absf(d.fish.clock-guest.ticks/60.)<.009,"演示与模块只有一次推进")
	_ok(d.workshop.library.size()==13 and d.workshop.count.values().min()>0,"原工坊 13 件均已实例化")
	_ok(guest.ink.host==guest and guest.ink.font25!=null and guest.ink.size.x>800,"中文画布已挂接")
	_ok(guest.ink._prompt(d.fish).contains("高岸"),"首次提示")
	_ok(guest.guide.next_name()=="背风石座" and guest.guide.length_left>41.,"沿铺面引导至钓台")
	_ok(guest.guide.routes.size()==d.atlas.links.size()-2,"跳过桥的两个测量点")
	for k in guest.guide.routes:
		_ok(guest.guide.routes[k][0].size()>0 and guest.guide.routes[k][0][-1]==d.atlas.knots.quay,"引导连通 "+k)
	for i in guest.AIMS.size():
		_tap(KEY_G)
		_ok(guest.guide.length_left>0. and guest.guide.ahead.is_finite(),"轮换目的地 "+guest.guide.destination)
	_ok(guest.guide.destination=="quay","轮换回主线")
	print("入口配置  ",guest.scene_file_path,"  挂载 ",d.scene_file_path,"  出生 ",guest.walker.position,"  独立相机 ",guest.eye.is_current(),"  实例化母件 ",d.workshop.library.size())
	_sound()

func _sound() -> void:
	var peak:=0
	var voiced:=0
	var distinct: Array[PackedByteArray]=[]
	var stream_list: Array=guest.sound.library.values()
	stream_list.append(guest.sound.water.stream)
	for clip in stream_list:
		var data: PackedByteArray=clip.data
		if not data in distinct: distinct.append(data)
		var local_peak:=0
		for i in range(0,data.size(),2):
			local_peak=maxi(local_peak,absi(data.decode_s16(i)))
		if local_peak>0: voiced+=1
		peak=maxi(peak,local_peak)
		_ok(clip.mix_rate==16000 and not clip.stereo and local_peak>0 and local_peak<32767,"单声道波形有效且没有饱和")
		_ok(data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,"音头与音尾回零")
	_ok(guest.sound.water.stream.loop_end*2==guest.sound.water.stream.data.size(),"涌泉循环端点")
	_ok(not guest.sound.can_play,"无窗口未启动声音播放实例")
	_ok(distinct.size()==stream_list.size(),"按原始采样字节去重")
	print("入口波形  内存合成 ",voiced," 段  字节去重 ",distinct.size()," 段  16 位单声道  最大绝对样本 ",peak,"  未进行实际扬声器试听")

func _key(code: int,pressed: bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=pressed
	tree.root.push_input(e,true)

func _tap(code: int) -> void:
	_key(code,true)
	_key(code,false)

func _time(dt:=1./15.) -> void:
	var start: Vector3=guest.walker.position
	guest.simulate(dt)
	meter+=guest.walker.position.distance_to(start)
	steps+=1

func _controls() -> void:
	var start: Vector3=guest.walker.position
	_tap(KEY_F9)
	_ok(guest.modal=="restore" and guest.basin.fish.paused,"缺档时确认重读")
	_tap(KEY_E)
	_ok(guest.modal.is_empty() and not guest.basin.fish.paused and guest.hint.contains("没有可读"),"缺档提示可见且没有卡在弹窗")
	_ok(guest.walker.position==start and guest.store.revision==0 and guest.store.issue=="缺档","缺档时保留旅程")
	_key(KEY_W,true)
	for i in 6: _time()
	_ok(guest.walker.position.distance_to(start)>.7 and guest.basin.focus==guest.walker.position,"按键行走和焦点同步")
	var interrupted: Vector3=guest.walker.position
	guest.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_time()
	guest.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	_time()
	_ok(guest.walker.position==interrupted and guest.keys.is_empty(),"失焦解除行走")
	_key(KEY_W,false)
	_tap(KEY_H)
	_time()
	_ok(guest.modal=="help" and guest.basin.fish.paused and guest.sound.stopped,"旅簿暂停")
	_tap(KEY_H)
	_ok(guest.modal.is_empty() and not guest.basin.fish.paused,"旅簿关闭")
	for code in [KEY_N,KEY_L,KEY_M]: _tap(code)
	_ok(guest.basin.night==1. and guest.basin.simple and guest.sound.quiet,"演示昼夜、低配、静音")
	for code in [KEY_N,KEY_L,KEY_M]: _tap(code)
	_ok(guest.basin.night<.5 and not guest.basin.simple and not guest.sound.quiet,"恢复日景与细饰")
	var pad:=InputEventJoypadMotion.new()
	pad.axis=JOY_AXIS_LEFT_X
	pad.axis_value=.82
	tree.root.push_input(pad,true)
	_time()
	_ok(guest.input_kind=="pad" and guest.motion.x>0,"手柄轴事件")
	guest._joystick(0,false)
	_ok(guest.axes.is_empty() and guest.motion==Vector2.ZERO,"手柄断开清理")
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_RIGHT
	mouse.pressed=true
	tree.root.push_input(mouse,true)
	var turn:=InputEventMouseMotion.new()
	turn.relative=Vector2(-68,0)
	var before_yaw: float=guest.yaw
	tree.root.push_input(turn,true)
	mouse.pressed=false
	tree.root.push_input(mouse,true)
	_ok(guest.yaw>before_yaw and not guest.turn_drag,"鼠标右键转向及松手")
	var touch:=InputEventScreenTouch.new()
	touch.position=Vector2(121,567)
	touch.pressed=true
	touch.index=3
	tree.root.push_input(touch,true)
	var drag:=InputEventScreenDrag.new()
	drag.position=Vector2(125,522)
	drag.relative=Vector2(4,-45)
	drag.index=3
	tree.root.push_input(drag,true)
	_ok(guest.input_kind=="touch" and guest.touch_move.y<0,"触屏事件仿真")
	var right:=InputEventScreenTouch.new()
	right.index=4
	right.position=Vector2(864,382)
	right.pressed=true
	tree.root.push_input(right,true)
	before_yaw=guest.yaw
	var pan:=InputEventScreenDrag.new()
	pan.index=4
	pan.position=Vector2(930,381)
	pan.relative=Vector2(66,-1)
	tree.root.push_input(pan,true)
	_ok(guest.touches.size()==2 and guest.yaw<before_yaw and guest.touch_move.y<0,"双指行走转向彼此独立")
	right.pressed=false
	tree.root.push_input(right,true)
	_ok(guest.touches.size()==1 and guest.touch_move.y<0,"只抬右指仍能移动")
	touch.pressed=false
	tree.root.push_input(touch,true)
	_ok(guest.touch_move==Vector2.ZERO and guest.touches.is_empty(),"触摸松手清理")
	_tap(KEY_R)
	_ok(absf(guest.guide.angle_from(guest.walker.position,guest.yaw))<.0001,"按键对准沿路方向")

func _along(id: String) -> bool:
	guest.guide.update(guest.walker.position,guest.basin.fish.level,true)
	var begin: float=meter
	if not _ok(guest.guide.destination==id,"目的地 "+id): return false
	var goal: Vector3=guest.guide.route_line[-1]
	var max_steps:=ceili(guest.guide.length_left/.15)+20
	var tries:=0
	var stuck:=0
	# 和试玩者一样按前进与沿路对准，不能移点或直接写入镜头朝向。
	_key(KEY_W,true)
	while guest.walker.position.distance_to(goal)>.225:
		_tap(KEY_R)
		var prev: Vector3=guest.walker.position
		_time()
		tries+=1
		stuck=stuck+1 if prev.distance_squared_to(guest.walker.position)<.00002 else 0
		if tries>max_steps or stuck>=4:
			_key(KEY_W,false)
			return _ok(false,"引导受阻 "+id+" "+str(guest.walker.position)+" 朝 "+str(guest.guide.ahead))
	_key(KEY_W,false)
	for i in 3: _time()
	var target: Dictionary=guest.nearby
	print("入口导向  ",guest.guide.next_name(),"  距离 ",snappedf(meter-begin,.01)," 米  交互 ",target.get("title","无"),"  焦点 ",guest.walker.position)
	return _ok(target.get("id","")==id and guest.basin.focus==guest.walker.position,"到达操作范围 "+id)

func _fish_to_reel() -> bool:
	_tap(KEY_E)
	if not _ok(guest.basin.fish.phase==F.SIT and guest.walker.locked,"坐钓锁定行走"): return false
	_tap(KEY_E)
	for i in 45:
		_time(.1)
		if guest.basin.fish.phase==F.BITE: break
	_ok(guest.sound.last_event=="bite" and guest.ink._prompt(guest.basin.fish).contains("提竿"),"咬口声音事件与提示")
	_tap(KEY_E)
	return _ok(guest.basin.fish.phase==F.REEL,"提竿进入收线")

func _journey() -> bool:
	if not _along("quay"): return false
	_tap(KEY_E)
	_tap(KEY_E)
	_time(.1)
	_tap(KEY_Q)
	_time(.1)
	_ok(not guest.walker.locked and guest.basin.fish.phase==F.WALK and stage_marks.is_empty() and guest.store.revision==0,"抛竿中途收具，允许离开且无结算")
	if not _fish_to_reel(): return false
	_key(KEY_SPACE,true)
	_time(.21)
	var f=guest.basin.fish
	var pull: float=f.pull
	_ok(pull>.55 and guest.basin.tackle.beam_lines.size()==10,"按住收线改变张力与鱼线")
	guest._focus_change(true)
	_time(.5)
	_ok(f.pull==pull and not guest.basin.is_holding and not guest._pressed_reel,"收线时失焦")
	guest._focus_change(false)
	_key(KEY_SPACE,false)
	_tap(KEY_F5)
	_tap(KEY_F9)
	_ok(guest.modal=="restore" and guest.store.revision==1,"收线瞬间记档并请求重载")
	_tap(KEY_E)
	if not _ok(f.phase==F.WALK and f.level==0 and not guest.walker.locked,"收线瞬间重载不进鱼篓"): return false
	if not _fish_to_reel(): return false
	var held:=false
	for i in 135:
		if held and f.pull>.64:
			_key(KEY_SPACE,false)
			held=false
		elif not held and f.pull<.51:
			_key(KEY_SPACE,true)
			held=true
		_time(.1)
		if f.phase!=F.REEL: break
	_key(KEY_SPACE,false)
	if not _ok(f.phase==F.NEAR and f.level==0,"抄鱼前不结算"): return false
	_tap(KEY_E)
	for i in 9: _time(.1)
	_ok(guest.basin.tackle.net.visible and f.level==0,"抄网在途")
	for i in 9: _time(.1)
	if not _ok(f.level==1 and not guest.walker.locked and guest.basin.houses.creel.visible,"落岸有鱼，继续行走"): return false
	if not _along("fire"): return false
	_tap(KEY_E)
	for i in 42: _time(.1)
	if not _ok(f.level==2 and guest.basin.houses.serving.visible,"成羹上桌"): return false
	if not _along("reed"): return false
	_tap(KEY_E)
	for i in 17: _time(.1)
	_tap(KEY_E)
	if not _ok(f.level==3 and guest.basin.houses.lamplit.visible and stage_marks==[1,2,3],"放归后留痕且不可重领"): return false
	if not _along("back"): return false
	_ok(guest.walker.position.distance_to(guest.basin.get_node("Return").position)<.35,"实际抵达归点地坪")
	_tap(KEY_E)
	_ok(guest.modal=="return" and not guest.closing,"归点二次确认")
	_tap(KEY_Q)
	_ok(guest.modal=="" and not f.paused,"退出可撤回")
	_tap(KEY_E)
	if not _failed_save(): return false
	_tap(KEY_E)
	var revision: int=guest.store.revision
	_tap(KEY_E)
	_tap(KEY_F5)
	_ok(guest.store.revision==revision and not guest.sound.prepared,"退出后不再响应重复输入")
	return _ok(guest.closing and guest.store.revision==5 and guest.modal=="ended","回灯存退")

func _failed_save() -> bool:
	# 仅在本次隔离槽下另建空目录占用待写文件名，让文件打开真实失败，不改文件权限。
	var store=guest.store
	var root_before: String=store.root
	var revision: int=store.revision
	if not _ok(root_before=="res://.25_test/"+slot+"/" and revision==4,"写入故障只限隔离槽"): return false
	var guard:=root_before+"25_write_probe/"
	var dest: String="25_tide_a.json" if store.selected!="25_tide_a.json" else "25_tide_b.json"
	var result:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(guard+dest))
	if not _ok(result==OK,"可建立隔离写入冲突"): return false
	store.root=guard
	_tap(KEY_E)
	store.root=root_before
	_ok(not guest.closing and guest.modal=="return" and store.issue=="无法写入隔离档" and guest.hint.contains("存档未成功") and not guest.saving,"写入失败留在归点可重试")
	_ok(guest.basin.fish.paused and guest.basin.fish.level==3 and guest.sound.prepared,"失败没有卸载旅程")
	var old: Dictionary=store.read_slot(store.selected)
	var kept: bool=store.revision==revision and old.get("revision",-1)==revision
	print("入口故障  缺档可继续  归点写入受阻 ",store.issue,"  仍在确认页 ",guest.modal=="return","  上次记录完整 ",kept)
	return _ok(kept,"失败未覆盖上一个完整记录")
