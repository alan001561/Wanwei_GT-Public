extends Node3D

# 独立入口的相机、输入和持久化。只调用本区实例，不注册全局输入或自动加载项。
const Archive = preload("32_archive.gd")
const Dial = preload("32_dial.gd")
const Chime = preload("32_chime.gd")
const Chart = preload("../districts/glass_deep/32_lacquer/core/32_chart.gd")
const Keel = preload("../districts/glass_deep/32_lacquer/core/32_keel.gd")
const WALK_RATE := 4.25
const RUN_RATE := 7.35
const VIEW_MASK := 1 | 2
const KEY_ACTIONS := {
	KEY_E:"use", KEY_Q:"change", KEY_R:"tow", KEY_F5:"save", KEY_F9:"load",
	KEY_L:"detail", KEY_N:"night", KEY_M:"mute", KEY_ESCAPE:"menu",
	KEY_TAB:"guide", KEY_ENTER:"confirm", KEY_F:"face"
}
const PAD_ACTIONS := {
	JOY_BUTTON_A:"use", JOY_BUTTON_X:"change", JOY_BUTTON_Y:"face",
	JOY_BUTTON_START:"menu", JOY_BUTTON_DPAD_UP:"guide", JOY_BUTTON_DPAD_RIGHT:"save",
	JOY_BUTTON_DPAD_LEFT:"load", JOY_BUTTON_DPAD_DOWN:"tow"
}

@onready var site = get_node("32_lacquer")
var check_mode := false
var archive
var dial
var chime
var camera: Camera3D
var env: Environment
var key_light: DirectionalLight3D
var reflection: SubViewport
var mirrored: Camera3D
var ready_for_input := false
var paused := false
var ended := false
var guide := true
var resumed := false
var focused := true
var toast := ""
var toast_left := 0.
var daylight := .20
var heading := 0.
var pitch := .125
var distance := 5.35
var eye_distance := 5.35
var look_wait := 0.
var speed_xy := Vector2.ZERO
var strides := 0.
var held := {}
var pad_buttons := {}
var pad_axes := {}
var pointer_drag := false
var gestures := {}
var touch_stick := Vector2.ZERO
var touch_brake := false
var using_pad := false
var pending_load := 0.
var session_dirty := false
var ui_cooldown := 0.
var last_action := ""
var last_rev := -1
var error_reason := ""

func _ready() -> void:
	check_mode = check_mode or "--32-check" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless"
	if not site or not site.get("active"):
		push_error("32 · 玄漆舟坞未装载，无法进入试玩")
		if check_mode:
			get_tree().quit(1)
		return
	archive=Archive.new(check_mode)
	_build_view()
	var layer:=CanvasLayer.new()
	layer.name="32_独立行记"
	add_child(layer)
	dial=Dial.new()
	dial.name="32_舟坞指引"
	dial.setup(site.lettering)
	layer.add_child(dial)
	dial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chime=Chime.new()
	chime.name="32_独立听景"
	add_child(chime)
	chime.prepare()
	site.feedback.connect(_on_feedback)
	Input.joy_connection_changed.connect(_joy_changed)
	_set_light(.2)
	site.set_focus(Chart.ORIGIN)
	place_camera(0.,false)
	if not check_mode:
		resume_on_start()
	ready_for_input=true
	refresh_hud()
	if check_mode:
		print("32 入口就绪 · ",scene_file_path," · 隔离检查 · ",site.get_node("Spawn").position)

func resume_on_start() -> void:
	resumed=restore_saved(false)
	if not resumed and not _only_missing():
		say("旧记录未通过核对，未覆盖。可先自由走访。",6.)
	if not resumed and toast=="":
		say("从左前方的桐木栈起手，或随意沿铜灯走走。",5.2)

func _build_view() -> void:
	camera=Camera3D.new()
	camera.name="32_独立跟随"
	camera.near=.075
	camera.far=328.
	camera.fov=64.
	add_child(camera)
	camera.current=true
	var world:=WorldEnvironment.new()
	world.name="32_洞内空气"
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("172b32")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b8d3e0")
	env.fog_enabled=true
	env.fog_density=.007
	env.fog_light_color=Color("528287")
	env.fog_sky_affect=0.
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.12
	world.environment=env
	add_child(world)
	key_light=DirectionalLight3D.new()
	key_light.name="32_天井漫光"
	key_light.rotation_degrees=Vector3(-52.,-33.,-9.)
	key_light.light_color=Color("ffe1b8")
	# 顶部封岩，主光模拟井口漫射。舟坞局部灯仍由模块随焦点选择。
	key_light.shadow_enabled=false
	add_child(key_light)
	if not check_mode:
		prepare_reflection()

