extends Node3D

## 独立演示才持有相机、光照、输入与持久化。模块可由宿主原样载入。
const A=preload("res://districts/glass_deep/25_moonpool/25_atlas.gd")
const F=preload("res://districts/glass_deep/25_moonpool/25_fishery.gd")
const Store=preload("25_store.gd")
const Way=preload("25_guide.gd")
const KEYMAP:={
	KEY_W:"up",KEY_S:"down",KEY_A:"left",KEY_D:"right",KEY_UP:"up",KEY_DOWN:"down",
	KEY_LEFT:"left",KEY_RIGHT:"right",KEY_SHIFT:"run",KEY_E:"act",KEY_ENTER:"act",
	KEY_SPACE:"reel",KEY_ESCAPE:"back",KEY_Q:"back",KEY_H:"help",KEY_F1:"help",
	KEY_N:"night",KEY_L:"detail",KEY_M:"mute",KEY_F5:"save",KEY_F9:"restore",
	KEY_G:"guide",KEY_R:"reset_view",KEY_J:"pan_left",KEY_K:"pan_right"
}
const PAD:={
	JOY_BUTTON_A:"act",JOY_BUTTON_B:"back",JOY_BUTTON_X:"reel",JOY_BUTTON_Y:"guide",
	JOY_BUTTON_RIGHT_SHOULDER:"run",JOY_BUTTON_LEFT_SHOULDER:"reset_view",
	JOY_BUTTON_START:"help",JOY_BUTTON_DPAD_UP:"save",JOY_BUTTON_DPAD_DOWN:"restore"
}
const AIMS:=["","back","D24_25","D20_25","D25_30","east","north","loom","well","salt","moss","west"]
@onready var basin=$Basin
@onready var walker=$Walker
@onready var eye: Camera3D=$Eye
@onready var air: WorldEnvironment=$Air
@onready var ink=$Paper/Ink
@onready var sound=$Sound
var guide=Way.new()
var store
var booted:=false
var headless:=false
var standalone:=false
var started_from_save:=false
var test_slot:=""
var ticks:=0
var input_kind:="keys"
var modal:=""
var closing:=false
var saving:=false
var lost:=false
var previous_phase:=""
var hint:=""
var hint_time:=0.0
var yaw:=.118
var tilt:=-.119
var zoom:=4.14
var gaze:=Vector3.ZERO
var handoff:=false
var motion:=Vector2.ZERO
var keys:={}
var axes:={}
var touch_move:=Vector2.ZERO
var touch_origin:=Vector2.ZERO
var touches:={}
var turn_drag:=false
var camera_shape:=SphereShape3D.new()
var lens_target:=Vector3.ZERO
var startup_error:=""
var nearby:={}
var story_age:=0.
var selected_goal:=0
var _pressed_reel:=false

static func _is_test_slot(value: String) -> bool:
	var parts:=value.split("_")
	if value.length()>72 or not value.is_valid_identifier() or parts.size()!=4 or parts[0]!="entry": return false
	for i in range(1,4):
		if not parts[i].is_valid_int(): return false
	return true

