extends Node3D

## 本层独占演示相机、环境、输入、混音和本地档。宿主只需挂载 module.tscn。
const BODY:=preload("res://demo/36_walker.gd")
const GESTURE:=preload("res://demo/36_inputs.gd")
const STORE:=preload("res://demo/36_store.gd")
const AUDIO:=preload("res://demo/36_audio.gd")
const PAPER:=preload("res://demo/36_hud.gd")
@onready var area:=$"36_slatequay"
var avatar:=BODY.new()
var keys:=GESTURE.new()
var files:=STORE.new()
var camera:=Camera3D.new()
var env:=Environment.new()
var keylight:=DirectionalLight3D.new()
var audio:=AUDIO.new()
var hud:=PAPER.new()
var yaw:=0.0
var pitch:=-.237
var desired_distance:=3.18
var current_distance:=2.97
var mode:="play"
var menu_index:=0
var hints:=true
var contrast:=false
var compact:=false
var info:={}
var second:={}
var guide:=PackedVector3Array()
var _guide_dt:=0.0
var _last_night:=-1.0
var _ready36:=false
var test_driver:=false
var camera_test:=false
var rest_saved:=false
var touchzones:={}
var moves_accepted:=0
var _lens_shape:=SphereShape3D.new()
var _near_food:=Marker3D.new()

func _ready() -> void:
	var args:=OS.get_cmdline_user_args()
	test_driver="--probe36" in args or has_meta("_36_isolated")
	var cycle: String=get_meta("_36_cycle","")
	var replay:=test_driver and DisplayServer.get_name()=="headless" and cycle.is_valid_int() and cycle.length()<=22
	add_child(avatar)
	avatar.start(area,area.BASE)
	_build_lighting()
	if replay:
		files.attach(area,"test36_input_cold_"+cycle)
	elif test_driver or "--samples36" in args:
		files.attach(area,STORE.test_name("input"))
	else:
		files.attach(area,"guest" if "--guest" in args else "local")
		# 明确新旅程时跳过恢复，仍保留轮换槽的既有次序。
		if "--new36" in args:files.find_latest()
	area.changed.connect(_event)
	area.journey_ended.connect(_finish)
	_near_food.name="36_近镜实物"
	camera.add_child(_near_food)
	if area.view!=null:
		area.view.follow_hand(_near_food,true)
		avatar.foot.connect(area.view.effects.on_foot)
	add_child(audio)
	audio.install(area,avatar)
	var canvas:=CanvasLayer.new()
	canvas.name="36_随行札记"
	add_child(canvas)
	canvas.add_child(hud)
	hud.install(self)
	get_window().size_changed.connect(_window_metrics)
	_window_metrics()
	if (not test_driver or replay) and not "--new36" in args and not "--samples36" in args:
		reload_local(false)
	if "--low" in args:area.set_low_detail(true)
	_ready36=true
	_update_status(1.)
	_camera(1.)
	if test_driver:set_physics_process(false)
	if "--samples36" in args:
		var sampler=load("res://tests/36_samples.gd").new()
		add_child(sampler)
		sampler.call_deferred("run",self)
	elif DisplayServer.get_name()=="headless" and "--check-entry36" in args:
		call_deferred("_check_entry")

func _check_entry() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var valid: bool=mode=="play" and avatar.global_position==area.BASE and not area.blocked(area.BASE)
	valid=valid and get_viewport().get_camera_3d()==camera and is_physics_processing()
	valid=valid and area.view!=null and area.view.bank.faults.is_empty() and not area.view.groups.is_empty()
	valid=valid and files.folder==STORE.ROOT+"guest/" and files.generation==0 and audio.streams.size()==21
	if valid:
		print("独立试玩入口就绪 ",avatar.global_position,"，相机 ",camera.name,"，访客槽 ",files.folder,
			"，地图路段 ",area.layout.links.size(),"，声源 ",audio.streams.size(),"。仅无窗口。")
	else:print("独立试玩入口失配")
	await audio.drain()
	get_tree().quit(0 if valid else 1)

