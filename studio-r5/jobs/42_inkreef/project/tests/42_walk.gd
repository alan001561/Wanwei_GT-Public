extends SceneTree

const Traverse=preload("42_traverse.gd")
const Demo=preload("res://demo/42_guest.tscn")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene=Demo.instantiate()
	scene.storage.test_mode=true
	scene.storage.suffix=str(OS.get_process_id())
	root.add_child(scene)
	current_scene=scene
	for j in 8: await physics_frame
	var journey:=Traverse.new(self,scene)
	var result:=await journey.execute()
	scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if result.errors.is_empty() else 1)
