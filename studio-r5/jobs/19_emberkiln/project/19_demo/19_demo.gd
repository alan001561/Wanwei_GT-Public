extends Node3D

# 试玩层只驱动已经存在的分区、碰撞和单炉账本。拆下这个场景后不留下输入或环境。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const Feet = preload("19_feet.gd")
const Routes = preload("19_routes.gd")
const Store = preload("19_store.gd")
const Panel19 = preload("19_panel.gd")
const Stories = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const Replay = preload("19_replay.gd")
const WAYNAMES := ["随炉","归途","西涧","东脊","南汀"]
const WAYGATES := ["","","D18_19","D19_20","D19_24"]
const Y := Vector3.UP
const X := Vector3.RIGHT
const MSG := ["沉泥入手。到手轮前还能换器形。","慢慢收足，等盏沿立起来。","釉已挂匀，去照火间。","火已起。三候后移去退火亭。",
	"盏已凉，去邻铺盛一勺热汤。","捧稳了，小满席还留着一双筷。","旧瓦锔好了。小满席的孩子在窑背给你留了盏灯。"]
@onready var district = $District
var feet: Feet
var guide := Routes.new()
var store: Store
var hud: Panel19
var eye: Camera3D
var env: Environment
var sun: DirectionalLight3D
var bounce: DirectionalLight3D
var yaw := 0.0
var pitch := -0.24
var orbit := 3.24
var distance := 3.24
var night := 0.0
var dark := false
var close_view := false
var lamp_view := false
var story_view := -1
var story_near := -1
var story_goal := -1
var map_cursor := 0
var near_blend := 0.0
var destination := 0
var waypoint := Vector3.ZERO
var nearby := -1
var on_return := false
var gate_id := ""
var route_index := -1
var feet_dir := Vector2.ZERO
var held := {}
var finger_left := -1
var finger_look := -1
var stick_origin := Vector2.ZERO
var touch_vector := Vector2.ZERO
var game_move := Vector2.ZERO
var game_look := Vector2.ZERO
var dragging := false
var pad_run := false
var walking_guide := false
var following := PackedVector3Array()
var next_stop := 0
var stuck := 0.0
var look_time := 0.0
var approach_speed := 0.0
var settle_yaw := 0.0
var settle_left := 0.0
var overlook := false
var look_back := 0.0
var completed := false
var running := false
var inactive := false
var _resume_clock := false
var transient_run := false
var test_key := ""
var damaged := false
var saved_revision := -1
var saved_elapsed := -1
var prompt := ""
var note := ""
var note_left := 0.0
var note_duration := 0.0
var goal_text := ""
var goal_m := 0.0
var goal_azimuth := 0.0
var wait_time := 0.0
var accepting := false
var hands := false
var step_time := 0.0
var _slot := 1
var _armed := false
var _guide_time := 0.0
var _camera_sweep: PhysicsShapeQueryParameters3D

func _ready() -> void:
	if not is_instance_valid(district) or not district.has_method("act") or not district.ground:
		push_error("19 独立场景缺少可交互的 District")
		return
	var args := OS.get_cmdline_user_args()
	# 即使直接无窗口启动而未附带脚本参数，也不能读写试玩槽。
	transient_run = DisplayServer.get_name()=="headless" or "--19-volatile" in args or "--19-capture" in args or "--19-bench" in args or "--19-contact" in args
	for token in args:
		if token.begins_with("--19-slot="):
			_slot = clampi(int(token.trim_prefix("--19-slot=")),1,9)
	# 只有用例在入树之前提供短数字标记，路径始终由演示脚本生成。
	if not test_key.is_empty():
		assert(test_key.is_valid_int() and test_key.length()<26)
		store = Store.new(true)
		store.folder += "19_entry_%d/" % int(test_key)
		transient_run = false
	else:
		store = Store.new(false,_slot)
	feet = Feet.new()
	feet.name = "19_步行"
	add_child(feet)
	feet.setup(district)
	district.set_focus(feet.position)
	_make_camera()
	_add_light()
	var layer := CanvasLayer.new()
	layer.name = "19_行旅"
	add_child(layer)
	hud = Panel19.new()
	hud.name = "19_同行笺"
	hud.journey = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_book()
	district.condition_changed.connect(_condition)
	running = true
	_armed = true
	refresh(true)
	_pose(0.0,false)
	print("19_emberkiln · 独立试玩就绪 · 出生 ",feet.position," · ", "无写入" if transient_run else ("隔离复测" if test_key else "试玩槽 %d" % _slot))
	if "--19-play" in args and DisplayServer.get_name()=="headless":
		for frame in range(90):
			await get_tree().physics_frame
		print("19_PLAY_OK · 主场景运行九十物理帧")
		_finish()
	for mode in Replay.MODES:
		if mode in args:
			var director := Replay.new()
			var code: int = await director.produce(self,mode)
			_finish(code)
			break

