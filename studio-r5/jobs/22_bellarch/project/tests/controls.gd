extends SceneTree
## 真主场景测试。不给角色设置位置或写进度，只投递输入事件并读取屏上同源的引导。
const Main = preload("res://demo/22_demo.tscn")
const Demo = preload("res://demo/22_demo.gd")
const Capture = preload("res://tests/22_capture.gd")
const R = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
var play: Demo
var down := {}
var errors: Array[String] = []
var checks := 0
var turns := 0
var last_line := ""
var last_steps := 0.0
var still := 0
var measured_frames := 0
var route_frames := 0
var stuck_to := 0
var min_arm := INF
var max_arm := 0.0
var input_ops := 0
var begun := 0
var sky_turn := false
var floor_count := 0
var bad_height := 0
var taken := false
var sent := false
var served := false
var picked := false
var walked := 0.0
var watched := false
var dusk_changed := false
var stair_save := false
var stair_load := false
var stair_entry := ""
var initial_dusk := 0.0
var initial_energy := 0.0
var tour := Capture.new()
var journey_start := 0
var observing := false

func _initialize() -> void:
	call_deferred("_start")

func _ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		errors.append(text)
		print("22_FAIL ",text)

func _key(k: Key, held: bool) -> void:
	if down.has(k)==held:
		return
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = held
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	if held: down[k] = true
	else: down.erase(k)
	input_ops += 1

func _press(k: Key) -> void:
	_key(k,true)
	_key(k,false)

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
		if observing:
			_count_ground()

func _count_ground() -> void:
	measured_frames += 1
	min_arm = minf(min_arm,play.actual_len)
	max_arm = maxf(max_arm,play.actual_len)
	if not play.pilot.grounded:
		bad_height += 1

func _inputs() -> void:
	_ok(play.is_test and play.chosen_slot.begins_with("test_main_"),"未切换到隔离档")
	_ok(play.cam.current and play.cam.fov==67 and play.get_viewport().get_camera_3d()==play.cam,"主相机不正确")
	_ok(play.world.get_node("Spawn").position==R.ZERO,"入口坐标不符")
	_ok(play.guide.visible and play.guide.hint.contains("桥门"),"引导缺首段")
	_press(KEY_G)
	_press(KEY_L)
	_press(KEY_N)
	_press(KEY_M)
	await _wait(2)
	_ok(not play.guide.visible and play.world.low and play.world.night>.9 and play.world.audio.muted,"关闭引导、轻装、夜景、静音")
	_ok(not play.sun.shadow_enabled and play.cam.far==375.0,"低档未减影距")
	_press(KEY_G)
	_press(KEY_L)
	_press(KEY_N)
	_press(KEY_F1)
	await _wait(2)
	_ok(play.held and not play.world.low and play.world.night<.12 and play.guide.visible,"菜单和晨光恢复")
	_press(KEY_ESCAPE)
	await _wait(2)
	_ok(not play.held,"未能关闭菜单")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	var to_window := play.get_viewport().get_final_transform()
	touch.position = to_window*Vector2(154,479)
	Input.parse_input_event(touch)
	var slide := InputEventScreenDrag.new()
	slide.index = 2
	slide.position = to_window*Vector2(154,390)
	Input.parse_input_event(slide)
	var right := InputEventScreenTouch.new()
	right.index = 3
	right.pressed = true
	right.position = to_window*Vector2(903,484)
	Input.parse_input_event(right)
	var pad := InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_RIGHT_X
	pad.axis_value = .81
	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	_key(KEY_D,true)
	print("22_输入实值 移动触点 ",play.move_finger," 镜头触点 ",play.pan_finger," 摇杆 ",play.hud.joystick," 手柄轴 ",play.sticks," 视口 ",play.hud.size)
	_ok(play.move_finger==2 and play.pan_finger==3 and play.hud.joystick.y<-.8 and not play.sticks.is_empty(),"双指和手柄事件未进入主场景")
	play.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_ok(play.keydown.is_empty() and play.sticks.is_empty() and play.hud.joystick.is_zero_approx() and play.move_finger==-1 and play.pan_finger==-1 and play.pressed.is_empty(),"失焦残留移动或按键")
	play.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	_key(KEY_D,false)
	_ok(play.active,"回焦后不能操控")
	await _wait(3)
	print("22_输入检查 键盘/手柄轴/两指/菜单/失焦/明暗/轻装 后台事件；屏幕真触未验")

