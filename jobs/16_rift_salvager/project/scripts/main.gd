extends Node2D

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const PickupScript = preload("res://scripts/pickup.gd")
const FxScript = preload("res://scripts/fx.gd")
const BackdropVisualScript = preload("res://scripts/backdrop_visual.gd")
const AudioManagerScript = preload("res://scripts/audio_manager.gd")
const HudScript = preload("res://scripts/hud.gd")
const REQUIRED_ENERGY := 50
const WELL_RADIUS := 92.0

var player: CharacterBody2D
var camera: Camera2D
var extraction_position := Vector2(0, -22)
var extraction_active := false
var wave := 0
var wave_state := "boot"
var enemies_alive := 0
var spawn_queue := 0
var spawn_timer := 0.0
var intermission_timer := 0.0
var objective := "定位潮汐核心"
var screen_shake_amount := 0.0
var hud: Control
var hud_banner: Label
var hud_volume: Label
var volume_timer := 0.0
var hud_banner_timer := 0.0
var extraction_ring: Node2D
var audio_manager: Node
var external_glow: Sprite2D
var run_ended := false
var elapsed := 0.0
var kills := 0
var stop_ticks := 0
var pending_stop := 0
var post: ShaderMaterial
var impact := 0.0
var banner_tween: Tween
var visual_rng := RandomNumberGenerator.new()

func _ready() -> void:
	randomize()
	visual_rng.randomize()
	RenderingServer.set_default_clear_color(Color("#06101a"))
	_build_world()
	_build_hud()
	audio_manager = AudioManagerScript.new()
	audio_manager.name = "Audio"
	add_child(audio_manager)
	if audio_manager.audio_enabled:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_close_game, CONNECT_ONE_SHOT)
	player = PlayerScript.new()
	player.name = "Player"
	player.position = Vector2(0, 300)
	add_child(player)
	player.shot_fired.connect(_on_shot_fired)
	player.dash_triggered.connect(_on_dash)
	player.took_damage.connect(_on_player_damage)
	player.player_died.connect(_on_player_died)
	player.energy_changed.connect(func(_value): hud.charge_pulse = 1.0)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.zoom = Vector2(0.92, 0.92)
	camera.position = Vector2.ZERO
	camera.ignore_rotation = true
	player.add_child(camera)
	camera.reset_smoothing()
	_create_extraction_zone()
	start_next_wave()

func _close_game() -> void:
	# Allow the audio driver to consume the stop commands before shutting down.
	audio_manager.stop_all()
	await get_tree().create_timer(0.15, true, false, true).timeout
	get_tree().quit()