func _finish(code := 0) -> void:
	if not running:
		return
	_clear_controls()
	running = false
	district.set_process(false)
	district.sound.stop_all()
	# 让最后一个混音缓冲完全离开播放队列。
	await get_tree().create_timer(0.16).timeout
	get_tree().quit(code)

func _make_camera() -> void:
	eye = Camera3D.new()
	eye.name = "19_随行镜"
	eye.near = 0.043
	eye.far = 620.0
	eye.fov = 58.0
	add_child(eye)
	eye.make_current()
	_camera_sweep = PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.138
	_camera_sweep.shape = probe
	_camera_sweep.collision_mask = 3
	_camera_sweep.margin = 0.014

func _add_light() -> void:
	var room := WorldEnvironment.new()
	room.name = "19_地下光境"
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.fog_enabled = true
	env.fog_sky_affect = 0.63
	env.fog_light_energy = 0.48
	room.environment = env
	add_child(room)
	sun = DirectionalLight3D.new()
	sun.name = "19_炉顶天光"
	sun.rotation_degrees = Vector3(-46,-38,0)
	sun.light_color = Color("ffe1bc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 54.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	bounce = DirectionalLight3D.new()
	bounce.name = "19_涧水反光"
	bounce.light_color = Color("a9d9e6")
	bounce.rotation_degrees = Vector3(-17,139,0)
	bounce.shadow_enabled = false
	add_child(bounce)
	_illuminate()

func _illuminate() -> void:
	env.background_color = Color("454357").lerp(Color("181f34"),night)
	env.ambient_light_color = Color("c6c1c9").lerp(Color("9fa6c4"),night)
	env.ambient_light_energy = lerpf(0.62,0.39,night)
	env.fog_light_color = Color("706279").lerp(Color("434b66"),night)
	env.fog_density = lerpf(0.0037,0.0053,night)
	sun.light_energy = lerpf(1.07,0.43,night)
	bounce.light_energy = lerpf(0.38,0.29,night)
	district.set_night(night)

func _load_book() -> void:
	if transient_run:
		tell("本次轻测不读写旅档")
		return
	var book := store.read_best()
	if book.is_empty():
		damaged = FileAccess.file_exists(store.path(0)) or FileAccess.file_exists(store.path(1))
		tell("两册都无法读取，已保留原档。本次只游览。" if damaged else "沿窑背下坡，去取一团沉泥。随时可以改道。",5.0)
		return
	district.restore(book)
	damaged = not district.last_error.is_empty()
	if damaged:
		tell("旅档校验未通过，已保留原档。",5.0)
		return
	saved_revision = district.batch.revision
	saved_elapsed = district.batch.elapsed
	var recovered := false
	for message in store.messages:
		if not message.begins_with("缺档"):
			recovered = true
	tell(("从上册恢复" if recovered else "上回的炉记还在")+" · "+Batch.WORDS[district.batch.phase],3.8)

func checkpoint(show_note := true) -> bool:
	if not _armed or damaged or transient_run:
		if show_note:
			tell("本次为临时试玩，未更动旅档。" if transient_run else "旅档不可写，原件已保留。")
		return false
	var book: Dictionary = district.snapshot()
	if book.revision!=saved_revision or book.elapsed!=saved_elapsed:
		if not store.save(book):
			tell("没能写入本组旅档，仍可继续行走。",4.2)
			return false
		saved_revision = book.revision
		saved_elapsed = book.elapsed
	if show_note:
		tell("炉记已存 · 第 %d 册" % store.generation)
	return true

func _condition(phase: int, _revision: int) -> void:
	if not running or completed:
		return
	if phase==Batch.Phase.READY:
		tell("余温散了，来退火亭取盅。")
	elif phase==Batch.Phase.REST:
		tell("火已收，盅移上了独立冷却台。")
	elif phase==Batch.Phase.SHAPED:
		tell("坯身已立，可以去铜花釉室。")
	if not transient_run and not damaged:
		checkpoint(false)
	refresh(true)

func tell(message: String, seconds := 2.65) -> void:
	note = message
	note_left = seconds
	note_duration = seconds
	if hud:
		hud.queue_redraw()

func _clear_controls() -> void:
	held.clear()
	dragging = false
	finger_left = -1
	finger_look = -1
	touch_vector = Vector2.ZERO
	game_move = Vector2.ZERO
	game_look = Vector2.ZERO
	feet_dir = Vector2.ZERO
	pad_run = false
	settle_left = 0.0
	overlook = false
	_cancel_walk()
	if feet:
		feet.velocity = Vector3.ZERO

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if inactive:
			return
		inactive = true
		_clear_controls()
		if running and _armed and not completed:
			_resume_clock = district.is_processing()
			district.set_process(false)
			district.sound.pause_scene(true)
			checkpoint(false)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if inactive and running and _armed and not completed:
			district.set_process(_resume_clock)
			district.sound.pause_scene(false)
			district.sound.resume_wheel(district.batch)
		inactive = false
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and running and _armed and not completed:
		checkpoint(false)
	elif what==NOTIFICATION_EXIT_TREE:
		_armed = false
		running = false
		_clear_controls()

func _cancel_walk() -> void:
	walking_guide = false
	following.clear()
	next_stop = 0
	stuck = 0.0
	approach_speed = 0.0

func _turn(shift: Vector2) -> void:
	settle_left = 0.0
	overlook = false
	yaw = wrapf(yaw-shift.x,-PI,PI)
	pitch = clampf(pitch-shift.y,-0.94,0.39)
	look_time = 1.2

func _input(event: InputEvent) -> void:
	if not running or inactive:
		return
	if hud.map_open:
		_map_input(event)
		return
	if hud.help_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_H,KEY_F1]:
			_help()
		elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]:
			_help()
		elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and hud.hit_at(event.position)=="help":
			_help()
		elif event is InputEventScreenTouch and event.pressed and hud.hit_at(event.position)=="help":
			_help()
		return
	if event is InputEventKey:
		var key: int = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if event.echo:
			return
		if not event.pressed:
			held.erase(key)
			return
		if held.has(key):
			return
		held[key] = true
		if completed:
			if key==KEY_ESCAPE:
				_finish()
			elif key==KEY_ENTER or key==KEY_E:
				resume()
			return
		match key:
			KEY_W,KEY_A,KEY_S,KEY_D:
				settle_left = 0.0
				overlook = false
				_cancel_walk()
			KEY_E, KEY_ENTER: interact()
			KEY_Q: select_setting("form",-1 if event.shift_pressed else 1)
			KEY_G: select_setting("glaze")
			KEY_R: set_route(0 if destination==1 else 1)
			KEY_TAB: set_route((destination+1)%WAYNAMES.size())
			KEY_SPACE: toggle_walk()
			KEY_C: _toggle_look()
			KEY_F: face_target()
			KEY_F5: checkpoint()
			KEY_H,KEY_F1: _help()
			KEY_M: _map()
			KEY_V: toggle_quiet()
			KEY_F6: mix_channel(0)
			KEY_F7: mix_channel(1)
			KEY_F8: mix_channel(2)
			KEY_N: dark = not dark
			KEY_L: detail()
			KEY_ESCAPE:
				_clear_controls()
				close_view = false
				set_route(1)
	elif event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			return
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			if _button(hud.hit_at(event.position)):
				return
		if completed:
			return
		if event.button_index==MOUSE_BUTTON_RIGHT or event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				orbit = maxf(0.8,orbit-0.34)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				orbit = minf(5.8,orbit+0.34)
	elif event is InputEventMouseMotion and dragging:
		_turn(event.relative*0.0041)
	elif event is InputEventScreenTouch:
		hud.touch_mode = true
		if event.pressed:
			if _button(hud.hit_at(event.position)) or completed:
				return
			if event.position.x<hud.size.x*0.48 and finger_left<0:
				finger_left = event.index
				stick_origin = event.position
			elif finger_look<0:
				finger_look = event.index
		else:
			if finger_left==event.index:
				finger_left = -1
				touch_vector = Vector2.ZERO
			if finger_look==event.index:
				finger_look = -1
	elif event is InputEventScreenDrag:
		if event.index==finger_left:
			touch_vector = ((event.position-stick_origin)/76.0).limit_length(1.0)
			_cancel_walk()
		elif event.index==finger_look:
			_turn(event.relative*0.0052)
	elif event is InputEventJoypadMotion and not completed:
		var value: float = 0.0 if absf(event.axis_value)<0.17 else event.axis_value
		match event.axis:
			JOY_AXIS_LEFT_X: game_move.x = value
			JOY_AXIS_LEFT_Y: game_move.y = value
			JOY_AXIS_RIGHT_X: game_look.x = value
			JOY_AXIS_RIGHT_Y: game_look.y = value
		if game_move.length()>0.17:
			_cancel_walk()
	elif event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_LEFT_STICK:
			pad_run = event.pressed
		if not event.pressed:
			return
		if completed:
			if event.button_index==JOY_BUTTON_A:
				resume()
			return
		match event.button_index:
			JOY_BUTTON_A: interact()
			JOY_BUTTON_B: set_route(0 if destination==1 else 1)
			JOY_BUTTON_X: select_setting("form")
			JOY_BUTTON_Y: select_setting("glaze")
			JOY_BUTTON_DPAD_LEFT: set_route(posmod(destination-1,WAYNAMES.size()))
			JOY_BUTTON_DPAD_RIGHT: set_route((destination+1)%WAYNAMES.size())
			JOY_BUTTON_DPAD_UP: dark = not dark
			JOY_BUTTON_DPAD_DOWN: detail()
			JOY_BUTTON_RIGHT_SHOULDER: toggle_walk()
			JOY_BUTTON_LEFT_SHOULDER: _toggle_look()
			JOY_BUTTON_START: _help()
			JOY_BUTTON_BACK: _map()
			JOY_BUTTON_RIGHT_STICK: toggle_quiet()

