extends SceneTree
const Play=preload("res://tests/39_guest.gd")
const Controls=preload("res://tests/39_inputs.gd")
func _initialize() -> void:
	test.call_deferred()
func test() -> void:
	var user=Play.new(self)
	await user.start()
	var c=Controls.new(user)
	await c.run()
	await user.close()
	print("输入检查 %d，失败 %d"%[user.checks,user.errors.size()])
	quit(0 if user.errors.is_empty() else 1)
