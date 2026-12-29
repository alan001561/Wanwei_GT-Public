extends SceneTree
const Guest:=preload("res://demo/37_guest.tscn")
const Controller:=preload("37_replay.gd")
const Studios:=preload("37_studios.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var guest:=Guest.instantiate()
	guest.testing=true
	root.add_child(guest)
	var bot:=Controller.new()
	bot.bind(guest)
	await physics_frame
	await physics_frame
	var visits:=Studios.new()
	var ok:=visits.run(bot)
	print("37 六坊往返 ",ok,"，按键与转镜 ",guest.event_count,"，里程 ",visits.report.get("continuous_metres",0.0))
	guest.queue_free()
	await process_frame
	quit(0 if ok else 1)
