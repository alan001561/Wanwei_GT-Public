extends Node3D

const Pilot := preload("pilot.gd")
const STARTS := {
	KEY_4: [Vector2(-16398,-1024),-PI/2.0,"西口东进"],
	KEY_5: [Vector2(-15490,-1122),PI/2.0,"背风靠泊"],
	KEY_6: [Vector2(-10246,-245),PI,"双汊入湾"],
	KEY_7: [Vector2(-4082,-768),PI/2.0,"西返归航"]
}
@onready var module: Node3D = $CeladonModule
@onready var player: CharacterBody3D = $Player
var pilot := Pilot.new()
var sea: MeshInstance3D
var tide := 0.0
var berths: Array = []
var berthed := -1
var _entry := KEY_4
var _focused := true
var _wait_release := false

var _night_amount := 0.0
var _low_detail := false
var _environment: Environment
var _sun: DirectionalLight3D
var _status_label: Label
var _hint_label: Label
var _interaction_lock := false
var _last_message := "西进港航线已标记：先看海鸟，再看陶焰。"

func _ready() -> void:
	_create_environment()
	_preview_water()
	add_child(pilot)
	pilot.setup(module)
	berths = JSON.parse_string(FileAccess.get_file_as_string(module.ROOT+"route.json")).berths
	_create_ui()
	module.set_focus(player.position)
	_snap_to_village()

func _process(_delta: float) -> void:
	module.set_focus(pilot.position if pilot.active else player.position)
	_update_lighting()
	_update_ui()

func _physics_process(delta: float) -> void:
	if not _focused: return
	var throttle := int(Input.is_key_pressed(KEY_W))-int(Input.is_key_pressed(KEY_S))
	var steer := int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	var braking := Input.is_key_pressed(KEY_SPACE)
	if _wait_release:
		if throttle == 0 and steer == 0 and not braking:
			_wait_release = false
			player.accepts_input = true
		return
	if pilot.active:
		pilot.pilot_step(throttle,steer,braking,delta)

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		pilot.stop()
		_release_keys()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true

func _release_keys() -> void:
	_wait_release = true
	player.accepts_input = false

func _unhandled_input(event: InputEvent) -> void:
	if not _focused: return
	if pilot.active and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		pilot.look_offset(event.relative)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_N:
			_night_amount = 1.0 if _night_amount < 0.5 else 0.0
			module.set_night(_night_amount)
			pilot._paint.set_shader_parameter("night",_night_amount)
		KEY_L:
			_low_detail = not _low_detail
			module.set_low_detail(_low_detail)
			pilot._paint.set_shader_parameter("simple",_low_detail)
		KEY_4, KEY_5, KEY_6, KEY_7:
			_sail(event.keycode)
		KEY_T:
			_level(-0.45 if tide == 0.0 else (0.45 if tide < 0.0 else 0.0))
		KEY_R:
			if pilot.active: _sail(_entry)
		KEY_F:
			_transfer()
		KEY_1:
			_snap_to_village()
		KEY_2:
			_snap_to_boat()
		KEY_3:
			_snap_to_high_watch()
		KEY_E:
			if not pilot.active: _try_interact()

func _create_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#b7e0ed")
	_environment.fog_enabled = true
	_environment.fog_density = 0.0017
	_environment.fog_light_color = Color("#bddee7")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#8fc2bd")
	_environment.ambient_light_energy = 0.72
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.name = "CeladonDemoEnvironment"
	world.environment = _environment
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.name = "WarmWestSun"
	_sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	_sun.light_color = Color("#d9f4e8")
	_sun.light_energy = 1.35
	_sun.shadow_enabled = true
	add_child(_sun)

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CeladonHUD"
	add_child(layer)
	var panel := ColorRect.new()
	panel.position = Vector2(22.0, 20.0)
	panel.size = Vector2(660.0, 132.0)
	panel.color = Color(0.02, 0.12, 0.14, 0.82)
	layer.add_child(panel)
	_status_label = Label.new()
	_status_label.position = Vector2(40.0, 34.0)
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color("#e7e7d3"))
	layer.add_child(_status_label)
	_hint_label = Label.new()
	_hint_label.position = Vector2(40.0, 111.0)
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color("#a9d7c2"))
	layer.add_child(_hint_label)

func _update_ui() -> void:
	if pilot.active:
		var h: float = module.floor_height(pilot.position)
		var sounding := "无实测海床" if not is_finite(h) else "水深 %.2f 米"%(tide-h)
		var pilot_hint := "左青双盏 · 右橙单盏" if -pilot.basis.z.x>0.0 else "左橙单盏 · 右青双盏"
		if absf(pilot.basis.z.x) < 0.6:
			pilot_hint = "循双弧门靠泊" if pilot.basis.z.z<0 else "循湾口双灯出海"
		if _near_berth()>=0:
			pilot_hint = "F 系缆登岸" if absf(pilot.speed_mps)<=0.9 else "已近接驳点，空格刹停"
		_status_label.text = "青瓷汀 · %s　%s\n航速 %.1f 米/秒　试潮 %+.2f 米　%s\n%s"%[
			STARTS[_entry][2],"夜" if _night_amount>0.5 else "昼",pilot.speed_mps,tide,sounding,
			pilot_hint if pilot.warning.is_empty() else pilot.warning]
		_hint_label.text = "W/S 进退　A/D 掌舵　空格 停　右键 环视　T 试潮　N 昼夜　L 分档　R 重试　1 步行"
		return
	var nearest := _nearest_anchor(2.8)
	var focus_text := "靠岸步行｜果埠渔村"
	if berthed == 0:
		focus_text = "背风埠｜潮尺旁"
	elif player.position.distance_to(Vector3(-10246, 1.54, -124.5)) < 8.0:
		focus_text = "船面机位｜礁石避风坞"
	elif player.position.distance_to(Vector3(-10216, 25.4, 20)) < 16.0:
		focus_text = "高坡机位｜归航灯列"
	_status_label.text = "青瓷汀  ·  %s\n%s\n%s" % [
		focus_text,
		"夜间" if _night_amount > 0.5 else "日间",
		_last_message
	]
	_hint_label.text = ("E 交互　" if not nearest.is_empty() else "")+("F 登船　" if berthed>=0 else "")+\
		"WASD 移动　右键 转向　1–3 机位　4 西口　5 避风　6 果埠　7 西返　N 夜　L 分档"

