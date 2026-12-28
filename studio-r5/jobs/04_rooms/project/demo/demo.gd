extends Node3D

const MODULE_SCENE := preload("res://districts/glass_tide/modules/04_rooms/module.tscn")

var module: Node3D
var camera: Camera3D
var room_index := 0
var rooms: Array
var feet := Vector3.ZERO
var night := false
var low := false
var shoulder := true
var hud := Label.new()
var sky := Environment.new()
var sun := DirectionalLight3D.new()

func _ready() -> void:
	_build_environment()
	module = MODULE_SCENE.instantiate()
	module.name = "Rooms04"
	add_child(module)
	_build_camera()
	rooms = module.interior_manifest()
	add_child(hud)
	hud.position = Vector2(24,20)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	_cycle_room(0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		camera.rotation.y -= event.relative.x*0.003
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.003,-1.32,1.32)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_PAGEUP: _cycle_room(-1)
			KEY_PAGEDOWN: _cycle_room(1)
			KEY_E,KEY_ENTER: module.interact_nearest(feet)
			KEY_C: shoulder = not shoulder
			KEY_N:
				night = not night
				sky.ambient_light_energy = 0.19 if night else 0.62
				sun.light_energy = 0.14 if night else 0.84
				module.set_night(float(night))
			KEY_L:
				low = not low
				module.set_low_detail(low)

func _physics_process(delta: float) -> void:
	var motion := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	motion += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var step := Vector3(motion.x,0,motion.y).normalized().rotated(Vector3.UP,camera.rotation.y)*minf(delta*3.25,0.1)
	var origin: Vector3 = rooms[room_index].threshold
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		var candidate: Vector3 = feet+step*axis
		var q := candidate-origin
		if q.z>0 and (absf(q.x)>1.68 or q.z>2.94):
			continue
		if q.z<=0:
			var support: float = module.walk_height(candidate)
			if not is_finite(support):
				continue
			candidate.y = support
		if not module.blocked(candidate):
			feet = candidate
	module.set_focus(feet)
	var eye := feet+Vector3.UP*1.64
	var requested := eye+camera.basis.z*2.1+camera.basis.x*0.31+Vector3.UP*0.24
	camera.position = module.camera_safe_position(eye,requested) if shoulder else eye
	var mix_zone: Dictionary = module.ambience_at(feet)
	sky.tonemap_exposure = lerpf(sky.tonemap_exposure,mix_zone.exposure,delta*6.0)
	var s: Dictionary = module.room_specs[room_index]
	hud.text = "%s  %s   ·   %s\nWASD 行走   鼠标转向   E 门   C 肩后/近看   PgUp / PgDn 换户   N 日夜   L 低配" % [s.id,s.name,"门前" if mix_zone.weight<0.4 else s.route]

func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	var env := sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#08232d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7ac3c0")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#1f5860")
	env.fog_density = 0.008
	environment.environment = env
	add_child(environment)

	var moon := sun
	moon.name = "MoonFill"
	moon.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	moon.light_color = Color("#93c4d3")
	moon.light_energy = 0.72
	moon.shadow_enabled = true
	add_child(moon)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DebugCamera"
	camera.current = true
	camera.fov = 62.0
	add_child(camera)

func _cycle_room(step: int) -> void:
	room_index = posmod(room_index + step, rooms.size())
	feet = rooms[room_index].threshold+Vector3.BACK*2.62
	camera.position = feet+Vector3.UP*1.64
	camera.rotation = Vector3.ZERO
	module.set_focus(feet)

