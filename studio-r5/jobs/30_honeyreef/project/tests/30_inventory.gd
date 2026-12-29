extends SceneTree
const Cases=preload("res://tests/30_famine.gd")
func _initialize() -> void:
	var suite:=Cases.new()
	var failed:=suite.run()
	quit(1 if failed or suite.tests<100 else 0)
