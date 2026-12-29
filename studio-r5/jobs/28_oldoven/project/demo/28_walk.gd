extends Node3D

const Book=preload("28_store.gd")
const Builder=preload("28_build_mode.gd")
const Overlay=preload("28_hud.gd")
const Music=preload("res://districts/glass_deep/28_oldoven/sound/28_soundscape.gd")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
@onready var zone=$District
@onready var cam:Camera3D=$Rig/Look
@onready var key:DirectionalLight3D=$Key
@onready var fill:DirectionalLight3D=$Fill
var builder
var hud
var sound
var store
var env:=Environment.new()
var feet:=Routes.START
var velocity:=Vector3.ZERO
var yaw:=0.
var pitch:=.083
var entry_distance:=0.
var entry_sight:=true
var guide_focus:=false
var arm:=4.73
var zoom:=4.73
var eye_y:=-226.46
var fov:=61.5
var travel:=0.
var target:Dictionary={}
var goal:Dictionary={}
var notice:=""
var notice_time:=0.
var notice_length:=0.
var selected_story:Dictionary={}
var menu:=""
var survey:=false
var close_view:=false
var dark_target:=0.
var safe_point:=Routes.START
var dry_run:=false
var guest:=false
var active:=true
var disable_mouse:=false
var use_touch:=false
var use_pad:=false
var running:=false
var fullscreen_hud:=true
var held:Dictionary={}
var fingers:Dictionary={}
var stick:=Vector2.ZERO
var stick_origin:=Vector2.ZERO
var pressed_buttons:Dictionary={}
var cam_probe:=PhysicsShapeQueryParameters3D.new()
var carrier:Node3D
var nearby_return:=false
var inspect_until:=0.
var inspect_at:=Vector3.ZERO
var _time:=0.
var _poll:=0.
var _last_dusk:=-1.
var _signal_token:=0
var _safe_close:=false
var _paused_by_focus:=false
var _registered:=false

func _ready() -> void:
	var flags:=OS.get_cmdline_user_args()
	dry_run=dry_run or DisplayServer.get_name()=="headless" or "--28-test" in flags or "--28-proof" in flags
	guest="--guest" in flags
	disable_mouse=dry_run
	use_touch=DisplayServer.is_touchscreen_available()
	builder=Builder.new(zone)
	store=Book.new(dry_run)
	sound=Music.new()
	sound.name="28_三路音场"
	add_child(sound)
	hud=Overlay.new()
	hud.name="28_行旅簿"
	$Screen.add_child(hud)
	hud.host=self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.focus_mode=Control.FOCUS_NONE
	_setup_lighting()
	var probe:=SphereShape3D.new()
	probe.radius=.196
	cam_probe.shape=probe
	cam_probe.collide_with_bodies=true
	cam_probe.collide_with_areas=false
	_make_tray()
	zone.feedback.connect(_feedback)
	zone.clock_enabled=false
	if not dry_run:
		get_tree().auto_accept_quit=false
		if not use_touch:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	_registered=true
	if not dry_run and "--new" not in flags:read_game()
	else:say("从晒麦坪出发　　先去看看双轮谷车",4.1)
	_lighting(true)
	zone.set_focus(feet)
	_update_targets()
	_camera(.016,true)
	if "--28-test" in flags:
		print("28 独立主场景已就绪 · 访客 ",guest,"，测试隔离 ",dry_run,"，落脚 ",feet,"，无阻碍 ",not zone.blocked(feet))

func _setup_lighting() -> void:
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("9b8577")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b2a9ac")
	env.ambient_light_energy=.685
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.062
	env.tonemap_white=3.57
	env.fog_enabled=true
	env.fog_density=.0068
	env.fog_light_color=Color("94756b")
	env.fog_light_energy=.671
	env.fog_sun_scatter=.178
	env.fog_aerial_perspective=.312
	env.fog_sky_affect=.81
	env.glow_enabled=false
	$Air.environment=env

