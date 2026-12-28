extends Node3D
## 金蕊岩城独立入口。模块保有账本，演示根只持有输入、镜头、照明和已打开的菜单。
const MOVER = preload("20_motion.gd")
const CAMERA = preload("20_camera.gd")
const GUIDE = preload("20_guide.gd")
const SUN = preload("20_sun.gd")
const STORE = preload("20_store.gd")
const HUD = preload("20_hud.gd")
const KEYS := {
	KEY_E:"use",KEY_ENTER:"use",KEY_ESCAPE:"back",KEY_M:"map",KEY_B:"journal",
	KEY_G:"guide",KEY_R:"face",KEY_L:"low",KEY_N:"night",KEY_T:"mute",
	KEY_LEFT:"prev",KEY_RIGHT:"next",KEY_F:"page",KEY_V:"tower"
}
const PAD := {
	JOY_BUTTON_A:"use",JOY_BUTTON_B:"back",JOY_BUTTON_X:"guide",JOY_BUTTON_Y:"map",
	JOY_BUTTON_DPAD_LEFT:"prev",JOY_BUTTON_DPAD_RIGHT:"next",JOY_BUTTON_START:"back",
	JOY_BUTTON_RIGHT_SHOULDER:"face",JOY_BUTTON_BACK:"journal",JOY_BUTTON_LEFT_SHOULDER:"page",JOY_BUTTON_RIGHT_STICK:"tower"
}
const MOVEMENT := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]
const PREVIEWS := ["blend","trade","return","end","workshop"]
@onready var area = get_node("20_saffron")
@onready var cam: Camera3D = get_node("20_saffron_Camera")
var feet := MOVER.new()
var rig := CAMERA.new()
var nav := GUIDE.new()
var lights := SUN.new()
var hud := HUD.new()
var store
# 测试在场景进树前指定全新隔离槽。无窗口直启也不访问试玩档。
var test_key := ""
var ready_for_play := false
var no_hud := false
var lite := false
var night := 0.0
var touch_mode := false
var menu := ""
var big_map := false
var recipes := [[2,2,2],[3,2,1],[3,1,2],[2,1,3],[1,2,3],[1,3,2],[2,3,1],[1,1,4],[4,1,1],[1,4,1]]
var recipe_index := 0
var journal_index := 0
var shop_book := false
var shop_index := 0
var road_book := false
var post_index := 0
var offer := {}
var nearby := {}
var pending_site := ""
var pending_ticket := -1
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick := Vector2.ZERO
var look_id := -1
var held := {}
var looking := false
var focused := true
var _pad := -1
var _pad_reset := false
var _last_step := 0.0
var _refresh := 0.0
var _snap := true
var _saved_serial := -1
var _touch_buttons := {}
var pin_target := ""

func _ready() -> void:
	if not area._loaded or not area.build_error.is_empty():
		push_error("20_saffron 独立入口无法接入本区")
		return
	if DisplayServer.get_name()=="headless" and test_key.is_empty():
		test_key = "headless_%s_%s" % [OS.get_process_id(),Time.get_ticks_usec()]
	store = STORE.new(test_key)
	var state: Dictionary = store.read()
	if not state.is_empty() and area.restore(state):
		_saved_serial = int(area.ledger.data.serial)
	feet.setup(area,area.get_node("Spawn").position)
	add_child(feet)
	add_child(lights)
	lights.setup(area)
	nav.setup(area)
	area.set_focus(feet.position)
	get_node("20_saffron_Interface").add_child(hud)
	hud.setup(self)
	touch_mode = DisplayServer.is_touchscreen_available()
	area.drying_ready.connect(_on_timers_ready)
	Input.joy_connection_changed.connect(_pad_changed)
	_choose_pad()
	ready_for_play = true
	refresh()
	rig.watch(feet.position,area.island(area.index.landmarks[0].position),true)
	cam.transform = Transform3D(Basis(Vector3.RIGHT,rig.pitch+rig.tilt),feet.position+Vector3(.31,2.5,4.25))
	if not store.diagnostics.is_empty():
		hud.info(store.status,false,6)
	elif state.is_empty():
		hud.info("风塔前有一畦新蕊。靠近按 E 采摘，或按 G 另选去处。",true,5.8)
	else:
		hud.info("归灯还亮着。按 B 翻看上次的香簿。")
	print("20_saffron 独立试玩已就绪 · ",store.status," · 出生点 ",feet.position," · 实物点 ",area.sites.size())

