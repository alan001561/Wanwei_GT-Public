extends Node3D

# 所有操控仅在独立试玩中生效。Traveller 是宿主挂点，不生成替代角色。
const O:=Vector3(-4096,-228,-4096)
const GUIDE=preload("17_guide.gd")
const HUD=preload("17_hud.gd")
const SAVE=preload("17_save.gd")
const SIGHT=preload("17_sightline.gd")
const CAMERA_EYE:=1.58
const CAMERA_RADIUS:=.213
const NEAR_LIMIT:=.16
const EPS:=.0001
const KEYMAP:={KEY_E:"use",KEY_Q:"season",KEY_R:"face",KEY_TAB:"route",KEY_M:"mute",KEY_N:"night",KEY_L:"detail",KEY_H:"hud",KEY_ESCAPE:"pause",KEY_F5:"save",KEY_F9:"load",KEY_ENTER:"exit"}
const JOYMAP:={JOY_BUTTON_A:"use",JOY_BUTTON_X:"season",JOY_BUTTON_Y:"route",JOY_BUTTON_START:"pause",JOY_BUTTON_B:"resume",JOY_BUTTON_RIGHT_SHOULDER:"face",JOY_BUTTON_BACK:"save"}
const JOY_MENU:={JOY_BUTTON_A:"resume",JOY_BUTTON_B:"resume",JOY_BUTTON_START:"resume",JOY_BUTTON_Y:"night",JOY_BUTTON_X:"detail",JOY_BUTTON_DPAD_LEFT:"mute",JOY_BUTTON_DPAD_UP:"load",JOY_BUTTON_BACK:"save",JOY_BUTTON_RIGHT_SHOULDER:"exit"}
@onready var district=$District
@onready var traveller:Node3D=$Traveller
@onready var lens:Camera3D=$Camera3D
@onready var sky:WorldEnvironment=$Cavern
@onready var audio17=$Audio
var guide=GUIDE.new()
var guard=SIGHT.new()
var hud=HUD.new()
var storage
var origin_save:Dictionary={}
var loaded:=false
var paused:=false
var ended:=false
var status:=""
var test_slot:=""
var probe:=false
var actor:Node3D
var input_keys:Dictionary={}
var input_gamepad:=Vector2.ZERO
var input_eye:=Vector2.ZERO
var active_pad:=-1
var run_pad:=false
var touch_move:=-1
var touch_eye:=-1
var touch_run:=false
var touch_dir:=Vector2.ZERO
var dragging:=false
var yaw:=0.
var pitch:=-.11
var reach:=3.76
var spring:=3.76
var view_center:=O+Vector3.UP*CAMERA_EYE
var speed:=Vector3.ZERO
var travel:=0.
var ground_distance:=0.
var facing:=0.
var cast_ball:=SphereShape3D.new()
var shape_query:=PhysicsShapeQueryParameters3D.new()
var current:Dictionary={}
var goal:Dictionary={}
var save_dirty:=false
var save_delay:=0.
var request_number:=0
var last_motion:=Vector3.ZERO
var was_focused:=true
var step_id:=0
var signal_count:=0
var save_events:=0
var is_capture:=false
var inspection

