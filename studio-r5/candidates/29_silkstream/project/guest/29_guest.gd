extends Node3D
## 独立访客控制器。宿主仅加载 module.tscn，不会受到镜头、输入、声音或本地册架影响。
const Routes = preload("29_routes.gd")
const Books = preload("29_shelf.gd")
const Trade = preload("res://districts/glass_deep/29_silkstream/29_weaver.gd")
const PAUSE := ["back","save","load","help","mix0","mix1","mix2","night","low","leave"]
const RETURN := ["save_return","back","leave"]
const ENDED := ["back","exit"]

@onready var district = get_node("29_silkstream")
@onready var actor: CharacterBody3D = get_node("29_访客")
@onready var rig = get_node("29_机位")
@onready var audio = get_node("29_三声")
@onready var hud = get_node("29_绘层/29_题签")
var nav := Routes.new()
var shelf
var test_tag := ""
var mode := "walk"
var night_target := 0.0
var goal := ""
var bearing := {}
var closest := {}
var joy_id := -1
var joy_center := Vector2.ZERO
var joy_axis := Vector2.ZERO
var look_id := -1
var dragging := false
var auto_run := false
var held := {}
var stick := Vector2.ZERO
var turn := Vector2.ZERO
var speed := Vector3.ZERO
var pace := 0.0
var serial := 0
var ticket_prefix := ""
var muted_from := [true,true,true]
var sun := DirectionalLight3D.new()
var sky := Environment.new()
var help_parent := "walk"
var focused := true
var initialized := false
var sealing := false

func _ready() -> void:
	district.automatic_clock=false
	nav.build(district)
	shelf=Books.new(test_tag)
	ticket_prefix="%d-%d-"%[int(Time.get_unix_time_from_system()*1000000),get_instance_id()]
	var ambient := WorldEnvironment.new()
	ambient.name="29_泉昼"
	sky.background_mode=Environment.BG_COLOR
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambient.environment=sky
	add_child(ambient)
	sun.name="29_檐下光"
	sun.rotation_degrees=Vector3(-47,-33,0)
	sun.directional_shadow_max_distance=83.0
	add_child(sun)
	district.feedback.connect(_feedback)
	district.travel_end.connect(_at_end)
	hud.bind(self)
	actor.position=district.get_node("Spawn").position
	rig.face_point(actor.position,district.cues.spring.position)
	_light()
	_refresh()
	initialized=true
	if not shelf._books().is_empty():
		hud.toast("泉埠留有前册  ·  F9 续游，或从这里开始")

func _light() -> void:
	var t: float=district.night
	sky.background_color=Color("82b1ad").lerp(Color("102438"),t)
	sky.ambient_light_color=Color("d6e7e4").lerp(Color("8db6de"),t)
	sky.ambient_light_energy=lerpf(0.76,0.37,t)
	sun.light_energy=lerpf(1.52,0.46,t)
	sun.light_color=Color("ffe0b1").lerp(Color("b2c9ff"),t)
	sun.shadow_enabled=not district.low

func _feedback(note: String,cue: String) -> void:
	hud.toast(note)
	audio.cue(cue)

func _at_end(_id: String) -> void:
	goal="return"

func goal_key() -> String:
	return district.work.next_site() if goal.is_empty() else goal

func _refresh() -> void:
	district.set_focus(actor.position)
	closest=district.nearest(actor.position)
	bearing=nav.hint(actor.position,goal_key())

func release_controls() -> void:
	held.clear()
	stick=Vector2.ZERO
	turn=Vector2.ZERO
	speed=Vector3.ZERO
	actor.velocity=Vector3.ZERO
	joy_axis=Vector2.ZERO
	joy_id=-1
	look_id=-1
	dragging=false
	auto_run=false
	pace=0.0

func page(value: String) -> void:
	release_controls()
	mode=value
	hud.focus_idx=0
	hud.presses.clear()
	hud.queue_redraw()

func _ticket() -> String:
	serial+=1
	return ticket_prefix+str(serial)

func put_away(at_return: bool=false) -> bool:
	if sealing:
		return false
	sealing=true
	var ok:=_write_folio(at_return)
	sealing=false
	return ok

func _write_folio(at_return: bool) -> bool:
	var folio: Dictionary=shelf.record(district,actor.position,rig.yaw,rig.pitch,rig.reach,audio.part)
	var receipt:=""
	if at_return:
		_refresh()
		if not district.initialized or closest.get("key","")!="return":
			hud.toast("请先回到泉埠归灯")
			return false
		# 先用同一套规则预演，不改变真实织单、工序、信号或声音。
		var preview:=Trade.new()
		receipt=_ticket()
		if not preview.restore(folio.state.loom) or not preview.act("return",receipt).ok:
			hud.toast("返程记录未通过核对，原册保留")
			return false
		folio.state.loom=preview.s
	if not shelf.save(folio,district):
		hud.toast("未能保存，仍留在这里  ·  "+shelf.issue)
		return false
	# 封册和提交间没有等待点。只有可读回的账本才能触发实际返程。
	if at_return and not district.interact("return",receipt).ok:
		hud.toast("已封册，返程未确认  ·  请读取最新册页")
		return false
	hud.toast("已封新册  ·  旧册仍在")
	return true