func refresh() -> void:
	if not ready_for_play:
		return
	nearby = area.site_at(feet.position)
	nav.update(feet.position)
	_refresh = .115
	hud.queue_redraw()

func _on_timers_ready() -> void:
	# 复花和风干到点不产生交易票号。区域只在计时归零时发一次信号，同帧合并留档。
	if ready_for_play:
		_save()
		refresh()

func _choose_pad() -> void:
	var devices := Input.get_connected_joypads()
	_pad = -1 if devices.is_empty() else devices[0]

func _pad_changed(_device: int,_connected: bool) -> void:
	clear_input()
	_choose_pad()

func clear_input() -> void:
	held.clear()
	stick = Vector2.ZERO
	stick_id = -1
	look_id = -1
	_touch_buttons.clear()
	looking = false
	_pad_reset = true
	feet.speed = Vector2.ZERO

func _notification(what: int) -> void:
	if not ready_for_play:
		return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused = false
		clear_input()
		if menu in PREVIEWS:
			_show("")
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		clear_input()
		focused = true

func _pad_vector(x_axis: int,y_axis: int) -> Vector2:
	if _pad<0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_pad,x_axis),Input.get_joy_axis(_pad,y_axis))
	return v.normalized()*clampf((v.length()-.18)/.82,0,1)

