# 独立试玩入口。输入、灯光、相机和磁盘生命周期均止于本场景。
extends Node3D
const Way = preload("41_way.gd")
const Stay = preload("41_stay.gd")
const Geo = preload("41_ground.gd")
const Q = preload("41_quarters.gd")
const Music=preload("41_music.gd")
const Rain=preload("41_rain.gd")
const SUN := [
	["正午", -51,-39, "ffe8c6",1.13, "cbd7e2",.64, "3c748f","dacba9",.00165,  0., 0.],
	["雨后", -38,-27, "ecf5ff",.91, "bdcfdb",.60, "546e80","c5d1d0",.00295, .12, 1.],
	["薄暮", -17, 61, "ffb479",.94, "c6b2c0",.48, "625a84","f9b277",.00235, .55,.16],
	["月色", -42,127, "89b5dc",.44, "92acca",.32, "152940","486580",.00210, 1.,.20],
	["逆光", -27,158, "ffdfb6",1.16, "c4d5dd",.62, "4b7997","edcf9c",.00185,  0., 0.],
	["细雨", -42,-19, "c8e3eb",.74, "b6c9d7",.63, "436275","acc5c8",.0049, .19, 1.]
]
@onready var city = $City
@onready var pawn = $Traveler
@onready var guide = $Overlay/Guide
var way := Way.new()
var stay := Stay.new()
var music:=Music.new()
var shower:=Rain.new()
var weather := 0
var keys := {}
var axes := Vector4.ZERO
var touch_motion := Vector2.ZERO
var finger := -1
var eyes := -1
var thumb := Vector2.ZERO
var guest := false
var input_source := "keyboard"
var menu := ""
var cursor := 0
var options: Array = []
var hint := ""
var hint_time := 0.0
var raw_prompt := ""
var paused_input := false
var booted := false
var hide_ui := false
var pending_save_quit := false
var _clock := 0.0
var _recapture := false
var _weather_material: ProceduralSkyMaterial
var _sky: Environment
var _request_load := false
var page_line:=0

func _ready() -> void:
	if not city.ready_to_walk or not city.view.library.failures.is_empty():
		push_error("41 独立入口没有取得完整的区块")
		get_tree().quit(2)
		return
	guest="--guest" in OS.get_cmdline_user_args()
	_sky=$Skywell.environment
	_weather_material=_sky.sky.sky_material
	way.setup(city.city)
	stay.setup(false,guest)
	pawn.start(city)
	add_child(shower)
	shower.setup(city)
	music.name="41_Hearing"
	add_child(music)
	music.setup(self)
	if not music.failures.is_empty():
		push_error("41 声音未就绪")
		get_tree().quit(2)
		return
	city.baked.connect(_baked)
	guide.setup(self)
	set_weather(0)
	booted=true
	tell("沿石阶左侧找红帷麦粉摊。也可以先去逛逛。",5.5)
	_refresh()
	print("41 独立入口已就绪 · ", "访客" if guest else "独立", " · ",pawn.position," · ",RenderingServer.get_current_rendering_method())
	if DisplayServer.get_name()=="headless" and "--check_boot41" in OS.get_cmdline_user_args():_test_boot()

func _test_boot() -> void:
	for i in 8:await get_tree().physics_frame
	await stop_scene()
	print("41_BOOT_CLOSED  八个物理帧完成，播放器已释放")
	get_tree().quit(0)

func _exit_tree() -> void:
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _baked() -> void:
	music.play_cue("baked")
	tell("桂子饼鼓起来了，回到炉口就能取饼。",5)

func set_weather(index: int) -> void:
	weather=posmod(index,SUN.size())
	var s: Array=SUN[weather]
	$Sun.rotation_degrees=Vector3(s[1],s[2],0)
	$Sun.light_color=Color(s[3])
	$Sun.light_energy=s[4]
	_sky.ambient_light_color=Color(s[5])
	_sky.ambient_light_energy=s[6]
	_weather_material.sky_top_color=Color(s[7])
	_weather_material.sky_horizon_color=Color(s[8])
	_weather_material.ground_horizon_color=Color(s[8]).darkened(.145)
	_weather_material.ground_bottom_color=Color(s[5]).darkened(.78)
	_sky.fog_light_color=Color(s[8]).lerp(Color(s[5]),.56)
	_sky.fog_density=s[9]
	city.set_night(s[10])
	city.set_wetness(s[11])
	shower.update_sky(city,pawn.position,weather==5)
	music.reconsider()

func tell(text: String, seconds:=3.8) -> void:
	hint=text
	hint_time=seconds
	if is_instance_valid(guide):guide.queue_redraw()

