extends SceneTree
const Suite:=preload("33_windows.gd")
func _initialize():
	var suite:=Suite.new()
	quit(0 if suite.run() else 1)
