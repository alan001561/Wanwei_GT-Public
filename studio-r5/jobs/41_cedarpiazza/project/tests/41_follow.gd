extends SceneTree
# 与有坐标的长路验收独立。按玩家看到的路标转向并向前步行，识别在同层交叉口来回改向的错误。
const Events=preload("41_input_walk.gd")
const STOPS=["buy","mill","oven","side","table","return","D36_41","return","D41_42","return","under_north","under_east","return"]
var game
var player
var driver:=Events.new()
var reached:=0
var last_stop:=""
var departures:=0

func _initialize() -> void:
	call_deferred("_run")

func _walk_away() -> bool:
	# 上路靠 E 折返时的实际朝向，下路靠 R 对准下一处路标，均从静止按住 W 一秒。
	var gate: bool=last_stop in ["D36_41","D41_42"]
	if not gate:driver.press(KEY_R)
	var before: Vector3=player.position
	var distance: float=game.way.meters
	var aim: Vector3=game.way.next+game.city.ORIGIN-before
	driver.key(KEY_W,true)
	driver.hold(60)
	driver.key(KEY_W,false)
	driver.hold(10)
	game._refresh()
	var moved: Vector3=player.position-before
	var street: String=game.way.street
	print(last_stop,"  按键离站 ",snappedf(moved.length(),.001)," 米  所在 ",street,"  余程减少 ",snappedf(distance-game.way.meters,.001)," 米")
	if moved.dot(aim.normalized())<3.8 or moved.length()>4.2 or distance-game.way.meters<3.5:return false
	if game.city.blocked(player.position) or player.moving or not game.keys.is_empty():return false
	if gate:
		var n: Vector3=game.city.Geo.vec(game.city.city.gates[last_stop].normal)
		if moved.dot(n)>-3.8 or game.way.cue!="return":return false
	elif street!="谷底石路" or absf(moved.y)>.12:return false
	departures+=1
	return true

func _go(target: String) -> bool:
	for i in 8:
		if game.way.cue==target:break
		driver.press(KEY_TAB)
	if game.way.cue!=target:return false
	if last_stop in ["D36_41","D41_42","under_north","under_east"] and not _walk_away():
		print("按键无法从 ",last_stop," 离站")
		return false
	var travel: float=player.step_total
	var remaining: float=game.way.meters
	for j in 4000:
		game._refresh()
		var here: Vector3=player.position-game.city.ORIGIN
		var goal: Vector3=game.way.graph.get_point_position(game.way.stops[target])
		var final_gap:=goal.distance_to(here)
		if final_gap<.75:
			reached+=1
			last_stop=target
			print("跟随路标抵达 ",target,"  相对出生点 ",here,"  现场提示 ",game.action_name())
			return true
		driver.press(KEY_R)
		var move:=Vector3.FORWARD.rotated(Vector3.UP,player.yaw)*minf(1.172,final_gap)
		if not player.step_by(move,false):
			print("引导受阻 ",target,"  ",here,"  下一点 ",game.way.next,"  ",player.stop_reason)
			return false
		if j%12==0:game.city.set_focus(player.position)
		if player.step_total-travel>remaining*1.17+12:
			print("路标超出计划距离，可能在岔口回摆 ",target,"  ",here)
			return false
	return false

func _streets() -> bool:
	# 反向翻阅手记，只跟随屏幕指针转向。不读取路网折线设定运动方向。
	var sequence:Array=game.Q.VISITS.keys()
	sequence.reverse()
	var n:=0
	for id in sequence:
		driver.button(JOY_BUTTON_BACK)
		if game.menu!="book":return false
		for k in 16:
			if game.options[game.cursor]==id:break
			driver.button(JOY_BUTTON_DPAD_UP)
		driver.button(JOY_BUTTON_A)
		if game.way.cue!=id or not _go(id):return false
		driver.press(KEY_E)
		n+=1
		if game.city.journey.seen.size()!=n or game.city.journey.step!=0 or game.city.journey.last_event!="story":return false
		await physics_frame
	if not _go("return"):return false
	if game.city.nearest(player.position)!="return" or game.city.snapshot().coins!=3:return false
	print("41_STREET_GUIDE_OK  手柄逆序选点 16 处和回城  直接跟随 R 的运动里程 ",snappedf(player.step_total,.001)," 米  不计入去重")
	return true

func _run() -> void:
	var session:=""
	var reading:=false
	var street_mode:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check41="):session=arg.trim_prefix("--check41=")
		if arg=="--resume41":reading=true
		if arg=="--streets41":street_mode=true
	if DisplayServer.get_name()!="headless" or not session.is_valid_int() or session.length()>21:
		print("本复测需无窗口运行，由本组复跑脚本给出独立测试序号。")
		quit(2)
		return
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene=game
	var job:String=game.Stay.workspace()
	game.stay.directory=job.path_join("scratch/41_checks/route_"+session)
	player=game.pawn
	driver.attach(game)
	await physics_frame
	await physics_frame
	if not game.guest or player.position!=game.city.ORIGIN or game.city.journey.step!=0:
		quit(3)
		return
	if street_mode:
		var ok:=await _streets()
		await game.stop_scene()
		quit(0 if ok else 9)
		return
	if reading:
		driver.press(KEY_F9)
		driver.press(KEY_DOWN)
		driver.press(KEY_ENTER)
		await physics_frame
		await physics_frame
		var state: Dictionary=game.city.snapshot()
		if state.step==7 and state.visited.size()==2 and state.set_table and state.returned and player.position==game.city.get_node("Return").position:
			print("41_REOPEN_OK  新进程接续  摆席与归程各一次  终点 ",state.visited,"  落点 ",player.position)
			await game.stop_scene()
			quit(0)
		else:
			print("重进程回读失败 ",game.stay.report)
			quit(4)
		return
	if DirAccess.dir_exists_absolute(game.stay.directory):
		print("测试序号重复，保留已有测试档")
		quit(5)
		return
	for target in STOPS:
		if not _go(target):
			quit(6)
			return
		if target in ["buy","mill","oven","side","table","D36_41","D41_42"] or game.city.journey.step==6:
			driver.press(KEY_E)
			if game.city.journey.step==3:
				game.city._process(4.1)
				driver.press(KEY_E)
		await physics_frame
	if reached!=STOPS.size() or departures!=4 or game.city.journey.step!=7:
		quit(7)
		return
	driver.press(KEY_E)
	driver.press(KEY_DOWN)
	driver.press(KEY_ENTER)
	if game.pending_save_quit and game.stay.version==1:
		print("41_SAVE_EXIT_OK  依路标抵达 ",reached," 处，按键离站 ",departures," 次，歇脚菜单存退")
	else:
		print("存退失败 ",game.stay.report)
		quit(8)
