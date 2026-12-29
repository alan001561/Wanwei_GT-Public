extends Node3D

## 只在独立场景中拥有相机、光照、原始输入与本地存档。
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const District=preload("res://districts/glass_deep/42_inkreef/42_module.gd")
const HUD=preload("42_hud.gd")
const STORE=preload("42_slot.gd")
const Sound=preload("42_sound.gd")
const Chart=preload("42_chart.gd")
@onready var district:District=$District
@onready var body:CharacterBody3D=$Guest
@onready var camera:Camera3D=$Camera
@onready var env:Environment=$Weather.environment
var hud:HUD
var chart:Chart
var keys:Dictionary={}
var sticks:Dictionary={}
var drags:Dictionary={}
var touch_move:=Vector2.ZERO
var rotate_mouse:=false
var yaw:=0.
var pitch:=.234
var distance:=3.68
var eye_distance:=3.68
var immersion:=0.
var previous_safe:=L.S
var storage:=STORE.new()
var last_event:=""
var last_save:=""
var ending:=false
var controls_enabled:=true
var request_use:=false
var elapsed:=0.
var recoveries:=0
var sound:Sound
var home_gate:=""
var movement_finger:=-1
var external_grip:Node3D
var carrying:MeshInstance3D
var touch_ui:=false
var touch_keys:Dictionary={}
var profile_motion:=false
var last_motion_usec:=0

func _ready() -> void:
	body.position=district.get_node("Spawn").position+Vector3.UP*.018
	previous_safe=L.S
	hud=HUD.new()
	hud.name="42_潮札"
	hud.guest=self
	$Overlay.add_child(hud)
	chart=Chart.new()
	chart.guest=self
	chart.name="42_潮图"
	$Overlay.add_child(chart)
	sound=Sound.new()
	sound.name="42_潮声与短弦"
	add_child(sound)
	district.feedback.connect(_on_feedback)
	district.changed.connect(_on_scene_change)
	district.set_focus(body.position)
	_update_camera(.016)
	if storage.has_slot(): hud.note("归庭记录可用　F9 读档",4.)
	else: hud.note("沿左岸找带绯纹的贝壳，走近按 E 拾起。",5.)

func attach_external_actor(actor:Node3D,grip:Node3D=null) -> void:
	# 宿主只传已获准的角色，演示层没有替身模型。
	if actor==null or actor.get_parent()!=null or $Guest/ExternalActor.get_child_count()>0: return
	$Guest/ExternalActor.add_child(actor)
	if grip!=null and actor.is_ancestor_of(grip):
		external_grip=grip
		carrying=MeshInstance3D.new()
		carrying.name="42_随身粥碗"
		external_grip.add_child(carrying)
		_on_scene_change()

func _on_scene_change() -> void:
	if is_instance_valid(carrying):
		carrying.visible=district.cooked and not district.served
		carrying.mesh=district.palette.model("bowl",district.lite)
		carrying.position=-district.palette.socket("bowl","pickup",district.lite)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_controls()

func clear_controls() -> void:
	keys.clear()
	sticks.clear()
	drags.clear()
	touch_keys.clear()
	rotate_mouse=false
	request_use=false
	touch_move=Vector2.ZERO
	movement_finger=-1
	if is_instance_valid(chart): chart.clear_motion()

func _touch_action(point:Vector2) -> String:
	var canvas:=get_viewport().get_visible_rect().size
	if point.x<274. and point.y<120.: return "chart"
	if point.y>canvas.y-81.:
		if point.x<222.: return "help"
		if point.x>canvas.x-115.: return "save"
		if point.x>canvas.x-229.: return "load"
		if point.x>canvas.x-366. and body.position.distance_to(L.R)<2.85: return "end"
	return ""

func _touch_fire(code:String) -> void:
	match code:
		"help": hud.help=not hud.help
		"save": _save()
		"load": _load()
		"end": _end_at_table()
		"chart": chart.toggle()