func _lighting(force:=false) -> void:
	var d:float=zone.darkness
	if not force and absf(d-_last_dusk)<.004:return
	_last_dusk=d
	env.background_color=Color("b99571").lerp(Color("292b46"),d)
	env.ambient_light_color=Color("c7b3af").lerp(Color("8491b7"),d)
	env.ambient_light_energy=lerpf(.735,.392,d)
	env.fog_light_color=Color("ae8974").lerp(Color("434763"),d)
	env.fog_density=lerpf(.00543,.009,d)
	env.fog_light_energy=lerpf(.646,.422,d)
	key.light_energy=lerpf(1.136,.363,d)
	key.light_color=Color("ffdcaf").lerp(Color("879bce"),d)
	key.shadow_enabled=not zone.low_detail
	fill.light_energy=lerpf(.238,.163,d)
	env.tonemap_exposure=lerpf(1.096,1.152,d)

func _make_tray() -> void:
	# 携行食物可交给宿主挂点，演示时托盘只放在镜头近处。
	carrier=Node3D.new()
	carrier.name="28_回礼盘"
	cam.add_child(carrier)
	carrier.position=Vector3(.294,-.205,-.529)
	carrier.rotation_degrees=Vector3(14.,-13.,-4.)
	carrier.scale=Vector3.ONE*.351
	zone.bank.put(carrier,"tray")
	zone.bank.put(carrier,"fold",Vector3(0,.03,.057),-.197)
	zone.bank.put(carrier,"loaf",Vector3(-.033,.087,-.062),.484,Vector3.ONE*.771)
	for food in carrier.get_children():food.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carrier.visible=false

func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP,yaw)

func _feedback(info:Dictionary) -> void:
	say(info.get("message",""),3.193 if info.ok else 2.63)
	if info.ok and info.has("sound"):sound.cue(info.sound)
	if info.ok and info.get("event","") in ["knead","cut","proof","heat","take","serve","flour"]:
		var item=zone.sites.get(info.get("target",""),{})
		if not item.is_empty():
			inspect_until=1.106
			inspect_at=item.position+Vector3.UP*1.05

func say(text:String,seconds:=2.8) -> void:
	notice=text
	notice_time=seconds
	notice_length=seconds

func read_game() -> bool:
	if builder.active:builder.leave()
	var outcome:Dictionary=store.load_best(zone)
	if outcome.ok:
		entry_sight=false
		guide_focus=false
		inspect_until=0.
		survey=false
		feet=outcome.feet
		yaw=outcome.yaw
		pitch=outcome.pitch
		eye_y=feet.y+1.54
		safe_point=feet
		dark_target=zone.darkness
		zone.set_focus(feet)
		_lighting(true)
		_clear_input()
		_update_targets()
		_camera(.016,true)
	say(outcome.message,3.84)
	return outcome.ok

func write_game() -> bool:
	var outcome:Dictionary=store.write(zone,feet,yaw,pitch)
	say(outcome.message,3.247)
	return outcome.ok

func _finish() -> void:
	if not write_game():return
	_safe_close=true
	if not dry_run:get_tree().quit()

func _update_targets() -> void:
	target=zone.candidate(feet,forward())
	goal=zone.goal_from(feet)
	nearby_return=feet.distance_to(Routes.BACK)<3.37
	carrier.visible=zone.recipe.phase in [9,10] and not builder.active and menu==""
	carrier.get_child(2).visible=zone.recipe.phase==9

func _menu(mode:String) -> void:
	menu=mode
	_clear_input()
	hud.hits.clear()
	if not disable_mouse and not use_touch:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if menu.is_empty() else Input.MOUSE_MODE_VISIBLE
	_update_targets()
	hud.queue_redraw()

func interact() -> void:
	if builder.active:
		var result:Dictionary=builder.submit(feet,forward())
		if not result.ok:say(result.message)
		elif not builder.active:say("烤房落成　　转动溪口手碾，接住第一捧粉",3.537)
		_update_targets()
		return
	_update_targets()
	if target.is_empty():
		say(zone.recipe.hint(zone.frame))
		return
	var original:=target
	_signal_token+=1
	var info:Dictionary=zone.use(original.id,feet,"28_local_"+str(_signal_token))
	if not info.ok:
		say(info.message)
		return
	match info.get("event",""):
		"build":
			say(builder.enter(feet,forward(),original.id))
			guide_focus=builder.active and builder.guided
		"save":
			if write_game():_menu("end")
		"turn_back":
			yaw=wrapf(yaw+PI,-PI,PI)
			inspect_until=0
		"read":
			selected_story=original
			_menu("story")
		"rest":
			selected_story=original
			if selected_story.get("body","")=="":selected_story={}
			_menu("rest")
	_update_targets()

