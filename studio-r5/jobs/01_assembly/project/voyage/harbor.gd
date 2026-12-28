extends Node3D

const Soundings = preload("res://voyage/soundings.gd")
const Pilot = preload("res://voyage/pilot.gd")
const Navigation = preload("res://voyage/navigation.gd")
const Logbook = preload("res://voyage/logbook.gd")
const SPAWN := Vector3(-66, 2.4, 64)
const DOCK := Vector3(-94, 1.25, 64)
const INN := Vector3(-18, 2.8, 41.2)
const MOORING := Vector3(-120, 0, 64)
const PORTS := ["灯穗港","青瓷汀","云笋岫","凝酪峡","赤釉环","鲸鸣石门","星盐渊","莲糖湾","桂蜜台"]
const LOOK := [
	Vector3(-25,5,53), Vector3(-10239,5.5,-101), Vector3(-9541,38,-10300),
	Vector3(18,24,-9789), Vector3(10582,19.15,-10599.7), Vector3(10234,21,496),
	Vector3(9482,6.7,10182), Vector3(-482,3.5,10030), Vector3(-10228,9,10486)
]
const VIEWS := [
	Vector3(-91,30,84), Vector3(-10246,3.26,-124.5), Vector3(-9562,44,-10281),
	Vector3(-36,21,-9649), Vector3(10587,20.5,-10581), Vector3(10214,11,371),
	Vector3(9451,6.2,10158), Vector3(-534,24,10073), Vector3(-10368,43,10578)
]
const SKIES := ["clear_day","sunset","night_sailing","dawn_fog","local_shower"]
const SKY_CN := ["晴昼","薄暮","夜航","晨雾","阵雨"]
const LIGHT := [0.0,0.4,1.0,0.12,0.22]
const TASKS := ["到栈桥接过今日海鲜","把海鲜送到潮汤客栈","回渡口，为归船点灯","归灯宴已开席"]
const SAVE := "user://voyage_v2.cfg"
enum {WALK, SAIL, VIEW}
@onready var island = $Island
@onready var eye: Camera3D = $Eye
@onready var chart = $Overlay/Chart
@onready var score = $Score
var sea: Node
var sky: Node
var rooms: Node
var mode := WALK
var pos := SPAWN
var speed := Vector3.ZERO
var yaw := PI/2
var pitch := -0.08
var target_yaw := PI/2
var target_pitch := -0.08
var cruise := 0.0
var site := 0
var phase := 0
var weather := 0
var low := false
var running_time := 0.0
var step_distance := 0.0
var seen := 1
var meals := 0
var save_path := SAVE
var store: Node3D
var lamp: OmniLight3D
var weather_tween: Tween
var traveling := false
var _last_focus := Vector3.INF
var walking_y := SPAWN.y
var automated := false
var depth_cell := Vector2i(-2,-2)
var depth_cache := {}
var soundings := Soundings.new()
var pilot := Pilot.new()
var warning_time := -10.0
var logbook := 0
var gate_marks := 0
var guided := false
var course := PackedVector3Array()
var course_index := 0
var course_id := 0
var inbound := false
var passage_speed := 1
var harbor_departure := false
var trips: Array
var interact_after := 0.0

func _ready() -> void:
	automated = OS.get_cmdline_user_args().has("--capture") or get_tree().current_scene != self
	var isolated: String = get_tree().get_meta("voyage_test_save","")
	if isolated.begins_with("user://journey_test_") and isolated.ends_with(".cfg") and isolated.get_file()==isolated.trim_prefix("user://"):
		save_path=isolated
	sea = island.get_module_by_id("13")
	trips=sea.route_manifest().excursions
	sky = island.get_module_by_id("14")
	rooms = island.get_module_by_id("04")
	soundings.load_chart()
	sea.ocean_surface.bind_soundings(soundings)
	pilot.bind_chart(island,soundings)
	$World.environment = Environment.new()
	var canopy := ProceduralSkyMaterial.new()
	canopy.sun_angle_max = 8.0
	canopy.sun_curve = 0.08
	canopy.sky_curve = .31
	$World.environment.sky = Sky.new()
	$World.environment.sky.sky_material = canopy
	$World.environment.background_mode = Environment.BG_SKY
	$World.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	sky.call("bind_environment" if sky.has_method("bind_environment") else "inject", $World, $Sun)
	sea.set_boat_pose(MOORING, PI/2, 0.0)
	_update_depth()
	_setup_feast()
	chart.scene = self
	if not soundings.active:
		chart.flash(soundings.chart_error)
	if save_path==SAVE and not automated and (FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path+".bak")):
		restore()
	_apply_sky(weather)
	_update_camera(1.0)
	if OS.get_cmdline_user_args().has("--capture"):
		_capture.call_deferred()

