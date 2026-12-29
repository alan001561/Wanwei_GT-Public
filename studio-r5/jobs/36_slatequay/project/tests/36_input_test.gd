extends SceneTree

## 输入事件进入 SceneTree，角色走演示的同一套加速、贴阶、碰撞、交互与档案代码。
const GUEST:=preload("res://demo/36_guest.tscn")
const DT:=1.0/60
var game
var errors:=0
var ticks:=0
var events:=0
var count_press:=0
var cycle:=""
var steps:=PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,what: String) -> void:
	if not ok:
		print("输入失配 ",what,"　位置 ",game.avatar.global_position-game.area.BASE)
		errors+=1

func emit_input(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	events+=1

func press(k: Key, state: bool) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=k
	ev.keycode=k
	ev.pressed=state
	emit_input(ev)

func key(k: Key) -> void:
	press(k,true)
	press(k,false)
	count_press+=1

func joy(btn: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=btn
		event.pressed=down
		emit_input(event)

func touch(i: int,xy: Vector2,on: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.position=root.get_screen_transform()*xy
	e.index=i
	e.pressed=on
	emit_input(e)

func pan(i: int,p: Vector2,d: Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=i
	e.position=root.get_screen_transform()*p
	e.relative=root.get_screen_transform().basis_xform(d)
	emit_input(e)

func time_step(n:=1) -> void:
	for j in range(n):
		ticks+=1
		game.step(DT)
		game.area._process(DT)
		if game.area.view!=null:
			game.area.view._process(DT)
			game.area.view.effects._process(DT)

func go(axis: int, target: float) -> bool:
	var p: Vector3=game.avatar.global_position-game.area.BASE
	var dir:=signf(target-p[axis])
	if absf(target-p[axis])<.18:return true
	var btn: Key=KEY_D if dir>0 else KEY_A
	if axis==2:btn=KEY_S if dir>0 else KEY_W
	press(btn,true)
	for i in range(3500):
		var q: Vector3=game.avatar.global_position-game.area.BASE
		var v: float=absf(game.avatar.velocity[axis])
		if dir*(target-q[axis])<=v*v/(2.*25.):break
		time_step()
		if i>100 and game.avatar.hit!="":break
	press(btn,false)
	time_step(19)
	var end: Vector3=game.avatar.global_position-game.area.BASE
	var ok:=absf(target-end[axis])<.236
	check(ok,"行走轴 %d 目标 %.3f 障碍 %s"%[axis,target,game.avatar.hit])
	return ok

func interact(stage: int) -> void:
	check(not game.info.is_empty(),"交互有对应提示")
	key(KEY_E)
	check(game.area.stage==stage,"期望阶段 %d，实际 %d"%[stage,game.area.stage])
	var p: Vector3=game.avatar.global_position-game.area.BASE
	steps.append("阶段 %d　%.3f / %.3f / %.3f"%[stage,p.x,p.y,p.z])

func moving_props() -> void:
	var show=game.area.view
	if show==null:return
	var stage: int=game.area.stage
	check(show._shelf.visible==(stage in [1,3,4]),"随身实物对应阶段")
	if show._shelf.visible:
		var eye: Vector3=game.camera.to_local(show._shelf.global_position)
		check(eye.x>.04 and eye.y<-.086 and eye.z<-.086,"近镜实物在右下 "+str(eye))
		check(show._shelf.get_child(0).visible==(stage==1),"竹筐切换")
		check(show._shelf.get_child(1).visible==(stage in [3,4]),"热碗切换")
	for j in range(2):
		check(show.moving["收桨%d"%j].visible==(stage>=4),"分食后收桨")
	var hinge:=Vector3(-.412,.037,0)
	var p: Vector3=show.moving["笼盖"].transform*hinge
	var rest: Vector3=game.area.ground.v(game.area.layout.special.lid)+hinge
	check(rest.distance_to(p)<.00005,"笼盖轴心偏移 "+str(rest.distance_to(p)))

func meal_route() -> bool:
	if not go(2,-24.464):return false
	interact(1)
	time_step(2)
	moving_props()
	key(KEY_E)
	check(game.area.stage==1,"重复取筐")
	key(KEY_F5)
	check(game.files.generation==1,"按键存档")
	key(KEY_L)
	time_step(1)
	moving_props()
	key(KEY_L)
	if not go(0,103) or not go(2,-32.483):return false
	interact(2)
	interact(2)
	time_step(65)
	var active: float=game.area.steam_left
	key(KEY_F5)
	time_step(33)
	check(game.area.steam_left<active,"蒸制时钟推进")
	key(KEY_F9)
	check(game.area.stage==2 and absf(game.area.steam_left-active)<.0001,"蒸制中途存读")
	print("重进蒸制，计时 %.4f 秒，重读 %.4f 秒"%[active,game.area.steam_left])
	moving_props()
	joy(JOY_BUTTON_A)
	check(game.area.stage==2,"手柄提前开盖保护")
	time_step(230)
	interact(3)
	for j in range(36):
		time_step()
		moving_props()
	if not go(2,-24.05) or not go(0,106.) or not go(2,-15.365):return false
	interact(4)
	if game.area.view!=null:
		check(game.area.view.moving["上菜0"].visible and not game.area.view.moving["上菜3"].visible,"逐碗上菜")
	time_step(34)
	moving_props()
	if game.area.view!=null:check(game.area.view.moving["上菜3"].visible,"四碗全部落桌")
	key(KEY_E)
	check(game.area.stage==4,"分食不可重复结算")
	if not go(2,-24.01) or not go(0,0) or not go(2,0) or not go(0,-6) or not go(2,2):return false
	interact(5)
	moving_props()
	check(game.mode=="play","交付不强退")
	key(KEY_E)
	check(game.mode=="rest" and game.rest_saved,"返回点休息与存储")
	joy(JOY_BUTTON_A)
	check(game.mode=="play","手柄继续")
	key(KEY_F9)
	check(game.area.stage==5 and game.files.generation==3,"存退再进")
	if game.area.view!=null:
		check(game.area.view.moving["留饭灯"].visible and game.area.view.moving["带回"].visible,"重读留灯和饭")
	return true

func _run() -> void:
	game=GUEST.instantiate()
	game.set_meta("_36_isolated",true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cycle36=") and a.substr(10).is_valid_int():
			cycle=a.substr(10)
			game.set_meta("_36_cycle",cycle)
	root.add_child(game)
	await physics_frame
	await physics_frame
	check(game.test_driver and game.files.folder.contains("test36_input_"),"测试存档隔离")
	if errors:
		quit(1)
		return
	check(game.avatar.global_position==game.area.BASE,"新档立即步行")
	joy(JOY_BUTTON_START)
	joy(JOY_BUTTON_DPAD_DOWN)
	check(game.mode=="menu" and game.menu_index==1,"手柄菜单焦点")
	joy(JOY_BUTTON_A)
	await process_frame
	check(game.mode=="map","从菜单到地图")
	var before: float=game.hud.mag
	joy(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.hud.mag>before,"缩放")
	joy(JOY_BUTTON_B)
	press(KEY_W,true)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.keys.movement()==Vector2.ZERO and game.keys.aim==Vector2.ZERO,"失焦清空")
	press(KEY_W,false)
	var extent:=root.get_visible_rect().size
	var left:=extent*Vector2(.12,.73)
	var right:=extent*Vector2(.72,.56)
	var lower:=extent.y*.123
	touch(1,left,true)
	touch(2,right,true)
	pan(1,left+Vector2(0,-lower),Vector2(0,-lower))
	pan(2,right+Vector2(49,0),Vector2(49,0))
	print("双指校对 ",game.get_viewport().get_visible_rect().size,"　控制指 ",game.keys.touch_left," / ",game.keys.touch_right,"　移动 ",game.keys.movement(),"　转镜 ",game.keys.aim)
	check(game.keys.movement().y<-.58 and game.keys.aim.x>.02,"双指分离")
	touch(1,left+Vector2(0,-lower),false)
	touch(2,right+Vector2(49,0),false)
	check(game.keys.movement().is_zero_approx(),"抬手清空")
	game.keys.clear()
	key(KEY_R)
	check(game.area.rain==0.,"雨停")
	key(KEY_T)
	check(game.area.night>.5,"黄昏")
	key(KEY_V)
	check(game.audio.quiet,"三路静音")
	for label in game.audio.created:check(AudioServer.is_bus_mute(AudioServer.get_bus_index(label)),"静音总线 "+label)
	key(KEY_V)
	for label in game.audio.created:check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(label)),"声音恢复 "+label)
	for name36 in game.audio.streams:
		var wave:AudioStreamWAV=game.audio.streams[name36]
		check(not wave.stereo and wave.mix_rate==24000 and wave.data.size()>384 and wave.format==AudioStreamWAV.FORMAT_16_BITS,"单声道实载 "+name36)
		if game.audio.ambience.has(name36):
			check(wave.loop_mode==AudioStreamWAV.LOOP_FORWARD and wave.loop_end==wave.data.size()/2,"循环点 "+name36)
	print("实载单声道 ",game.audio.streams.size(),"，循环 ",game.audio.ambience.size(),"，静音与复位总线 ",game.audio.created.size())
	key(KEY_L)
	check(game.area.low_detail,"低档")
	key(KEY_L)
	check(not game.area.low_detail,"高档")
	var completed:=meal_route()
	check(completed,"送笋全程")
	print("\n".join(steps))
	print("SceneTree 事件 %d，接收命令 %d，时步 %d，运动 %.3f 米，异常 %d"%[events,game.moves_accepted,ticks,game.avatar.odometer,errors])
	print("输入由 Input.parse_input_event 注入，未连接实体手柄或触摸屏。")
	if cycle!="" and errors==0:
		key(KEY_E)
		joy(JOY_BUTTON_DPAD_DOWN)
		joy(JOY_BUTTON_DPAD_DOWN)
		check(game.mode=="rest" and game.options()[game.menu_index][0]=="exit" and game.files.generation==4,"菜单退出位置")
		if errors==0:
			joy(JOY_BUTTON_A)
			return
	await game.audio.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)