func command(action:String) -> void:
	if not _registered:return
	if menu!="":
		match action:
			"layer","map_level":
				if menu=="map":hud.large_map=not hud.large_map
			"back","map","help","interact","continue":_menu("")
			"save":write_game()
			"load":
				if read_game():_menu("")
			"finish":
				if menu in ["end","pause"]:_finish()
			"mute":sound.silence(not sound.muted)
			"detail":
				zone.set_low_detail(not zone.low_detail)
				_lighting(true)
		return
	match action:
		"back":
			if builder.active:builder.leave()
			elif survey:survey=false
			else:_menu("pause")
		"interact":interact()
		"build":
			guide_focus=false
			if builder.active:builder.leave()
			else:say(builder.enter(feet,forward()))
		"save":write_game()
		"load":read_game()
		"map":
			hud.large_map=feet.distance_to(Routes.START)>97.
			_menu("map")
		"help":_menu("help")
		"detail":
			zone.set_low_detail(not zone.low_detail)
			_lighting(true)
			say("轻量档 · 近景减量" if zone.low_detail else "细景档 · 麦浪与织物")
		"night":dark_target=1. if dark_target<.51 else 0.
		"mute":
			sound.silence(not sound.muted)
			say("合上声音" if sound.muted else "听见风和灶火")
		"survey":survey=not survey
		"sprint":running=not running
		"next","prev":
			var offset:=1 if action=="next" else -1
			if builder.active:builder.select(offset)
			else:zoom=clampf(zoom+offset*.496,.785,8.9)
		"rotate":
			if builder.active:builder.rotate()
		"snap":
			if builder.active:builder.mode()
		"guide":
			if builder.active:builder.toggle_guide(feet,forward())
		"layer":
			if builder.active:builder.layer()
		"cycle":
			if builder.active:builder.cycle+=1
		"salvage":
			if builder.active:
				var response:Dictionary=builder.reclaim(feet)
				if not response.ok:say(response.message)
		"far","near":
			if builder.active:builder.adjust(.457 if action=="far" else -.457)
		"hud":fullscreen_hud=not fullscreen_hud

func _look(delta:Vector2) -> void:
	entry_sight=false
	guide_focus=false
	yaw=wrapf(yaw-delta.x,-PI,PI)
	pitch=clampf(pitch-delta.y,-1.,.408)
	inspect_until=0.