func accept_actor(actor: Node3D) -> bool:
	var accepted:=avatar.accept_actor(actor)
	if accepted:area.bind_carry_hook(avatar.carry)
	return accepted

func _window_metrics() -> void:
	var win:=get_window()
	if win==null:return
	var extent:=win.size
	compact=extent.y<600 or extent.x<1024
	var desired:=Vector2i(1024,576) if compact else Vector2i(1440,810)
	if extent.x<extent.y and extent.x<800:
		desired=Vector2i(576,576) if extent.x<520 else Vector2i(824,824)
	if win.content_scale_size!=desired:win.content_scale_size=desired
	keys.clear()
	touchzones={}
	hud.queue_redraw()

func _build_lighting() -> void:
	var sky:=WorldEnvironment.new()
	sky.name="36_薄雾"
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("203943")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9bc3c7")
	env.ambient_light_energy=.72
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.0
	env.tonemap_white=4.2
	env.fog_enabled=true
	env.fog_density=.0068
	env.fog_sky_affect=.78
	env.fog_light_color=Color("79969c")
	env.fog_light_energy=.662
	env.glow_enabled=true
	env.glow_intensity=.209
	env.glow_hdr_threshold=1.43
	sky.environment=env
	add_child(sky)
	keylight.name="36_岩隙斜光"
	keylight.light_color=Color("ffdfad")
	keylight.light_energy=1.15
	keylight.rotation_degrees=Vector3(-43,119,0)
	keylight.shadow_enabled=true
	keylight.directional_shadow_max_distance=82.
	keylight.shadow_normal_bias=1.19
	add_child(keylight)
	camera.name="36_随身镜头"
	camera.fov=65
	camera.near=.069
	camera.far=419
	add_child(camera)
	camera.current=true
	_lens_shape.radius=.145

func sync_sun() -> void:
	var t: float=area.night
	env.background_color=Color("496b72").lerp(Color("101f2d"),t)
	env.ambient_light_color=Color("afc9cc").lerp(Color("7796b9"),t)
	env.ambient_light_energy=lerpf(.687,.443,t)
	env.fog_light_color=Color("7b9da4").lerp(Color("293c58"),t)
	env.fog_light_energy=lerpf(.66,.453,t)
	env.fog_density=.0058+.0027*area.rain
	keylight.light_color=Color("ffe0ab").lerp(Color("b4cef3"),t)
	keylight.light_energy=lerpf(1.34,.38,t)
	keylight.shadow_enabled=not area.low_detail
	camera.far=267. if area.low_detail else 419.
	_last_night=t

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_PAUSED]:
		if keys:keys.clear()
		if is_instance_valid(avatar):avatar.velocity=Vector3.ZERO

func _input(event: InputEvent) -> void:
	if not _ready36 or camera_test:return
	var cmd:=keys.parse(event,get_viewport().get_visible_rect().size,mode,touchzones)
	if not cmd.is_empty():
		moves_accepted+=1
		command(cmd)
		get_viewport().set_input_as_handled()

func change_mode(value: String) -> void:
	keys.clear()
	avatar.velocity=Vector3.ZERO
	mode=value
	touchzones={}
	menu_index=0
	if value=="map":hud.open_map()
	hud.queue_redraw()

func options() -> Array:
	if mode=="rest":
		return [["continue","再逛一会儿"],["save","重新保存"],["exit","结束本地旅程"]]
	return [
		["continue","继续行走"],["map","看埠图"],["save","保存脚下位置"],["load","回到上次存档"],
		["return","恢复原路线" if area.return_guide else "引我回埠"],
		["rain","停雨" if area.rain>.01 else "听雨"],["night","点灯 / 换时辰"],
		["quality","恢复近景" if area.low_detail else "轻量显示"],
		["contrast","普通字号" if contrast else "大字与高对比"],
		["mute","恢复声音" if audio.quiet else "静音"],
		["hint","显示路标" if not hints else "隐藏路标"]]