func _ready() -> void:
	if not district.get("prepared"):
		push_error("17_glassvine 区域未就绪")
		return
	district.set_physics_process(false)
	var actor_file:=""
	for arg in OS.get_cmdline_user_args():
		if arg=="--17-probe" and test_slot.is_empty():test_slot="17_guest_check_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
		if arg in ["--capture","--performance","--17-check-views"]:is_capture=true
		if arg.begins_with("--actor="):actor_file=arg.trim_prefix("--actor=")
	if is_capture and test_slot.is_empty():test_slot="17_views_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	probe=not test_slot.is_empty()
	if probe and (not ("x"+test_slot).is_valid_identifier() or not (test_slot.begins_with("17_guest_check_") or test_slot.begins_with("17_views_") or test_slot.begins_with("17_route_check_"))):
		push_error("测试不可占用用户档或其他探针")
		return
	storage=SAVE.new(probe)
	if probe:storage.slot=test_slot
	guide.configure(district)
	guard.build(district)
	hud.name="17_随行笺"
	$UI.add_child(hud)
	hud.touch=DisplayServer.is_touchscreen_available()
	Input.joy_connection_changed.connect(_pad_changed)
	district.changed.connect(_on_change)
	district.local_finish.connect(_finish)
	district.trip_endpoint.connect(_turnback)
	cast_ball.radius=CAMERA_RADIUS
	shape_query.shape=cast_ball
	shape_query.collision_mask=1
	shape_query.margin=.021
	shape_query.collide_with_bodies=true
	shape_query.collide_with_areas=false
	_set_environment()
	if not actor_file.is_empty():_attach(actor_file)
	origin_save=district.snapshot()
	_restore(true)
	loaded=true
	_update_actions()
	_camera(0.,true)
	_refresh_ui(0.)
	if not probe:get_tree().auto_accept_quit=false
	print("17_GUEST_READY 主场景就绪，",("独立探针" if probe else "本地旅程"),"　中文字体 ",hud.font_ok,"　外部角色 ",is_instance_valid(actor))
	if is_capture:
		var camera_suite=load("res://tests/17_views.gd")
		if not camera_suite is Script or not camera_suite.can_instantiate():
			push_error("17_glassvine 机位脚本不可用")
			get_tree().quit(1)
			return
		inspection=camera_suite.new()
		add_child(inspection)
		inspection.start.call_deferred(self)

func _attach(file:String) -> void:
	if not file.begins_with("res://demo/17_") or not file.ends_with(".tscn") or file.contains("..") or file.contains("\\") or file=="res://demo/17_guest.tscn" or not ResourceLoader.exists(file):
		printerr("未接入角色，保留独立肩后镜头")
		return
	var scene=load(file)
	if scene is PackedScene:
		var candidate=scene.instantiate()
		if candidate is Node3D and candidate.find_children("*","Skeleton3D",true,false).size()>0 and candidate.find_children("*","Camera3D",true,false).is_empty():
			actor=candidate
			traveller.add_child(actor)
			return
		candidate.free()
	printerr("角色未满足骨骼和相机隔离条件")

func _set_environment() -> void:
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode=Environment.TONE_MAPPER_ACES
	e.tonemap_exposure=1.04
	e.tonemap_white=4.1
	e.fog_enabled=true
	e.fog_light_energy=.82
	e.fog_density=.0056
	e.fog_sky_affect=.74
	e.fog_height=-264.
	e.fog_height_density=.02
	sky.environment=e
	set_evening(0.)

func set_evening(amount:float) -> void:
	district.set_night(amount)
	var k:float=district.night
	var e:=sky.environment
	e.background_color=Color("69838a").lerp(Color("142635"),k)
	e.ambient_light_color=Color("bdd3d7").lerp(Color("8696c4"),k)
	e.ambient_light_energy=lerpf(.77,.44,k)
	e.fog_light_color=Color("72939b").lerp(Color("2b475b"),k)
	$Key.light_energy=lerpf(1.26,.44,k)
	$Key.light_color=Color("ffe0ad").lerp(Color("98bdfe"),k)
	$Rim.light_energy=lerpf(.39,.24,k)

func _restore(first:bool) -> bool:
	var prev:Dictionary=storage.load_newest(district.assess)
	status=storage.info
	if prev.is_empty() and not first:
		hud.notify(status)
		return false
	var frame:Dictionary=origin_save if prev.is_empty() else prev
	district.restore(frame)
	if not district.committed:
		status=district.last_issue
		hud.notify(status)
		return false
	traveller.position=district.focus
	request_number=district.brew.s.serial
	var saved_route:Dictionary={}
	if frame.get("view") is Dictionary:
		var v:Dictionary=frame.view
		if v.get("route") is Dictionary:saved_route=v.route
		if _real(v.get("yaw")):yaw=wrapf(v.yaw,-PI,PI)
		if _real(v.get("pitch")):pitch=clampf(v.pitch,-.86,.49)
		if _real(v.get("reach")):reach=clampf(v.reach,1.18,5.97)
		if _real(v.get("dusk")):set_evening(clampf(v.dusk,0.,1.))
		if v.get("low") is bool:district.set_low_detail(v.low)
		if v.get("mute") is bool:audio17.set_muted(v.mute)
	$Key.shadow_enabled=not district.low
	_reset_input()
	ended=false
	save_dirty=false
	guide.restore_view(district,saved_route)
	_update_actions()
	_camera(0.,true)
	if not prev.is_empty():
		hud.first_intro=0.
		hud.notify(status)
	if not district.last_issue.is_empty():hud.notify(district.last_issue)
	return true

