extends SceneTree
const Suite=preload("res://tests/40_assets_suite.gd")

func _initialize() -> void:
	call_deferred("_execute")

func _execute() -> void:
	var suite=Suite.new()
	var ok:bool=await suite.run(self)
	quit(0 if ok else 1)
