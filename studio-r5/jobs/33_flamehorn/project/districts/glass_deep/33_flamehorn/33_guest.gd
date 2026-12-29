extends Node3D
## 独立演示的输入、环境、相机、音频与本地存档均留在这一层。
const Controls := preload("33_control.gd")
const Store := preload("33_store.gd")
@onready var district=$District
@onready var camera33=$Camera
@onready var mixer=$Sound
@onready var hud=$Canvas/Hud
var control:=Controls.new()
var store
var sky:=Environment.new()
var overlay:=""
var test_token:=""
var auto_tick:=true
var loaded:=false
var saved_revision:=0
var suspended:=false
var closing:=false
var headless:=false
var session_ready:=false
var last_save_ok:=false
var last_save_error:=""
var failed_revision:=-1
var retry_wait:=0.
var events_last: Array=[]
var exit_delay:=0.
var last_settings:=-1.
var check_ticks:=-1

func _ready() -> void:
	headless=DisplayServer.get_name()=="headless"
	var args:=OS.get_cmdline_user_args()
	if headless and "--33-check" in args and auto_tick:check_ticks=12
	# 所有无窗口试跑强制使用独立的代次，不会读写试玩者的档。
	if test_token.is_empty() and (headless or "--33-check" in args):
		test_token="33_无窗口_%d_%d"%[Time.get_ticks_usec(),OS.get_process_id()]
	store=Store.new(test_token)
	sky.background_mode=Environment.BG_COLOR
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_sky_contribution=0.
	sky.tonemap_mode=Environment.TONE_MAPPER_ACES
	sky.tonemap_exposure=1.024
	sky.fog_enabled=true
	sky.fog_density=.00461
	sky.fog_sky_affect=.758
	sky.fog_light_energy=.887
	$Environment.environment=sky
	hud.connect_guest(self)
	control.touch=DisplayServer.is_touchscreen_available()
	Input.joy_connection_changed.connect(_controller_changed)
	loaded=read_slot(false)
	district.play_step(0.,{})
	events_last=district.poll()
	lighting()
	hud.tick(0.)
	session_ready=true
	_pointer()
	set_physics_process(auto_tick)
	if not auto_tick:district.set_process(false)
	if headless:
		print("33_开场 ",scene_file_path," 入口=",district.journey.duel.pos," 读档=",loaded," 隔离=",not test_token.is_empty())

func lighting() -> void:
	var amount:float=district.dusk
	if is_equal_approx(last_settings,amount):return
	last_settings=amount
	sky.background_color=Color("#5f4b61").lerp(Color("#1a203d"),amount)
	sky.fog_light_color=Color("#947376").lerp(Color("#384268"),amount)
	sky.ambient_light_color=Color("#dae1fc").lerp(Color("#9faeee"),amount)
	sky.ambient_light_energy=lerpf(.65,.406,amount)
	$Key.light_energy=lerpf(1.114,.479,amount)
	$Bounce.light_energy=lerpf(.391,.222,amount)
	$Key.shadow_enabled=not district.low_detail
	camera33.far=269. if district.low_detail else 487.
	sky.fog_density=.00843 if district.low_detail else .00516

func read_slot(notify:=true) -> bool:
	# 写入失败后立即读档不能丢掉刚领到的香炭。先重试，失败则保留内存中的旅程。
	if session_ready and failed_revision>=0 and saved_revision!=district.journey.revision:
		if not save_slot(false):return false
	var ok:bool=store.read_into(district)
	if ok:
		control.reset()
		district.journey.duel.clear_inputs()
		saved_revision=district.journey.revision
		camera33.recenter(district.journey.duel.face)
		camera33.snap=true
		hud.route_timer=0.
		hud.intro=0.
		last_settings=-1.
		failed_revision=-1;retry_wait=0.;last_save_error=""
		if store.last_path.ends_with(Store.RESERVE):hud.tip("已从同一次存档恢复旅程。",4.)
		elif not store.report.is_empty():hud.tip("新档不完整，已回到上一份完整记录。",4.)
		elif notify:hud.tip("已接续这段旅程")
	elif notify:
		hud.tip("没有完整的本区存档，保留当前进度。",4.)
	return ok

func save_slot(notify:=true) -> bool:
	var state:Dictionary=district.snapshot()
	var invalid:PackedStringArray=district.journey.check_state(state)
	last_save_ok=invalid.is_empty() and store.write(state)
	if last_save_ok:
		saved_revision=district.journey.revision
		last_save_error="";failed_revision=-1;retry_wait=0.
		if notify:hud.tip("这段旅程已记下。")
	else:
		failed_revision=district.journey.revision;retry_wait=1.
		last_save_error="、".join(store.report if invalid.is_empty() else invalid)
		hud.tip("未保存，旅程仍在。"+last_save_error,5.,Color("#ff9667"))
	return last_save_ok

