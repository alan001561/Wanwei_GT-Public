extends SceneTree
const Scene=preload("res://demo/28_walk.tscn")
const Journey=preload("28_journey.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	await physics_frame
	var journey=Journey.new()
	journey.run(demo)
	var passed:bool=journey.errors.is_empty() and demo.zone.recipe.phase==11
	demo.free()
	quit(0 if passed else 1)