func _input(event:InputEvent) -> void:
	if not controls_enabled or ending: return
	if chart.visible:
		chart.handle(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag: touch_ui=true
	if event is InputEventKey or event is InputEventJoypadButton: touch_ui=false
	if event is InputEventKey:
		var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if event.echo: return
		keys[code]=event.pressed
		if event.pressed:
			match code:
				KEY_E,KEY_SPACE: request_use=true
				KEY_F5: _save()
				KEY_F9: _load()
				KEY_L: _toggle_detail()
				KEY_N: _toggle_light()
				KEY_R: _toggle_rain()
				KEY_M: _toggle_sound()
				KEY_TAB: chart.toggle()
				KEY_F: hud.large=not hud.large
				KEY_H: hud.help=not hud.help
				KEY_ENTER,KEY_KP_ENTER: _end_at_table()
				KEY_ESCAPE:
					hud.help=false
					clear_controls()
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT: rotate_mouse=event.pressed
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var tap:=_touch_action(event.position)
			if tap in ["chart","help"]: _touch_fire(tap)
			else: request_use=true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance=clampf(distance+(-.38 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .38),1.02,5.77)
	elif event is InputEventMouseMotion and rotate_mouse:
		_turn(event.relative)
	elif event is InputEventJoypadMotion:
		sticks[event.axis]=event.axis_value
	elif event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_LEFT_SHOULDER: keys[KEY_SHIFT]=event.pressed
		if event.pressed:
			match event.button_index:
				JOY_BUTTON_A: request_use=true
				JOY_BUTTON_X: _save()
				JOY_BUTTON_Y: _load()
				JOY_BUTTON_START: _end_at_table()
				JOY_BUTTON_BACK: hud.help=not hud.help
				JOY_BUTTON_RIGHT_SHOULDER: chart.toggle()
				JOY_BUTTON_RIGHT_STICK: hud.large=not hud.large
				JOY_BUTTON_DPAD_LEFT: _toggle_detail()
				JOY_BUTTON_DPAD_UP: _toggle_rain()
				JOY_BUTTON_DPAD_DOWN: _toggle_light()
				JOY_BUTTON_DPAD_RIGHT: _toggle_sound()
	elif event is InputEventScreenTouch:
		if event.pressed:
			var command:=_touch_action(event.position)
			if not command.is_empty():
				touch_keys[event.index]=command
				return
			var left:bool=event.position.x<get_viewport().get_visible_rect().size.x*.44
			if left and movement_finger!=-1: return
			if left: movement_finger=event.index
			drags[event.index]=[event.position,left,0.]
		elif touch_keys.has(event.index):
			var command:String=touch_keys[event.index]
			touch_keys.erase(event.index)
			if not event.canceled and command==_touch_action(event.position): _touch_fire(command)
		elif drags.has(event.index):
			if drags[event.index][1]:
				touch_move=Vector2.ZERO
				movement_finger=-1
			elif drags[event.index][2]<16. and not event.canceled: request_use=true
			drags.erase(event.index)
	elif event is InputEventScreenDrag and drags.has(event.index):
		drags[event.index][2]+=event.relative.length()
		if drags[event.index][1]:
			touch_move=((event.position-Vector2(drags[event.index][0]))/73.).limit_length(1.)
		else: _turn(event.relative)

func _turn(delta:Vector2) -> void:
	yaw=wrapf(yaw-delta.x*.004,-PI,PI)
	pitch=clampf(pitch+delta.y*.0038,-.51,1.11)

func _held(code:int) -> float:
	return 1. if keys.get(code,false) else 0.

func _stick(x:int,y:int) -> Vector2:
	var v:=Vector2(sticks.get(x,0.),sticks.get(y,0.))
	return v.normalized()*clampf((v.length()-.17)/.83,0.,1.)

func _physics_process(delta:float) -> void:
	if ending or not district.active: return
	var start_usec:=Time.get_ticks_usec() if profile_motion else 0
	elapsed+=delta
	var look:=_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
	look+=Vector2(_held(KEY_RIGHT)-_held(KEY_LEFT),_held(KEY_DOWN)-_held(KEY_UP))
	_turn(look*delta*499.)
	var motion:=Vector2(_held(KEY_D)-_held(KEY_A),_held(KEY_S)-_held(KEY_W))
	motion+=_stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)+touch_move
	motion=motion.limit_length(1.)
	var heading:=Vector3(motion.x,0,motion.y).rotated(Vector3.UP,yaw)
	var speed:=8.53 if _held(KEY_SHIFT) else 4.69
	var lateral:=Vector3(body.velocity.x,0,body.velocity.z).move_toward(heading*speed,delta*29.)
	var from:=body.position
	var next:=body.position+lateral*delta
	if district.ground.blocked(next):
		var tx:=body.position+Vector3.RIGHT*lateral.x*delta
		var tz:=body.position+Vector3.BACK*lateral.z*delta
		if not district.blocked(tx): lateral.z=0.
		elif not district.blocked(tz): lateral.x=0.
		else: lateral=Vector3.ZERO
	body.velocity=Vector3(lateral.x,-.8 if body.is_on_floor() else maxf(-23.,body.velocity.y-25.*delta),lateral.z)
	body.move_and_slide()
	if heading.length_squared()>.08:
		var hook:Node3D=$Guest/ExternalActor
		hook.rotation.y=lerp_angle(hook.rotation.y,atan2(-heading.x,-heading.z),minf(1.,delta*10.))
	var floor_y:=district.floor_height(body.position)
	if floor_y==-INF or body.position.y<floor_y-.24 or L.deep(body.position):
		recoveries+=1
		body.position=previous_safe+Vector3.UP*.016
		body.velocity=Vector3.ZERO
	elif body.is_on_floor() and not district.blocked(body.position):
		previous_safe=body.position
	district.set_focus(body.position)
	if not home_gate.is_empty() and body.position.distance_to(L.S)<4.:
		home_gate=""
		hud.note("潮灯就在脚边。再往南几步是共食案。")
	if body.is_on_floor():
		sound.walk(body.position,minf(.3,from.distance_to(body.position)),lateral.length(),delta,district,immersion)
	if request_use:
		request_use=false
		last_event=district.interact(body.position)
		if last_event.is_empty(): hud.note("走近贝壳、藻叶或潮灯旁的器物。",1.65)
	chart.update_route(body.position)
	_update_camera(delta)
	if not chart.visible: hud.queue_redraw()
	if profile_motion: last_motion_usec=Time.get_ticks_usec()-start_usec