func _pointer() -> void:
	if headless or not test_token.is_empty():return
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if control.touch or suspended or not overlay.is_empty() else Input.MOUSE_MODE_CAPTURED

func _controller_changed(_device: int,_plugged: bool) -> void:
	control.reset()
	district.journey.duel.clear_inputs()

func _input(event: InputEvent) -> void:
	if not session_ready or suspended or closing or not auto_tick:return
	control.on_event(event,hud.size,overlay)

func panel(mode: String) -> void:
	overlay=mode
	control.reset()
	district.journey.duel.clear_inputs()
	if mode=="map":hud.toggle_map()
	mixer.suspended(suspended or not mode.is_empty())
	_pointer()
	hud.queue_redraw()

func _notification(what: int) -> void:
	if not session_ready or closing:return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:
		if headless:return
		suspended=what==NOTIFICATION_APPLICATION_FOCUS_OUT
		control.reset()
		district.journey.duel.clear_inputs()
		mixer.suspended(suspended or not overlay.is_empty())
		_pointer()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:
		_finish()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		panel("help" if overlay.is_empty() else "")

func _finish() -> void:
	if closing:return
	if overlay!="ended" and not save_slot(false):
		panel("")
		return
	closing=true
	control.reset()
	mixer.release_audio()
	exit_delay=.18

func _physics_process(dt: float) -> void:
	if closing:
		exit_delay-=dt
		if exit_delay<=0.:
			if check_ticks==0:print("33_正常退出 已存隔离档=",last_save_ok," 音频已停止=",mixer.silence)
			get_tree().quit()
		return
	if suspended or not session_ready:return
	var wheel:float=control.wheel
	control.wheel=0.
	if overlay.is_empty():
		camera33.aim(dt,control.camera_delta(dt),wheel)
	elif overlay=="map":
		hud.map_change(wheel,control.drag_map)
		control.drag_map=Vector2.ZERO
	var cmd:Dictionary=control.command(camera33.yaw)
	if not overlay.is_empty():
		if cmd.has("quit") and overlay!="map":_finish()
		elif cmd.has("resume") or cmd.has("escape") or cmd.has("map") or cmd.has("help") or cmd.has("use"):
			panel("")
		elif overlay=="map" and cmd.has("guide"):
			district.journey.cycle()
			hud.route_timer=0.
		hud.tick(dt)
		return
	if cmd.has("map") or cmd.has("help") or cmd.has("escape"):
		panel("map" if cmd.has("map") else "help")
		return
	if cmd.has("night"):district.set_night(1. if district.dusk<.5 else 0.)
	if cmd.has("detail"):
		district.set_low_detail(not district.low_detail)
		last_settings=-1.
	if cmd.has("mute"):mixer.set_silent(not mixer.muted)
	if cmd.has("read"):
		read_slot()
		cmd.clear()
	if cmd.has("align"):
		var goal:Array=district.journey.hint()
		camera33.recenter(goal[0]-district.journey.duel.pos)
	if cmd.has("save"):save_slot()
	travel(dt,cmd)
	camera33.place(dt,district)
	if check_ticks>0:
		check_ticks-=1
		if check_ticks==0:_finish()

## 自动验收也经过同一输入落地、事件消费和保存顺序。
func travel(dt: float,cmd: Dictionary) -> Array:
	if suspended or closing or not overlay.is_empty():return []
	district.play_step(dt,cmd)
	events_last=district.poll()
	for e in events_last:
		if e.id in ["impact","parry","hurt","counter","final_impact"]:
			camera33.impact(.91 if e.id in ["counter","final_impact"] else .632)
		elif e.id in ["home","retry"]:
			camera33.snap=true
			camera33.recenter(district.journey.duel.face)
	hud.show_events(events_last)
	mixer.update(dt,district.journey,events_last)
	var ending:bool=district.journey.want_end
	retry_wait=maxf(0.,retry_wait-dt)
	var changed:bool=district.journey.revision!=saved_revision
	if ending or (changed and (failed_revision!=district.journey.revision or retry_wait<=0.)):
		var ok:=save_slot(false)
		district.journey.want_end=false
		if ok and ending:panel("ended")
	lighting()
	hud.tick(dt)
	return events_last