func command(cmd: String) -> void:
	if mode=="map":
		match cmd:
			"in","out":
				hud.zoom_map(1.39 if cmd=="in" else 1./1.39)
			"map","menu","cancel","continue","ok":
				change_mode("play")
			"use","center":
				hud.center_map()
			"close_note":
				hud.note_index=-1
				hud.queue_redraw()
			"look","previous":
				hud.browse_note(1 if cmd=="look" else -1)
			"trail":
				area.next_trail()
				hints=true
				_guide_dt=0
				_update_status(0.)
				hud.frame_trail()
			"return":
				area.return_guide=not area.return_guide
				hints=true
				_guide_dt=0
				_update_status(0.)
				hud.frame_trail()
		return
	if cmd in ["cancel","menu","continue","dismiss"]:
		change_mode("menu" if mode=="play" else "play")
		return
	if mode in ["menu","rest"]:
		var choices:=options()
		if compact and choices.size()>6 and cmd in ["left","right"]:
			var rows:=ceili(choices.size()*.5)
			menu_index=mini(menu_index+rows,choices.size()-1) if menu_index<rows else menu_index-rows
			hud.queue_redraw()
			return
		if cmd=="up" or cmd=="down":
			menu_index=posmod(menu_index+(1 if cmd=="down" else -1),choices.size())
			hud.queue_redraw()
			return
		if cmd=="use" or cmd=="ok":
			cmd=choices[menu_index][0]
		if cmd=="continue":
			change_mode("play")
			return
		if cmd=="exit":
			if rest_saved:
				_ready36=false
				await audio.drain()
				if test_driver:print("已由休息菜单退出，隔离档序号 ",files.generation)
				get_tree().quit()
			else:hud.notify("档案没有保存成功。请先重新保存。")
			return
	match cmd:
		"map":
			change_mode("map")
		"use","ok","look":
			if mode!="play":return
			var event: String=area.interact(avatar.global_position,cmd=="look")
			if not event.is_empty():
				_guide_dt=0
				_update_status(0.0)
		"in","out":
			desired_distance=clampf(desired_distance+(-.41 if cmd=="in" else .41),1.24,5.16)
		"save":
			rest_saved=files.save(avatar.global_position,yaw)
			hud.notify("已存下这一步。" if rest_saved else "未能保存  "+files.last_issue)
		"load":
			reload_local(true)
		"rain":
			area.rain=0.0 if area.rain>.01 else .89
			sync_sun()
			hud.notify("洞雨渐歇，石面会慢慢干。" if area.rain<.01 else "岩缝落雨，走木廊可避开湿阶。")
		"night":
			area.set_night(.57 if area.night<.34 else (1.0 if area.night<.93 else 0.0))
			sync_sun()
		"quality":
			area.set_low_detail(not area.low_detail)
			sync_sun()
			hud.notify("已切换到轻量显示。" if area.low_detail else "已恢复近景。")
		"contrast":
			contrast=not contrast
		"mute":
			audio.toggle()
			hud.notify("岸声、动作和短调已静音。" if audio.quiet else "声音已恢复。")
		"hint":
			hints=not hints
		"return":
			area.return_guide=not area.return_guide
			hints=true
			_guide_dt=0
	hud.queue_redraw()

func reload_local(explicit: bool) -> void:
	var data:=files.load_latest()
	if data.is_empty():
		if explicit or not files.last_issue.is_empty():
			hud.notify("没有可用的本地档。"+files.last_issue)
		return
	keys.clear()
	avatar.place(data.feet)
	yaw=data.heading
	avatar.facing=yaw
	avatar.socket.rotation.y=yaw
	if not files.last_issue.is_empty():hud.notify("已找回完整槽。"+files.last_issue)
	if mode!="play":change_mode("play")
	_guide_dt=0
	sync_sun()
	if _ready36:
		_update_status(0.)
		_camera(1.)
		hud.queue_redraw()

func _finish() -> void:
	rest_saved=files.save(avatar.global_position,yaw)
	change_mode("rest")
	if not rest_saved:hud.notify("保留在埠边，写入未成功。"+files.last_issue)