func _setup_feast() -> void:
	store = preload("res://voyage/art/feast.glb").instantiate()
	add_child(store)
	store.position = Vector3(-22.9,2.8,43.5)
	var ground: float = island.floor_height(store.position)
	if is_finite(ground) and absf(ground-store.position.y)<.7:
		store.position.y = ground
	store.rotation.y = 0.29
	for part in store.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("Cedar"):
			var wood := StandardMaterial3D.new()
			wood.albedo_texture = preload("res://voyage/art/Diffuse.jpg")
			wood.normal_enabled = true
			wood.normal_texture = preload("res://voyage/art/nor_gl.jpg")
			wood.normal_scale = 0.48
			wood.roughness_texture = preload("res://voyage/art/Rough.jpg")
			wood.uv1_triplanar = true
			wood.uv1_scale = Vector3.ONE * 0.85
			part.material_override = wood
	lamp = OmniLight3D.new()
	lamp.light_color = Color("ffb35a")
	lamp.omni_range = 5.4
	store.add_child(lamp)
	lamp.position = Vector3(0,1.75,0.78)
	var steam := CPUParticles3D.new()
	steam.amount = 20
	steam.lifetime = 0.4
	steam.gravity = Vector3(.12,.48,0)
	steam.direction = Vector3.UP
	steam.initial_velocity_min = .6
	steam.initial_velocity_max = 1.3
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	steam.emission_box_extents = Vector3(.69,.02,.06)
	steam.scale_amount_min = .02
	steam.scale_amount_max = .07
	steam.color_ramp = Gradient.new()
	steam.color_ramp.colors = PackedColorArray([Color(1,.89,.73,.42), Color(1,1,1,0)])
	steam.mesh = SphereMesh.new()
	steam.mesh.radial_segments = 8
	steam.mesh.rings = 3
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.vertex_color_use_as_albedo = true
	steam.mesh.material = mist
	store.add_child(steam)
	steam.position = Vector3(0,1.34,0)

func _unhandled_input(e: InputEvent) -> void:
	if traveling:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		target_yaw -= e.relative.x*.003
		target_pitch = clampf(target_pitch - e.relative.y*.0026, -1.38, 1.25)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode >= KEY_1 and e.keycode <= KEY_9:
		_travel(view.bind(e.keycode-KEY_1))
		return
	match e.keycode:
		KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			chart.help = false
		KEY_TAB:
			chart.help = not chart.help
			score.cue()
		KEY_H: chart.hidden_hud = not chart.hidden_hud
		KEY_N: change_sky((weather+1)%SKIES.size())
		KEY_L:
			low = not low
			island.set_low_detail(low)
			chart.flash("轻量画质" if low else "精细画质")
		KEY_E:
			if running_time>=interact_after:
				interact()
		KEY_T:
			if mode==SAIL:
				if guided:
					guided=false
					chart.flash("接回船舵")
				else:
					start_pilot()
		KEY_G:
			if mode==SAIL and not guided and pos.distance_to(MOORING)<=34:
				select_trip(posmod(course_id+(-1 if e.shift_pressed else 1),trips.size()))
			else:
				chart.flash("请在港内停船后择线")
		KEY_K:
			if mode==SAIL and guided:
				passage_speed = {1:6,6:24,24:1}[passage_speed]
				chart.flash("航时 ×%d"%passage_speed)
		KEY_F:
			if mode == SAIL and pos.distance_to(MOORING)<34.0:
				_travel(disembark)
			elif mode == WALK and pos.distance_to(DOCK)<9.0:
				_travel(board)
			else:
				chart.flash("靠近栈桥再上下船")
		KEY_R: _travel(home)
		KEY_F5:
			var ready := soundings.load_chart()
			sea.ocean_surface.bind_soundings(soundings)
			depth_cache.clear()
			depth_cell = Vector2i(-2,-2)
			_update_depth()
			chart.flash("海图已重载" if ready and soundings.failures.is_empty() else "海图不完整 · 可按 R 安全回港")
		KEY_F6: chart.flash("航记已保存" if save_game() else "此处无法保存")
		KEY_F9: _travel(restore)

