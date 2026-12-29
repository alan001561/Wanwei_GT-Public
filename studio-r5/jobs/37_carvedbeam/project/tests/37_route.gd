extends SceneTree
const Demo:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Journal:=preload("res://demo/37_journal.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var guest=Demo.instantiate()
	guest.testing=true
	guest.journal=Journal.new("route_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id()))
	root.add_child(guest)
	var bot:=Replay.new()
	bot.bind(guest)
	await physics_frame
	await physics_frame
	var success:=bot.course()
	if success:
		print("  逆行重过门槛与外廊")
		success=bot.reverse_course()
	print("37 实走 ",success," 事件 ",guest.event_count," 物理步 ",bot.ticks," 里程 ",snappedf(guest.rider.travel,.01),
		" 上下台阶 ",Vector2(bot.max_rise,bot.max_drop)," 镜头收缩步 ",bot.turn_hits)
	print("  物理射线取样 ",bot.ray_samples," 误差 ",bot.misses," ",bot.physics_ray_mismatches)
	guest.queue_free()
	await process_frame
	quit(0 if success else 1)
