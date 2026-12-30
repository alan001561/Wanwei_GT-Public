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
const FAIR_PORT := [0,2,4,7,8]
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
var second_lamp: OmniLight3D
var stall_paper: StandardMaterial3D
var weather_tween: Tween
var traveling := false
var _last_focus := Vector3.INF
var walking_y := SPAWN.y
var automated := false
var depth_cell := Vector2i(-2,-2)
var depth_cache := {}
var depth_views:=preload("res://voyage/bathymetry.gd").new()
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
var festival := 0
var imprints := 0
var met := 0
var winter := true
var shore_party := false
var fair_cursor := -1
var anchored_at := MOORING
var anchored_yaw := PI/2
var fair_return := false
var fair_path := PackedVector3Array()
var fair_index := 0
var neighbors

func _ready() -> void:
	automated = OS.get_cmdline_user_args().has("--capture") or get_tree().current_scene != self
	var isolated: String = get_tree().get_meta("voyage_test_save","")
	if isolated.begins_with("user://journey_test_") and isolated.ends_with(".cfg") and isolated.get_file()==isolated.trim_prefix("user://"):
		save_path=isolated
	sea = island.get_module_by_id("13")
	trips=sea.route_manifest().excursions
	sky = island.get_module_by_id("14")
	rooms = island.get_module_by_id("04")
	if soundings.load_chart():
		island.attach_coast()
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
	depth_views.start(soundings,VIEWS)
	_setup_feast()
	chart.scene = self
	neighbors=preload("res://voyage/neighbors.gd").new()
	neighbors.name="归灯宴来客"
	add_child(neighbors)
	neighbors.bind(self)
	if not soundings.active:
		chart.flash(soundings.chart_error)
	if save_path==SAVE and not automated and (FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path+".bak")):
		restore()
	_apply_sky(weather)
	_update_camera(1.0)
	if not automated and not low and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility":
		_prime_views.call_deferred()
	if OS.get_cmdline_user_args().has("--capture"):
		_capture.call_deferred()

func _prime_views() -> void:
	# 兼容渲染器在首次见到材质时同步编译。借已有世界和网格各画一次，
	# 不调用 set_focus，不移动玩家，不复制场景、光源和碰撞体。
	const PRIME:=1<<19
	if get_tree().current_scene!=self or not is_inside_tree():
		return
	for instance:VisualInstance3D in find_children("*","VisualInstance3D",true,false):
		if instance.layers&PRIME:
			return
	var windows:Array[SubViewport]=[]
	var original:=eye.cull_mask
	for i in VIEWS.size():
		var window:=SubViewport.new()
		window.size=Vector2i(64,36)
		window.msaa_3d=get_viewport().msaa_3d
		window.render_target_update_mode=SubViewport.UPDATE_ONCE
		add_child(window)
		windows.append(window)
		var region:String=island.region_for_chunk(island.chunk_for_island(VIEWS[i])).left(2)
		var district:Node3D=island.get_module_by_id(region)
		var stops:Array[Node3D]=[district]
		# 节庆在岛根下单独加载，不是区域的子节点；水亭的薄瓣、
		# 蜜涧和蒸汽各有独立程序，不能靠浮屋的材质预热。
		if island.festivals.has(region):
			stops.append(island.festivals[region])
		for stop in stops:
			if not stop or i==0:
				continue
			for source:GeometryInstance3D in stop.find_children("*","GeometryInstance3D",true,false):
				if source.is_visible_in_tree() or not source.get_base().is_valid():
					continue
				var proxy:GeometryInstance3D
				if source is MultiMeshInstance3D:
					proxy=MultiMeshInstance3D.new()
					proxy.multimesh=source.multimesh
				elif source is MeshInstance3D:
					proxy=MeshInstance3D.new()
					proxy.mesh=source.mesh
					for surface in source.get_surface_override_material_count():
						var finish:Material=source.get_surface_override_material(surface)
						if finish:
							proxy.set_surface_override_material(surface,finish)
				else:
					continue
				proxy.transform=source.global_transform
				proxy.layers=PRIME
				proxy.cast_shadow=source.cast_shadow
				proxy.material_override=source.material_override
				window.add_child(proxy)
		var camera:=Camera3D.new()
		camera.near=eye.near
		camera.far=eye.far
		camera.fov=eye.fov
		camera.cull_mask=original|PRIME
		camera.transform=Transform3D(Basis.IDENTITY,VIEWS[i]).looking_at(LOOK[i])
		window.add_child(camera)
		camera.force_update_transform()
	eye.cull_mask=original&~PRIME
	await RenderingServer.frame_post_draw
	for window in windows:
		for proxy in window.get_children():
			if proxy is GeometryInstance3D:
				proxy.hide()
	eye.cull_mask=original
	for window in windows:
		await get_tree().process_frame
		window.queue_free()