func prepare_reflection() -> void:
	if reflection!=null:
		return
	reflection=SubViewport.new()
	reflection.name="32_倒影片"
	reflection.size=Vector2i(480,270)
	reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	reflection.gui_disable_input=true
	reflection.world_3d=get_world_3d()
	add_child(reflection)
	mirrored=Camera3D.new()
	mirrored.name="32_镜下相机"
	mirrored.fov=camera.fov
	mirrored.cull_mask=camera.cull_mask & ~(1<<16)
	mirrored.near=.09
	mirrored.far=158.
	reflection.add_child(mirrored)
	mirrored.current=true
	site.set_canal_reflection(reflection.get_texture())

func _set_light(value: float) -> void:
	daylight=clampf(value,0.,1.)
	site.set_night(daylight)
	key_light.light_energy=lerpf(1.27,.365,daylight)
	env.ambient_light_energy=lerpf(.94,.57,daylight)
	env.fog_light_energy=lerpf(.78,.265,daylight)
	env.background_color=Color("223940").lerp(Color("08191f"),daylight)

func _update_mirror() -> void:
	if reflection==null:
		return
	var p: Vector3=site.journey.pos
	var active: bool=not check_mode and not site.is_low and absf(p.x)<58. and p.z> -174. and p.z<24. and not paused
	reflection.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	site.water.set_shader_parameter("reflecting",active)
	if not active:
		return
	var extent:=get_viewport().get_visible_rect().size
	var desired:=Vector2i(480,clampi(roundi(480.*extent.y/maxf(1.,extent.x)),144,480))
	if reflection.size!=desired:
		reflection.size=desired
	var origin:=camera.global_position
	origin.y=2.*(Chart.ORIGIN.y+Chart.WATER)-origin.y
	var forward: Vector3=-camera.global_basis.z
	forward.y=-forward.y
	mirrored.global_position=origin
	mirrored.look_at(origin+forward,Vector3.UP)

func forward_axis() -> Vector3:
	return Vector3(sin(heading),0.,-cos(heading))

func _near_roof(p: Vector3) -> bool:
	return site.journey.aboard() and absf(p.z-Chart.BRIDGE)<10.8

func place_camera(dt: float,probe:=true) -> void:
	var at: Vector3=site.journey.pos
	var boating: bool=site.journey.aboard()
	var forward:=forward_axis()
	var side:=forward.cross(Vector3.UP)
	var focus:=Chart.ORIGIN+at+Vector3.UP*(1.14 if boating else 1.51)
	var length:=distance+(2.38 if boating else 0.)
	var elevation:=pitch+(.167 if boating else 0.)
	var shoulder:=.39 if not boating else .71
	var boom:=-forward*length*cos(elevation)+Vector3.UP*length*sin(elevation)+side*shoulder
	if _near_roof(at):
		var clearance:=smoothstep(4.3,10.8,absf(at.z-Chart.BRIDGE))
		var max_y:=Chart.ORIGIN.y+Chart.SOFFIT-.33-focus.y
		boom.y=minf(boom.y,lerpf(max_y,6.,clearance))
		boom*=lerpf(.67,1.,clearance)
	var aim:=boom.normalized()
	var reach:=boom.length()
	if probe:
		# 五射线保护相机近裁面，变窄时立即收近，离开门框后缓慢放远。
		var space:=get_world_3d().direct_space_state
		for offset: Vector3 in [Vector3.ZERO,side*.17,-side*.17,Vector3.UP*.138,Vector3.DOWN*.138]:
			var start:=focus+offset
			var ray:=PhysicsRayQueryParameters3D.create(start,start+aim*reach,VIEW_MASK)
			ray.hit_back_faces=true
			var hit:=space.intersect_ray(ray)
			if not hit.is_empty():
				reach=maxf(.085,minf(reach,start.distance_to(hit.position)-.175))
	eye_distance=minf(reach,lerpf(eye_distance,reach,1.-exp(-6.4*dt))) if dt>0. else reach
	camera.global_position=focus+aim*eye_distance
	camera.look_at(focus+forward*(.87 if boating else .19),Vector3.UP)
	_update_mirror()

func _physics_process(dt: float) -> void:
	if not ready_for_input or not focused or paused or ended:
		return
	simulate(minf(dt,.068))
	place_camera(dt)

