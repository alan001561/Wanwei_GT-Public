extends Node3D
## 只在独立工程装配演示。区块根保持岛内原点，宿主可直接实例化 module.tscn。

const Walker := preload("31_walker.gd")
const Camera := preload("31_camera.gd")
const Controls := preload("31_controls.gd")
const Sound := preload("31_sound.gd")
const Guide := preload("31_guide.gd")
const Slot := preload("31_slot.gd")
const Hud := preload("31_hud.gd")
@onready var district: Node3D=get_node("31_jadefalls")
@onready var sun: DirectionalLight3D=get_node("31_岩隙日光")
@onready var fill: DirectionalLight3D=get_node("31_回光")
var atmosphere:=Environment.new()
var walker:=Walker.new()
var camera:=Camera.new()
var controls:=Controls.new()
var sound:=Sound.new()
var hud:=Hud.new()
var guide
var slot
var lights: Array[OmniLight3D]=[]
var isolated:=false
var suspended:=false
var pause_reasons: Dictionary={}
var ended:=false
var guest:=false
var smoke:=false
var smoke_ticks:=0
var jump_requested:=false
var night_target:=0.
var ready_for_input:=false
var closing:=false
var frame_index:=0
var last_recovery:=0
var last_hint: Dictionary={}
var recent_command:=""
var buttons_this_tick: Dictionary={}
var manual_turn:=0.
var last_lights:=Vector3.INF
var stamp:=0.

func _ready() -> void:
	var args:=OS.get_cmdline_user_args()
	smoke=args.has("--smoke") and DisplayServer.get_name()=="headless" and not isolated
	guest=args.has("--guest")
	if OS.has_feature("mobile"):
		controls.device="touch"
	_init_sky()
	add_child(walker)
	walker.setup(district)
	add_child(camera)
	camera.init_follow(walker)
	sound.name="31_声场"
	add_child(sound)
	sound.setup(district)
	guide=Guide.new(district)
	get_node("31_纸上路引").add_child(hud)
	hud.setup(self)
	slot=Slot.new(guest,smoke or isolated)
	walker.said.connect(hud.speak)
	walker.travel.end_requested.connect(_depart)
	walker.travel.mode_changed.connect(_motion)
	if not smoke and not isolated:
		var state: Dictionary=slot.read()
		if not state.is_empty():
			district.restore(state)
			hud.speak("旧桥还在。歇脚、挂绳和席面已从本区档案恢复。")
		else:
			hud.speak("循灯过桥，摇一摇吊篮。往西沿石阶走，也能到瀑脚。")
	camera.pitch=.186
	camera.follow(0.)
	_update_lights()
	_refresh_ui(0.)
	ready_for_input=true
	if isolated:
		set_physics_process(false)
	if smoke:
		print("31 主场景已装配 | 岛内 ",walker.position," | 交互 ",district.actions.size()," | 音源 ",district.Data.clips.size())

func _init_sky() -> void:
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_ACES
	atmosphere.tonemap_white=2.15
	atmosphere.fog_enabled=true
	atmosphere.fog_sky_affect=.71
	atmosphere.fog_density=.00291
	atmosphere.fog_light_energy=.76
	atmosphere.fog_sun_scatter=.124
	get_node("31_洞天").environment=atmosphere
	for i in 4:
		var glow:=OmniLight3D.new()
		glow.name="31_灯晕_"+str(i)
		glow.light_color=Color("ffb861")
		glow.omni_range=5.42
		glow.omni_attenuation=1.21
		glow.visible=false
		add_child(glow)
		lights.append(glow)
	_daylight(0.)

func _daylight(value: float) -> void:
	district.set_night(value)
	sun.light_energy=lerpf(1.17,.341,value)
	sun.light_color=Color("effff8").lerp(Color("95bbdc"),value)
	fill.light_energy=lerpf(.333,.217,value)
	atmosphere.background_color=Color("497479").lerp(Color("102535"),value)
	atmosphere.ambient_light_color=Color("9abbbe").lerp(Color("6b9bb0"),value)
	atmosphere.ambient_light_energy=lerpf(.79,.48,value)
	atmosphere.fog_light_color=Color("64918f").lerp(Color("214155"),value)
	for light in lights:
		light.light_energy=lerpf(.97,2.19,value)