func _update_camera(delta:float) -> void:
	var target:=body.position+Vector3.UP*1.46
	var offset:=Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var start:=to_global(target)
	var end:=to_global(target+offset*distance)
	var query:=PhysicsRayQueryParameters3D.create(start,end,15,[body.get_rid()])
	query.hit_back_faces=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	var want:=distance if hit.is_empty() else maxf(.231,start.distance_to(hit.position)-.205)
	eye_distance=minf(want,lerpf(eye_distance,want,1.-exp(-7.5*delta)))
	camera.position=target+offset*eye_distance
	camera.look_at(start,Vector3.UP)
	var basin:=L.immersed_in(camera.position)
	var submerged:=0.
	if basin>=0:
		submerged=smoothstep(-.32,.347,L.tide(basin,district.seconds)-camera.position.y)
	immersion=lerpf(immersion,submerged,1.-exp(-5.8*delta))
	env.fog_density=lerpf(.006+district.rain*.003,.071,immersion)
	env.fog_light_color=Color(.143,.318,.388).lerp(Color(.183,.314,.367),district.rain).lerp(Color(.053,.346,.39),immersion)

func _apply_weather() -> void:
	$CavernKey.light_energy=lerpf(1.21,.31,district.dark)*(1.-.28*district.rain)
	$CavernKey.light_color=Color("ffdbb3").lerp(Color("bedfea"),district.rain).lerp(Color("e99a76"),district.dark*.7)
	$Bounce.light_energy=lerpf(.47,.29,district.dark)
	env.ambient_light_energy=lerpf(.73,.42,district.dark)*(1.-.095*district.rain)

func _toggle_light() -> void:
	var night:=1.-district.dark
	district.set_night(night)
	_apply_weather()
	hud.note("暮潮" if night>.5 else "昼光")

func _toggle_rain() -> void:
	district.set_rain(1.-district.rain)
	_apply_weather()
	hud.note("岩隙落雨" if district.rain>.5 else "云散雨收")

func _toggle_sound() -> void:
	sound.toggle()
	hud.note("已静音" if sound.muted else "恢复潮声")

func _toggle_detail() -> void:
	district.set_low_detail(not district.lite)
	hud.note("近景精简" if district.lite else "近景细作")

func _on_feedback(code:String,text:String) -> void:
	last_event=code
	if code.begins_with("end_"):
		home_gate=code.trim_prefix("end_")
		chart.pin=""
	sound.cue(code)
	hud.note(text,4.61)

func _save() -> bool:
	var view:={"rain":district.rain,"dark":district.dark,"distance":distance,"muted":sound.muted,"lite":district.lite,"home":home_gate}
	last_save=storage.write_slot(district,body.position,yaw,pitch,view)
	hud.note("已记下行程和潮位。" if last_save.is_empty() else last_save)
	return last_save.is_empty()

func _load() -> bool:
	var state:Dictionary=storage.read_slot(district)
	if state.is_empty():
		hud.note(storage.error)
		return false
	clear_controls()
	body.position=state.position+Vector3.UP*.018
	body.velocity=Vector3.ZERO
	yaw=state.yaw
	pitch=state.pitch
	home_gate=""
	chart.pin=""
	chart.last=Vector3.INF
	if state.has("view"):
		district.set_low_detail(state.view.lite)
		district.set_night(state.view.dark)
		district.set_rain(state.view.rain)
		home_gate=state.view.get("home","")
		distance=state.view.distance
		if sound.muted!=state.view.muted: sound.toggle()
		_apply_weather()
	sound.stride=0.
	immersion=0.
	eye_distance=distance
	previous_safe=state.position
	district.set_focus(body.position)
	hud.note("潮声回到了离开时的那一刻。")
	return true

func _end_at_table() -> void:
	if body.position.distance_to(L.R)>2.85:
		hud.note("回到南券口的共食案，便可存档离庭。")
		return
	if _save():
		ending=true
		get_tree().quit()