func _input(event:InputEvent) -> void:
	if not _registered or not active:return
	if event is InputEventKey:
		if event.echo:return
		use_pad=false
		if event.pressed and fingers.is_empty():use_touch=false
		var k=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if not event.pressed:
			held.erase(k)
			if k==KEY_ALT:close_view=false
			return
		if menu.is_empty():held[k]=true
		if k==KEY_ALT and menu.is_empty():close_view=true
		if builder.active and menu.is_empty() and k>=KEY_1 and k<=KEY_9:
			builder.select((int(builder.index/9)*9+int(k-KEY_1))%28-builder.index)
			return
		var table:={KEY_ESCAPE:"back",KEY_F:"interact",KEY_E:"interact",KEY_SPACE:"interact",KEY_ENTER:"interact",
			KEY_B:"build",KEY_F5:"save",KEY_F9:"load",KEY_M:"map",KEY_H:"help",KEY_N:"night",KEY_L:"detail",
			KEY_K:"mute",KEY_V:"survey",KEY_Q:"prev",KEY_R:"rotate",KEY_TAB:"snap",KEY_G:"guide",KEY_Z:"layer",
			KEY_C:"cycle",KEY_X:"salvage",KEY_BRACKETLEFT:"near",KEY_BRACKETRIGHT:"far",KEY_Y:"finish",
			KEY_T:"next",KEY_F2:"hud"}
		if table.has(k):command(table[k])
	elif event is InputEventMouseMotion and menu=="" and (not use_touch or event.button_mask&MOUSE_BUTTON_MASK_RIGHT):
		if not use_touch or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:_look(event.relative*.00273)
	elif event is InputEventMouseButton:
		if not event.pressed:return
		if menu!="":
			var key0:String=hud.hit(event.position)
			if not key0.is_empty():command(key0)
			return
		use_touch=false
		match event.button_index:
			MOUSE_BUTTON_LEFT:command("interact")
			MOUSE_BUTTON_WHEEL_UP:command("prev")
			MOUSE_BUTTON_WHEEL_DOWN:command("next")
			MOUSE_BUTTON_RIGHT:command("rotate" if builder.active else "survey")
	elif event is InputEventJoypadButton:
		use_pad=true
		if fingers.is_empty():use_touch=false
		if not event.pressed:return
		var actions:={JOY_BUTTON_A:"interact",JOY_BUTTON_B:"back",JOY_BUTTON_X:"build",JOY_BUTTON_Y:"rotate",JOY_BUTTON_BACK:"map",
			JOY_BUTTON_START:"back",JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_LEFT_STICK:"sprint",
			JOY_BUTTON_RIGHT_STICK:"survey",JOY_BUTTON_DPAD_UP:"layer",JOY_BUTTON_DPAD_LEFT:"cycle",JOY_BUTTON_DPAD_RIGHT:"snap",JOY_BUTTON_DPAD_DOWN:"salvage"}
		if menu!="" and event.button_index==JOY_BUTTON_Y:command("finish")
		elif menu in ["pause","end"] and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
			command({JOY_BUTTON_DPAD_LEFT:"save",JOY_BUTTON_DPAD_RIGHT:"load",JOY_BUTTON_DPAD_UP:"detail",JOY_BUTTON_DPAD_DOWN:"mute"}[event.button_index])
		elif actions.has(event.button_index):command(actions[event.button_index])
	elif event is InputEventScreenTouch:
		use_touch=true
		if not event.pressed or event.canceled:
			if fingers.get(event.index,"")=="walk":stick=Vector2.ZERO
			fingers.erase(event.index)
			return
		hud.touch_layout()
		var cmd:String=hud.hit(event.position)
		if cmd!="":
			fingers[event.index]="key"
			command(cmd)
		elif menu=="":
			var view:=get_viewport().get_visible_rect().size
			if event.position.x<view.x*.418 and event.position.y>view.y*.395 and "walk" not in fingers.values():
				stick_origin=event.position
				fingers[event.index]="walk"
			else:fingers[event.index]="look"
	elif event is InputEventScreenDrag:
		if fingers.get(event.index,"")=="walk":stick=((event.position-stick_origin)/72.).limit_length(1.)
		if fingers.get(event.index,"")=="look":_look(event.relative*.0046)

func _clear_input() -> void:
	held.clear()
	fingers.clear()
	pressed_buttons.clear()
	stick=Vector2.ZERO
	velocity=Vector3.ZERO
	running=false
	close_view=false

func _motion(dt:float) -> void:
	var move:=Vector2(float(held.has(KEY_D) or held.has(KEY_RIGHT))-float(held.has(KEY_A) or held.has(KEY_LEFT)),float(held.has(KEY_S) or held.has(KEY_DOWN))-float(held.has(KEY_W) or held.has(KEY_UP)))+stick
	if not Input.get_connected_joypads().is_empty():
		var pad:int=Input.get_connected_joypads()[0]
		var aim:=Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		var axis:=Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		if aim.length()>.188:_look(aim*dt*2.17)
		if axis.length()>.188:move+=axis
	move=move.limit_length(1.)
	var fast:bool=running or held.has(KEY_SHIFT)
	var speed:=2.536 if builder.active or close_view else (7.21 if fast else 4.16)
	var next:=Vector3(move.x,0,move.y).rotated(Vector3.UP,yaw)*speed
	velocity=velocity.move_toward(next,dt*(26. if next.length_squared()>.1 else 37.))
	if velocity.length_squared()>.0001:
		var before:=feet
		feet=zone.walk(feet,velocity*dt)
		travel+=before.distance_to(feet)
		# 开场保留整扇轮的轮廓，走入村巷后视线落回手艺。手动转镜立即接管。
		if entry_sight:
			entry_distance+=before.distance_to(feet)
			pitch=lerpf(.083,-.173,smoothstep(0.,6.1,entry_distance))
			if entry_distance>=6.1:entry_sight=false
		if before.distance_to(feet)>.012:inspect_until=0.
		if travel>(1.59 if fast else 1.14):
			travel=0.
			sound.tread(zone.contact.material_at(feet),fast)
	if not feet.is_finite() or zone.blocked(feet):
		feet=safe_point if not zone.blocked(safe_point) else Routes.START
		velocity=Vector3.ZERO
	else:safe_point=feet
	zone.set_focus(feet)