func _refresh() -> void:
	if not booted:return
	way.locate(pawn.position-city.ORIGIN,pawn.yaw,city.journey.target())
	raw_prompt=city.nearest(pawn.position,way.pinned)
	guide.visible=not hide_ui or menu!=""
	guide.queue_redraw()

func action_name() -> String:
	if raw_prompt=="":return ""
	if city.journey.target()==raw_prompt:
		if city.journey.remaining>0:return "炉中还要 %d 秒"%ceili(city.journey.remaining)
		return city.journey.WORK[city.journey.step]
	if raw_prompt=="return":return "存下旅程或歇脚"
	if raw_prompt in Q.VISITS:
		return "再看 · "+city.city.notes[raw_prompt].title if raw_prompt in city.journey.seen else Q.VISITS[raw_prompt][1]
	return city.city.sites[raw_prompt].label

func _use() -> void:
	if menu!="" or not booted:return
	var selected: String=city.nearest(pawn.position,way.pinned)
	var text: String=city.use(pawn.position,way.pinned)
	music.react(city.journey.last_event,selected,city.journey.step)
	match city.journey.last_event:
		"rest":
			_show("rest")
			return
		"back":
			var id: String=city.nearest(pawn.position)
			var n:=Geo.vec(city.city.gates[id].normal)
			clear_input()
			pawn.yaw=atan2(n.x,n.z)
			pawn.pitch=-.112
			way.choose(1)
			text+=" 已标出回城路线。"
		"step":
			way.choose(0)
		"story","recall":
			page_line=Q.VISITS.keys().find(selected)
	tell(text if text!="" else "再靠近一点，出现提示后就可以动手。",5.0)
	_refresh()

func clear_input() -> void:
	keys.clear()
	axes=Vector4.ZERO
	finger=-1
	eyes=-1
	touch_motion=Vector2.ZERO
	if is_instance_valid(pawn):pawn.stop()

func _notification(what: int) -> void:
	if not booted:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		paused_input=true
		music.focus_lost(true)
		clear_input()
		_capture(false)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		paused_input=false
		music.focus_lost(false)
		clear_input()

func _capture(value: bool) -> void:
	if DisplayServer.get_name()=="headless":return
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE

func _show(mode: String) -> void:
	if mode!="" and menu=="":_recapture=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	clear_input()
	_capture(mode=="" and _recapture)
	menu=mode
	cursor=0
	match mode:
		"rest":options=["存下旅程，继续走","存下旅程并结束","先不歇脚"]
		"pause":options=["继续走","查看路线图","从归程记录接续","变换天色","切换远近细节","操作说明","翻开街坊手记","调整声音"]
		"sound":_audio_menu()
		"book":
			options=Q.VISITS.keys()
			cursor=options.find(way.pinned) if way.pinned!="" else page_line
		"load":options=["保留眼前进度","读档并回到歇脚处"]
		"help":options=["回到城里"]
		_:options=[]
	_refresh()

func _audio_menu() -> void:
	options=[]
	for i in 3:
		options.append("%s     ‹   %d%%   ›"%[Music.ROUTES[i],music.trims[i]*20])
	options.append("恢复声音" if music.muted else "全部静音")
	options.append("回到城里")

func _adjust(index:int,direction:int) -> void:
	if index in [0,1,2]:music.adjust(index,direction)
	elif index==3:music.silence(not music.muted)
	cursor=index
	_audio_menu()
	_refresh()

func atmosphere() -> Dictionary:
	return {"weather":weather,"low":city.low_detail,"muted":music.muted,"levels":music.trims.duplicate()}

func _resume_from_record() -> bool:
	var record:=stay.latest(city.journey)
	if record.is_empty():
		tell(stay.report+"，保留眼前进度。")
		return false
	var rest: Vector3=city.get_node("Return").position
	if city.blocked(rest):
		tell("歇脚处暂时不能落脚，保留眼前进度。")
		return false
	city.restore(record)
	if city.journey.issue!="":
		tell(city.journey.issue)
		return false
	clear_input()
	pawn.position=rest
	pawn.yaw=0
	pawn.pitch=-.128
	way.choose(0)
	city.set_focus(rest)
	if not stay.options.is_empty():
		music.trims=stay.options.levels.duplicate()
		music.muted=stay.options.muted
		set_weather(int(stay.options.weather))
		city.set_low_detail(stay.options.low)
		$Sun.shadow_enabled=not city.low_detail
	music.reset_after_load()
	shower.update_sky(city,rest,weather==5)
	tell("有一份记录损坏，已用另一份接续。" if stay.recovered else "已接上上次的旅程。")
	_refresh()
	return true

