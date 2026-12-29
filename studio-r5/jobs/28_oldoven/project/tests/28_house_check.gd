extends SceneTree
const Scene=preload("res://demo/28_walk.tscn")
const House=preload("28_house.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	var house:=House.new(demo)
	await house.run(self)
	print("28 两层通行 ",house.done,"，断言 ",house.checks,"，问题 ",house.errors.size())
	demo.free()
	quit(0 if house.done and house.errors.is_empty() else 1)