func _watch_boat() -> void:
	_key(KEY_W,false)
	await _wait(12)
	var anchor := play.pilot.position
	var initial_yaw := play.yaw
	var first := play.world.city.hull.global_position
	var stage_before: Dictionary = play.world.snapshot().meal
	var step: Vector3 = play.world.audio.cue_at.get("落脚",Vector3.INF)
	var foot_gap := play.world.audio.room.to_global(step).distance_to(anchor)
	_ok(foot_gap<1.75 and play.world.audio.cue_at.has("过驳"),"实际落脚声位置或过驳铃错误")
	_press(KEY_E)
	var seen := 0
	var cast_count := 0
	var largest := 0.0
	for i in 124:
		await physics_frame
		_count_ground()
		if i==52:
			await tour.observe(play)
		if i<34:
			continue
		var point := play.world.city.hull.global_position+Vector3.UP*2.33
		var lens := play.cam.global_position
		var angle := rad_to_deg((-play.cam.global_basis.z).angle_to(point-lens))
		var ray := PhysicsRayQueryParameters3D.create(lens,point,3)
		var hits := play.get_world_3d().direct_space_state.intersect_ray(ray)
		cast_count += 1
		largest = maxf(largest,angle)
		if play.watching and hits.is_empty() and angle<6.0 and play.cam.is_position_in_frustum(point):
			seen += 1
		elif cast_count-seen<4:
			print("22_视线疑点 ",i," 相机 ",lens-R.ZERO," 船心 ",point-R.ZERO," 偏角 ",angle," 视锥 ",play.cam.is_position_in_frustum(point)," 交点 ",hits.get("position",R.ZERO)-R.ZERO)
	var travelled := first.distance_to(play.world.city.hull.global_position)
	print("22_倚栏望驳 物理无遮挡且在视锥 ",seen,"/",cast_count," 船行米 ",travelled," 船心最大偏角度 ",largest," 声源至停步米 ",foot_gap," 真绘未验")
	_ok(seen==cast_count and travelled>8 and play.watch_blend>.99,"望驳未跟随真船或镜头穿栏")
	_press(KEY_E)
	await _wait(31)
	_ok(not play.watching and play.watch_blend==0.0 and play.pilot.position.distance_to(anchor)<.006 and absf(angle_difference(play.yaw,initial_yaw))<.0001,"退出观船改变脚点或行进朝向")
	_ok(play.world.snapshot().meal==stage_before,"观船改变了餐箱状态")
	watched = true

func _reenter() -> void:
	var saved_slot := play.chosen_slot
	var file := play.save.picked
	var feet := play.pilot.position
	if not saved_slot.begins_with("test_main_"):
		_ok(false,"拒绝读回非本次测试档")
		return
	play.free()
	await _wait(2)
	play = Main.instantiate()
	root.add_child(play)
	await _wait(3)
	# 新实例明确接回此次隔离槽。实际恢复只走 F9 输入和游戏自身的校验、读档路径。
	play.chosen_slot = saved_slot
	play.save = Demo.Archive.new(saved_slot)
	_press(KEY_F9)
	await _wait(5)
	var diff := play.pilot.position.distance_to(feet)
	var boxes := play.world.region.find_children("22_唯一餐箱","Node3D",true,false).size()
	print("22_独立重进 F9 ",play.save.picked," 脚点差米 ",diff," 餐箱 ",boxes," 开席 ",play.world.seat_count," 交互 ",play.guide.cue)
	_ok(play.save.picked==file and diff<.012 and play.guide.cue=="归铃存退","正式返回点读档失败")
	_ok(play.world.holder=="席间" and boxes==1 and play.world.seat_count==1 and play.world.city.tableware.visible,"重进未保留唯一餐箱和碗筷")

