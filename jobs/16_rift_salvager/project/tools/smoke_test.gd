extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		push_error(why)

func restart() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	current_scene._unhandled_key_input(key)
	await scene_changed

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
	Input.action_press("extract")
	await process_frame
	check(not game.run_ended,"远处禁止撤离")
	unit.position=game.extraction_position
	await process_frame
	await process_frame
	Input.action_release("extract")
	check(game.wave_state=="escaped" and game.extraction_ring.complete,"撤离与结算")
	if not game.run_ended:
		quit(1)
		return
	await restart()
	game = current_scene
	check(game.wave==1 and game.kills==0 and not game.run_ended,"通关重开")
	game.player.take_damage(110)
	check(game.wave_state=="lost" and game.player.health==0,"死亡结算")
	await restart()
	game=current_scene
	check(game.player.health==100 and game.wave==1 and not game.extraction_active,"死亡重开")
	if DisplayServer.get_name()!="headless":
		for bus in ["SFX","Ambience","Music"]:
			check(AudioServer.get_bus_index(bus)>=0,bus)
		check(game.audio_manager.ambience_player.playing,"环境声播放")
	for i in range(15):
		await process_frame
	print("RIFT ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