func _travel(action: Callable) -> void:
	traveling = true
	score.cue()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(chart,"veil",1.0,.19)
	tween.tween_callback(action)
	tween.tween_callback(func(): _update_camera(1.0))
	tween.tween_property(chart,"veil",0.0,.36)
	tween.tween_callback(func(): traveling=false)

func _place(p: Vector3, kind: int, angle: float, tilt: float) -> void:
	mode = kind
	guided = false
	course.clear()
	course_index=0
	inbound=false
	passage_speed=1
	harbor_departure=false
	speed = Vector3.ZERO
	cruise = 0.0
	pos = p
	walking_y = p.y
	target_yaw = angle
	target_pitch = tilt
	yaw = angle
	pitch = tilt
	chart.help = false
	island.set_focus(pos)
	_update_depth()
	_last_focus = pos
	if mode != SAIL:
		sea.set_boat_pose(MOORING, PI/2, 0.0)

func view(index: int) -> void:
	site = index
	seen |= 1 << site
	var direction: Vector3 = (LOOK[site] - VIEWS[site]).normalized()
	_place(VIEWS[site], VIEW, atan2(-direction.x,-direction.z), asin(direction.y))
	chart.flash(PORTS[site])

func home() -> void:
	site = 0
	_place(SPAWN, WALK, -1.21 if phase == 1 else PI/2, -.08)
	chart.flash("灯穗港 · 归航道")

func board() -> void:
	if not pilot.clear(MOORING,PI/2):
		chart.flash(pilot.reason)
		return
	_place(MOORING, SAIL, PI/2, -.24)
	harbor_departure=true
	sea.set_boat_pose(pos, yaw, 0.0)
	chart.flash("离岸 · 西进港航道")

func disembark() -> void:
	_place(DOCK, WALK, -PI/2, -.08)
	chart.flash("系船 · 灯穗港")

func goal() -> Vector3:
	return INN if phase == 1 else DOCK

func interact() -> void:
	if mode == VIEW:
		var point := landing(pos,false)
		if not point.is_finite() and site==5 and pos.distance_to(VIEWS[5])<4.0:
			point=landing(Vector3(10183,1.5,446))
		if point.is_finite():
			_place(point, WALK, yaw, -.08)
			chart.flash("已落地 · "+PORTS[site])
		else:
			chart.flash("脚下无可行走地面")
		return
	if mode==SAIL and harbor_departure and not inbound and course.size()>1 and course_index>=course.size() and pos.distance_to(course[-1])<24:
		logbook |= 1<<course_id
		seen |= 1<<int(trips[course_id].port)
		chart.flash(trips[course_id].stamp+" · 航印入册",true)
		if not save_game():
			chart.flash("已记录航印 · 航记写入失败，按 F6 重试")
		return
	if mode != WALK:
		chart.flash("靠近渡口后按 F 靠岸")
		return
	if pos.distance_to(goal()) < 4.2:
		interact_after=running_time+.44
		phase = (phase+1)%4
		if phase == 3:
			meals += 1
		change_sky([0,1,2,2][phase],false)
		chart.flash(["又一日启航","鲜鱼入篓 · 回客栈","热汤出锅 · 归船将至","灯火长明 · 归灯宴开席"][phase],true)
		var toward := goal()-pos
		target_yaw = atan2(-toward.x,-toward.z) if phase in [1,2] else PI/2
		if not save_game():
			chart.flash("任务已推进 · 航记写入失败，按 F6 重试")
	elif rooms.has_method("interact_nearest") and rooms.interact_nearest(pos):
		chart.flash("门扇已转动")
	else:
		chart.flash("再靠近一点")