func _real(value) -> bool:
	return (value is float or value is int) and is_finite(value)

func persist(feedback:=true) -> bool:
	if not loaded:return false
	district.set_focus(traveller.position)
	var snapshot:Dictionary=district.snapshot()
	snapshot["view"]={"yaw":yaw,"pitch":pitch,"reach":reach,"low":district.low,"dusk":district.night,"mute":audio17.muted,"route":guide.save_view()}
	var success:bool=storage.save_state(snapshot,district.assess)
	status=storage.info
	if success:
		save_events+=1
		save_dirty=false
	if feedback or not success:hud.notify(status)
	return success

func _finish() -> void:
	ended=persist(false)
	paused=ended
	_reset_input()
	if ended:status="本趟已保存　·　下次从归途石继续"
	_refresh_ui(0.)

func _turnback(id:String) -> void:
	guide.turn_back(id)
	_update_actions()
	_face_goal()
	hud.notify("前方是旅途边口，沿金色指针走回桥头。")
	audio17.play_cue("taste")

func _on_change(text:String,code:String) -> void:
	signal_count+=1
	if not text.is_empty():hud.notify(text,5.25 if code=="paper" else 3.4)
	if not code.is_empty():audio17.play_cue(code)
	if code in ["juice","rest","ready","shared"]:
		save_dirty=true
		save_delay=.37

func _notification(what:int) -> void:
	if not loaded:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if not was_focused:return
		was_focused=false
		_reset_input()
		if not is_capture:
			paused=true
			if not ended:status="已停下，回到窗口后可继续。"
			_refresh_ui(0.)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		was_focused=true
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and not probe:
		if persist(false):get_tree().quit()
		else:paused=true

func _reset_input() -> void:
	input_keys.clear()
	dragging=false
	input_gamepad=Vector2.ZERO
	input_eye=Vector2.ZERO
	active_pad=-1
	run_pad=false
	touch_move=-1
	touch_eye=-1
	touch_run=false
	touch_dir=Vector2.ZERO
	hud.stick_busy=false
	speed=Vector3.ZERO
	ground_distance=0.

func _pad_changed(device:int,connected:bool) -> void:
	if connected or device!=active_pad:return
	_reset_input()
	hud.controller=false
	if not paused and not is_capture:
		status="手柄已断开，接好后再出发。"
		_pause(true)

func _pause(value:bool) -> void:
	_reset_input()
	paused=value
	if not value:ended=false
	_refresh_ui(0.)

func _face_goal() -> void:
	if goal.is_empty():return
	var v:Vector3=goal.at+O-traveller.position
	if Vector2(v.x,v.z).length_squared()>.025:yaw=atan2(-v.x,-v.z)
	pitch=-.115

func action(key:String) -> bool:
	if not loaded:return false
	if paused and key not in ["save","load","exit","resume","pause","mute","detail","night","hud"]:return false
	match key:
		"use":
			request_number=maxi(request_number,district.brew.s.serial)+1
			var ok:bool=district.interact(traveller.position,request_number)
			if ok and not paused:
				if current.get("kind","")=="pick":guide.picked_at(district,current.index)
				if current.get("kind","") in ["pick","press","vat","serve"]:
					guide.chosen=0
					guide.juice_path=0
				save_dirty=true
				save_delay=.34
			elif not ok and current.is_empty():hud.notify("靠近果架、木榨或手艺台再动手。")
			_update_actions()
			return ok
		"season":
			district.season()
			save_dirty=true
			save_delay=.62
		"route":
			hud.notify("路引　"+guide.cycle(district))
			_update_actions()
			save_dirty=true
			save_delay=.75
		"face":_face_goal()
		"night":
			set_evening(1. if district.night<.5 else 0.)
			status="掌灯" if district.night>.5 else "天光"
			hud.notify(status)
		"mute":
			audio17.set_muted(not audio17.muted)
			status="已静音" if audio17.muted else "声音已恢复"
			hud.notify(status)
		"detail":
			district.set_low_detail(not district.low)
			$Key.shadow_enabled=not district.low
			status="简化细节" if district.low else "完整细节"
			hud.notify(status)
		"hud":hud.hide_hud=not hud.hide_hud
		"pause":_pause(not paused)
		"resume":_pause(false)
		"run":touch_run=not touch_run
		"save":return persist()
		"load":
			var done:=_restore(false)
			if done:_pause(false)
			return done
		"exit":
			if not paused:return false
			if not persist(false):return false
			ended=true
			if not probe:get_tree().quit()
		_:return false
	return true