func _exit_tree() -> void:
	depth_views.stop()

func _contact_patch(parent: Node3D, center: Vector3, size: Vector2, density: float) -> void:
	# Soft, short-range occlusion. Keep it on the supporting surface, not on the bowl.
	var ramp := GradientTexture2D.new()
	ramp.width = 96
	ramp.height = 96
	ramp.fill = GradientTexture2D.FILL_RADIAL
	ramp.fill_from = Vector2(.5,.5)
	ramp.fill_to = Vector2(1.,.5)
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.,.38,.65,1.])
	ramp.gradient.colors = PackedColorArray([Color(1,1,1,1),Color(1,1,1,.83),Color(1,1,1,.31),Color(1,1,1,0)])
	var shade := StandardMaterial3D.new()
	shade.albedo_texture = ramp
	shade.albedo_color = Color(.055,.029,.018,density)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.disable_receive_shadows = true
	shade.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = shade
	patch.mesh = plane
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = center
	patch.visibility_range_end = 32.
	patch.visibility_range_end_margin = 1.
	parent.add_child(patch)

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
			wood.normal_scale = .31
			wood.roughness_texture = preload("res://voyage/art/Rough.jpg")
			wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			wood.albedo_color = Color("e5c6ac")
			wood.uv1_triplanar = true
			wood.uv1_scale = Vector3.ONE * .54
			part.material_override = wood
		elif part.name.begins_with("Paper"):
			stall_paper = part.get_active_material(0).duplicate()
			part.layers = 1<<18
			stall_paper.emission_enabled = true
			stall_paper.emission = Color("ffad50")
			part.material_override = stall_paper
		elif str(part.name) in ["Jade","Glaze","Soup","Brass","Lacquer"]:
			var finish: StandardMaterial3D = part.get_active_material(0).duplicate()
			finish.roughness = {"Jade":.27,"Glaze":.24,"Soup":.14,"Brass":.38,"Lacquer":.36}[str(part.name)]
			if part.name == &"Jade":
				finish.albedo_color = Color("417676")
			if part.name == &"Glaze":
				finish.albedo_color = Color("c7d4bd")
			part.material_override = finish
	for i in 3:
		_contact_patch(store,Vector3((i-1)*.62,.9945,.012),Vector2(.62,.55),.74)
	_contact_patch(store,Vector3(0,.012,0),Vector2(3.22,1.85),.62)
	lamp = OmniLight3D.new()
	lamp.light_cull_mask = lamp.light_cull_mask & ~(1<<18)
	lamp.light_color = Color("ffc078")
	lamp.omni_range = 4.3
	lamp.omni_attenuation = 1.52
	lamp.light_specular = .53
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 32.
	lamp.distance_fade_length = 9.
	store.add_child(lamp)
	lamp.position = Vector3(-.96,1.75,.71)
	second_lamp = lamp.duplicate()
	second_lamp.position.x = .96
	store.add_child(second_lamp)
	var lamps := Vector4(lamp.global_position.x,lamp.global_position.z,second_lamp.global_position.x,second_lamp.global_position.z)
	island.get_module_by_id("02")._terrain_material.set_shader_parameter("stall_lamps",lamps)
	island.get_module_by_id("03")._finish.set_shader_parameter("stall_lamps",lamps)
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.vertex_color_use_as_albedo = true
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.billboard_keep_scale = true
	var plume := GradientTexture2D.new()
	plume.fill = GradientTexture2D.FILL_RADIAL
	plume.fill_from = Vector2(.5,.5)
	plume.fill_to = Vector2(1,.5)
	plume.gradient = Gradient.new()
	plume.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	plume.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	mist.albedo_texture = plume
	var vapor := QuadMesh.new()
	vapor.material = mist
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.,.18,.57,1.])
	fade.colors = PackedColorArray([Color(1,.84,.72,0),Color(1,.89,.76,.26),Color(1,.95,.88,.14),Color(1,1,1,0)])
	for bowl in 3:
		var steam := CPUParticles3D.new()
		steam.name = "汤汽%d" % (bowl+1)
		steam.amount = 6 if bowl == 1 else 7
		steam.lifetime = .38
		steam.gravity = Vector3(.17,.44,0)
		steam.direction = Vector3.UP
		steam.spread = 13.
		steam.initial_velocity_min = .68
		steam.initial_velocity_max = 1.04
		steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		steam.emission_box_extents = Vector3(.084,.008,.066)
		steam.scale_amount_min = .088
		steam.scale_amount_max = .15
		steam.color_ramp = fade
		steam.mesh = vapor
		steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam.position = Vector3((bowl-1)*.62,1.225,0)
		store.add_child(steam)