func change_sky(index: int, notify := true) -> void:
	if weather_tween:
		weather_tween.kill()
	weather = index
	if notify:
		chart.flash(SKY_CN[index])
	weather_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	weather_tween.tween_property(chart,"mist",.84,.32)
	weather_tween.tween_callback(_apply_sky.bind(index))
	weather_tween.tween_property(chart,"mist",0.0,.55)

func _apply_sky(index: int) -> void:
	weather = index
	sky.set_preset(SKIES[index])
	island.get_module_by_id("03").rain(index==4)
	island.set_night(LIGHT[index])
	if sea.has_method("set_weather"):
		sea.set_weather(Vector2(.4,.8),Vector2(.14,.01),Color("176776"),$World.environment.sky.sky_material.sky_horizon_color)
	lamp.light_energy = 1.0 + LIGHT[index]*2.5
	$World.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	$Sun.directional_shadow_max_distance = 185.0 if mode != VIEW else 650.0

func _physics_process(dt: float) -> void:
	if automated or traveling:
		return
	var input := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))).limit_length()
	if mode != SAIL:
		target_yaw += (float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT))) * dt*2
		target_pitch = clampf(target_pitch+(float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN)))*dt,-1.38,1.25)
	if mode == VIEW:
		var rise := float(Input.is_key_pressed(KEY_SPACE))-float(Input.is_key_pressed(KEY_CTRL))
		speed = speed.lerp(Vector3(input.x,rise,-input.y).rotated(Vector3.UP,yaw)*(180 if Input.is_key_pressed(KEY_SHIFT) else 38),1-exp(-dt*6))
		pos = (pos+speed*dt).clamp(Vector3(-16380,1,-16380), Vector3(16380,780,16380))
	elif mode == SAIL:
		if guided and input.length_squared()>.001:
			guided=false
			chart.flash("手动掌舵")
		if guided:
			for _tick in passage_speed:
				if not guided or not steer(dt):
					break
		else:
			sail(input,dt)
	else:
		var wish := Vector3(input.x,0,-input.y).rotated(Vector3.UP,yaw)
		speed = speed.lerp(wish*(8.6 if Input.is_key_pressed(KEY_SHIFT) else 4.2),1-exp(-dt*14))
		walk(speed*dt)

func walk(offset: Vector3) -> bool:
	if offset.length_squared()<1e-9:
		return false
	var before := pos
	for move in [offset, Vector3(offset.x,0,0), Vector3(0,0,offset.z)]:
		if move.length_squared()<1e-9:
			continue
		var next: Vector3 = pos+move
		var y: float = island.floor_height(next)
		if not is_finite(y) or y<.04 or absf(y-pos.y)>.72:
			continue
		next.y = y
		var local := store.to_local(next)
		if absf(local.x)<1.3 and absf(local.z)<.54 and local.y<2.65:
			continue
		if not island.blocked(next):
			pos = next
			break
	step_distance += pos.distance_to(before)
	if step_distance > 1.78:
		step_distance = fmod(step_distance,1.78)
		var step: String = rooms.ambience_at(pos).step if site==0 else "street"
		score.foot("wood" if step=="wood" or (step=="street" and site==0 and pos.x< -72) else "hard")
	return pos != before

func select_trip(index: int) -> void:
	course_id = index
	course.clear()
	course_index = 0
	inbound = false
	chart.flash("领航 · "+trips[course_id].name)

func start_pilot() -> bool:
	if mode!=SAIL:
		return false
	if course.is_empty():
		if pos.distance_to(MOORING)>34:
			chart.flash("请先驶回泊位择线")
			return false
		course=Navigation.outbound(sea.route_manifest(),course_id,MOORING)
		course_index=1
		inbound=false
	elif course_index>=course.size():
		course=Navigation.outbound(sea.route_manifest(),course_id,MOORING,inbound)
		if not inbound:
			course.reverse()
		course_index=1
		inbound=not inbound
	guided=true
	chart.flash("沿灯返港" if inbound else "启航 · "+trips[course_id].name)
	return true