func simulate(dt: float) -> void:
	var left:=float(held.has(KEY_A) or held.has(KEY_LEFT))
	var right:=float(held.has(KEY_D) or held.has(KEY_RIGHT))
	var up:=float(held.has(KEY_W) or held.has(KEY_UP))
	var down:=float(held.has(KEY_S) or held.has(KEY_DOWN))
	var move:=(Vector2(right-left,up-down)+_stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)+touch_stick).limit_length(1.)
	var look:=_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
	if look.length()>.01:
		turn_view(Vector2(look.x,-look.y)*dt*740.)
	look_wait=maxf(0.,look_wait-dt)
	var j=site.journey
	j.saved_time+=dt
	var before: Vector3=j.pos
	if j.aboard():
		var brake:=held.has(KEY_SPACE) or pad_buttons.has(JOY_BUTTON_B) or touch_brake
		site.pilot(dt,move.y,move.x,brake)
		if look_wait<=0. and not pointer_drag:
			heading=lerp_angle(heading,j.boat.yaw,1.-exp(-dt*4.9))
		chime.flow(absf(j.boat.speed)/8.)
	else:
		var fast:=held.has(KEY_SHIFT) or pad_buttons.has(JOY_BUTTON_LEFT_SHOULDER)
		speed_xy=speed_xy.move_toward(move*(RUN_RATE if fast else WALK_RATE),dt*(18. if move.length()>.01 else 23.))
		var f:=forward_axis()
		var direction:=f*speed_xy.y+f.cross(Vector3.UP)*speed_xy.x
		site.move_local(direction.normalized(),dt,speed_xy.length())
		strides+=before.distance_to(j.pos)
		if strides>(1.42 if fast else 1.11):
			strides=0.
			chime.step(absf(j.pos.z-Chart.BRIDGE)<3.2 and j.pos.y>0.)
		chime.flow(0.)
	if before.distance_squared_to(j.pos)>.000001:
		session_dirty=true

func _stick(x: int,y: int) -> Vector2:
	var stick:=Vector2(pad_axes.get(x,0.),-pad_axes.get(y,0.))
	if stick.length()<.20:
		return Vector2.ZERO
	return stick.normalized()*minf(1.,(stick.length()-.20)/.80)

func turn_view(delta: Vector2) -> void:
	heading=wrapf(heading+delta.x*.0041,-PI,PI)
	pitch=clampf(pitch+delta.y*.0038,-.22,.79)
	look_wait=2.3

func clear_input() -> void:
	held.clear()
	pad_buttons.clear()
	pad_axes.clear()
	gestures.clear()
	touch_stick=Vector2.ZERO
	pointer_drag=false
	touch_brake=false
	speed_xy=Vector2.ZERO
	look_wait=0.
	if dial:
		dial.stick=Vector2.ZERO
		dial.stick_origin=Vector2.ZERO

func _joy_changed(_id: int,connected: bool) -> void:
	if not connected:
		using_pad=false
		clear_input()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused=false
		clear_input()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focused=true

func _input(event: InputEvent) -> void:
	if not ready_for_input or not focused:
		return
	if event is InputEventKey:
		var key: int=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if event.echo:
			return
		using_pad=false
		if event.pressed:
			if held.has(key):
				return
			held[key]=true
			if KEY_ACTIONS.has(key):
				command(KEY_ACTIONS[key])
		else:
			held.erase(key)
	elif event is InputEventJoypadMotion:
		pad_axes[event.axis]=event.axis_value
		if absf(event.axis_value)>.25:
			using_pad=true
	elif event is InputEventJoypadButton:
		using_pad=true
		if event.pressed:
			if pad_buttons.has(event.button_index):
				return
			pad_buttons[event.button_index]=true
			if PAD_ACTIONS.has(event.button_index):
				command(PAD_ACTIONS[event.button_index])
			elif (paused or ended) and event.button_index==JOY_BUTTON_B:
				command("menu")
		else:
			pad_buttons.erase(event.button_index)
	elif event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			return
		using_pad=false
		if event.button_index==MOUSE_BUTTON_RIGHT:
			pointer_drag=event.pressed and not paused and not ended
		elif event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			var action: String=dial.button_at(event.position)
			if action!="":
				command(action)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance=clampf(distance+(-.52 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .52),1.45,8.)
	elif event is InputEventMouseMotion and pointer_drag:
		turn_view(event.relative)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch(event)