func toggle_quiet() -> void:
	district.sound.quiet(not district.sound.muted)
	district.sound.resume_wheel(district.batch)
	tell("窑街已静音" if district.sound.muted else "已恢复窑街声")

func mix_channel(i: int) -> void:
	var audio = district.sound
	var old: float = audio.gain[i]
	audio.level(i,0.45 if old>0.45 else (0.0 if old>0.0 else 1.0))
	audio.resume_wheel(district.batch)
	tell("%s音量 · %d%%" % [audio.GROUPS[i],roundi(audio.gain[i]*100)])

func _map() -> void:
	if not hud.map_open:
		map_cursor = maxi(0,story_goal)
		if story_goal<0:
			for i in range(12):
				if not (district.batch.seen & (1<<i)):
					map_cursor = i
					break
	hud.map_open = not hud.map_open
	_clear_controls()
	hud.queue_redraw()

func _map_input(event: InputEvent) -> void:
	var step := 0
	var choose := false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M,KEY_ESCAPE: _map()
			KEY_DOWN,KEY_S: step = 1
			KEY_UP,KEY_W: step = -1
			KEY_ENTER,KEY_E,KEY_SPACE: choose = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_B,JOY_BUTTON_BACK: _map()
			JOY_BUTTON_DPAD_DOWN: step = 1
			JOY_BUTTON_DPAD_UP: step = -1
			JOY_BUTTON_A: choose = true
	elif (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT):
		var hit: String = hud.hit_at(event.position)
		if hit=="map":
			_map()
		elif hit.begins_with("story_"):
			map_cursor = int(hit.get_slice("_",hit.get_slice_count("_")-1))
			choose = true
	if step!=0:
		map_cursor = posmod(map_cursor+step,12)
		hud.queue_redraw()
	if choose:
		_map()
		follow_story(map_cursor)