func _start() -> void:
	play = Main.instantiate()
	root.add_child(play)
	await _wait(5)
	await _inputs()
	play.hud.touch = DisplayServer.is_touchscreen_available()
	_ok(tour.begin(play),"取景环境核验不通过")
	if errors.size()>0:
		_finish()
		return
	begun = Time.get_ticks_usec()
	observing = true
	journey_start = Engine.get_physics_frames()
	for i in 18500:
		await physics_frame
		var guide := play.guide
		var p := play.pilot
		var local := p.position-R.ZERO
		var action := guide.cue
		var world := play.world
		var on := p.on_car
		var which := world.lift.station()
		var info := guide.title+" "+guide.hint
		if info!=last_line:
			print("22_指引 ",info,"  脚 ",local," → ",guide.target-R.ZERO)
			turns += 1
			last_line = info
			if turns>165:
				_ok(false,"引导反复切换")
				break
		_count_ground()
		await tour.observe(play)
		if play.saved_return:
			break
		if not p.position.is_finite() or not play.cam.position.is_finite() or p.recoveries!=0:
			_ok(false,"步行中位置无效或发生回撤")
			break
		if action=="倚栏望驳" and not watched:
			await _watch_boat()
			continue
		var moving := true
		var use := false
		if action=="捧起餐箱":
			taken = true
			use = true
		elif action=="挂好餐箱":
			_ok(world.lift.at_hook(local) and not world.lift.guarded,"挂箱提示早于安全交接区")
			sent = true
			use = true
		elif action=="随箱上楼" and world.lift.target!=4:
			use = true
		elif action=="接过热饭":
			picked = true
			use = true
		elif action=="摆上共桌":
			served = true
			use = true
		elif action=="归铃存退" and served:
			use = true
		elif action=="唤台" and taken and not sent and world.lift.target!=0:
			use = true
		if use:
			_key(KEY_W,false)
			_press(KEY_E)
			still = 0
			continue
		if world.holder=="挂钩" and on:
			moving = false
			if world.lift.speed>1.3 and not sky_turn:
				sky_turn = true
				initial_dusk = world.night
				initial_energy = play.sun.light_energy
				_press(KEY_F5)
			if sky_turn and world.lift.speed>1.48 and not dusk_changed:
				_press(KEY_N)
				dusk_changed = true
			if sky_turn and not play.save.picked.is_empty() and world.lift.speed>1.77 and floor_count==0:
				_ok(dusk_changed and world.night>.9 and play.sun.light_energy<initial_energy,"读档前未改变现场光照")
				_press(KEY_F9)
				floor_count += 1
		if picked and local.x>96.1 and local.y>1.14 and local.y<1.84 and not stair_save:
			stair_save = true
			stair_entry = play.save.picked
			_press(KEY_F5)
		if stair_save and not stair_load and play.save.picked!=stair_entry and local.y<1.05:
			stair_load = true
			_key(KEY_W,false)
			_press(KEY_F9)
			await _wait(3)
			print("22_返程梯间续档 ",play.save.picked," 脚点 ",play.pilot.position-R.ZERO," 下个转折 ",guide.target-R.ZERO)
			_ok(play.pilot.position.y-R.ZERO.y>1.1 and guide.target.x-R.ZERO.x>96,"外梯重进未沿本段到达转弯坪")
			continue
		if on and world.holder=="手提" and not world.hot and which==0 and not sent:
			moving = true
		if guide.distance<.32 and action=="" and not on:
			moving = false
		if moving:
			# Home 只把肩后镜头对准当前可见铜签，前行由 W 键执行。
			var d := guide.target-p.position
			if absf(angle_difference(play.yaw,atan2(d.z,d.x)))>.016:
				_press(KEY_HOME)
		_key(KEY_W,moving)
		if p.travel-last_steps<.002:
			still += 1
		else:
			still = 0
		last_steps = p.travel
		if still>80 and (moving or not on) or still>1060:
			_ok(false,"引导停滞 %s 脚 %s 目标 %s 交互 %s 箱 %s 台 %s 门 %s"%[guide.hint,local,guide.target-R.ZERO,action,world.holder,world.lift.state(),world.lift.brake_for])
			break
		if i%180==0 and moving:
			route_frames += 1
	_key(KEY_W,false)
	observing = false
	_ok(tour.finish(),"路线取景不完整")
	if not tour.real:
		_ok(measured_frames==Engine.get_physics_frames()-journey_start,"行进中漏采物理帧")
	_ok(taken and sent and picked and served,"未执行完捧箱、挂箱、取饭、开席")
	_ok(play.saved_return and play.world.seat_count==1,"归铃没有真正写档或开席次数错误")
	_ok(play.pilot.recoveries==0 and bad_height==0,"出现离地或安全回撤 "+str(bad_height))
	_ok(sky_turn and floor_count==1 and not play.load_result.is_empty(),"运动中的 F5 与 F9 未生效")
	_ok(watched and stair_save and stair_load,"未覆盖可选望驳或外梯续档")
	_ok(absf(play.sun.light_energy-initial_energy)<.0001 and absf(play.world.night-initial_dusk)<.0001,"续档后晨暮与场景灯光不同步")
	_ok(play.pilot.travel>500 and turns>15,"实际路程或向导切换不完整")
	_ok(min_arm>=.25 and max_arm<8 and min_arm<max_arm-.1,"相机防穿未触发或尺寸异常")
	print("22_键盘实走 里程米 ",snappedf(play.pilot.travel,.001)," 物理帧 ",measured_frames," 脱地 ",bad_height," 回撤 ",play.pilot.recoveries," 镜臂米 ",min_arm," 至 ",max_arm," 指引段 ",turns," 事件 ",input_ops)
	if play.saved_return:
		var latest := play.save.recover()
		_ok(latest.get("meal",{}).get("held_by","")=="席间" and latest.meal.seated==1,"归铃档内容不完整")
		_ok(Vector3(latest.feet[0],latest.feet[1],latest.feet[2]).distance_to(play.world.get_node("Return").position)<2.36,"存退脚点不在归铃区")
		print("22_存退档 ",play.save.picked," 开席 ",latest.meal.seated," 餐箱 ",latest.meal.held_by," 脚点 ",latest.feet)
		await _reenter()
	_finish()

func _finish() -> void:
	print("22_主场景断言 ",checks," 失败 ",errors.size())
	play.free()
	print("22_RESULT ","PASS" if errors.is_empty() else "FAIL"," 22_真实主场景键盘引导")
	quit(0 if errors.is_empty() else 1)
