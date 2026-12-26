extends Node3D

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

func _ready() -> void:
	automated = OS.get_cmdline_user_args().has("--capture") or get_tree().current_scene != self
	sea = island.get_module_by_id("13")
	sky = island.get_module_by_id("14")
	rooms = island.get_module_by_id("04")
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
	if not automated and FileAccess.file_exists(save_path):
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
		KEY_E: interact()
		KEY_F:
			if mode == SAIL and pos.distance_to(MOORING)<34.0:
				_travel(disembark)
			elif mode == WALK and pos.distance_to(DOCK)<9.0:
				_travel(board)
			else:
				chart.flash("靠近栈桥再上下船")
		KEY_R: _travel(home)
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
	_place(MOORING, SAIL, PI/2, -.24)
	sea.set_boat_pose(pos, yaw, 0.0)
	chart.flash("离岸 · 西进港航道")

func disembark() -> void:
	_place(DOCK, WALK, -PI/2, -.08)
	chart.flash("系船 · 灯穗港")

func goal() -> Vector3:
	return INN if phase == 1 else DOCK

func interact() -> void:
	if mode == VIEW:
		var ground: float = island.floor_height(pos)
		if is_finite(ground) and ground > .2 and not island.blocked(Vector3(pos.x,ground,pos.z)):
			_place(Vector3(pos.x,ground,pos.z), WALK, yaw, -.08)
			chart.flash("已落地")
		else:
			chart.flash("脚下无可行走地面")
		return
	if mode != WALK:
		chart.flash("靠近渡口后按 F 靠岸")
		return
	if pos.distance_to(goal()) < 4.2:
		phase = (phase+1)%4
		if phase == 3:
			meals += 1
		change_sky([0,1,2,2][phase],false)
		chart.flash(["又一日启航","鲜鱼入篓 · 回客栈","热汤出锅 · 归船将至","灯火长明 · 归灯宴开席"][phase],true)
		var toward := goal()-pos
		target_yaw = atan2(-toward.x,-toward.z) if phase in [1,2] else PI/2
		save_game()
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
		score.foot("wood" if pos.x< -72 else "hard")
	return pos != before

func sail(input: Vector2, dt: float) -> void:
	target_yaw -= input.x*dt*1.16
	cruise = lerpf(cruise,input.y*(30.0 if Input.is_key_pressed(KEY_SHIFT) else 14.0),1-exp(-dt*1.6))
	var next := pos + Vector3.FORWARD.rotated(Vector3.UP,yaw)*cruise*dt
	var ground: float = island.floor_height(next)
	if sea.blocked(next) or island.blocked(next) or (ground > -.65 and ground < 5.5):
		cruise *= -.15
	else:
		pos = next
	sea.set_boat_pose(pos, yaw, cruise)
	step_distance += absf(cruise)*dt
	if step_distance>10.0:
		step_distance=0
		score.foot("water")

func _process(dt: float) -> void:
	running_time += dt
	if not traveling:
		_update_camera(dt)
	chart.queue_redraw()

func _update_camera(dt: float) -> void:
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

# 仅缓存当前位置附近的九块水深。采样点位于像素中心，空白海域没有虚构的底面。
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
			var tile: Image = depth_cache.get(key)
			if tile==null:
				var path := "res://tiles/x%03d_z%03d/height_mm.i32"%[key.x,key.y]
				if not FileAccess.file_exists(path):
					continue
				var mm := FileAccess.get_file_as_bytes(path).to_int32_array()
				if mm.size()!=257*257:
					push_error("水深数据错误 "+path)
					continue
				var depth := PackedFloat32Array()
				depth.resize(257*257)
				for j in mm.size():
					depth[j]=-mm[j]*.001
				tile=Image.create_from_data(257,257,false,Image.FORMAT_RF,depth.to_byte_array())
			if patch==null:
				patch=Image.create_empty(769,769,false,Image.FORMAT_RF)
				patch.fill(Color(1000,0,0))
			patch.blit_rect(tile,Rect2i(0,0,257,257),Vector2i(dx+1,dz+1)*256)
			tiles[key]=tile
	depth_cache=tiles
	var origin: Vector3 = island.chunk_origin(cell)
	sea.set_depth_map(patch,Rect2(origin.x-256.5,origin.z-256.5,769,769))

func save_game() -> bool:
	var data := ConfigFile.new()
	data.set_value("run","version",2)
	for field in ["pos","target_pitch","target_yaw","mode","site","weather","phase","meals","seen"]:
		data.set_value("run",field,get(field))
	return data.save(save_path) == OK

func restore() -> bool:
	var data := ConfigFile.new()
	if data.load(save_path)!=OK or data.get_value("run","version",0)!=2:
		chart.flash("还没有可用的航记")
		return false
	var p: Variant = data.get_value("run","pos",null)
	if not p is Vector3 or not p.is_finite() or absf(p.x)>=16384 or absf(p.z)>=16384 or p.y<0 or p.y>1000:
		return false
	for pair in [["mode",3],["site",9],["phase",4],["weather",5],["meals",1000000],["seen",512]]:
		var value: Variant = data.get_value("run",pair[0],null)
		if not value is int or value<0 or value>=pair[1]:
			return false
	for key in ["target_pitch","target_yaw"]:
		var angle: Variant = data.get_value("run",key,null)
		if not angle is float or not is_finite(angle):
			return false
	for field in ["site","phase","meals","seen","weather"]:
		set(field,data.get_value("run",field))
	_place(p,data.get_value("run","mode"),data.get_value("run","target_yaw"),data.get_value("run","target_pitch"))
	if mode==SAIL:
		sea.set_boat_pose(pos,yaw,0.0)
	if weather_tween:
		weather_tween.kill()
	chart.mist=0
	_apply_sky(weather)
	chart.flash("已从航记归来")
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