func follow_story(i: int) -> void:
	if i<0 or i>11:
		return
	close_view = false
	set_route(1 if i==11 else 0)
	if i!=11:
		story_goal = i
		refresh(true)
	if i==11 and district.home_lamp.item<0:
		tell("小满席还没开饭。先添一碗汤，回来再看铃。",4.5)
	elif hands:
		tell("手中有器物。先送到下一站，再空手近看。",4.5)
	else:
		tell("已标出"+Stories.title(i)+"。循路到达后，近看便能读到来由。",4.2)

func _help() -> void:
	hud.help_open = not hud.help_open
	_clear_controls()
	hud.queue_redraw()

func _button(command: String) -> bool:
	if completed:
		if command=="resume":
			resume()
		elif command=="leave":
			_finish()
		return true
	match command:
		"action": interact()
		"form": select_setting("form")
		"glaze": select_setting("glaze")
		"route": set_route((destination+1)%WAYNAMES.size())
		"home": set_route(0 if destination==1 else 1)
		"walk","walk_top": toggle_walk()
		"look": _toggle_look()
		"map": _map()
		"quiet": toggle_quiet()
		"night": dark = not dark
		"detail": detail()
		"help": _help()
		"save": checkpoint()
		_: return false
	return true

func can_see_bell() -> bool:
	# 托盘上有东西时，仍让旅人看手中这件。
	return on_return and not hands and district.home_lamp.item>=0

