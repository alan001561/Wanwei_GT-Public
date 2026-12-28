extends SceneTree
const Scene = preload("res://districts/glass_deep/19_emberkiln/module.tscn")
const Feet = preload("res://19_demo/19_feet.gd")
const Walker = preload("19_walker.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var zone := Scene.instantiate()
	var feet := Feet.new()
	root.add_child(zone)
	zone.set_process(false)
	root.add_child(feet)
	feet.setup(zone)
	await physics_frame
	await physics_frame
	var probe := Walker.new(zone,feet)
	var passed := probe.walk_all()
	print("步行结果 ",passed," · ",probe.errors)
	zone.sound.stop_all()
	feet.queue_free()
	zone.queue_free()
	await preload("19_drain.gd").settle(self)
	if passed:
		print("19_WALK_OK")
	quit(int(not passed))
