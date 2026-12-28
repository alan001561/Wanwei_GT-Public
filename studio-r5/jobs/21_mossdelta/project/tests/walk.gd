extends SceneTree
const Module = preload("res://districts/glass_deep/21_mossdelta/module.tscn")
const Routes = preload("res://tests/21_routes.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var zone=Module.instantiate()
	root.add_child(zone)
	await physics_frame
	await physics_frame
	var ok:=Routes.new().run(zone)
	zone.queue_free()
	await process_frame
	quit(0 if ok else 1)