func _nearest_anchor(max_distance: float) -> Dictionary:
	var nearest := {}
	var best := max_distance
	for record in module.anchors():
		var distance := player.position.distance_to(record.get("position", Vector3.ZERO))
		if distance < best:
			best = distance
			nearest = record
	return nearest

func _try_interact() -> void:
	if _interaction_lock:
		return
	var nearest := _nearest_anchor(2.8)
	if nearest.is_empty():
		_last_message = "沿树下小路向北，穿过瓷门就是码头。"
		return
	_interaction_lock = true
	_last_message = module.activate_anchor(String(nearest.get("id", "")))
	await get_tree().create_timer(0.45).timeout
	_interaction_lock = false

func _update_lighting() -> void:
	if _environment == null:
		return
	_environment.ambient_light_energy = lerpf(0.72, 0.28, _night_amount)
	_environment.background_color = Color("#b7e0ed").lerp(Color("#07161e"), _night_amount)
	_environment.fog_light_color = _environment.background_color
	_sun.light_energy = lerpf(1.35, 0.18, _night_amount)
	_sun.light_color = Color("#d9f4e8").lerp(Color("#526a83"), _night_amount)

func _snap_to_village() -> void:
	_walk()
	player.place(Vector3(-10240,0,-111),Vector3(-10240,5.7,-91))
	_last_message = "靠岸步行机位：树下小路通向渔舍、腌渍坊与井台。"

func _snap_to_boat() -> void:
	_walk()
	player.place(Vector3(-10246,0,-124.5),Vector3(-10239,5.5,-101))
	_last_message = "船面机位：观察陶焰、浅滩和海鸟群的节奏。"

func _snap_to_high_watch() -> void:
	_walk()
	player.place(Vector3(-10216,0,20),Vector3(-10240,4.5,-95))
	_last_message = "高坡机位：青碧海色、柑树边线和反向回航灯号可同时辨认。"

func _preview_water() -> void:
	var ocean := MeshInstance3D.new()
	sea = ocean
	var plane := PlaneMesh.new()
	# 演示水面覆盖相机远裁面；跨口的外延不写入总装海域。
	plane.size = Vector2(18200,14000)
	ocean.mesh = plane
	ocean.position = Vector3(-10240,0,0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("preview_water.gdshader")
	ocean.material_override = mat
	add_child(ocean)

func _walk() -> void:
	_release_keys()
	pilot.stop()
	pilot.active = false
	pilot.moored = false
	pilot.hide()
	player.sailing = false
	player.camera.make_current()
	berthed = -1
	_level(0)

func _sail(entry: int) -> void:
	_entry = entry
	_release_keys()
	player.sailing = true
	berthed = -1
	pilot.launch(STARTS[entry][0],STARTS[entry][1],tide)
	module.set_focus(pilot.position)
	_last_message = "东进左青双盏、右橙单盏；西返相反。"

func _level(m: float) -> void:
	# 正式 GT 海平面仍为零。只有演示水面、舢板和视觉湿痕参与潮差复测。
	if pilot.active or pilot.moored:
		var at := pilot.position
		at.y = m
		var old := pilot.tide
		pilot.tide = m
		if not pilot._clearance(at,pilot.basis).is_empty():
			pilot.tide = old
			pilot.warning = "先移至深水，再试落潮。"
			return
	tide = clampf(m,-0.45,0.45)
	sea.position.y = tide
	module._preview_level(tide)
	pilot.update_level(tide)

func _near_berth() -> int:
	for i in berths.size():
		var xz: Array = berths[i].water_xz
		if Vector2(pilot.position.x,pilot.position.z).distance_to(Vector2(xz[0],xz[1])) <= 3.3:
			return i
	return -1

func _transfer() -> void:
	if pilot.active:
		var i := _near_berth()
		if i < 0 or absf(pilot.speed_mps)>0.90:
			pilot.warning = "对准潮尺旁的接驳水面，按空格停稳。"
			return
		var xz: Array = berths[i].deck_xz
		var deck := Vector3(xz[0],0,xz[1])
		if module.blocked(deck) or not is_finite(module.floor_height(deck)): return
		berthed = i
		_release_keys()
		pilot.stop()
		pilot.active = false
		pilot.moored = true
		player.sailing = false
		player.place(deck,deck+Vector3(0,2.1,12))
		player.camera.make_current()
		_last_message = "已系缆。给同伴留一碗柑饭，回到接驳处按 F 登船。"
	elif berthed>=0:
		var xz: Array = berths[berthed].deck_xz
		if Vector2(player.position.x,player.position.z).distance_to(Vector2(xz[0],xz[1]))>2.6:
			_last_message = "沿来路回到接驳处再登船。"
			return
		_release_keys()
		player.sailing = true
		pilot.launch(Vector2(pilot.position.x,pilot.position.z),pilot.rotation.y,tide)
		berthed = -1