func steer(dt: float) -> bool:
	if not guided or course_index>=course.size():
		return false
	var dest := course[course_index]
	var input := Navigation.helm(pos,target_yaw,dest,dt)
	if not sail(input,dt,true):
		guided = false
		return false
	if pos.distance_to(dest)<=1.5:
		var gates: Array = sea.route_manifest().gates
		for i in gates.size():
			if pos.distance_to(Navigation.point(gates[i].position))<25:
				gate_marks |= 1<<i
		course_index+=1
		if course_index>=course.size():
			guided=false
			chart.flash("泊位已到 · 按 F 系船" if inbound else "已抵达 · 按 E 记航印")
	return true

func sail(input: Vector2, dt: float, full := false) -> bool:
	var before := pos
	var ok := true
	full = full or Input.is_key_pressed(KEY_SHIFT)
	var throttle := clampf(input.y,-1,1)
	var desired := throttle * (30.0 if full and throttle>0 else 14.0)
	var steps := maxi(1,ceili(dt*maxf(absf(cruise),absf(desired))/.65))
	var tick := dt/steps
	for _i in steps:
		target_yaw = wrapf(target_yaw-clampf(input.x,-1,1)*tick*1.16,-PI,PI)
		var heading := lerp_angle(yaw,target_yaw,1-exp(-tick*16))
		cruise = lerpf(cruise,desired,1-exp(-tick*1.6))
		var next := pos + Vector3.FORWARD.rotated(Vector3.UP,heading)*cruise*tick
		if not pilot.clear(next,heading):
			cruise = 0.0
			target_yaw = yaw
			if running_time-warning_time>1.7:
				warning_time = running_time
				chart.flash(pilot.reason)
			ok = false
			break
		yaw = heading
		pos = next
	sea.set_boat_pose(pos,yaw,cruise)
	step_distance += before.distance_to(pos)
	if step_distance>10.0:
		step_distance=0
		score.foot("water")
	return ok

func _process(dt: float) -> void:
	running_time += dt
	var shelter: float = rooms.ambience_at(pos).weight if mode==WALK and site==0 else 0.0
	score.set_context(mode,cruise,weather,shelter)
	if not traveling:
		_update_camera(dt)
	chart.queue_redraw()

func _update_camera(dt: float) -> void:
	if mode!=SAIL:
		yaw = lerp_angle(yaw,target_yaw,1-exp(-dt*16))
	pitch = lerpf(pitch,target_pitch,1-exp(-dt*16))
	eye.rotation = Vector3(pitch,yaw,0)
	if mode==SAIL:
		eye.position = pos + Vector3(0,5.5,13.8).rotated(Vector3.UP,yaw)
	elif mode==WALK:
		walking_y = lerpf(walking_y,pos.y,1-exp(-dt*16))
		eye.position = Vector3(pos.x, walking_y+1.66+.028*sin(step_distance*TAU/1.78)*minf(speed.length()/4,1), pos.z)
	else:
		eye.position = pos
	if _last_focus.distance_squared_to(pos)>.25:
		_last_focus=pos
		island.set_focus(pos)
		_update_depth()

# 图像只服务于渲染，碰撞和读档永远查询逻辑海图。航道和深海直接采控制网。
func _update_depth() -> void:
	var cell: Vector2i = island.chunk_for_island(pos)
	if cell == depth_cell:
		return
	depth_cell = cell
	var tiles := {}
	var patch: Image
	for dz in range(-1,2):
		for dx in range(-1,2):
			var key := cell+Vector2i(dx,dz)
			if soundings.kind_at(key) not in [Soundings.SITE,Soundings.APRON]:
				continue
			var tile: Image = depth_cache.get(key)
			if tile==null:
				var mm := soundings.tile(key)
				if mm.is_empty():
					continue
				var depth := PackedFloat32Array(Array(mm))
				tile=Image.create_from_data(257,257,false,Image.FORMAT_RF,depth.to_byte_array())
			if patch==null:
				patch=Image.create_empty(769,769,false,Image.FORMAT_RF)
				patch.fill(Color(1.0e8,0,0))
			patch.blit_rect(tile,Rect2i(0,0,257,257),Vector2i(dx+1,dz+1)*256)
			tiles[key]=tile
	depth_cache=tiles
	var origin: Vector3 = island.chunk_origin(cell)
	sea.set_depth_map(patch,Rect2(origin.x-256.5,origin.z-256.5,769,769))