func resume_latest() -> bool:
	var folio: Dictionary=shelf.latest(district)
	if folio.is_empty():
		hud.toast(shelf.issue+"  ·  保留当前进度")
		return false
	district.restore(folio.state)
	if not district.archive_issue.is_empty():
		hud.toast(district.archive_issue)
		return false
	night_target=district.night
	district.set_low_detail(folio.detail)
	audio.set_mix(folio.sound)
	muted_from=folio.sound.duplicate() if true in folio.sound else [true,true,true]
	actor.position=Vector3(folio.place[0],folio.place[1],folio.place[2])
	rig.yaw=wrapf(folio.heading,-PI,PI)
	rig.pitch=clampf(folio.tilt,-0.341,1.105)
	rig.reach=clampf(folio.look,1.236,6.382)
	goal=""
	_light()
	_refresh()
	page("walk")
	hud.toast("新册有损，已找回较早的完整册" if shelf.recovered else "回到上次停下的地方")
	return true

func _buttons() -> Array:
	match mode:
		"map":
			return nav.menu_targets.map(func(x): return "pin/"+x)+["trail","map_size","back"]
		"pause": return PAUSE
		"return": return RETURN
		"ended": return ENDED
		"help": return ["back"]
	return []

func act(code: String) -> void:
	if not initialized or not focused or sealing or code.is_empty():
		return
	if code=="confirm":
		if mode=="walk":
			code="interact"
		else:
			var buttons:=_buttons()
			if buttons.is_empty():
				return
			code=buttons[hud.focus_idx%buttons.size()]
	if code=="back":
		page(help_parent if mode=="help" else "walk")
		return
	if mode!="walk" and not code in _buttons() and not (mode=="map" and code.begins_with("pin/")):
		return
	match code:
		"pause","map": page(code)
		"help":
			help_parent=mode
			page("help")
		"interact":
			_refresh()
			if closest.is_empty():
				hud.toast("再靠近一点  ·  M 打开路引")
			elif closest.key=="return":
				page("return")
			else:
				var key: String=closest.key
				var reply: Dictionary=district.interact(closest.id,_ticket())
				if reply.ok and goal==key:
					goal=""
		"dye","form","motif":
			if not district.select(code,1):
				hud.toast("这一道工序已经定好，请先完成手里的织单")
		"camera": rig.close_up=not rig.close_up
		"run": auto_run=not auto_run
		"night": night_target=0.0 if night_target>0.5 else 1.0
		"low":
			district.set_low_detail(not district.low)
			_light()
		"mix0","mix1","mix2":
			var channels: Array=audio.part.duplicate()
			var i:=int(code.right(1))
			channels[i]=not channels[i]
			audio.set_mix(channels)
		"mute":
			if true in audio.part:
				muted_from=audio.part.duplicate()
				audio.set_mix([false,false,false])
			else:
				audio.set_mix(muted_from)
		"map_size": hud.near_view=not hud.near_view
		"trail":
			goal=""
			page("walk")
		"save": put_away()
		"load": resume_latest()
		"save_return":
			if mode=="return" and put_away(true):
				page("ended")
		"leave":
			if mode in ["pause","return"] and put_away(mode=="return"):
				get_tree().quit()
		"exit":
			if mode=="ended":
				get_tree().quit()
		_:
			if mode=="map" and code.begins_with("pin/") and nav.pins.has(code.substr(4)):
				goal=code.substr(4)
				page("walk")
	_refresh()
	hud.queue_redraw()

func _notification(what: int) -> void:
	if not initialized:
		return
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused=false
		if mode=="walk":
			page("pause")
		else:
			release_controls()
	elif what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focused=true
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:
		if mode=="ended":
			get_tree().quit()
		else:
			page("pause")
			hud.focus_idx=PAUSE.size()-1
			hud.toast("尚未退出  ·  选择保存并离开，或继续游历")

func _command(code: String) -> void:
	if code=="toggle":
		act("pause" if mode=="walk" else "back")
	elif code in ["map","help"] and mode==code:
		act("back")
	elif mode!="walk" and code in ["next","prev"]:
		var count:=_buttons().size()
		hud.pad_mode=true
		hud.focus_idx=posmod(hud.focus_idx+(1 if code=="next" else -1),count)
		hud.queue_redraw()
	elif mode=="walk" and code=="next":
		var entries: Array=nav.menu_targets
		goal=entries[(entries.find(goal_key())+1)%entries.size()]
		_refresh()
	else:
		act(code)

