extends SceneTree

func _init() -> void:
	call_deferred("go")

func go() -> void:
	var region := preload("res://districts/glass_deep/26_saltchime/module.tscn").instantiate()
	root.add_child(region)
	region.set_process(false)
	var r := preload("res://tests/26_route.gd").new()
	r.start(root,region)
	await physics_frame
	await physics_frame
	r.short_route()
	r.walker.queue_free()
	region.queue_free()
	await process_frame
	quit(0 if r.notes.is_empty() else 1)