func save_game() -> bool:
	return Logbook.write(self)

func safe_walk(p: Vector3, near_ground := true) -> Vector3:
	var y: float = island.floor_height(p)
	if not is_finite(y) or y<.04 or (near_ground and absf(p.y-y)>.8):
		return Vector3.INF
	p.y=y
	var q:=store.to_local(p)
	if (absf(q.x)<1.3 and absf(q.z)<.54 and q.y<2.65) or island.blocked(p):
		return Vector3.INF
	return p

func landing(p: Vector3, near_ground := true) -> Vector3:
	var candidate := safe_walk(p,near_ground)
	if candidate.is_finite():
		return candidate
	var key: String = rooms.nearest_door(p)
	if not key.is_empty():
		var door: Vector3 = rooms.door_nodes[key].get_parent().position
		candidate=safe_walk(door+Vector3.BACK*.78)
		if candidate.is_finite():
			return candidate
	for ring in range(1,13 if near_ground else 37):
		for i in 16:
			var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.0)
			candidate=safe_walk(p+ray*ring*(.45 if near_ground else 1.5),near_ground)
			if candidate.is_finite():
				return candidate
	return Vector3.INF

func restore() -> bool:
	var data := Logbook.read(save_path)
	var backup := data.is_empty()
	if backup:
		data=Logbook.read(save_path+".bak")
	if data.is_empty():
		chart.flash("还没有可用的航记")
		return false
	var p: Vector3 = data.pos
	var route := PackedVector3Array()
	var note := "已从备份归来" if backup else "已从航记归来"
	if data.mode==SAIL:
		if not pilot.clear(p,data.target_yaw):
			chart.flash("船位不安全 · "+pilot.reason)
			return false
		if data.course_index>0:
			route=Navigation.outbound(sea.route_manifest(),data.course_id,MOORING,not data.inbound)
			if data.inbound:
				route.reverse()
			if data.course_index>route.size() or (data.guided and data.course_index==route.size()):
				chart.flash("航线已变化 · 请核对航记")
				return false
		elif data.guided or data.inbound:
			return false
	elif data.mode==WALK:
		var safe := landing(p)
		if not safe.is_finite():
			safe=SPAWN
			data.site=0
		if not safe.is_equal_approx(p):
			note="原落点受阻 · 已安置到安全地面"
		p=safe
	# Commit only after the whole record, pose and course have been validated.
	for field in ["site","phase","meals","seen","weather","course_id","logbook","gate_marks"]:
		set(field,data[field])
	_place(p,data.mode,data.target_yaw,data.target_pitch)
	if mode==SAIL:
		sea.set_boat_pose(pos,yaw,0.0)
		course=route
		course_index=data.course_index
		inbound=data.inbound
		harbor_departure=data.harbor_departure
		guided=data.guided
	if weather_tween:
		weather_tween.kill()
	chart.mist=0
	_apply_sky(weather)
	chart.flash(note)
	return true

func _capture() -> void:
	var folder := ProjectSettings.globalize_path("res://../captures")
	DirAccess.make_dir_recursive_absolute(folder)
	for i in range(13):
		if i>0 and i<=9:
			view(i-1)
		elif i==10:
			site=0
			phase=1
			_place(Vector3(-21.9,2.8,46.6),WALK,.17,-.12)
			_apply_sky(2)
		elif i==11:
			board()
			_apply_sky(1)
		elif i==12:
			_place(SPAWN,WALK,-1.20,-.08)
			_apply_sky(0)
		chart.toast=""
		_update_camera(1)
		for frame in range(6):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder+"/view%02d.png"%i)
	get_tree().quit()