func _process(delta: float) -> void:
	impact = maxf(0.0, impact-delta*6.0)
	post.set_shader_parameter("impact",impact)
	if volume_timer > 0.0:
		volume_timer = maxf(volume_timer - delta, 0.0)
		hud_volume.modulate.a = minf(volume_timer * 4.0, 1.0)
	if run_ended:
		return
	elapsed += delta
	if hud_banner_timer > 0.0:
		hud_banner_timer -= delta
		hud_banner.modulate.a = clamp(hud_banner_timer * 2.0, 0.0, 1.0)
	if screen_shake_amount > 0.0:
		screen_shake_amount = move_toward(screen_shake_amount, 0.0, delta * 22.0)
		camera.offset = Vector2(visual_rng.randf_range(-1.0, 1.0), visual_rng.randf_range(-1.0, 1.0)) * screen_shake_amount
	else:
		camera.offset = camera.offset.move_toward(Vector2.ZERO, delta * 30.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	var layer := [KEY_F1, KEY_F2, KEY_F3].find(event.keycode)
	if layer >= 0 and audio_manager.audio_enabled:
		var level: int = audio_manager.cycle_volume(["Ambience", "Music", "SFX"][layer])
		hud_volume.text = "%s  %d%%" % [["环境", "音乐", "动作"][layer], level]
		hud_volume.modulate.a = 1.0
		volume_timer = 1.6
		return
	if run_ended:
		if event.physical_keycode == KEY_R or event.keycode == KEY_R:
			get_tree().reload_current_scene()
		return
	if event.is_action_pressed("extract") and extraction_active and _in_well() and player.energy >= REQUIRED_ENERGY:
		extraction_ring.complete = true
		audio_manager.play_music_pulse(480.0)
		_finish(true)

func _in_well() -> bool:
	return player.global_position.distance_squared_to(extraction_position) <= WELL_RADIUS * WELL_RADIUS

func hit_stop(ticks: int) -> void:
	if not run_ended:
		pending_stop = maxi(pending_stop, clampi(ticks, 2, 6))
		impact = maxf(impact,.4 if ticks<=2 else 1.0)

func _physics_process(delta: float) -> void:
	if run_ended:
		return
	# Hits can arrive before or during physics. Commit once at the start of
	# the next complete step, keeping colliders and input listeners registered.
	var was_frozen := stop_ticks > 0
	stop_ticks = maxi(stop_ticks - 1, pending_stop)
	pending_stop = 0
	if was_frozen != (stop_ticks > 0):
		get_tree().call_group("combat", "set_physics_process", stop_ticks == 0)
	if stop_ticks > 0:
		return
	_process_wave(delta)
	if extraction_active:
		_process_extraction()

func _finish(success: bool) -> void:
	run_ended = true
	stop_ticks = 0
	pending_stop = 0
	camera.offset = Vector2.ZERO
	wave_state = "escaped" if success else "lost"
	get_tree().call_group("combat", "set_physics_process", false)
	objective = "回收完成" if success else "机体离线"
	hud_banner.position.y = 152.0
	show_banner(("%s %d 能量   ·   击破 %d   ·   用时 %.1f 秒" % [
		"已带回" if success else "损失", player.energy, kills, elapsed]), 999.0)

func _build_world() -> void:
	var background := Sprite2D.new()
	background.name = "Backdrop"
	background.texture = load("res://assets/generated/backdrop.svg")
	background.scale = Vector2(2.18, 2.18)
	background.position = Vector2.ZERO
	background.z_index = -4
	add_child(background)
	external_glow = Sprite2D.new()
	external_glow.name = "GodotGlowMapSupplement"
	external_glow.texture = load("res://assets/external/godot_glow_map.webp")
	external_glow.scale = Vector2(3.8, 3.8)
	external_glow.modulate = Color(0.12, 0.72, 0.78, 0.055)
	external_glow.z_index = -3
	add_child(external_glow)
	var visual := BackdropVisualScript.new()
	visual.name = "MaterialDetails"
	add_child(visual)
	var relay := Sprite2D.new()
	relay.name = "BlenderSalvageRelay"
	relay.texture = load("res://assets/generated/salvage_relay.png")
	relay.position = Vector2(520, -150)
	relay.scale = Vector2(0.68, 0.68)
	relay.modulate = Color(0.78, 0.94, 0.95, 0.92)
	relay.z_index = 1
	add_child(relay)

func _create_extraction_zone() -> void:
	extraction_ring = Node2D.new()
	extraction_ring.name = "ExtractionRing"
	extraction_ring.position = extraction_position
	extraction_ring.z_index = 2
	extraction_ring.set_script(load("res://scripts/extraction_zone.gd"))
	extraction_ring.radius = WELL_RADIUS
	add_child(extraction_ring)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var shader_rect := ColorRect.new()
	layer.add_child(shader_rect)
	shader_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = preload("res://shaders/post_process.gdshader")
	shader_rect.material = post
	hud = HudScript.new()
	hud.game = self
	layer.add_child(hud)
	hud_volume = Label.new()
	hud_volume.position = Vector2(990, 625)
	hud_volume.size = Vector2(256, 32)
	hud_volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_volume.add_theme_color_override("font_color", Color("#ffca80"))
	hud.add_child(hud_volume)
	hud_banner = Label.new()
	hud_banner.position = Vector2(362, 21)
	hud_banner.size = Vector2(556, 44)
	hud_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_banner.add_theme_font_size_override("font_size", 18)
	hud_banner.add_theme_color_override("font_color", Color("#e8ffff"))
	hud.add_child(hud_banner)

func show_banner(text: String, duration: float) -> void:
	hud_banner.text = text
	hud_banner_timer = duration
	hud_banner.modulate.a = 1.0
	if banner_tween:
		banner_tween.kill()
	hud_banner.pivot_offset = hud_banner.size*.5
	hud_banner.scale = Vector2.ONE*.87
	banner_tween = create_tween()
	banner_tween.tween_property(hud_banner,"scale",Vector2.ONE,.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func start_next_wave() -> void:
	if wave >= 3:
		begin_extraction()
		return
	wave += 1
	wave_state = "spawning"
	spawn_queue = 4 + wave * 3
	spawn_timer = 0.1
	objective = "清除第 %d 波失控哨兵" % wave
	show_banner("波次 %d  //  失控单位接近" % wave, 1.8)
	if is_instance_valid(audio_manager):
		audio_manager.play_music_pulse(110.0 + wave * 18.0)

func _process_wave(delta: float) -> void:
	if wave_state == "spawning":
		spawn_timer -= delta
		if spawn_queue > 0 and spawn_timer <= 0.0:
			_spawn_enemy()
			spawn_queue -= 1
			spawn_timer = 0.32 if spawn_queue > 0 else 0.0
		if spawn_queue == 0:
			wave_state = "combat"
	elif wave_state == "combat" and enemies_alive <= 0 and spawn_queue <= 0:
		wave_state = "intermission"
		intermission_timer = 2.5
		objective = "波次完成：系统自动校准中"
		player.weapon_damage += 4
		player.max_health += 10
		player.health = min(player.max_health, player.health + 18)
		show_banner("校准完成  //  武器输出提升", 1.5)
	elif wave_state == "intermission":
		intermission_timer -= delta
		if intermission_timer <= 0.0:
			start_next_wave()

func _spawn_enemy() -> void:
	var enemy := EnemyScript.new()
	var angle := randf() * TAU
	var radius := randf_range(600.0, 850.0)
	enemy.position = Vector2(cos(angle), sin(angle) * 0.72) * radius
	enemy.setup(player, "elite" if wave >= 2 and (spawn_queue==1 or randf()<.2) else "normal", wave)
	add_child(enemy)
	enemy.defeated.connect(_on_enemy_defeated)
	enemies_alive += 1

func _on_enemy_defeated(position: Vector2, elite: bool) -> void:
	if run_ended:
		return
	kills += 1
	enemies_alive = max(0, enemies_alive - 1)
	spawn_fx(position, "death", Color(1.0, 0.56, 0.28) if elite else Color(0.42, 0.94, 1.0), 0.38)
	$MaterialDetails.remember(position, false, visual_rng.randf() * TAU)
	play_sfx(205.0 if elite else 330.0, 0.13, 0.12)
	var pickup_chance := 0.72 if elite else 0.34
	if kills%3==0 or randf() < pickup_chance:
		var pickup := PickupScript.new()
		pickup.position = position.clamp(Vector2(-998,-478),Vector2(998,538))
		pickup.setup("energy", 12 if elite else 7)
		add_child.call_deferred(pickup)
	if elite and randf() < 0.45:
		var repair := PickupScript.new()
		repair.position = (position + Vector2(22, 0)).clamp(Vector2(-998, -478), Vector2(998, 538))
		repair.setup("repair", 18)
		add_child.call_deferred(repair)

func begin_extraction() -> void:
	wave_state = "extraction"
	extraction_active = true
	extraction_ring.active = true
	for item in get_tree().get_nodes_in_group("cores"):
		item.recall(player)
	show_banner("潮汐核心已暴露  //  撤离井上线", 3.0)
	if is_instance_valid(audio_manager):
		audio_manager.play_music_pulse(240.0)

func _process_extraction() -> void:
	if player.energy < REQUIRED_ENERGY:
		objective = "核心回收中 · 还需 %d 能量" % (REQUIRED_ENERGY - player.energy)
	elif _in_well():
		objective = "已抵达撤离井"
	else:
		objective = "沿信标返回撤离井"

func _on_shot_fired(origin: Vector2, direction: Vector2, damage: int) -> void:
	var projectile := ProjectileScript.new()
	projectile.setup(origin, direction, damage, player)
	add_child(projectile)

func _on_dash(position: Vector2) -> void:
	spawn_fx(position, "dash", Color(0.44, 0.96, 1.0), 0.36)
	$MaterialDetails.remember(position, true, player.aim_direction.angle())
	spawn_fx(position,"dust",Color.WHITE,.31)
	screen_shake(3.5)

func _on_player_damage(_amount: int) -> void:
	hit_stop(5)
	show_banner("装甲受损  //  维持移动", 0.65)

func _on_player_died() -> void:
	_finish(false)

func spawn_fx(position: Vector2, kind: String, tint: Color, duration := 0.28) -> void:
	var fx := FxScript.new()
	fx.position = position
	fx.seed_angle = visual_rng.randf() * TAU
	fx.setup(kind, tint, duration)
	add_child(fx)

func screen_shake(amount: float) -> void:
	screen_shake_amount = max(screen_shake_amount, amount)

func play_sfx(frequency: float, duration: float, volume: float) -> void:
	if is_instance_valid(audio_manager):
		audio_manager.play_sfx(frequency, duration, volume)

