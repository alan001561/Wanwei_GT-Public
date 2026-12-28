extends RefCounted
## 单机试玩驱动。走完整套演示按钮路径，重启后从隔离目录加载，查输入释放和总线撤卸。
const Demo=preload("res://demo/26_walk.tscn")
const Diary=preload("res://demo/26_diary.gd")
const Salt=preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
var failures:=[]
var assertions:=0
var game: Node3D
var root: Node
var pre_buses:=0
var frames:=[]
var old_slot:=""
var archive:={}

func check(ok: bool, note: String) -> void:
	assertions+=1
	if not ok:
		failures.append(note)
		printerr("演示失败 · ",note)

func key(k: int, down: bool = true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=down
	game._input(e)

func hit(k: int) -> void:
	key(k)
	key(k,false)

func pad_press(button: int) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=button
	event.pressed=true
	game._input(event)
	event.pressed=false
	game._input(event)

func station(x: float, z: float, kind: String) -> void:
	var p: Vector3=game.region.HOME+Vector3(x,0,z)
	p.y=game.region.floor_height(p)
	game.player.feet_at(p)
	game.region.set_focus(p)
	game.refresh()
	check(game.near.get("kind","")==kind and not game.region.blocked(p),"演示工位 "+kind)

func interact(expected: String, idx: int = 0) -> void:
	if game.options.is_empty():
		check(false,"选项缺失 "+expected)
		return
	var ok:=false
	for i in game.options.size():
		var item: Array=game.options[game.option]
		if item[1]==expected and item[2]==idx:
			ok=true
			break
		hit(KEY_R)
	check(ok,"选项 "+expected+"/"+str(idx))
	if ok: hit(KEY_E)

func spawn() -> void:
	game=Demo.instantiate()
	game.test_mode=true
	root.add_child(game)
	await root.get_tree().physics_frame
	await root.get_tree().process_frame
	check(game.installed and game.region.loaded,"演示就绪")
	check(game.camera.current,"主镜头")
	check(game.score.enabled and game.score.streams.size()==14,"声音流数量")
	check(AudioServer.bus_count==pre_buses+3,"三路声音")
	if "--audio-probe" in OS.get_cmdline_user_args():
		await root.get_tree().create_timer(.17).timeout
		check(game.score.river.playing and game.score.song.playing,"静默设备循环播放")
		print("静默设备混音进度 · 河流 ",game.score.river.get_playback_position()," s，曲调 ",game.score.song.get_playback_position()," s")

func release() -> void:
	game.score.stop_streams()
	if "--audio-probe" in OS.get_cmdline_user_args():
		await root.get_tree().create_timer(.21).timeout
	game.score.shutdown()
	game.queue_free()
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	check(AudioServer.bus_count==pre_buses,"本区音频总线卸载")

func controls() -> void:
	game.set_physics_process(false)
	game.active_input=true
	var home: Vector3=game.player.feet()
	key(KEY_W)
	for i in range(10): game._physics_process(1./60.)
	check(game.player.feet().distance_to(home)>.09 and game.velocity.length()>.1,"键盘可起步")
	var touch:=InputEventScreenTouch.new()
	touch.pressed=true
	touch.index=3
	touch.position=Vector2(162,553)
	game._input(touch)
	touch.index=4
	touch.position=Vector2(1083,473)
	game._input(touch)
	var drag:=InputEventScreenDrag.new()
	drag.index=3
	drag.position=Vector2(211,633)
	game._input(drag)
	drag.index=4
	drag.relative=Vector2(64,-12)
	var old_yaw: float=game.yaw
	game._input(drag)
	check(game.stick.length()>.3 and game.stick_id==3 and game.look_id==4 and game.yaw!=old_yaw,"多指独立")
	var pad:=InputEventJoypadMotion.new()
	pad.axis=JOY_AXIS_LEFT_X
	pad.axis_value=.1
	game._input(pad)
	pad.axis=JOY_AXIS_LEFT_Y
	game._input(pad)
	check(game.pad_vector(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)==Vector2.ZERO,"圆形死区过滤双轴漂移")
	pad.axis=JOY_AXIS_LEFT_X
	pad.axis_value=.63
	game._input(pad)
	var mb:=InputEventMouseButton.new()
	mb.button_index=MOUSE_BUTTON_RIGHT
	mb.pressed=true
	game._input(mb)
	check(game.drag_mouse and game.axes[JOY_AXIS_LEFT_X]>.2,"鼠标与手柄")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.axes.is_empty() and game.keys.is_empty() and not game.drag_mouse and game.stick_id<0 and game.look_id<0 and game.velocity==Vector3.ZERO,"失焦清理")
	hit(KEY_ESCAPE)
	check(game.overlay=="","失焦期间忽略返回")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	game.player.feet_at(home)
	hit(KEY_M)
	check(game.overlay=="map","地图界面")
	await root.get_tree().process_frame
	hit(KEY_TAB)
	check(not game.local_map,"地图缩放")
	await root.get_tree().process_frame
	game.command("goal4")
	check(game.choice==4 and game.arrow.name=="南 · 煨云" and game.arrow.length>2000.,"向南寻路")
	game.command("goal0")
	hit(KEY_B)
	check(game.overlay=="book","手札界面")
	await root.get_tree().process_frame
	game.command("back")
	hit(KEY_H)
	check(game.overlay=="help","说明界面")
	await root.get_tree().process_frame
	hit(KEY_RIGHT)
	check(game.page_focus()=="detail","键盘焦点")
	hit(KEY_E)
	check(game.region.low,"键盘在说明中精简")
	hit(KEY_E)
	game.command("back")
	pad_press(JOY_BUTTON_Y)
	pad_press(JOY_BUTTON_DPAD_RIGHT)
	pad_press(JOY_BUTTON_A)
	check(game.overlay=="" and game.choice==1,"手柄地图选方向")
	game.command("goal0")
	pad_press(JOY_BUTTON_START)
	pad_press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.page_focus()=="new","手柄跳到新旅程")
	pad_press(JOY_BUTTON_A)
	check(game.overlay=="new","手柄另开前确认")
	pad_press(JOY_BUTTON_B)
	check(game.overlay=="","取消另开")
	game._input(pad)
	game._pad_changed(0,false)
	check(game.axes.is_empty() and not game.pad_mode,"拔出手柄清状态")
	hit(KEY_V)
	for label in game.score.channels:
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(label)),"静音 "+label)
	hit(KEY_V)
	hit(KEY_J)
	for emitter in game.score.sources: check(emitter.panning_strength==0.,"折叠到单声道")
	hit(KEY_J)
	game.score.mix_audio(.016,game.region,game.region.HOME+Vector3(0.,-12.,-112.))
	check(game.score.under_bell,"桥下触发低钟")
	game.score.mix_audio(.016,game.region,game.region.HOME+Vector3(0.,0.,-46.))
	check(game.score.under_bell,"离开触发圈保持安静")
	game.score.mix_audio(.016,game.region,game.region.HOME)
	check(not game.score.under_bell,"离开钟区可再响")
	hit(KEY_N)
	game._process(1.5)
	check(game.region.night==1.,"换灯")
	hit(KEY_L)
	check(game.region.low and not game.daylight.shadow_enabled,"轻装")
	hit(KEY_L)
	hit(KEY_N)
	game._process(1.5)
	check(not game.region.low and game.region.night==0.,"昼夜恢复")