func can_read_story() -> bool:
	return story_near>=0 and not hands and not on_return and nearby<0 and gate_id.is_empty()

func _read_story() -> void:
	var i := story_near
	var row: Array = Stories.ROWS[i]
	_cancel_walk()
	feet.velocity = Vector3.ZERO
	story_view = i
	lamp_view = false
	close_view = true
	var front := Stories.heading(i)
	settle_yaw = atan2(front.x,front.z)
	settle_left = 0.75
	if district.inspect_site(i):
		if not transient_run and not damaged and saved_revision!=district.batch.revision:
			return
		tell(row[5],6.4)
	else:
		tell(row[6],4.1)

func _toggle_look() -> void:
	if close_view:
		close_view = false
		if story_view==6 and story_near==6:
			_face_kilns()
		return
	overlook = false
	if can_read_story():
		_read_story()
		return
	story_view = -1
	close_view = true
	lamp_view = can_see_bell()
	if not lamp_view:
		return
	_cancel_walk()
	var lamp = district.home_lamp
	settle_yaw = atan2(lamp.basis.z.x,lamp.basis.z.z)
	settle_left = 0.56
	if district.inspect_home():
		if not transient_run and not damaged and saved_revision!=district.batch.revision:
			return # 保留原有的写入失败提示。
		tell("“你给我添碗，我给你留灯。” %s倒扣成了铃。" % lamp.title,5.8)
	else:
		tell("小满席的回礼 · "+lamp.title+"做的碗铃。",3.4)

func detail() -> void:
	district.set_low_detail(not district.low)
	sun.shadow_enabled = not district.low
	eye.far = 355.0 if district.low else 620.0
	tell("已收起远处细饰" if district.low else "已展开瓦当与细木")

