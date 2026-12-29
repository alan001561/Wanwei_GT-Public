extends SceneTree
const Play=preload("res://tests/39_guest.gd")
func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var user=Play.new(self)
	var ok:bool=await user.run()
	quit(0 if ok else 1)