func _rotate(delta17:Vector2) -> void:
	yaw=wrapf(yaw-delta17.x,-PI,PI)
	pitch=clampf(pitch-delta17.y,-.86,.49)

func _input(event:InputEvent) -> void:
	if not loaded or not was_focused or is_capture:return
	if event is InputEventKey:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if event.echo:return
		hud.controller=false
		if event.pressed:
			hud.touch=false
			if paused and not KEYMAP.has(key):return
			if input_keys.has(key):return
			input_keys[key]=true
			if KEYMAP.has(key):action(KEYMAP[key])
		else:input_keys.erase(key)
	elif event is InputEventJoypadButton:
		active_pad=event.device
		hud.controller=true
		if event.pressed:hud.touch=false
		if paused:
			if event.pressed and JOY_MENU.has(event.button_index):action(JOY_MENU[event.button_index])
		elif event.button_index==JOY_BUTTON_LEFT_SHOULDER:run_pad=event.pressed
		elif event.pressed and JOYMAP.has(event.button_index):action(JOYMAP[event.button_index])
	elif event is InputEventJoypadMotion:
		if paused:return
		var value:=float(event.axis_value)
		if absf(value)<.17:value=0.
		else:value=signf(value)*(absf(value)-.17)/.83
		if value!=0.:
			active_pad=event.device
			hud.controller=true
			hud.touch=false
		elif event.device!=active_pad:return
		match event.axis:
			JOY_AXIS_LEFT_X:input_gamepad.x=value
			JOY_AXIS_LEFT_Y:input_gamepad.y=value
			JOY_AXIS_RIGHT_X:input_eye.x=value
			JOY_AXIS_RIGHT_Y:input_eye.y=value
	elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			dragging=event.pressed and not paused
		elif event.pressed and not paused:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:reach=maxf(1.18,reach-.39)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:reach=minf(5.97,reach+.39)
	elif event is InputEventMouseMotion and dragging and not paused:
		_rotate(event.relative*.0041)
	elif event is InputEventScreenTouch:
		hud.touch=true
		hud.controller=false
		if event.pressed and not event.canceled:
			var key:=str(hud.pick_button(event.position))
			if key!="":
				action(key)
			elif not paused:
				if event.position.x<get_viewport().get_visible_rect().size.x*.46 and touch_move<0:
					touch_move=event.index
					hud.stick_busy=true
					hud.stick_origin=event.position
					hud.stick_end=event.position
				elif touch_eye<0:touch_eye=event.index
		else:
			if event.index==touch_move:
				touch_move=-1
				touch_dir=Vector2.ZERO
				hud.stick_busy=false
			if event.index==touch_eye:touch_eye=-1
	elif event is InputEventScreenDrag and not paused:
		if event.index==touch_move:
			hud.stick_end=event.position
			touch_dir=((event.position-hud.stick_origin)/(62.*hud.scale17)).limit_length()
		elif event.index==touch_eye:_rotate(event.relative*.0052)

func _held(k:Key) -> float:
	return 1. if input_keys.has(k) else 0.

func _command_input(dt:float) -> Vector2:
	var keyboard:=Vector2(_held(KEY_D)-_held(KEY_A),_held(KEY_S)-_held(KEY_W))
	var view:=Vector2(_held(KEY_RIGHT)-_held(KEY_LEFT),_held(KEY_DOWN)-_held(KEY_UP))
	_rotate((input_eye+view).limit_length()*Vector2(2.61,1.82)*dt)
	return (keyboard+touch_dir+input_gamepad).limit_length()