func select_setting(option: String, step := 1) -> void:
	var b = district.batch
	if district.choose(option,step):
		tell(str(P.FORMS[b.form][0])+" · "+P.FIRES[b.glaze])
	else:
		tell("在淘土房或溪轮坊，转轮前换器形。" if option=="form" else "挂釉之前，在土房、轮坊或釉室切换窑气。")

func interact() -> bool:
	if not running or completed or inactive:
		return false
	refresh()
	_cancel_walk()
	if on_return:
		if not checkpoint(false) and not transient_run and not damaged:
			return false
		_clear_controls()
		district.set_process(false)
		district.sound.pause_scene(true)
		completed = true
		hud.help_open = false
		hud.queue_redraw()
		return true
	if not gate_id.is_empty():
		set_route(1)
		tell("此段旅途到此。已标出回火庭的来路。")
		return true
	if can_read_story():
		_toggle_look()
		return true
	if nearby<0:
		tell("面向引路纹，走近台前再动手。")
		return false
	var station := nearby
	if not district.act(P.PREFIX+P.WORK[station][0],district.batch.revision):
		tell("再等 %.1f 秒" % wait_time if wait_time>0.0 and station==Batch.NEXT[district.batch.phase] else Batch.WORDS[district.batch.phase])
		return false
	if station==6:
		set_route(1)
	else:
		set_route(0)
	if not damaged and not transient_run and district.batch.revision!=saved_revision:
		tell("本次操作已完成，存档写入失败。可按 F5 重试。")
	else:
		tell(MSG[station])
	return true

func resume() -> void:
	_clear_controls()
	completed = false
	district.set_process(true)
	district.sound.pause_scene(false)
	district.sound.resume_wheel(district.batch)
	set_route(0)
	tell("仍可再烧一炉，也可以沿支路散步。")

func set_route(which: int) -> void:
	_cancel_walk()
	story_goal = -1
	destination = clampi(which,0,WAYNAMES.size()-1)
	refresh(true)

func face_target() -> void:
	if story_near==6 and not close_view:
		_face_kilns()
		return
	var d := waypoint-feet.position
	if absf(d.x)+absf(d.z)>0.12:
		yaw = atan2(-d.x,-d.z)
		pitch = -0.25
	look_time = 0.0
	settle_left = 0.0

func _face_kilns() -> void:
	var d := P.O+Vector3(24.0,10.0,-82.0)-(feet.position+Y*1.45)
	settle_yaw = atan2(-d.x,-d.z)
	settle_left = 1.95
	overlook = true
	look_time = 0.0
	tell("桥下是南汀。对岸，八道窑火沿山脊往上走。",4.8)

func toggle_walk() -> void:
	if walking_guide:
		_cancel_walk()
		return
	refresh(true)
	if (story_goal>=0 and story_near==story_goal) or (story_goal<0 and destination==0 and nearby==Batch.NEXT[district.batch.phase]) or (destination==1 and on_return) or (destination>=2 and gate_id==WAYGATES[destination]):
		tell("已在目的地 · "+prompt)
		return
	# 与屏上指向共用起步段，从路中改道不用折返到身后的节点。
	following = guide.current.slice(guide.index)
	next_stop = 0
	if following.is_empty():
		tell("先回到石道上再循路。")
		return
	close_view = false
	overlook = false
	feet.velocity = Vector3.ZERO
	walking_guide = true
	settle_left = 0.0
	look_time = 0.0
	stuck = 0.0

