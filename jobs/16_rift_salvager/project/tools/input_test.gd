extends SceneTree

# Only send physical key and mouse events. Observe gameplay through the same
# scene, collision signals and physics ticks used when launching the project.
var game
var failures := 0
var shots := 0
var dashes := 0
var hits := 0
var firing := false
var held := {}
var cursor := Vector2.ZERO
var cores := 0
var collected := 0
var repairs := 0
var elites := {}
var wave_kills := []
var stops := {}
var levels := {"Ambience": -200.0, "Music": -200.0, "SFX": -200.0}
var audio_count := 0
var test_repair := OS.get_cmdline_user_args().has("--repair-route")
var timed := OS.get_cmdline_user_args().has("--measure-frames")
var review := OS.get_cmdline_user_args().has("--review-frames")
var frame_deltas := PackedInt64Array()
var stamp := 0
var captured := {}

func post_draw() -> void:
	if timed:
		var now := Time.get_ticks_usec()
		if stamp:
			frame_deltas.append(now-stamp)
		stamp=now
	elif review and is_instance_valid(game) and current_scene==game:
		var label := ""
		if game.run_ended:
			label=str(game.wave_state)
		elif game.extraction_active:
			label="extract"
		elif game.enemies_alive>=3 and game.kills>0:
			label="wave-"+str(game.wave)
		if label.is_empty() or captured.has(label):
			return
		var img:=root.get_texture().get_image()
		check(img!=null and img.save_png("user://rift-"+label+".png")==OK,"无法留存实机帧 "+label)
		captured[label]=true

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func key(code: Key, down: bool) -> void:
	if held.get(code, false) == down:
		return
	held[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func aim(world: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	# Input.parse_input_event accepts window pixels, including letterbox offsets.
	var screen: Vector2 = root.get_final_transform() * root.get_canvas_transform() * world
	motion.position = screen
	motion.global_position = screen
	motion.relative = screen - cursor
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if firing else 0
	cursor = screen
	Input.parse_input_event(motion)

func shoot(down: bool) -> void:
	if down == firing:
		return
	firing = down
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.position = cursor
	event.global_position = cursor
	Input.parse_input_event(event)

func release_all() -> void:
	shoot(false)
	for code in held.keys():
		key(code, false)
	Input.flush_buffered_events()

func observe(node: Node) -> void:
	if node.get_script() == game.PickupScript:
		if node.kind == "energy":
			cores += 1
		node.collected.connect(on_collected)
	elif node.get_script() == game.EnemyScript and node.elite:
		elites[game.wave] = true

func on_collected(kind: String, amount: int) -> void:
	if kind == "energy":
		collected += amount
	else:
		repairs += 1

func track_closest() -> void:
	if test_repair and game.wave == 2 and game.player.health > 86:
		# Leave the weapon idle until contact makes an actual repair observable.
		shoot(false)
		return
	var target: Node2D
	var best := 700.0
	var visible := root.get_visible_rect().grow(-6.0)
	for actor in get_nodes_in_group("combat"):
		if actor.get_script() != game.EnemyScript or actor.is_queued_for_deletion():
			continue
		var distance: float = actor.position.distance_to(game.player.position)
		if distance < best and visible.has_point(root.get_canvas_transform() * actor.position):
			target = actor
			best = distance
	if target:
		aim(target.position)
	shoot(target != null)

func frozen_sample(unit: CharacterBody2D) -> Array:
	var sample := [unit.position, unit.velocity, unit.fire_cooldown, unit.dash_cooldown,
		game.spawn_timer, game.intermission_timer, game.spawn_queue]
	for actor in get_nodes_in_group("combat"):
		if not actor.is_queued_for_deletion() and actor.get_script() != game.PickupScript:
			sample.append(actor.position)
	return sample

func meter() -> void:
	for bus in levels:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			levels[bus] = maxf(levels[bus], maxf(AudioServer.get_bus_peak_volume_left_db(index, 0),
				AudioServer.get_bus_peak_volume_right_db(index, 0)))

func verify_mix() -> void:
	var mixer = game.audio_manager
	check(mixer.music_player.playing and mixer.music_player.bus == "Music", "配乐持续播放")
	check(mixer.ambience_player.playing and mixer.ambience_player.bus == "Ambience", "环境声持续播放")
	check(AudioServer.bus_count == audio_count, "重开重复增加音频总线")
	print("INPUT driver=", AudioServer.get_driver_name(), " peaks_db=", levels)
	for i in range(3):
		var bus: String = levels.keys()[i]
		var code: Key = [KEY_F1, KEY_F2, KEY_F3][i]
		var index := AudioServer.get_bus_index(bus)
		check(index >= 0 and levels[bus] > -55.0 and levels[bus] < 0.0, bus + " 无有效电平或过载")
		if index < 0:
			continue
		var gains := []
		for step in [0.5, 0.25, 0.0, 1.0]:
			key(code, true)
			key(code, false)
			Input.flush_buffered_events()
			await physics_frame
			for other in levels:
				var id := AudioServer.get_bus_index(other)
				var expected: float = step if other == bus else 1.0
				var actual := 0.0 if AudioServer.is_bus_mute(id) else db_to_linear(
					AudioServer.get_bus_volume_db(id) - mixer.BUS_DB[other])
				check(is_equal_approx(actual, expected), bus + " 调音影响 " + other)
				if other == bus:
					gains.append(snappedf(actual, 0.01))
		print("INPUT ", bus, " dB=", AudioServer.get_bus_volume_db(index), " gain=", gains)

func restart() -> void:
	var old_id: int = current_scene.get_instance_id()
	key(KEY_R, true)
	key(KEY_R, false)
	Input.flush_buffered_events()
	for tick in range(90):
		await physics_frame
		if current_scene != null and current_scene.get_instance_id() != old_id:
			game = current_scene
			check(game.wave == 1 and game.kills == 0 and game.player.health == 100
				and game.player.energy == 0 and not game.run_ended and not game.extraction_active
				and game.stop_ticks == 0 and get_nodes_in_group("cores").is_empty(), "R 重开残留局内状态")
			return
	check(false, "R 未经输入分发重开")

func run() -> void:
	if timed or review:
		check(not (timed and review) and DisplayServer.get_name()!="headless","实机取样与截图须分开")
		if timed:
			check(not OS.get_cmdline_args().has("--fixed-fps"),"计时不可用固定时间步")
		RenderingServer.frame_post_draw.connect(post_draw)
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	check(change_scene_to_file(entry) == OK, "无法加载默认主场景")
	await scene_changed
	game = current_scene
	seed(7135)
	if game.audio_manager.audio_enabled:
		physics_frame.connect(meter)
		audio_count = AudioServer.bus_count
	check(game.scene_file_path == "res://main.tscn", "主场景路径")
	var unit = game.player
	game.player.shot_fired.connect(func(_at, _direction, _damage): shots += 1)
	game.player.dash_triggered.connect(func(_at): dashes += 1)
	game.player.took_damage.connect(func(_damage): hits += 1)
	node_added.connect(observe)
	var start: Vector2 = unit.position
	await physics_frame
	await physics_frame
	aim(start + Vector2.RIGHT * 200.0)
	for tick in range(43):
		await physics_frame
	print("INPUT spawn=", start, " cursor=", cursor, " viewport=", root.get_mouse_position(),
		" aim=", unit.aim_direction, " camera=", game.camera.get_screen_center_position())
	check(unit.aim_direction.dot(Vector2.RIGHT) > 0.99, "鼠标坐标未到达玩家")
	check(Vector2.UP.rotated(unit.sprite.global_rotation).dot(unit.aim_direction) > 0.99, "机头偏离枪口")
	key(KEY_R, true)
	key(KEY_R, false)
	key(KEY_E, true)
	key(KEY_D, true)
	key(KEY_SPACE, true)
	for tick in range(15):
		await physics_frame
	release_all()
	check(game == current_scene and not game.run_ended and not game.extraction_active, "战斗时提前退出")
	check(unit.position.x > start.x + 80.0 and dashes == 1, "移动与冲刺")
	var frozen := 0
	var streak := 0
	var previous: Array = []
	var last_wave := 1
	for tick in range(5400):
		await physics_frame
		if game.wave > last_wave:
			wave_kills.append(game.kills)
			last_wave = game.wave
		if game.run_ended or (game.extraction_active and get_nodes_in_group("cores").is_empty()):
			break
		if game.stop_ticks > 0:
			frozen += 1
			streak += 1
			var sample := frozen_sample(unit)
			if streak > 1 and sample != previous and not stops.has("moved"):
				check(false, "顿帧时角色、弹体、冷却或出敌时钟仍在推进")
				stops["moved"] = true
			previous = sample
		elif streak > 0:
			stops[streak] = stops.get(streak, 0) + 1
			streak = 0
		track_closest()
	release_all()
	node_added.disconnect(observe)
	wave_kills.append(game.kills)
	print("INPUT waves=", wave_kills, " elites=", elites.keys(), " shots=", shots,
		" dash=", dashes, " damage_events=", hits, " stop=", frozen, " cores=", cores,
		" energy=", collected, " repairs=", repairs, " hp=", unit.health, " at=", unit.position)
	print("INPUT hit-stop physics ticks=", stops)
	check(stops.has(2) and stops.has(4), "普通命中与击破停顿帧数")
	check(wave_kills == [7, 17, 30] and elites.size() == 2, "三波击破及精英")
	check(shots > 30 and frozen >= 60 and unit.weapon_damage == 36 and unit.max_health == 130, "弹道与三次强化")
	check(cores >= 10 and collected >= 70 and unit.energy == collected and game.extraction_active
		and game.extraction_ring.active and get_nodes_in_group("cores").is_empty(), "核心掉落与末波回收")
	if game.run_ended or not game.extraction_active:
		finish()
		return
	if test_repair:
		await collect_repair()
	await walk_to_well()
	if not game.run_ended:
		finish()
		return
	await restart()
	var damage_events := 0
	var hurt_stop := 0
	var longest := 0
	var previous_hp: int = game.player.health
	for tick in range(1800):
		await physics_frame
		hurt_stop = hurt_stop + 1 if game.stop_ticks > 0 else 0
		longest = maxi(longest, hurt_stop)
		if game.player.health < previous_hp:
			previous_hp = game.player.health
			damage_events += 1
		if game.run_ended:
			break
	print("INPUT loss hits=", damage_events, " hp=", game.player.health, " state=", game.wave_state, " stop=", longest)
	check(longest == 5, "受伤 5 帧停顿")
	check(game.wave_state == "lost" and game.player.health == 0 and damage_events > 1, "敌人自然击毁玩家")
	for tick in range(24):
		await physics_frame
	await restart()
	for tick in range(20):
		await physics_frame
	check(game.enemies_alive > 0 and not game.run_ended, "死亡重开后未恢复出敌")
	if game.audio_manager.audio_enabled:
		await verify_mix()
	finish()

func steer(offset: Vector2, margin: float) -> void:
	key(KEY_A, offset.x < -margin)
	key(KEY_D, offset.x > margin)
	key(KEY_W, offset.y < -margin)
	key(KEY_S, offset.y > margin)

func collect_repair() -> void:
	var unit = game.player
	var pack: Area2D
	var farthest := 0.0
	for drop in get_nodes_in_group("combat"):
		if drop.get_script() == game.PickupScript and drop.kind == "repair":
			var distance: float = drop.position.distance_to(game.extraction_position)
			if distance > farthest:
				farthest = distance
				pack = drop
	if not pack:
		check(false, "精英没有掉落维修件")
		return
	var goal := pack.position
	var hp: int = unit.health
	var count := repairs
	for tick in range(400):
		steer(goal - unit.position, 15.0)
		await physics_frame
		if repairs > count:
			break
	release_all()
	for tick in range(18):
		await physics_frame
	print("INPUT repair goal=", goal, " at=", unit.position, " hp=", hp, " -> ", unit.health)
	check(hp < unit.max_health and repairs == count + 1 and unit.health == mini(unit.max_health, hp + 18),
		"实际拾取维修件并恢复 18 装甲")

func walk_to_well() -> void:
	var unit = game.player
	var start: Vector2 = unit.position
	var distance: float = start.distance_to(game.extraction_position)
	key(KEY_E, true)
	for tick in range(6):
		await physics_frame
	check(distance > 200.0 and not game.run_ended, "井外 E 不可结算")
	for tick in range(300):
		var delta: Vector2 = game.extraction_position - unit.position
		steer(delta, 30.0)
		var previous: Vector2 = unit.position
		await physics_frame
		check(previous.distance_to(unit.position) <= unit.speed / 60.0 + 0.1, "撤离移动突变")
		if delta.length() < 48.0 or game.run_ended:
			break
	release_all()
	for tick in range(20):
		await physics_frame
	check(unit.position.distance_to(game.extraction_position) < 92.0 and not game.run_ended, "井外一直按住 E 进井不可误撤")
	key(KEY_E, true)
	key(KEY_E, false)
	for tick in range(6):
		await physics_frame
	release_all()
	print("INPUT walk ", start, " -> ", unit.position, " state=", game.wave_state)
	check(game.wave_state == "escaped" and game.extraction_ring.complete, "按 E 撤离")
	for tick in range(24):
		await physics_frame

func finish() -> void:
	release_all()
	if timed or review:
		RenderingServer.frame_post_draw.disconnect(post_draw)
	if timed:
		var n:=frame_deltas.size()
		check(n>=600,"有效帧不足")
		if n:
			var data:=FileAccess.open("user://rift-frame-us.csv",FileAccess.WRITE)
			check(data!=null,"无法记录逐帧数据")
			if data:
				data.store_line("frame_us")
				for us in frame_deltas:
					data.store_line(str(us))
				data.close()
			frame_deltas.sort()
			print("RIFT DRAW frames=",n," gpu=",RenderingServer.get_video_adapter_name(),
				" size=",root.size," p50/95/99/peak_us=", [frame_deltas[ceili(n*.5)-1],
				frame_deltas[ceili(n*.95)-1],frame_deltas[ceili(n*.99)-1],frame_deltas[-1]])
	if review:
		print("RIFT SHOTS ",captured.keys())
		for label in ["wave-1","wave-2","wave-3","extract","escaped","lost"]:
			check(captured.has(label),"缺少实机画面 "+label)
	if physics_frame.is_connected(meter):
		physics_frame.disconnect(meter)
		unload_current_scene()
		await create_timer(0.15).timeout
	print("RIFT INPUT ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