func _event(kind: String,text: String) -> void:
	if is_instance_valid(hud) and hud.is_inside_tree():
		hud.notify(text,4.91 if kind=="note" else 3.66)
	if kind in ["meal","restore"] and area.view!=null and avatar.rig==null and not camera_test:
		position_carry()
		area.view._carry()
	_guide_dt=0.0

func _camera(delta: float) -> void:
	if camera_test:return
	var eye:=avatar.global_position
	eye.y=avatar.eye_height+1.507
	var basis36:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var offset:=basis36.z*desired_distance+basis36.x*.247
	var world:=get_world_3d().direct_space_state
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=_lens_shape
	probe.collision_mask=3
	probe.transform=Transform3D(Basis.IDENTITY,eye)
	probe.motion=offset
	var cast:=world.cast_motion(probe)
	var limit:=offset.length()
	if not cast.is_empty() and cast[0]<.999:limit=maxf(.099,cast[0]*limit-.081)
	var ray:=world.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+offset,3))
	if not ray.is_empty():limit=minf(limit,maxf(.10,eye.distance_to(ray.position)-.173))
	current_distance=limit if limit<current_distance else lerpf(current_distance,limit,1.-exp(-6.5*delta))
	camera.global_transform=Transform3D(basis36,eye+offset.normalized()*current_distance)
	position_carry()

func position_carry(force_near:=false) -> void:
	# 未接演员时按镜头纵向视角定位筐沿与碗口。竖屏留出左右余量，收臂时成比例缩短物距。
	# 此变换仅用于演示相机下的挂点，宿主手持件始终使用自身的米制尺寸。
	if (force_near or avatar.rig==null) and _near_food.is_inside_tree() and area.stage in [1,3,4]:
		var basket: bool=area.stage==1
		var dim:=get_viewport().get_visible_rect().size
		var depth:=.868
		var half_y:=depth*tan(deg_to_rad(camera.fov)*.5)
		var half_x:=half_y*clampf(dim.x/maxf(dim.y,1.),.30,2.64)
		var actual:=minf(.595 if basket else .922,half_x*(1.021 if basket else 1.767))
		var rim:=Vector3(half_x*.523,-half_y*(.684 if basket else .74),-depth)
		var pace:=clampf(avatar.velocity.length()*.22,0.,1.)
		var phase: float=avatar.stride_phase
		rim+=Vector3(minf(half_x*.024,.018)*cos(phase),.009*sin(phase*2.),0.)*pace
		var orient:=Basis.from_euler(Vector3(.092,.22,-.037+.024*sin(phase)*pace)).scaled(Vector3.ONE*actual)
		var q:=rim-orient*Vector3.UP*(.330 if basket else .116)
		var factor:=clampf((current_distance+.021)/1.1,.254,1.)
		_near_food.transform=Transform3D(orient.scaled(Vector3.ONE*factor),q*factor)

func _update_status(delta: float) -> void:
	if absf(_last_night-area.night)>.001:sync_sun()
	if mode=="play" and not camera_test:area.check_arrival(avatar.global_position)
	_guide_dt-=delta
	if _guide_dt<=0:
		guide=area.guide_line(avatar.global_position)
		_guide_dt=.216 if avatar.velocity.length()>3.96 else .326
	info=area.prompt(avatar.global_position)
	second=area.prompt(avatar.global_position,true) if info.get("action","")!="note" else {}

func step(delta: float) -> void:
	if mode=="play" and not camera_test:
		var look:=keys.turning(delta)
		yaw=wrapf(yaw-look.x,-PI,PI)
		pitch=clampf(pitch-look.y,-1.25,.49)
		var vector:=keys.movement()
		var motion:=Vector3(vector.x,0,vector.y).rotated(Vector3.UP,yaw)
		avatar.advance(motion,keys.running(),delta)
		_camera(delta)
	elif mode=="map":
		hud.drag_map(keys.map_pull-keys.movement()*delta*396.)
		keys.map_pull=Vector2.ZERO
	_update_status(delta)

func _physics_process(delta: float) -> void:
	step(delta)