func _update_lights() -> void:
	if last_lights.is_finite() and last_lights.distance_squared_to(walker.position)<4.:
		return
	last_lights=walker.position
	var positions: Array=district.nearest_lights(walker.position,2 if district.low_detail else 4)
	for i in lights.size():
		lights[i].visible=i<positions.size()
		if lights[i].visible:
			lights[i].position=positions[i]

func _motion(next: String) -> void:
	if next=="walk":
		guide.previous=Vector3.INF
		camera.accelerated=false
	manual_turn=0.
	jump_requested=false

func _refresh_ui(dt: float) -> void:
	if not walker.travel.busy() or last_hint.is_empty():
		last_hint=guide.get_target(walker.position)
	hud.update_view(dt,district.nearest(walker.position),last_hint)

func _notification(what: int) -> void:
	if not ready_for_input:
		return
	match what:
		NOTIFICATION_WM_WINDOW_FOCUS_OUT:set_suspended(true,&"window")
		NOTIFICATION_WM_WINDOW_FOCUS_IN:set_suspended(false,&"window")
		NOTIFICATION_APPLICATION_FOCUS_OUT:set_suspended(true,&"focus")
		NOTIFICATION_APPLICATION_FOCUS_IN:set_suspended(false,&"focus")
		NOTIFICATION_APPLICATION_PAUSED:set_suspended(true,&"paused")
		NOTIFICATION_APPLICATION_RESUMED:set_suspended(false,&"paused")
		NOTIFICATION_WM_CLOSE_REQUEST:
			if not isolated:
				shut_down()

func set_suspended(value: bool,reason: StringName=&"manual") -> void:
	# 窗口和应用的失焦、暂停通知可能交错到达。最后一个原因解除后才处理输入。
	if value:
		pause_reasons[reason]=true
	else:
		pause_reasons.erase(reason)
	var should_stop:=not pause_reasons.is_empty()
	if should_stop==suspended:
		return
	suspended=should_stop
	controls.clear()
	controls.suspended=suspended
	jump_requested=false
	buttons_this_tick.clear()
	sound.paused=suspended
	if suspended:
		walker.clear_input()
		for voice in sound.voices:
			voice.stop()
		sound.tick(0.,walker.position,walker.travel)
	elif not hud.help:
		walker.travel.resume()
		if walker.travel.frozen:
			hud.speak("滑梭仍锁在原位。可以继续，或退回上岸。")
	_refresh_ui(0.)

func _input(event: InputEvent) -> void:
	if not ready_for_input or suspended:
		return
	var verb:=controls.handle(event,get_viewport().get_visible_rect().size)
	if verb.is_empty():
		return
	# 多个设备在同一物理步发来“退”只算一次。刚刚拉闸时忽略同一步的松闸请求。
	if verb=="back" and walker.travel.busy() and not hud.help:
		verb="cancel"
	var unsafe_resume:=verb=="interact" and buttons_this_tick.has("cancel")
	if not unsafe_resume and not buttons_this_tick.has(verb):
		buttons_this_tick[verb]=true
		command(verb)
	get_viewport().set_input_as_handled()

func command(verb: String) -> void:
	if suspended:
		return
	recent_command=verb
	if ended:
		if verb in ["interact","confirm","load"]:
			load_local()
		elif verb=="back" and not isolated:
			shut_down()
		return
	if verb=="help" or (hud.help and verb=="back"):
		hud.help=not hud.help
		controls.clear()
		if hud.help:
			walker.clear_input()
			jump_requested=false
		else:
			walker.travel.resume()
		hud.queue_redraw()
		return
	if hud.help:
		return
	match verb:
		"interact":
			if not walker.use_nearby():
				if not walker.travel.busy():
					hud.speak("走近绞盘、绳桩或小桌再动手。")
		"back","cancel":
			if walker.travel.busy():
				walker.travel.cancel()
			elif verb=="back":
				command("help")
		"jump":
			if not walker.travel.busy():
				jump_requested=true
		"center":
			if not last_hint.is_empty():
				camera.center_on(last_hint.p-walker.position+Vector3.UP*.1)
				manual_turn=1.25
		"guide":
			hud.show_guide=not hud.show_guide
		"night":
			night_target=1.-night_target
		"detail":
			district.set_low_detail(not district.low_detail)
			sun.shadow_enabled=not district.low_detail
			last_lights=Vector3.INF
			hud.speak("已精简近景与阴影。" if district.low_detail else "已恢复近景与阴影。")
		"mute":
			sound.silence(not sound.muted)
			hud.speak("已静音。" if sound.muted else "水声渐起。")
		"save":
			if save_local():
				hud.speak("只记下做完的事。重读时从桥头启程。")
		"load":load_local()
	_refresh_ui(0.)