func indoors() -> bool:
	for roof in zone.village.roofs:
		var local:Vector3=(feet-roof[1]).rotated(Vector3.UP,-roof[2])
		if absf(local.x)<3.86 and absf(local.z)<3.41:return true
	return false

func _camera(dt:float,instant:=false) -> void:
	if guide_focus and builder.active and builder.guided:
		var delta:Vector3=builder.origin-feet
		if delta.length()>.25:
			var turn:=angle_difference(yaw,atan2(-delta.x,-delta.z))
			yaw=wrapf(yaw+clampf(turn,-2.95*dt,2.95*dt),-PI,PI)
			if absf(turn)<.004:guide_focus=false
	eye_y=feet.y+1.54 if instant else lerpf(eye_y,feet.y+1.54,1.-exp(-dt*19.))
	var pivot:=Vector3(feet.x,eye_y,feet.z)
	var side:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var desired:=zoom
	var next_pitch:=pitch
	var aim_yaw:=yaw
	if builder.active:
		desired=5.92
		next_pitch=minf(pitch,-.441)
	if survey or close_view:
		desired=.484
		pivot.y-=.196
	var watching:bool=inspect_until>0. and not survey and not close_view and not builder.active
	if watching:
		var d:=inspect_at-pivot
		var pulse:=smoothstep(0.,.316,1.106-inspect_until)*smoothstep(0.,.366,inspect_until)
		var bias:=clampf(angle_difference(yaw,atan2(-d.x,-d.z)),-.89,.89)
		aim_yaw=yaw+bias*.88*pulse
		next_pitch=lerpf(next_pitch,-.319,pulse*.72)
		desired=lerpf(desired,1.957,pulse)
	var back:=Basis.from_euler(Vector3(next_pitch,aim_yaw,0)).z
	var off:=back*desired+side*(.168 if desired>1. else .039)
	var limit:float=zone.contact.shorten_camera(pivot,off,.204)
	if Engine.is_in_physics_frame() and is_inside_tree():
		cam_probe.transform=Transform3D(Basis.IDENTITY,pivot)
		cam_probe.motion=off
		var hit:=get_world_3d().direct_space_state.cast_motion(cam_probe)
		if hit.size()==2:limit=minf(limit,maxf(0.,off.length()*hit[0]-.026))
	arm=limit if instant or limit<arm else lerpf(arm,limit,1.-exp(-dt*7.3))
	cam.position=pivot+off.normalized()*arm
	cam.rotation=Vector3(next_pitch,aim_yaw,0)
	var lens:=43.49 if close_view or survey else (55.28 if watching else 61.5)
	fov=lerpf(fov,lens,1.-exp(-dt*8.))
	cam.fov=fov
	carrier.position.y=-.205+.007*sin(_time*3.72)

func _physics_process(dt:float) -> void:
	if not _registered or not active:return
	_time+=dt
	if menu=="":
		_motion(dt)
		if builder.active:builder.update(feet,forward(),dt)
		if not is_equal_approx(zone.darkness,dark_target):
			zone.set_night(move_toward(zone.darkness,dark_target,dt*.43))
			_lighting()
		zone.advance(dt)
		inspect_until=maxf(0.,inspect_until-dt)
		_camera(dt)
		_poll-=dt
		if _poll<=0.:
			_update_targets()
			_poll=.076
		var furnace:=Vector3.INF
		if zone.recipe.oven>0:furnace=zone.frame.by_id(zone.recipe.oven).at
		sound.mix_zone(dt,feet,zone.recipe.served>0,furnace,indoors())
	notice_time=maxf(0.,notice_time-dt)
	hud.queue_redraw()

func _notification(what:int) -> void:
	if not _registered:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_input()
		if not dry_run:
			active=false
			_paused_by_focus=menu==""
			if _paused_by_focus:_menu("pause")
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		active=true
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and not dry_run:_finish()

func _exit_tree() -> void:
	_registered=false
	if not disable_mouse and not dry_run:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
