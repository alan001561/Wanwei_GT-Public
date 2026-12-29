extends SceneTree

const GUEST:=preload("res://demo/36_guest.tscn")
const SOAK:=preload("res://tests/36_soak.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game=GUEST.instantiate()
	game.set_meta("_36_isolated",true)
	root.add_child(game)
	await physics_frame
	await physics_frame
	var tracer:=SOAK.new()
	tracer.start(game,false)
	var n:=0
	for j in range(84000):
		n+=1
		var dt: float=[.034,.026,.041,.033,.017,.055][j%6]
		if tracer.steer(game,dt):break
	for row in tracer.passed:print(row.id," 累计 %.3f 米，岛内 "%row.metres,row.at)
	var ok: bool=tracer.issue.is_empty() and tracer.passed.size()==SOAK.PATH.size() and game.avatar.odometer>6300.
	if not ok:print("采样路线失配 ",tracer.issue)
	print("长程导行目标 %d / %d，逻辑时步 %d，未采集任何显卡帧数据。"%[tracer.passed.size(),SOAK.PATH.size(),n])
	await game.audio.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)