func _physics_process(delta: float) -> void:
	if not ready_for_play:
		return
	var p := _pad_vector(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
	var look := _pad_vector(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
	if _pad_reset and p.is_zero_approx() and look.is_zero_approx():
		_pad_reset = false
	if menu.is_empty() and focused:
		var move := Vector2(int(held.has(KEY_D))-int(held.has(KEY_A)),int(held.has(KEY_S))-int(held.has(KEY_W)))
		var run := held.has(KEY_SHIFT) or stick.length()>.92
		if not _pad_reset:
			move += p
			rig.rotate_view(look*delta*2.19)
			run = run or (_pad>=0 and Input.is_joy_button_pressed(_pad,JOY_BUTTON_LEFT_SHOULDER))
		feet.steer(move+stick,rig.yaw,run,delta)
		if feet.travelled-_last_step>.91:
			_last_step = feet.travelled
			area.sound.cue("foot")
	cam.transform = rig.sample(get_world_3d().direct_space_state,feet.position,delta,_snap)
	_snap = false
	lights.update(feet.position,night,lite)
	_refresh -= delta
	if _refresh<=0:
		refresh()
	_update_pin()

func _update_pin() -> void:
	pin_target = ""
	if not menu.is_empty() or nav.target.is_empty() or nav.length>29.0 or nav.length<1.1:
		return
	var point: Dictionary = area.sites[nav.target]
	if absf(point.stand.y-feet.position.y)>3.3:
		return
	var destination: Vector3 = point.position+Vector3.UP*.41
	if cam.is_position_behind(destination):
		return
	# 空间查询放在物理帧。路标遇到墙、楼板或拱脚只留转向提示，避免隔墙出现动手菱标。
	var query := PhysicsRayQueryParameters3D.create(cam.global_position,destination,1|8)
	query.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.position.distance_to(destination)<.09:
		pin_target = nav.target

func _show(value: String,site: Dictionary={}) -> void:
	clear_input()
	menu = value
	pending_site = site.get("id","")
	pending_ticket = int(area.ledger.data.serial)+1 if not site.is_empty() else -1
	offer = area.ledger.quote() if menu=="trade" else {}
	if menu=="blend":
		recipe_index = maxi(0,recipes.find(area.ledger.data.last_mix))
	elif menu=="journal":
		journal_index = maxi(0,area.ledger.data.batches.size()-1)
		shop_book = false
		road_book = false
		if not area.ledger.data.stamps.is_empty():
			post_index = int(area.ledger.data.stamps[-1])
		if not area.ledger.data.stories.is_empty():
			shop_index = int(area.ledger.data.stories[-1])
	elif menu=="map":
		var p: Vector3 = feet.position-area.ORIGIN
		big_map = absf(p.x)>78.0 or absf(p.z)>70.0
	hud.taps.clear()
	refresh()

func _save() -> bool:
	var state: Dictionary = area.snapshot()
	if not store.write(state):
		hud.info("未能留档 · "+store.status,false,6.5)
		return false
	_saved_serial = int(state.serial)
	return true

func _apply(id: String,options: Dictionary={},ticket: int=-1) -> void:
	var result: Dictionary = area.use_site(id,feet.position,options,ticket)
	if not result.ok:
		area.sound.cue("cancel")
	hud.info(result.message,result.ok,5.7 if result.message.length()>23 else 3.5)
	if result.ok and int(result.serial)!=_saved_serial:
		_save()
	refresh()

func _open_site() -> void:
	refresh()
	if nearby.is_empty() or area.blocked(feet.position):
		hud.info("再走近些，站到手艺人留出的地方。",false)
		return
	if nearby.kind=="story" and int(nearby.shop) in area.ledger.data.stories:
		_show("workshop",nearby)
		return
	if nearby.kind=="post" and int(nearby.post) in area.ledger.data.stamps:
		hud.info(nearby.body,true,6.5)
		return
	if nearby.kind=="trade" and area.ledger.quote().is_empty():
		hud.info("先配一包三味香，行商才好开价。",false)
		return
	if nearby.kind=="blend" and area.ledger.data.powder<1:
		hud.info("研好一筛干蕊才能配香。",false)
		return
	if nearby.kind in PREVIEWS:
		_show(nearby.kind,nearby)
	else:
		_apply(nearby.id)

func _confirm() -> void:
	var kind := menu
	var id := pending_site
	var ticket := pending_ticket
	var options := {}
	var shop_action: bool = nearby.get("kind","")=="story"
	if shop_action:
		options.workshop = true
	if kind=="trade":
		options.quote = offer.duplicate(true)
	elif kind=="blend":
		options.mix = recipes[recipe_index].duplicate()
	_show("")
	var expected: String = nearby.get("kind","")
	if expected=="story" and int(nearby.shop) in area.ledger.data.stories:
		expected = "workshop" if kind=="workshop" else nearby.service
	if nearby.get("id","")!=id or expected!=kind or area.blocked(feet.position) or ticket!=int(area.ledger.data.serial)+1:
		hud.info("地点或货签已变，请重新查看。行囊保持原样。",false)
		return
	match kind:
		"return":
			if _save():
				area.sound.cue("return")
				_show("finished")
		"end":
			nav.set_mode(1)
			refresh()
			_face()
			hud.info("循路回城，在归灯台歇脚。")
		"workshop":
			match nearby.service:
				"mill","taste":
					_apply(id,options,ticket)
				"trade","blend":
					if nearby.service=="trade" and area.ledger.quote().is_empty():
						hud.info("带着一包香囊再来，行商就能给你看价。",false)
					elif nearby.service=="blend" and area.ledger.data.powder<1:
						hud.info("等研出一份粉，再来借线缝囊。",false)
					else:
						_show(nearby.service,nearby)
				"night":
					command("night")
					area.sound.cue("return")
					hud.info("灯芯挑亮，已是夜市。" if night>0 else "归灯渐暗，天窗透亮。")
				"map","journal":
					_show(nearby.service)
				_:
					hud.info(nearby.after)
		"trade","blend":
			_apply(id,options,ticket)

func _face() -> void:
	if not nav.target.is_empty():
		rig.vista = false
		var v: Vector3 = nav.next-feet.position
		if v.length_squared()<.2:
			v = area.sites[nav.target].position-feet.position
		if Vector2(v.x,v.z).length()>.04:
			rig.yaw = atan2(-v.x,-v.z)
		rig.pitch = -.23

func command(action: String) -> void:
	if not ready_for_play or not focused or action.is_empty():
		return
	match action:
		"back":
			if menu in PREVIEWS:
				area.sound.cue("cancel")
				hud.info("收起手边的东西，行囊没有变化。")
			_show("help" if menu.is_empty() else "")
		"use":
			if menu.is_empty():
				_open_site()
			elif menu in PREVIEWS:
				_confirm()
			elif menu=="finished":
				get_tree().quit()
			elif menu=="journal" and (shop_book or road_book):
				if road_book:
					nav.find_post(post_index)
				else:
					nav.visit(shop_index)
				_show("")
				_face()
				hud.info("循路找「"+nav.label+"」。按 G 回到随香走。")
			else:
				_show("")
		"page":
			if menu=="map":
				nav.cycle_trail(feet.position)
				big_map = nav.trails.selected!=3
				refresh()
			elif menu=="journal":
				var old: bool = shop_book
				shop_book = not shop_book and not road_book
				road_book = old
		"prev","next","zoom":
			var step := -1 if action=="prev" else 1
			if menu=="blend":
				recipe_index = posmod(recipe_index+step,recipes.size())
			elif menu=="journal":
				if shop_book:
					shop_index = posmod(shop_index+step,area.index.houses.size())
				elif road_book:
					post_index = posmod(post_index+step,12)
				else:
					journal_index = posmod(journal_index+step,maxi(1,area.ledger.data.batches.size()))
			elif menu=="map":
				big_map = not big_map
			elif menu.is_empty():
				rig.rotate_view(Vector2(step*.28,0))
		"map","journal":
			_show("" if menu==action else action)
		"guide":
			if menu in ["","map"]:
				nav.cycle()
				refresh()
				hud.info("路标 · "+nav.modes[nav.mode])
		"face":
			refresh()
			_face()
		"tower":
			if menu not in ["","help"]:
				return
			_show("")
			var here: Vector3 = feet.position-area.ORIGIN
			if absf(here.y)<.35 and absf(here.x)<=23.5 and here.z>=-2 and here.z<=35.9:
				rig.watch(feet.position,area.island(area.index.landmarks[0].position))
			else:
				hud.info("回到归灯台或南坡前的空场，就能望见风塔。")
		"night":
			night = 1.0-night
			area.set_night(night)
			lights.update(feet.position,night,lite)
		"low":
			lite = not lite
			area.set_low_detail(lite)
			lights.update(feet.position,night,lite)
		"mute":
			area.sound.set_mute(not area.sound.muted)
	hud.queue_redraw()

func _touch(event: InputEventScreenTouch) -> void:
	touch_mode = true
	var key := hud.hit(event.position)
	if event.pressed:
		if not key.is_empty():
			_touch_buttons[event.index] = key
		elif menu.is_empty() and event.position.x<hud.size.x*.45 and stick_id<0:
			stick_origin = event.position
			stick_id = event.index
		elif menu.is_empty() and look_id<0:
			look_id = event.index
	else:
		if event.index==stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		if event.index==look_id:
			look_id = -1
		var pressed: String = _touch_buttons.get(event.index,"")
		_touch_buttons.erase(event.index)
		if not event.canceled and pressed==key and not key.is_empty():
			command(key)

func _input(event: InputEvent) -> void:
	if not ready_for_play or not focused:
		return
	if event is InputEventKey and not event.echo:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if key in MOVEMENT:
			if event.pressed and menu.is_empty():
				held[key] = true
			else:
				held.erase(key)
		elif event.pressed:
			command(KEYS.get(key,""))
	elif event is InputEventJoypadButton and event.pressed:
		_pad = event.device
		command(PAD.get(event.button_index,""))
	elif event is InputEventScreenTouch:
		_touch(event)
	elif event is InputEventScreenDrag and menu.is_empty():
		if event.index==stick_id:
			stick = ((event.position-stick_origin)/(58.0*hud.basis_scale)).limit_length()
		elif event.index==look_id:
			var pixels: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
			rig.rotate_view(pixels*.0043)
	elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			looking = event.pressed and menu.is_empty()
		elif event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:
				command(hud.hit(event.position))
			elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				var direction := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
				rig.distance = clampf(rig.distance+direction*.42,1.86,6.3)
	elif event is InputEventMouseMotion and looking and menu.is_empty():
		var pixels: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
		rig.rotate_view(pixels*.0042)
