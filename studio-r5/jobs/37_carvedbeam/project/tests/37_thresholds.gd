extends SceneTree
const Demo:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Rooms:=preload("37_rooms.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var guest=Demo.instantiate()
	guest.testing=true
	root.add_child(guest)
	var bot:=Replay.new()
	bot.bind(guest)
	await physics_frame
	await physics_frame
	var rooms:=Rooms.new()
	var ok:=rooms.run(bot)
	print("37 门槛测试 ",ok," ",JSON.stringify(rooms.result()))
	print("射线 ",bot.ray_samples," 超差 ",bot.misses," ",bot.physics_ray_mismatches)
	guest.queue_free()
	await process_frame
	quit(0 if ok else 1)