func _touch(event: InputEvent) -> void:
	dial.touch=true
	using_pad=false
	var id: int=event.index
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			var old: Array=gestures.get(id,[""])
			if old[0]=="move":
				touch_stick=Vector2.ZERO
				dial.stick=touch_stick
				dial.stick_origin=Vector2.ZERO
			if old[0]=="brake":
				touch_brake=false
			gestures.erase(id)
			return
		var cmd: String=dial.button_at(event.position)
		if cmd=="brake":
			touch_brake=true
			gestures[id]=["brake",event.position]
		elif cmd!="":
			command(cmd)
		elif not paused and not ended:
			var action: String="move" if event.position.x<dial.size.x*.43 else "look"
			for other in gestures.values():
				if other[0]==action:
					return
			gestures[id]=[action,event.position]
			if action=="move":
				dial.stick_origin=event.position
	elif gestures.has(id):
		var data: Array=gestures[id]
		if data[0]=="move":
			touch_stick=((event.position-data[1]) as Vector2).limit_length(82.)/82.
			dial.stick=touch_stick
			touch_stick.y=-touch_stick.y
		elif data[0]=="look":
			turn_view(event.relative)

func _only_missing() -> bool:
	for detail in archive.diagnostics:
		if "缺档" not in detail:
			return false
	return true

func save_local() -> bool:
	var ok: bool=archive.store(site.journey,site.walk)
	if ok:
		session_dirty=false
		error_reason=""
		say("归灯已记下第 %d 次留档。"%archive.generation,2.8)
		chime.cue("confirm")
	else:
		error_reason="、".join(archive.diagnostics)
		say("未能写入归灯，仍在原地。"+error_reason,6.)
	return ok

func restore_saved(announce:=true) -> bool:
	var found: Dictionary=archive.latest(site.journey,site.walk)
	if found.is_empty():
		if announce:
			say("尚无归灯记录。" if _only_missing() else "记录损坏，本次进度已保留。",3.)
		return false
	site.restore(found.data)
	error_reason=site.error_report
	if error_reason!="":
		say("本次进度已保留。"+error_reason,5.)
		return false
	site.journey.seen_end=false
	ended=false
	paused=false
	clear_input()
	heading=site.journey.boat.yaw if site.journey.aboard() else 0.
	site.work.pulse=0.
	site.work.effect.visible=false
	site.work.update(0.)
	place_camera(0.,false)
	session_dirty=false
	pending_load=0.
	var prefix:="从归灯返回。" if _only_missing() else "发现不完整记录，已回到可用的一格。"
	say(prefix+"　已运回香木 %d 捆。"%site.journey.delivery,4.)
	chime.cue("soft")
	refresh_hud()
	return true

func _perform(alternate: bool,override_id: String="") -> bool:
	var j=site.journey
	var key: String=j.nearest(j.pos) if override_id=="" else override_id
	if key=="":
		say("靠近案台、铜灯或船桩即可动手。",2.)
		return false
	if alternate and j.prompt(key)[1]=="":
		return false
	var before: bool=j.aboard()
	var old_rev: int=j.revision
	var old_end: bool=j.seen_end
	var ok: bool=site.interact(key,alternate,old_rev)
	if not ok:
		return false
	session_dirty=true
	if key=="end":
		if not save_local():
			j.seen_end=old_end
			return false
		if not alternate:
			ended=true
			paused=false
			clear_input()
			chime.flow(0.)
	elif before!=j.aboard():
		clear_input()
		heading=j.boat.yaw if j.aboard() else (0. if j.boat.moored==1 else PI)
		pitch=.13
		place_camera(0.,false)
	return true