func _key(event: InputEventKey) -> void:
	var key:=event.keycode
	if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]:
		if event.pressed and mode=="walk" and not event.echo:
			held[key]=true
		elif not event.pressed:
			held.erase(key)
	if not event.pressed or event.echo:
		return
	var keys:={KEY_ESCAPE:"toggle",KEY_E:"confirm",KEY_ENTER:"confirm",KEY_SPACE:"confirm",
		KEY_M:"map",KEY_H:"help",KEY_C:"camera",KEY_R:"motif",KEY_F:"form",KEY_Q:"dye",
		KEY_N:"night",KEY_L:"low",KEY_B:"mute",KEY_TAB:"next",KEY_F5:"save",KEY_F9:"load",
		KEY_DOWN:"next",KEY_UP:"prev"}
	if keys.has(key):
		_command(keys[key])

func _input(event: InputEvent) -> void:
	if not initialized or not focused or event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey:
		_key(event)
	elif event is InputEventJoypadButton and event.pressed:
		hud.pad_mode=true
		var pad:={JOY_BUTTON_A:"confirm",JOY_BUTTON_B:"toggle",JOY_BUTTON_START:"toggle",
			JOY_BUTTON_X:"dye",JOY_BUTTON_Y:"motif",JOY_BUTTON_RIGHT_SHOULDER:"form",
			JOY_BUTTON_BACK:"map",JOY_BUTTON_DPAD_UP:"prev",JOY_BUTTON_DPAD_DOWN:"next",
			JOY_BUTTON_LEFT_SHOULDER:"camera"}
		_command(pad.get(event.button_index,""))
	elif event is InputEventJoypadMotion and mode=="walk":
		var value: float=event.axis_value if absf(event.axis_value)>0.18 else 0.0
		match event.axis:
			JOY_AXIS_LEFT_X: stick.x=value
			JOY_AXIS_LEFT_Y: stick.y=value
			JOY_AXIS_RIGHT_X: turn.x=value
			JOY_AXIS_RIGHT_Y: turn.y=value
	elif event is InputEventMouseButton:
		hud.pad_mode=false
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging=false
			if event.pressed:
				var button: String=hud.what(event.position)
				dragging=button.is_empty() and mode=="walk"
				act(button)
		elif mode=="walk" and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				rig.zoom(-0.36)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				rig.zoom(0.36)
	elif event is InputEventMouseMotion and dragging and mode=="walk":
		rig.orbit(event.relative*0.0041)
	elif event is InputEventScreenTouch:
		hud.thumb=true
		hud.pad_mode=false
		if not event.pressed or event.canceled:
			if event.index==joy_id:
				joy_id=-1
				joy_axis=Vector2.ZERO
			if event.index==look_id:
				look_id=-1
		else:
			var button: String=hud.what(event.position)
			if not button.is_empty():
				act(button)
			elif mode=="walk":
				if event.position.x<hud.size.x*0.5:
					if joy_id<0:
						joy_id=event.index
						joy_center=event.position
				elif look_id<0:
					look_id=event.index
	elif event is InputEventScreenDrag and mode=="walk":
		if event.index==joy_id:
			joy_axis=((event.position-joy_center)/65.0).limit_length(1.0)
		elif event.index==look_id:
			rig.orbit(event.relative*0.0052)

func _physics_process(delta: float) -> void:
	if not initialized:
		return
	hud.update_time(delta)
	if not focused or mode!="walk":
		return
	var dt:=minf(delta,0.05)
	rig.orbit(turn*dt*2.4)
	var axis:=Vector2(int(held.has(KEY_D))-int(held.has(KEY_A)),
		int(held.has(KEY_S))-int(held.has(KEY_W)))
	axis=(axis+stick+joy_axis).limit_length()
	var direction:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,rig.yaw)
	var rate:=6.65 if held.has(KEY_SHIFT) or auto_run else 3.62
	speed=speed.move_toward(direction*rate,dt*(26.0 if axis.is_zero_approx() else 19.0))
	var start:=actor.position
	if not speed.is_zero_approx():
		actor.position=district.stride(start,speed*dt)
	var step:=actor.position-start
	actor.velocity=step/maxf(0.00001,dt)
	if step.length_squared()>0.000001:
		actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-step.x,-step.z),1.0-exp(-dt*14.0))
		pace+=step.length()
		if pace>=0.91:
			pace-=0.91
			audio.cue("step")
	if not is_equal_approx(district.night,night_target):
		district.set_night(move_toward(district.night,night_target,dt*0.67))
		_light()
	district.set_focus(actor.position)
	rig.follow(actor.position,dt)
	district.view_eye(rig.global_position)
	district.tick(dt)
	audio.listen(district.mill.theta,actor.position)
	closest=district.nearest(actor.position)
	bearing=nav.hint(actor.position,goal_key())