func _unhandled_input(e: InputEvent) -> void:
	if traveling:
		return
	if chart.roster:
		if e is InputEventKey and e.pressed and not e.echo:
			chart.book_key(e.keycode)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if chart.help:
			return
		target_yaw -= e.relative.x*.003
		target_pitch = clampf(target_pitch - e.relative.y*.0026, -1.38, 1.25)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if chart.help and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		chart.zoom_map(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		return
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
			chart.hidden_hud=false
			score.cue()
		KEY_B:
			if mode==WALK:
				speed=Vector3.ZERO
				chart.browse()
			else:
				chart.flash("落地后可翻阅来客簿")
		KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT:
			if chart.help:
				chart.zoom_map(1 if e.keycode in [KEY_EQUAL,KEY_KP_ADD] else -1)
		KEY_J:
			if mode==SAIL or shore_party:
				chart.flash("远航中 · 返港后可巡游五景")
			else:
				fair_cursor=posmod(fair_cursor+(-1 if e.shift_pressed else 1),FAIR_PORT.size()) if fair_cursor>=0 else (4 if e.shift_pressed else 0)
				_travel(fair_view.bind(fair_cursor))
		KEY_H: chart.hidden_hud = not chart.hidden_hud
		KEY_N: change_sky((weather+1)%SKIES.size())
		KEY_L:
			low = not low
			island.set_low_detail(low)
			neighbors.refresh()
			chart.flash("轻量画质" if low else "精细画质")
		KEY_Q:
			if mode==WALK and not chart.help:
				neighbors.greet()
		KEY_V:
			if mode==WALK and not chart.help:
				neighbors.change_outfit()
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
			if can_visit():
				_travel(fair_walk.bind(FAIR_PORT.find(int(trips[course_id].port)),true))
			elif shore_party and by_ferry():
				_travel(return_launch)
			elif shore_party:
				chart.flash("沿灯回渡口，再按 F 回船")
			elif mode == SAIL and pos.distance_to(MOORING)<34.0:
				_travel(disembark)
			elif mode == WALK and pos.distance_to(DOCK)<9.0:
				_travel(board)
			else:
				chart.flash("靠近栈桥再上下船")
		KEY_R: _travel(home)
		KEY_F5:
			depth_views.stop()
			var ready := soundings.load_chart()
			if ready:
				ready=island.attach_coast()
			chart.reset_map()
			sea.ocean_surface.bind_soundings(soundings)
			depth_cache.clear()
			depth_cell = Vector2i(-2,-2)
			_update_depth()
			depth_views.start(soundings,VIEWS)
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
	festival=0
	fair_path.clear()
	fair_return=false
	fair_index=0
	shore_party=false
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
	if neighbors:
		neighbors.current=-1
		neighbors.talking=-1
		neighbors.changing=false
		neighbors.refresh()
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

func fair_stop(i: int) -> Node3D:
	return island.festivals[island.DISTRICTS[i]]

func fair_view(i: int) -> void:
	var shot: PackedVector3Array=fair_stop(i).vista()
	var dir: Vector3=shot[0].direction_to(shot[1])
	site=FAIR_PORT[i]
	seen|=1<<site
	_place(shot[0],VIEW,atan2(-dir.x,-dir.z),asin(dir.y))
	festival=i+1
	fair_cursor=i
	chart.flash(island.FETE_NAMES[i]+" · 巡游")

func fair_walk(i: int, by_boat: bool) -> void:
	if by_boat and (not can_visit() or FAIR_PORT[i]!=int(trips[course_id].port)):
		chart.flash("先沿航线抵达本地水域")
		return
	var path: PackedVector3Array=island.trails[i]
	var q := safe_walk(path[0])
	if not q.is_finite():
		chart.flash("渡口有阻挡，暂不能登岸")
		return
	var dir := q.direction_to(path[1])
	if by_boat:
		if not pilot.clear(pos,yaw):
			chart.flash(pilot.reason)
			return
		anchored_at=pos
		anchored_yaw=yaw
	site=FAIR_PORT[i]
	seen|=1<<site
	_place(q,WALK,atan2(-dir.x,-dir.z),-.07)
	shore_party=by_boat
	if by_boat:
		_show_mooring()
	festival=i+1
	fair_cursor=i
	_follow_trail(false)
	chart.flash(("渡船接驳 · " if by_boat else "循灯探访 · ")+island.FETE_NAMES[i])

func _follow_trail(back: bool) -> void:
	fair_return=back
	var stop:=fair_stop(festival-1)
	fair_path=island.trails[festival-1].duplicate()
	if back:
		if stop.has_method("return_walk"):
			fair_path=stop.return_walk()
		else:
			fair_path.reverse()
	fair_index=0
	_advance_trail(true)

func _advance_trail(recover:=false) -> void:
	if fair_path.size()<2:
		return
	if recover or pos.distance_squared_to(fair_path[fair_index])>100.0:
		# 从最近的可达路段找回前进方向；三维距离区分重叠的上下两层。
		var nearest:=INF
		for i in range(1,fair_path.size()):
			var projected:=Geometry3D.get_closest_point_to_segment(pos,fair_path[i-1],fair_path[i])
			var distance:=pos.distance_squared_to(projected)
			if distance<nearest:
				nearest=distance
				fair_index=i
	while fair_index<fair_path.size()-1 and pos.distance_squared_to(fair_path[fair_index])<2.25:
		fair_index+=1

func trail_guide() -> Vector4:
	# 贴近路面并沿弯道前探，不把下一个路点的直线距离当成全程距离。
	var start:=Geometry3D.get_closest_point_to_segment(pos,fair_path[maxi(0,fair_index-1)],fair_path[fair_index])
	var mark:=start
	var left:=4.7
	var remaining:=pos.distance_to(start)
	if remaining>2.1:
		left=0.0
	for i in range(fair_index,fair_path.size()):
		var to:=fair_path[i]
		var length:=start.distance_to(to)
		if left>0.0:
			mark=start.move_toward(to,left)
			left-=length
		remaining+=length
		start=to
	return Vector4(mark.x,mark.y+.26,mark.z,remaining)

func _show_mooring() -> void:
	sea.set_boat_pose(anchored_at,anchored_yaw,0.0)

func by_ferry() -> bool:
	if not shore_party or festival<2 or mode!=WALK:
		return false
	if pos.distance_to(island.trails[festival-1][0])<3.6:
		return true
	var stop:=fair_stop(festival-1)
	return stop.has_method("return_walk") and pos.distance_to(stop.return_walk()[-1])<3.6

func return_launch() -> void:
	if not by_ferry():
		return
	var route:=Navigation.outbound(sea.route_manifest(),course_id,MOORING)
	if anchored_at.distance_to(route[-1])>=24 or not pilot.clear(anchored_at,anchored_yaw):
		chart.flash("泊位暂不安全 · F5 重载海图或 R 返港")
		return
	_place(anchored_at,SAIL,anchored_yaw,-.24)
	course=route
	course_index=route.size()
	harbor_departure=true
	_show_mooring()
	chart.flash("已回船 · 按 T 沿灯返港")

func nearby_imprint() -> int:
	for i in island.trails.size():
		var path: PackedVector3Array=island.trails[i]
		if not path.is_empty() and path[-1].distance_to(pos)<2.45:
			return i
	return -1

func can_visit() -> bool:
	return mode==SAIL and not guided and not inbound and harbor_departure and \
		course.size()>1 and course_index>=course.size() and pos.distance_to(course[-1])<24 and \
		FAIR_PORT.find(int(trips[course_id].port))>0

func interact() -> void:
	if mode == VIEW:
		if festival and pos.distance_to(fair_stop(festival-1).vista()[0])<6:
			_travel(fair_walk.bind(festival-1,false))
			return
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
	var mark := nearby_imprint()
	if mark>=0:
		interact_after=running_time+.52
		var fresh := (imprints & (1<<mark))==0
		imprints|=1<<mark
		if festival==mark+1:
			_follow_trail(true)
		chart.flash(island.FETE_NAMES[mark]+(" · 五景成卷" if imprints==31 else " · 留印入册") if fresh else "此景已留印",fresh)
		if not save_game():
			chart.flash("留印尚未写入 · 请按 F6 重试")
	elif pos.distance_to(goal()) < 4.2:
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
	sea.ocean_surface.bind_sunlight($Sun,$World.environment.sky.sky_material,1. if index==4 else 0.)
	lamp.light_energy = .08 + LIGHT[index]*.55
	second_lamp.light_energy = lamp.light_energy
	stall_paper.emission_energy_multiplier = .08 + LIGHT[index]*.53
	$World.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	$Sun.directional_shadow_max_distance = 185.0 if mode != VIEW else 650.0

func _physics_process(dt: float) -> void:
	if automated or traveling or chart.roster:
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
		if not island.blocked(next) and (not neighbors or not neighbors.blocked(next)):
			pos = next
			break
	step_distance += pos.distance_to(before)
	if festival and mode==WALK:
		_advance_trail()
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
	var origin: Vector3 = island.chunk_origin(cell)
	var prepared:=depth_views.image(cell)
	if prepared:
		sea.set_depth_map(prepared,Rect2(origin.x-256.5,origin.z-256.5,769,769))
		return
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
	sea.set_depth_map(patch,Rect2(origin.x-256.5,origin.z-256.5,769,769))

func save_game() -> bool:
	return Logbook.write(self)

func safe_walk(p: Vector3, near_ground := true) -> Vector3:
	var y: float = island.floor_height(p)
	if not is_finite(y) or y<.04 or (near_ground and absf(p.y-y)>.8):
		return Vector3.INF
	p.y=y
	var q:=store.to_local(p)
	if (absf(q.x)<1.3 and absf(q.z)<.54 and q.y<2.65) or island.blocked(p) or (neighbors and neighbors.blocked(p)):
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
			data.festival=0
			data.shore_party=false
			data.fair_return=false
		if data.shore_party:
			route=Navigation.outbound(sea.route_manifest(),data.course_id,MOORING)
			if data.anchored_at.distance_to(route[-1])>=24 or not pilot.clear(data.anchored_at,data.anchored_yaw):
				chart.flash("航记中泊位不安全 · 请核对海图")
				return false
		if not safe.is_equal_approx(p):
			note="原落点受阻 · 已安置到安全地面"
		p=safe
	# Commit only after the whole record, pose and course have been validated.
	for field in ["site","phase","meals","seen","weather","course_id","logbook","gate_marks","imprints","met","winter"]:
		set(field,data[field])
	_place(p,data.mode,data.target_yaw,data.target_pitch)
	festival=data.festival
	shore_party=data.shore_party
	fair_cursor=festival-1
	if festival and mode==WALK:
		_follow_trail(data.fair_return)
	if shore_party:
		anchored_at=data.anchored_at
		anchored_yaw=data.anchored_yaw
		_show_mooring()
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