func save_local() -> bool:
	if not slot.write(district.snapshot()):
		hud.speak("本区档案未能写入，仍可继续游览。")
		return false
	return true

func load_local() -> bool:
	var saved: Dictionary=slot.read()
	if saved.is_empty():
		hud.speak("还没有可读的本区档案。当前旅程已保留。")
		return false
	walker.travel.interrupt()
	district.restore(saved)
	walker.stand(district.get_node("Spawn").position)
	district.set_focus(walker.position)
	ended=false
	controls.clear()
	jump_requested=false
	camera.snap=true
	camera.yaw=0.
	camera.pitch=.186
	guide.previous=Vector3.INF
	hud.speak("桥头重逢，已经做完的事还在。")
	return true

func _depart() -> void:
	if save_local():
		ended=true
		controls.clear()
		jump_requested=false
		walker.velocity=Vector3.ZERO
		hud.queue_redraw()

func shut_down(status:=0) -> void:
	if closing:
		return
	closing=true
	ready_for_input=false
	set_physics_process(false)
	set_process_input(false)
	controls.clear()
	sound.release_players()
	# 即使没有图形窗口，混音线程也需处理停止请求。保持场景树存活至下一批音频缓冲完成。
	await get_tree().create_timer(.1,true,false,true).timeout
	if smoke or isolated:
		print("31 退出 | 播放器已停止 | 返回码 ",status)
	get_tree().quit(status)

func _physics_process(dt: float) -> void:
	if not ready_for_input:
		return
	if smoke:
		_smoke_input()
	simulate(dt)
	if smoke and smoke_ticks>=43:
		var ok: bool=walker.on_land and walker.position.z<8189.9 and walker.recoveries==0 and camera.is_current() and district.installed and district.actions.size()>31 and district.Data.clips.size()==12
		print("31 无窗口烟测 | 物理步 ",walker.steps," | 过桥方向 ",walker.position," | 恢复 ",walker.recoveries," | 通过 ",ok)
		shut_down(0 if ok else 1)

func _smoke_input() -> void:
	smoke_ticks+=1
	if smoke_ticks in [3,39]:
		var ev:=InputEventKey.new()
		ev.physical_keycode=KEY_W
		ev.pressed=smoke_ticks==3
		get_viewport().push_input(ev,true)

func simulate(dt: float) -> void:
	buttons_this_tick.clear()
	if suspended:
		return
	frame_index+=1
	if not ended and not hud.help:
		var motion:=controls.turn(dt)
		if motion.length_squared()>.001:
			manual_turn=3.75
			camera.turn(motion)
		manual_turn=maxf(0.,manual_turn-dt)
		camera.desired=clampf(camera.desired+controls.take_wheel(),1.19,7.81)
		if walker.travel.busy() and manual_turn==0. and not walker.travel.frozen:
			_face_travel(dt)
		var axis:=controls.move()
		walker.step(dt,camera.plan_input(axis),controls.run(),jump_requested)
		jump_requested=false
		if walker.recoveries!=last_recovery:
			last_recovery=walker.recoveries
			camera.snap=true
			controls.clear()
		camera.accelerated=(controls.run() and axis.length()>.68) or (walker.travel.mode=="zip" and not walker.travel.frozen)
		camera.follow(dt)
		district.set_focus(walker.position)
		_update_lights()
		if district.night!=night_target:
			_daylight(move_toward(district.night,night_target,dt*.369))
	sound.tick(dt,walker.position,walker.travel)
	stamp+=dt
	if stamp>.062 or walker.travel.busy():
		_refresh_ui(stamp)
		stamp=0.

func _face_travel(dt: float) -> void:
	var aim_yaw:=0.
	var pitch:=.0
	match walker.travel.mode:
		"zip":
			aim_yaw=PI-.044
			pitch=-.57
		"climb","lower":
			aim_yaw=.149
			pitch=.43 if walker.travel.mode=="climb" else -.36
		"lift":
			aim_yaw=.54
			pitch=-.409
		_:return
	camera.yaw=lerp_angle(camera.yaw,aim_yaw,1.-exp(-dt*2.42))
	camera.pitch=lerpf(camera.pitch,pitch,1.-exp(-dt*3.06))
