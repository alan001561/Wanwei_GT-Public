extends SceneTree
const ENTRY = preload("res://districts/glass_deep/20_saffron/module.tscn")
const WALKER = preload("20_walker.gd")

func _initialize() -> void:
	call_deferred("_probe")

func _probe() -> void:
	var area = ENTRY.instantiate()
	root.add_child(area)
	area.set_process(false)
	var w = WALKER.new()
	w.setup(area,root)
	await physics_frame
	await physics_frame
	var t := Time.get_ticks_msec()
	w.inside()
	var length = w.outer()
	print("米 ",length," 步 ",w.steps," 射线 ",w.rays," 最大偏差 ",w.worst_floor," 历时毫秒 ",Time.get_ticks_msec()-t)
	for issue in w.failures:
		print(issue)
	print("通过路段 ",w.report)
	w.body.queue_free()
	area.queue_free()
	await process_frame
	quit(0 if w.failures.is_empty() else 1)
