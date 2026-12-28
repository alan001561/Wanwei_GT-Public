extends SceneTree

func _init() -> void:
	var results := preload("res://tests/26_kitchen.gd").new().run()
	quit(0 if results.is_empty() else 1)
