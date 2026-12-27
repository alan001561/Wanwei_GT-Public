extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		push_error(why)

func send_key(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = pressed
	Input.parse_input_event(key)

func restart() -> void:
	send_key(KEY_R, true)
	send_key(KEY_R, false)
	await scene_changed

func check_stop(request: int, expected: int) -> void:
	var game = current_scene
	var count := 0
	game.hit_stop(request)
	for tick in range(10):
		await physics_frame
		if game.stop_ticks > 0:
			count += 1
			check(not game.player.is_physics_processing(), "停顿时玩家仍在更新")
		elif count > 0:
			break
	check(count == expected and game.player.is_physics_processing(), "停顿边界或恢复错误")
	print("STOP request=", request, " frozen=", count)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	var unit = game.player
	check(game.wave==1 and unit.health==100,"开局")
	check(game.camera.global_position.is_equal_approx(unit.position),"镜头初始偏差")
	seed(7135)
	var frozen := 0
	var shots := 0
	var bosses := {}
	for frame in range(4800):
		await physics_frame
		if game.run_ended or (game.extraction_active and unit.energy>=50):
			break
		if game.stop_ticks>0:
			frozen+=1
			continue
		var closest: Node2D
		var best := 710.0
		for actor in get_nodes_in_group("combat"):
			if actor.get_script()!=game.EnemyScript or actor.is_queued_for_deletion():
				continue
			if actor.elite:
				bosses[game.wave]=true
			var distance: float = actor.position.distance_to(unit.position)
			if distance<best:
				closest=actor
				best=distance
		if closest and unit.fire_cooldown<=0.0:
			unit.aim_direction = unit.position.direction_to(closest.position)
			unit._fire()
			shots += 1
	print("3WAVE kills=",game.kills," shots=",shots," freeze=",frozen," energy=",unit.energy," hp=",unit.health)
	check(game.kills==30 and game.wave==3 and bosses.size()==2,"三波与精英")
	check(frozen>=60 and shots>30,"弹体碰撞与停顿")
	check(game.extraction_active and unit.energy>=50 and game.extraction_ring.active,"清场回收核心")
	send_key(KEY_E, true)
	await process_frame
	check(not game.run_ended,"远处禁止撤离")
	send_key(KEY_E, false)
	var initial_y: float = unit.position.y
	send_key(KEY_W, true)
	for frame in range(150):
		await physics_frame
		if unit.position.distance_to(game.extraction_position) < 50.0:
			break
	send_key(KEY_W, false)
	check(initial_y - unit.position.y > 200.0 and not game.run_ended, "W 进井后仍需确认")
	send_key(KEY_E, true)
	await process_frame
	await process_frame
	send_key(KEY_E, false)
	check(game.wave_state=="escaped" and game.extraction_ring.complete,"撤离与结算")
	if not game.run_ended:
		quit(1)
		return
	await restart()
	game = current_scene
	check(game.wave==1 and game.kills==0 and not game.run_ended,"通关重开")
	check(game.player.energy == 0 and game.player.weapon_damage == 24 and game.stop_ticks == 0, "重开清空强化、能量与停顿")
	game.player.take_damage(110)
	check(game.wave_state=="lost" and game.player.health==0,"死亡结算")
	await restart()
	game=current_scene
	check(game.player.health==100 and game.wave==1 and not game.extraction_active,"死亡重开")
	await check_stop(0, 2)
	await check_stop(99, 6)
	if DisplayServer.get_name()!="headless" or game.audio_manager.audio_enabled:
		for bus in ["SFX","Ambience","Music"]:
			check(AudioServer.get_bus_index(bus)>=0,bus)
		check(game.audio_manager.ambience_player.playing,"环境声播放")
		check(game.audio_manager.music_player.playing, "音乐播放")
		check(game.audio_manager.ambience_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "底噪循环")
		check(game.audio_manager.music_player.stream.loop, "音乐循环")
	for i in range(15):
		await process_frame
	if game.audio_manager.audio_enabled:
		print("SMOKE audio=", AudioServer.get_driver_name())
		unload_current_scene()
		await create_timer(0.15).timeout
	print("RIFT ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