func _ready() -> void:
	headless=DisplayServer.get_name()=="headless"
	standalone=get_tree().current_scene==self
	if standalone: get_tree().auto_accept_quit=false
	if not basin._is_ready or not basin.has_node("Spawn") or not basin.has_node("Return"):
		_error("模块或入口挂点不可用")
		return
	basin.auto_advance=false
	air.environment=air.environment.duplicate()
	guide.book=basin.atlas
	store=Store.new(headless)
	var revisit:=false
	if headless:
		# 只有无窗口工程直启可重读之前的测试槽。参数只接受标识，不接收路径。
		if standalone:
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--25-revisit="):
					if revisit:
						_error("重复指定独立测试档")
						return
					revisit=true
					test_slot=arg.trim_prefix("--25-revisit=")
		if test_slot.is_empty() and not revisit:
			test_slot="entry_%d_%d_%d"%[OS.get_process_id(),int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
		if not _is_test_slot(test_slot):
			_error("独立测试档标识无效")
			return
		store.root+=test_slot+"/"
	var start: Vector3=basin.get_node("Spawn").position
	if start!=A.SPAWN or basin.blocked(start) or absf(basin.floor_height(start)-start.y)>.001:
		_error("出生点没有可走地坪")
		return
	walker.setup(basin,start)
	basin.line_event.connect(_event)
	basin.milestone.connect(_reached)
	basin.at_home.connect(_returning)
	basin.guide_requested.connect(_home_path)
	basin.activity_changed.connect(_activity)
	Input.joy_connection_changed.connect(_joystick)
	if DisplayServer.is_touchscreen_available(): input_kind="touch"
	started_from_save=store.load_latest(basin)
	if revisit and not started_from_save:
		_error("指定的隔离旅程无法续读")
		return
	if started_from_save:
		walker.position=basin.focus
		_note("已续上回的旅程。" if store.issue.is_empty() else "一份记录有损，已读取另一份完整记录。")
	elif store.issue!="缺档":
		_note("旧记录未通过核验，已从高岸开始。原记录保留。",6.)
		saving=false
	camera_shape.radius=.145
	guide.update(walker.position,basin.fish.level,true)
	_set_lighting(.16)
	_set_view(.0,true)
	eye.make_current()
	nearby=basin.target(walker.position)
	ink.bind(self)
	booted=true

func _error(reason: String) -> void:
	startup_error=reason
	booted=false
	push_error("25_moonpool 入口失败  "+reason)
	if standalone: get_tree().quit(2)

func _note(words: String,seconds:=4.) -> void:
	hint=words
	hint_time=seconds
	# 存退确认时物理步进停住了，写入失败也需要立即更新提示。
	ink.queue_redraw()

func _event(key: String,words: String) -> void:
	sound.cue(key)
	if not words.is_empty(): _note(words,5.2 if key=="chime" else 3.6)

func _activity(key: String,_where: Vector3) -> void:
	var phase:=key.trim_prefix("25_moonpool_")
	if phase!=F.WALK: motion=Vector2.ZERO
	if phase!=F.REEL:
		_pressed_reel=false
		keys.erase("reel")
	if phase==F.SIT and previous_phase==F.WALK:
		_wipe()
	walker.locked=phase!=F.WALK
	previous_phase=phase

func _reached(_stage: int) -> void:
	selected_goal=0
	guide.choice=""
	guide.update(walker.position,basin.fish.level,true)
	_save(false)

func _returning() -> void:
	_set_modal("return")

func _home_path(_k: String) -> void:
	selected_goal=1
	guide.choice="back"
	guide.update(walker.position,basin.fish.level,true)
	_note("循金色针尖走回高岸。可随时切换去处。")

func _set_lighting(amount: float) -> void:
	basin.set_night(amount)
	$Skylight.light_energy=lerpf(1.16,.36,amount)
	$Skylight.light_color=Color("cbefff").lerp(Color("819adf"),amount)
	air.environment.ambient_light_energy=lerpf(.77,.37,amount)
	air.environment.fog_light_color=Color("204857").lerp(Color("0b1b3a"),amount)
	$PierLamp.light_energy=lerpf(1.51,2.31,amount)
	$GuideLamp.light_energy=lerpf(1.48,2.6,amount)

func _save(report:=true) -> bool:
	if saving or not booted: return false
	saving=true
	var ok: bool=store.save_state(basin.snapshot())
	saving=false
	if not ok:
		_note("存档未成功，仍留在潭边。"+store.issue,6.)
	elif report:
		_note("已记下此刻的旅程。")
	return ok

func _reload() -> void:
	_wipe()
	if not store.load_latest(basin):
		_set_modal("")
		_note("此处还没有可读的旅程记录。" if store.issue=="缺档" else "记录未通过核验，保留当前旅程。")
		return
	walker.position=basin.focus
	walker.locked=false
	nearby=basin.target(walker.position)
	selected_goal=0
	guide.choice=""
	guide.update(walker.position,basin.fish.level,true)
	_set_modal("")
	_set_view(.0,true)
	_note("已回到上一次落脚处。" if store.issue.is_empty() else "一份记录有损，已恢复另一份完整记录。")

func _quit_with_save() -> void:
	if closing or not _save(false): return
	closing=true
	_set_modal("ended")
	sound.shutdown()
	if standalone and not headless:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_inside_tree(): get_tree().quit()

func _notification(what: int) -> void:
	if not booted: return
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus_change(true)
	elif what==NOTIFICATION_WM_WINDOW_FOCUS_IN or what==NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_change(false)
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and standalone:
		_quit_with_save()

func _joystick(_device: int,online: bool) -> void:
	if not online: _wipe()

func _focus_change(value: bool) -> void:
	if lost==value: return
	lost=value
	_wipe()
	_pause()

func _pause() -> void:
	var p:=lost or not modal.is_empty()
	basin.pause_play(p)
	sound.freeze(p)

func _wipe() -> void:
	keys.clear()
	axes.clear()
	touches.clear()
	touch_move=Vector2.ZERO
	turn_drag=false
	motion=Vector2.ZERO
	_pressed_reel=false
	basin.is_holding=false

func _set_modal(value: String) -> void:
	modal=value
	_wipe()
	_pause()
	ink.queue_redraw()

func _input(e: InputEvent) -> void:
	if not booted or lost or closing: return
	if e is InputEventKey:
		if e.echo: return
		var code: int=e.physical_keycode if e.physical_keycode else e.keycode
		if KEYMAP.has(code):
			input_kind="keys"
			order(KEYMAP[code],e.pressed)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			turn_drag=e.pressed
		elif e.button_index==MOUSE_BUTTON_LEFT:
			var action: String=ink.hit(e.position)
			if e.pressed:
				if not action.is_empty(): order(action,true)
				elif modal.is_empty(): order("reel" if basin.fish.phase==F.REEL else "act",true)
			else: order("reel",false)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom=clampf(zoom+(-.45 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .45),1.45,5.45)
	elif e is InputEventMouseMotion and turn_drag and modal.is_empty():
		_turn(e.relative*.0043)
	elif e is InputEventJoypadButton and PAD.has(e.button_index):
		input_kind="pad"
		order(PAD[e.button_index],e.pressed)
	elif e is InputEventJoypadMotion and modal.is_empty():
		var v: float=e.axis_value
		axes[e.axis]=signf(v)*maxf(0.,absf(v)-.16)/.84
		if absf(v)>.24: input_kind="pad"
	elif e is InputEventScreenTouch:
		input_kind="touch"
		if e.pressed:
			var action: String=ink.hit(e.position)
			if action.is_empty() and modal.is_empty():
				action="move" if e.position.x<ink.size.x*.42 and not "move" in touches.values() else "pan"
			if action=="move": touch_origin=e.position
			touches[e.index]=action
			order(action,true)
		else:
			var key: String=touches.get(e.index,"")
			touches.erase(e.index)
			if key=="move": touch_move=Vector2.ZERO
			if key not in touches.values(): order(key,false)
	elif e is InputEventScreenDrag and modal.is_empty():
		match touches.get(e.index,""):
			"move": touch_move=((e.position-touch_origin)/64.).limit_length(1.)
			"pan": _turn(e.relative*.005)

func _turn(v: Vector2) -> void:
	if basin.fish.phase!=F.WALK: return
	yaw=wrapf(yaw-v.x,-PI,PI)
	tilt=clampf(tilt-v.y,-.85,.57)

func order(button: String,down: bool) -> void:
	if button.is_empty() or lost or closing: return
	if not down:
		keys.erase(button)
		if button=="reel": _pressed_reel=false
		return
	if not modal.is_empty():
		if button in ["back","help"]: _set_modal("")
		elif button=="act":
			if modal=="return": _quit_with_save()
			elif modal=="restore": _reload()
			else: _set_modal("")
		elif button=="save" and modal=="help":
			_set_modal("")
			_save()
		return
	match button:
		"up","down","left","right","pan_left","pan_right","run": keys[button]=true
		"reel":
			if basin.fish.phase==F.REEL: _pressed_reel=true
		"act":
			basin.act()
			nearby=basin.target(walker.position)
		"back":
			if basin.fish.phase!=F.WALK:
				basin.release_tools()
				_wipe()
			else: _set_modal("help")
		"help": _set_modal("help")
		"reset_view":
			var v: Vector3=guide.ahead-walker.position
			yaw=atan2(-v.x,-v.z)
			tilt=-.14
			zoom=4.14
		"guide":
			selected_goal=(selected_goal+1)%AIMS.size()
			guide.choice=AIMS[selected_goal]
			guide.update(walker.position,basin.fish.level,true)
			_note(("顺着饭香去" if selected_goal==0 else "沿路去")+guide.next_name()+"。")
		"night":
			_set_lighting(.16 if basin.night>.5 else 1.)
			_note("高处的水光渐亮。" if basin.night<.5 else "暮潮到，岸灯明。")
		"detail":
			basin.set_low_detail(not basin.simple)
			$Skylight.shadow_enabled=not basin.simple
			_note("已收起远处细饰。" if basin.simple else "已恢复岸边细饰。")
		"mute":
			sound.silence(not sound.quiet)
			_note("已静音。" if sound.quiet else "已恢复声音。")
		"save": _save()
		"restore": _set_modal("restore")

func _axis(positive: String,negative: String) -> float:
	return float(keys.has(positive))-float(keys.has(negative))

func _physics_process(dt: float) -> void:
	if not booted or closing or lost or not modal.is_empty(): return
	simulate(dt)
	ticks+=1
	if ticks==5 and headless:
		var height: float=basin.floor_height(walker.position)
		if not eye.is_current() or get_viewport().get_camera_3d()!=eye or not walker.position.is_finite() or not is_finite(height) or absf(height-walker.position.y)>.001 or basin.blocked(walker.position):
			_error("物理帧就绪检查失败")
			return
		var mode:="--guest" if "--guest" in OS.get_cmdline_user_args() else "默认"
		var active:=standalone and get_tree().current_scene==self
		var isolated: bool=store.root=="res://.25_test/"+test_slot+"/"
		print("25_moonpool 主场景就绪  路径 ",scene_file_path,"  物理帧 ",ticks,"  相机 ",eye.is_current(),"  落脚 ",walker.position,"  时间推进 ",snappedf(basin.fish.clock,.0001),"  档案隔离 ",isolated,"  工程直启 ",active,"  参数 ",mode,"  新档 ",not started_from_save)
		if active and started_from_save:
			var state: Dictionary=basin.snapshot()
			print("25_moonpool 跨进程续档  版本序号 ",store.revision,"  进度 ",state.course,"  交互 ",nearby.get("id","无"),"  状态 ",basin.fish.phase,"  上岸 ",state.banked,"  成羹 ",state.served,"  放归 ",state.released,"  荷灯 ",basin.houses.lamplit.visible,"  双碗 ",basin.houses.serving.visible)

func simulate(dt: float) -> void:
	if not booted or closing or lost or not modal.is_empty(): return
	story_age+=dt
	hint_time=maxf(.0,hint_time-dt)
	var pan:=Vector2(axes.get(JOY_AXIS_RIGHT_X,.0)+_axis("pan_right","pan_left"),axes.get(JOY_AXIS_RIGHT_Y,.0))
	_turn(pan*dt*1.92)
	var raw:=Vector2(_axis("right","left"),_axis("down","up"))+touch_move
	raw+=Vector2(axes.get(JOY_AXIS_LEFT_X,.0),axes.get(JOY_AXIS_LEFT_Y,.0))
	var speed:=7.35 if keys.has("run") else 3.84
	if basin.fish.phase!=F.WALK: raw=Vector2.ZERO
	motion=motion.move_toward(raw.limit_length(1.)*speed,dt*(24. if raw.length_squared()>.025 else 32.))
	var before: Vector3=walker.position
	if motion.length_squared()>.0001:
		walker.go(Vector3(motion.x,0,motion.y).rotated(Vector3.UP,yaw)*dt)
	var moved:=before.distance_to(walker.position)
	basin.is_holding=_pressed_reel and basin.fish.phase==F.REEL
	basin.advance(dt,basin.is_holding)
	guide.update(walker.position,basin.fish.level)
	nearby=basin.target(walker.position)
	sound.tick(dt,moved,1.-smoothstep(70.,187.,walker.position.distance_to(A.POOL)))
	_set_view(dt,false)
	ink.queue_redraw()

func _set_view(dt: float,snap: bool) -> void:
	var f=basin.fish
	var base: Vector3=walker.position+Vector3.UP*1.46
	var look:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)
	var wanted:=base+look.z*zoom+look.x*.38
	var aim:=base-look.z*3.6+look.x*.18
	var lens:=61.
	if f.in_seat():
		base=F.SEAT+Vector3(.27,1.19,-.43)
		wanted=F.SEAT+Vector3(2.08,2.76,2.46)
		aim=F.SEAT+Vector3(.14,.29,-3.63)
		lens=54.
		if f.phase in [F.NEAR,F.LIFT]:
			wanted=F.SEAT+Vector3(2.15,2.09,1.63)
			aim=F.SEAT+Vector3(.25,-.26,-2.24)
	elif f.phase==F.COOK:
		base=basin.atlas.knots.fire+Vector3(0,1.32,-1.7)
		wanted=base+Vector3(1.42,1.29,2.03)
		aim=base+Vector3(-.44,-.168,.05)
		lens=49.
	elif f.phase==F.FREE:
		base=F.RELEASE+Vector3.UP*.97
		wanted=F.RELEASE+Vector3(-2.35,2.71,2.)
		aim=F.RELEASE+Vector3(.43,-.51,-4.4)
		lens=58.
	var k:=1. if snap else 1.-exp(-dt*10.)
	var dest:=wanted if snap else eye.position.lerp(wanted,k)
	var motion25:=dest-base
	if not snap and motion25.length()>.11:
		var ray:=PhysicsShapeQueryParameters3D.new()
		ray.shape=camera_shape
		ray.transform=Transform3D(Basis.IDENTITY,base)
		ray.motion=motion25
		ray.collision_mask=3
		var hits:=get_world_3d().direct_space_state.cast_motion(ray)
		if hits.size()>=1 and hits[0]<1.:
			dest=base+motion25*maxf(.015,hits[0]-.028)
	eye.position=dest
	gaze=aim if snap else gaze.lerp(aim,k)
	var forward:=gaze-eye.position
	if forward.length_squared()>.001 and absf(forward.normalized().y)<.9995:
		eye.look_at(gaze,Vector3.UP)
	eye.fov=lerpf(eye.fov,lens,k)
	lens_target=base
