extends SceneTree
const Play=preload("res://tests/39_guest.gd")
const Contract=preload("res://tests/39_contract.gd")
func _initialize() -> void:
	test.call_deferred()
func test() -> void:
	var user=Play.new(self)
	await user.start()
	var c=Contract.new(user)
	await c.execute()
	await user.close()
	print("独立接口检查 %d，失败 %d"%[user.checks,user.errors.size()])
	quit(0 if user.errors.is_empty() else 1)
