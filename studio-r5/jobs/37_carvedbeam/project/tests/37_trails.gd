extends SceneTree
const Demo:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Trails:=preload("37_long.gd")
const Journal:=preload("res://demo/37_journal.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var guest=Demo.instantiate()
	guest.testing=true
	guest.journal=Journal.new("ways_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id()))
	root.add_child(guest)
	var bot:=Replay.new()
	bot.bind(guest)
	await physics_frame
	await physics_frame
	var trails:=Trails.new()
	trails.setup(bot)
	var ok:=trails.run()
	print("37 路网 ",ok," ",JSON.stringify(trails.result()))
	print("射线 ",bot.ray_samples," 超差 ",bot.misses," ",bot.physics_ray_mismatches)
	guest.queue_free()
	await process_frame
	quit(0 if ok else 1)