func _tick(dt:float) -> void:
	if not loaded or is_capture:return
	if paused:
		_refresh_ui(0.)
		return
	step_id+=1
	var direction:=_command_input(dt)
	var sprint:bool=run_pad or touch_run or input_keys.has(KEY_SHIFT)
	var v:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,yaw)
	var desired:=v*(7.46 if sprint else 4.51)
	speed=speed.move_toward(desired,(23.5 if desired.length_squared()<.01 else 18.8)*dt)
	var p:=traveller.position
	district.set_focus(p)
	district.step_simulation(dt)
	var base:float=district.floor_height(p)
	if is_finite(base):p.y=base
	var next:Vector3=district.walk_to(p,speed*dt)
	if not guard.allow_step(p-O,next-O):
		next=district.walk_to(p,Vector3(0.,0.,speed.z)*dt)
		if not guard.allow_step(p-O,next-O):next=p
	last_motion=next-p
	var stride:=Vector2(last_motion.x,last_motion.z).length()
	travel+=stride
	ground_distance+=stride
	traveller.position=next
	if stride>.0001:
		facing=lerp_angle(facing,atan2(-last_motion.x,-last_motion.z),1.-exp(-dt*14.8))
		traveller.rotation.y=facing
	if is_instance_valid(actor) and actor.has_method("set_locomotion"):
		actor.call("set_locomotion",last_motion/maxf(.001,dt),district.brew.s.stage)
	if ground_distance>(1.39 if sprint else 1.14):
		ground_distance=0.
		audio17.step(is_finite(district.span.sample(next-O)) or next.y>O.y+3.,sprint)
	district.set_focus(next)
	audio17.travel(dt,next-O)
	if save_dirty:
		save_delay-=dt
		if save_delay<=0.:
			if not persist(false):save_delay=8.
	_update_actions()
	_camera(dt,false)
	_refresh_ui(dt)

func _physics_process(delta:float) -> void:
	_tick(minf(.05,delta))

func _update_actions() -> void:
	current=district.nearest(traveller.position)
	goal=guide.waypoint(district,traveller.position-O)

func _camera(dt:float,instant:bool) -> void:
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var up:=Vector3.UP
	var eye:=traveller.position+up*CAMERA_EYE
	var q:=eye-O
	if absf(q.x)<3.2 and q.z< -8. and q.z> -60. and q.y> -1.:
		eye.x=O.x+clampf(q.x,-1.923,1.923)
	view_center.x=eye.x
	view_center.z=eye.z
	view_center.y=eye.y if instant else lerpf(view_center.y,eye.y,1.-exp(-dt*14.))
	var ray:=(-forward*cos(pitch)-up*sin(pitch))*reach+right*.295
	var arm:=ray.length()
	shape_query.transform=Transform3D(Basis.IDENTITY,view_center)
	shape_query.motion=ray
	var space:=get_world_3d().direct_space_state
	var hit:=space.cast_motion(shape_query)
	var target:=arm
	if hit.size()==2 and hit[0]<1.:
		target=maxf(NEAR_LIMIT,arm*hit[0]-.042)
	target=guard.clip(view_center-O,ray,target,CAMERA_RADIUS)
	spring=target if instant or target<spring else lerpf(spring,target,1.-exp(-dt*7.8))
	lens.position=view_center+ray.normalized()*spring
	lens.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func _refresh_ui(dt:float) -> void:
	var s:Dictionary=district.brew.s
	var vec17:Vector3=goal.get("at",traveller.position-O)+O-traveller.position
	var local:=vec17.rotated(Vector3.UP,-yaw)
	var angle:=atan2(local.x,-local.z)
	var dist:float=goal.get("remaining",vec17.length())
	var dtext:="%.1f 米"%dist if dist<10. else ("%.2f 里"% (dist/500.) if dist>999. else "%.0f 米"%dist)
	var data:Dictionary={
		"room":guide.room(traveller.position-O),"inventory":district.brew.describe(),
		"spice":district.brew.FLAVORS[s.spice],"progress":district.brew.progress(),
		"action":guide.action(district,current),"angle":angle,"distance":"" if goal.is_empty() else dtext,
		"goal":goal.get("title","自由走走"),"hint":goal.get("detail","路引键可更换去处"),"stage":guide.stage_index(s),
		"paused":paused,"ended":ended,"status":status,"new":s.batch==0,
		"served":s.served,"stories":s.viewed.size()}
	hud.refresh(data,dt)