func _choose(index: int) -> void:
	if index<0 or index>=options.size():return
	var before:=menu
	if before=="sound" and index<4:
		_adjust(index,1)
		return
	if before=="book":
		page_line=index
		var id: String=options[index]
		if way.pinned==id:way.choose(0)
		else:way.pin(id)
		_show("")
		tell("已回到赴席路线。" if way.pinned=="" else "循路标到"+way.place(id)+"，到达后按 R 看向器物。")
		return
	_show("")
	if before=="pause":
		match index:
			1:_show("map")
			2:_show("load")
			3:_next_time()
			4:_detail()
			5:_show("help")
			6:_show("book")
			7:_show("sound")
	elif before=="rest" and index<2:
		if city.nearest(pawn.position)!="return":return
		if stay.save(city.journey,atmosphere()):
			tell("归程已记下。下次在菜单中选择接续。")
			if index==1:
				_finish()
		else:tell(stay.report+"，旅程仍在继续。")
	elif before=="load" and index==1:
		_request_load=true

func _finish() -> void:
	pending_save_quit=true
	await stop_scene()
	get_tree().quit(0)

func stop_scene() -> void:
	set_process_input(false)
	set_physics_process(false)
	city.set_process(false)
	city.view.set_process(false)
	booted=false
	music.shutdown()
	# 长路压测的一帧可超过倒计时时长。按真实时钟等混音线程交还声音资源。
	var end:=Time.get_ticks_msec()+176
	while Time.get_ticks_msec()<end:await get_tree().process_frame

func _next_time() -> void:
	set_weather(weather+1)
	tell("桂柱白石城 · "+SUN[weather][0],2.3)

func _detail() -> void:
	city.set_low_detail(not city.low_detail)
	shower.update_sky(city,pawn.position,weather==5)
	$Sun.shadow_enabled=not city.low_detail
	tell("轻量细节" if city.low_detail else "近景细节",2.0)

func _align_view() -> void:
	var local:Vector3=pawn.position-city.ORIGIN
	way.locate(local,pawn.yaw,city.journey.target())
	if way.cue=="free":return
	var spot:String=city.nearest(pawn.position,way.pinned)
	var close:bool=way.graph.get_point_position(way.stops[way.cue]).distance_to(local)<.747
	if close and spot==way.cue and spot in city.city.sites and spot not in city.city.gates:
		var focus:Vector3=Geo.vec(city.city.sites[spot].p)
		if spot in Q.VISITS:focus=city.view.crafts.aim(spot)
		match spot:
			"buy":focus=city.view.bowl.position+Vector3.UP*.235
			"mill":focus=city.view.mill.position+Vector3.UP*.326
			"oven":focus=Vector3(-25,1.113,-72.59)
			"side":focus=Vector3(-55.141,1.62,-41.968)
			"table":focus=Vector3(-103,1.043,-46.183)
			"return":focus=city.view.crafts.returning.position
		var delta_to:Vector3=focus-local-Vector3.UP*pawn.EYE
		pawn.yaw=atan2(-delta_to.x,-delta_to.z)
		pawn.pitch=clampf(delta_to.angle_to(Vector3.DOWN)-PI*.5,-1.08,.56)
	elif way.meters>.48:
		pawn.yaw=wrapf(pawn.yaw-way.turn,-PI,PI)
		pawn.pitch=-.127

func _key(code: int, pressed: bool) -> void:
	if not pressed:
		keys.erase(code)
		return
	if keys.has(code):return
	keys[code]=true
	if code==KEY_ESCAPE:
		_show("pause" if menu=="" else "")
		return
	if code==KEY_M:
		_show("" if menu=="map" else "map")
		return
	if code==KEY_J:
		_show("" if menu=="book" else "book")
		return
	if code==KEY_V and menu in ["","sound"]:
		_show("" if menu=="sound" else "sound")
		return
	if menu=="map":
		match code:
			KEY_ENTER, KEY_E, KEY_SPACE:_show("")
			KEY_TAB, KEY_RIGHT, KEY_D:way.choose(way.selection+1)
			KEY_LEFT, KEY_A:way.choose(way.selection-1)
			KEY_EQUAL, KEY_PLUS, KEY_UP, KEY_W:guide.magnify(1)
			KEY_MINUS, KEY_DOWN, KEY_S:guide.magnify(-1)
		_refresh()
		return
	if menu!="":
		if options.is_empty():return
		if menu=="sound" and cursor<3 and code in [KEY_RIGHT,KEY_D,KEY_LEFT,KEY_A]:
			_adjust(cursor,1 if code in [KEY_RIGHT,KEY_D] else -1)
			return
		if menu=="book" and code in [KEY_RIGHT,KEY_D,KEY_LEFT,KEY_A]:
			cursor=posmod(cursor+(8 if code in [KEY_RIGHT,KEY_D] else -8),options.size())
			_refresh()
			return
		match code:
			KEY_ENTER, KEY_SPACE, KEY_E:_choose(cursor)
			KEY_UP, KEY_W:cursor=posmod(cursor-1,options.size())
			KEY_DOWN, KEY_S, KEY_TAB:cursor=posmod(cursor+1,options.size())
		_refresh()
		return
	match code:
		KEY_E, KEY_SPACE:_use()
		KEY_T:_next_time()
		KEY_L:_detail()
		KEY_H:hide_ui=not hide_ui
		KEY_F1:_show("help")
		KEY_F9:_show("load")
		KEY_TAB:
			way.choose(way.selection+1)
			_refresh()
			tell("沿路指引 · "+way.place(way.cue),2.3)
		KEY_R:_align_view()
		KEY_C:pawn.auto_walk=not pawn.auto_walk
		KEY_W, KEY_A, KEY_S, KEY_D:pawn.auto_walk=false
	_refresh()