func refresh(force := false) -> void:
	var p := feet.position
	var b = district.batch
	nearby = district.active_site(p)
	story_near = district.memories.near(p)
	var needs_tray: bool = district.carrying()
	if hands!=needs_tray:
		hands = needs_tray
		_update_tray()
	on_return = district.home_lamp.in_reach(p)
	gate_id = district.gate_near(p)
	var idx: int = Batch.NEXT[b.phase]
	var new_route: int = guide.workshop[idx]
	goal_text = P.WORK[idx][1]
	if story_goal>=0:
		new_route = guide.points[Stories.stop(story_goal)]
		goal_text = Stories.title(story_goal)
	elif destination==1:
		new_route = guide.home
		goal_text = "窑背 · 归灯"
	elif destination>=2:
		new_route = guide.borders[WAYGATES[destination]]
		goal_text = WAYNAMES[destination]+" · 止步处"
	if route_index>=0 and route_index!=new_route and walking_guide:
		_cancel_walk()
	route_index = new_route
	waypoint = guide.direct(p,route_index,force)
	goal_m = guide.remaining
	if walking_guide and next_stop<following.size():
		waypoint = following[next_stop]
	goal_azimuth = _bearing(waypoint-p)
	wait_time = maxf(0.0,(Batch.TIMES[b.phase]-b.elapsed)*0.001)
	accepting = false
	if on_return:
		prompt = "收起行囊" if transient_run or damaged else "保存并结束"
		accepting = true
	elif not gate_id.is_empty():
		prompt = "沿路返回"
		accepting = true
	elif nearby>=0:
		if idx==nearby and wait_time>0.0:
			prompt = "%.1f 秒" % wait_time
		elif idx==nearby:
			prompt = P.WORK[nearby][5]
			accepting = true
		else:
			prompt = "下一站 · "+P.WORK[idx][1]
	elif can_read_story():
		prompt = "收镜" if close_view else ("再看看" if b.seen & (1<<story_near) else Stories.ROWS[story_near][4])
		accepting = true
	else:
		prompt = "停步" if walking_guide else "循路前行"
	if lamp_view and not can_see_bell():
		close_view = false
	if story_view>=0 and (story_view!=story_near or not can_read_story()):
		close_view = false
	hud.queue_redraw()

func _bearing(d: Vector3) -> float:
	if d.x*d.x+d.z*d.z<0.0225:
		return 0.0
	return wrapf(yaw-atan2(-d.x,-d.z),-PI,PI)

func _walk_to(delta: float) -> void:
	if next_stop>=following.size():
		_cancel_walk()
		return
	var d := following[next_stop]-feet.position
	d.y = 0
	var length := d.length()
	if length<0.056:
		next_stop += 1
		if next_stop>=following.size():
			_cancel_walk()
			feet.velocity = Vector3.ZERO
			refresh(true)
			if destination==0 and nearby>=0 and look_time<=0.0:
				settle_yaw = wrapf(float(P.WORK[nearby][4]),-PI,PI)
				settle_left = 0.49
			elif story_goal>=0 and story_near==story_goal and look_time<=0.0:
				var front := Stories.heading(story_goal)
				settle_yaw = atan2(front.x,front.z)
				settle_left = 0.53
			return
		d = following[next_stop]-feet.position
		d.y = 0
		length = d.length()
	if length<0.001:
		return
	var dir := d/length
	if look_time<=0.0:
		yaw = lerp_angle(yaw,atan2(-d.x,-d.z),1.0-exp(-5.6*delta))
	var speed := 4.1 if feet.position.distance_squared_to(P.O)<4900.0 else 7.55
	if next_stop==following.size()-1:
		speed = minf(speed,sqrt(25.0*length))
	approach_speed = move_toward(approach_speed,speed,delta*15.0)
	var advance := minf(length,approach_speed*delta)
	var pieces := maxi(1,ceili(advance/0.138))
	for j in range(pieces):
		if not feet.stride(feet.position+dir*(advance/pieces)):
			stuck += delta
			if stuck>0.28:
				_cancel_walk()
				tell("路前有阻挡，手动移到石道再循路。")
			return
	stuck = 0.0