func finish_dish() -> void:
	station(-7.,1.1,"draw")
	interact("draw")
	station(-7.,-5.41,"pool")
	interact("cut")
	interact("pour")
	game.region.advance_time(21.)
	game.refresh()
	interact("rake")
	station(11.,-13.78,"stove")
	interact("build")
	interact("cook",1)
	game.region.advance_time(2.)
	game.refresh()
	interact("lift")
	station(23.5,-12.63,"pick")
	interact("pick",1)
	station(37.36,-16.12,"pickle")
	interact("pickle",3)
	station(-7.8,11.4,"serve")
	interact("serve",3)
	check(game.region.art.season.plate3 and game.region.workshop.s.served==3,"旺火白霜梅上摊")
	check(game.arrow.name.contains("随时可归"),"摆一碗后指向归程石")
	station(0.,7.5,"return")
	interact("finish")
	check(game.overlay=="confirm","归程二次确认")
	hit(KEY_E)
	check(game.overlay=="result","保存成功结束卡")
	archive=game.region.snapshot()
	old_slot=game.diary.directory
	print("演示 · 白霜梅已摆，归程存档代次 ",game.diary.generation," · 演示装饰状态 ",game.region.art.season.plate3)

func orbit() -> void:
	var min_clear:=INF
	var near_wall:=0
	var invalid:=0
	for site in [[11.,-13.78],[37.36,-16.12],[-7.8,11.4],[-7.,-5.41],[16.,-41.86],[0.,0.]]:
		var p: Vector3=game.region.HOME+Vector3(site[0],0,site[1])
		game.player.feet_at(p)
		for i in 36:
			game.yaw=TAU*i/36.
			game.pitch=[.22,.67,-.129][i%3]
			var start:=Time.get_ticks_usec()
			game.rig(.016,true)
			frames.append(Time.get_ticks_usec()-start)
			var pivot:=p+Vector3.UP*1.514
			min_clear=minf(min_clear,pivot.distance_to(game.camera.position))
			if game.boom<game.distance-.07: near_wall+=1
			var query:=PhysicsRayQueryParameters3D.create(pivot,game.camera.position,3)
			var result:=game.get_world_3d().direct_space_state.intersect_ray(query)
			if not result.is_empty(): invalid+=1
	check(near_wall>0 and invalid==0,"镜头阻隔 "+str(invalid))
	print("镜头绕行 · 216 个朝向，收臂 ",near_wall,"，穿过采样障碍 ",invalid,"，最短臂 ",snappedf(min_clear,.001)," m")

func run(parent: Node) -> Array:
	root=parent
	pre_buses=AudioServer.bus_count
	await spawn()
	await controls()
	orbit()
	finish_dish()
	await root.get_tree().process_frame
	await release()
	await spawn()
	game.diary=Diary.new(old_slot.trim_suffix("/").get_file())
	game.load_saved()
	check(game.region.snapshot()==archive and game.player.feet()==game.region.get_node("Return").position,"完整卸载后重进")
	game.command("new")
	game.command("use")
	check(game.region.snapshot()==game.region.workshop.fresh() and game.diary.generation==0,"新旅程隔离")
	check(game.save_here() and FileAccess.file_exists(old_slot+"26_guest_b.sav"),"新组存档不覆盖第一槽")
	var probe:=Diary.new(old_slot.trim_suffix("/").get_file())
	check(probe.group=="26_guest_1" and not probe.inspect(game.region).is_empty(),"新组索引读回")
	await release()
	print("演示、听音与输入 · ",assertions," 项断言，失败 ",failures.size())
	return failures