func _touch(event: InputEventScreenTouch) -> void:
	var pos:=event.position
	if not event.pressed:
		if finger==event.index:
			finger=-1
			touch_motion=Vector2.ZERO
		if eyes==event.index:eyes=-1
		return
	if menu!="":
		guide.hit_panel(pos)
	elif guide.tap_action(pos):
		_use()
	elif pos.y<115:
		_show("map" if pos.x<guide.size.x*.65 else "pause")
	elif pos.x<guide.size.x*.47 and finger<0:
		finger=event.index
		thumb=pos
	elif eyes<0:eyes=event.index

func _input(event: InputEvent) -> void:
	if not booted or paused_input:return
	if event is InputEventKey:
		if event.echo:return
		input_source="keyboard"
		var code: int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		_key(code,event.pressed)
	elif event is InputEventJoypadButton:
		input_source="pad"
		var mapped: Dictionary={JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_START:KEY_ESCAPE,
			JOY_BUTTON_BACK:KEY_J,
			JOY_BUTTON_Y:KEY_M,JOY_BUTTON_X:KEY_R,JOY_BUTTON_LEFT_SHOULDER:KEY_SHIFT,
			JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
		if mapped.has(event.button_index):_key(mapped[event.button_index],event.pressed)
	elif event is InputEventJoypadMotion:
		if menu=="" and event.axis>=0 and event.axis<4:
			axes[event.axis]=event.axis_value
			if absf(event.axis_value)>.22:input_source="pad"
	elif event is InputEventMouseButton and event.pressed and event.device!=-1:
		input_source="keyboard"
		if event.button_index==MOUSE_BUTTON_WHEEL_UP or event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			var amount:=1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
			if menu=="map":guide.magnify(amount)
			elif menu=="":pawn.zoom=clampf(pawn.zoom-.386*amount,1.14,5.32)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if menu!="":guide.hit_panel(event.position)
			elif Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:_capture(true)
			else:_use()
		elif event.button_index==MOUSE_BUTTON_RIGHT and menu=="":_capture(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED)
	elif event is InputEventMouseMotion and menu=="" and event.device!=-1:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			pawn.look(event.relative*.00285)
	elif event is InputEventScreenTouch:
		input_source="touch"
		_touch(event)
	elif event is InputEventScreenDrag and menu=="":
		if event.index==finger:touch_motion=((event.position-thumb)/92.0).limit_length()
		if event.index==eyes:pawn.look(event.relative*.00345)

func _analog(value: Vector2) -> Vector2:
	return value.normalized()*clampf((value.length()-.17)/.83,0.0,1.0)

func _physics_process(delta: float) -> void:
	if not booted or paused_input or menu!="":return
	if _request_load:
		_request_load=false
		_resume_from_record()
	var movement:=Vector2(int(keys.has(KEY_D))-int(keys.has(KEY_A)),int(keys.has(KEY_S))-int(keys.has(KEY_W)))
	movement+=_analog(Vector2(axes.x,axes.y))+touch_motion
	var rotation_input:=Vector2(int(keys.has(KEY_RIGHT))-int(keys.has(KEY_LEFT)),int(keys.has(KEY_DOWN))-int(keys.has(KEY_UP)))
	pawn.look((rotation_input+_analog(Vector2(axes.z,axes.w)))*delta*2.09)
	pawn.drive(movement,keys.has(KEY_SHIFT) or touch_motion.length()>.96,delta)
	if weather==5:shower.update_sky(city,pawn.position,true)
	_clock+=delta
	if hint_time>0.0:
		hint_time=maxf(0.0,hint_time-delta)
		if hint_time<=0.0:hint=""
	if _clock>=.073:
		_clock=0
		_refresh()