func _physics_process(delta: float) -> void:
	if not running or inactive or completed:
		return
	look_time = maxf(0.0,look_time-delta)
	note_left = maxf(0.0,note_left-delta)
	var arrows := Vector2(int(held.has(KEY_RIGHT))-int(held.has(KEY_LEFT)),int(held.has(KEY_DOWN))-int(held.has(KEY_UP)))
	if not arrows.is_zero_approx() or not game_look.is_zero_approx():
		_turn((arrows+game_look)*delta*2.1)
	if settle_left>0.0:
		settle_left = maxf(0.0,settle_left-delta)
		var speed := 2.3 if overlook else 9.7
		yaw = lerp_angle(yaw,settle_yaw,1.0-exp(-speed*delta))
		var target_pitch := -0.055 if lamp_view else -0.29
		if story_view>=0 and close_view:
			target_pitch = -0.24 if story_view in [3,4,6,8] else -0.59
		if overlook:
			target_pitch = 0.037
		pitch = lerpf(pitch,target_pitch,1.0-exp(-speed*delta))
	var before := feet.travelled
	if walking_guide:
		_walk_to(delta)
	else:
		feet_dir = (Vector2(int(held.has(KEY_D))-int(held.has(KEY_A)),int(held.has(KEY_S))-int(held.has(KEY_W)))+touch_vector+game_move).limit_length(1.0)
		var dir := Basis(Y,yaw)*Vector3(feet_dir.x,0,feet_dir.y)
		feet.walk(delta,dir,held.has(KEY_SHIFT) or pad_run or touch_vector.length()>0.92)
	step_time = fmod(step_time+(feet.travelled-before)*4.13,TAU)
	district.sound.stride(feet.travelled-before)
	if feet.travelled>before:
		overlook = false
	if not is_equal_approx(night,float(dark)):
		night = move_toward(night,float(dark),delta*0.68)
		_illuminate()
	_guide_time += delta
	var refresh_path := _guide_time>0.36
	if refresh_path:
		_guide_time = 0.0
	refresh(refresh_path)
	_pose(delta,true)

func _pose(delta: float, test_obstruction: bool) -> void:
	var t := 1.0-exp(-10.0*delta)
	near_blend = lerpf(near_blend,float(close_view),t)
	var heading := Basis(Y,yaw)
	var frame := heading*Basis(X,pitch)
	var pivot := feet.position+Y*(1.45+0.68*look_back)+heading.x*0.15
	var aim := pivot
	var desired := orbit
	if near_blend>0.0001:
		desired = lerpf(orbit,1.10 if lamp_view else 0.72,near_blend)
		var subject := feet.position+heading*Vector3(0.16,1.06,-0.37)
		if story_view>=0:
			desired = lerpf(orbit,2.05 if story_view in [3,4,6,7,8,9] else 1.65,near_blend)
			subject = district.memories.targets[story_view]-Y*(0.124 if story_view in [2,7,8] else 0.075)
		elif lamp_view:
			subject = district.home_lamp.focus_point()
		elif district.workpiece.visible and district.workpiece.position.distance_to(feet.position)<2.89:
			subject = district.workpiece.position+Y*0.047
		elif nearby>=0:
			subject = P.site(P.WORK[nearby])*Vector3(0,0.91,0.063)
		aim = pivot.lerp(subject,near_blend)
	elif not close_view:
		lamp_view = false
		story_view = -1
	var allowed := desired
	if test_obstruction:
		_camera_sweep.transform = Transform3D(Basis.IDENTITY,aim)
		_camera_sweep.motion = frame.z*desired
		var result := get_world_3d().direct_space_state.cast_motion(_camera_sweep)
		if result.size()==2 and result[0]<1.0:
			allowed = maxf(0.086,desired*result[0]-0.04)
	if allowed<distance:
		distance = allowed
	else:
		distance = lerpf(distance,allowed,t)
	eye.transform = Transform3D(frame,aim+frame.z*distance)
	look_back = lerpf(look_back,float(overlook),1.0-exp(-2.7*delta))
	eye.fov = lerpf(58.0-26.0*look_back,38.0,near_blend)
	_update_tray()

func _update_tray() -> void:
	var heading := Basis(Y,yaw)
	var bob := 0.007*sin(step_time)*minf(1.0,feet.velocity.length()/4.0)
	var tray := Transform3D(heading,feet.position+heading*Vector3(0.19,1.035+bob,-0.39))
	district.tray_pose(tray,hands)