func command(action: String) -> bool:
	if not ready_for_input or action=="":
		return false
	if ended:
		if action in ["menu","confirm","use","resume"]:
			ended=false
			site.journey.seen_end=false
			clear_input()
			say("灯还亮着，随时可以再出发。",2.5)
		elif action=="quit":
			get_tree().quit()
		else:
			return false
		refresh_hud()
		return true
	if action=="menu" or action=="resume":
		paused=not paused if action=="menu" else false
		clear_input()
		if paused:
			chime.flow(0.)
		refresh_hud()
		return true
	if action=="quit" and paused:
		if not session_dirty or save_local():
			get_tree().quit()
			return true
		return false
	if action=="confirm":
		action="resume" if paused else "use"
		if paused:
			return command("resume")
	if paused and action not in ["load","save","mute","detail","night","guide"]:
		return false
	if action!="load":
		pending_load=0.
	var ok:=true
	match action:
		"use","change","tow":
			if last_action==action and ui_cooldown>0. and last_rev==site.journey.revision:
				return false
			ok=_perform(action=="change","tow" if action=="tow" else "")
			last_action=action
			last_rev=site.journey.revision
			ui_cooldown=.18
		"save":
			ok=save_local()
		"load":
			if session_dirty and pending_load<=0.:
				pending_load=3.5
				say("有未保存的进度。再按一次读档，回到上次记录。",3.5)
				ok=false
			else:
				pending_load=0.
				ok=restore_saved()
		"face":
			var target:=_destination()
			var delta: Vector3=target-site.journey.pos
			if site.journey.aboard():
				heading=site.journey.boat.yaw
			elif Vector2(delta.x,delta.z).length()>.24:
				heading=atan2(delta.x,-delta.z)
			pitch=.13
			look_wait=0.
		"guide":
			guide=not guide
		"detail":
			site.set_low_detail(not site.is_low)
			say("精简近景" if site.is_low else "完整近景",1.8)
		"night":
			_set_light(.94 if daylight<.5 else .12)
			say("入夜 · 留灯" if daylight>.5 else "晨光 · 开坞",1.8)
		"mute":
			chime.silence(not chime.muted)
			say("已静音" if chime.muted else "恢复声音",2.)
		_:
			ok=false
	refresh_hud()
	return ok

func _on_feedback(message: String,cue: String,_revision: int) -> void:
	say(message,clampf(.92+message.length()*.105,2.7,7.))
	chime.cue(cue)

func say(message: String,seconds: float) -> void:
	toast=message
	toast_left=seconds
	if dial:
		dial.bounce=.23

func _destination() -> Vector3:
	var j=site.journey
	var key: String=j.next_stop()
	if j.aboard():
		var port: Vector2=Chart.WHARF if key=="north" else Chart.HOME
		return Vector3(port.x,Chart.WATER,port.y)
	return j.locations[key][0]

func _process(dt: float) -> void:
	if not ready_for_input:
		return
	toast_left=maxf(0.,toast_left-dt)
	pending_load=maxf(0.,pending_load-dt)
	ui_cooldown=maxf(0.,ui_cooldown-dt)
	dial.bounce=maxf(0.,dial.bounce-dt)
	dial.elapsed+=dt
	if dial.elapsed>.065 or dial.bounce>0.:
		dial.elapsed=0.
		refresh_hud()

func refresh_hud() -> void:
	if not dial:
		return
	var j=site.journey
	var k=j.boat
	var name_here: String=j.nearest(j.pos)
	var current: Array=j.prompt(name_here)
	var objective: String=j.next_stop()
	var dest:=_destination()
	var delta: Vector3=dest-j.pos
	var horizontal:=Vector2(delta.x,delta.z)
	var angle:=wrapf(atan2(horizontal.x,-horizontal.y)-heading,-PI,PI)
	var here: String=j.locations[name_here][1] if j.locations.has(name_here) else ""
	var lead: String=j.invitation()
	var next_place: String=j.locations[objective][1]
	if name_here=="aboard":
		here=Keel.TYPES[j.index][0]
		if absf(k.pos.y-Chart.BRIDGE)<12.8:
			lead="低梁 · 已收帆，沿桥心通过"
		elif horizontal.length()<12.:
			lead="慢桨靠桩，刹停后系缆"
	elif name_here.begins_with("D"):
		lead="尽头已到，循地上铜榫尖端返程"
	var summary: String="%s　香木 %d 捆　同席 %d 次"%[Keel.TYPES[j.index][0],j.delivery,j.meals]
	if j.aboard():
		summary="%.1f 米/秒　吃水 %.2f 米　木 %d/%d　舟况 %d"%[absf(k.speed),k.draft(),k.cargo,k.capacity(),k.health]
	dial.model={
		"lead":lead,"dest":next_place,"range":horizontal.length(),"angle":angle,
		"here":here,"use":current[0],"change":current[1],"summary":summary,
		"notice":toast if toast_left>0. else "","guide":guide,"night":daylight>.5,
		"low":site.is_low,"silent":chime.muted,"pad":using_pad,"afloat":j.aboard(),
		"paused":paused,"ended":ended,"resume":resumed,"saved":archive.generation,
		"load_again":pending_load>0.,"count":j.voyages
	}
	dial.queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(site) and reflection!=null:
		site.set_canal_reflection(null)
