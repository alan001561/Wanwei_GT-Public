extends SceneTree
const Play=preload("39_guest.gd")
const Follow=preload("39_follow.gd")
func _initialize() -> void:
	check.call_deferred()
func check() -> void:
	var test:=Play.new(self)
	await test.start()
	var run:=Follow.new(test)
	var success:=run.run()
	await test.close()
	print("引路检查 %d，失败 %d"%[test.checks,test.errors.size()])
	quit(0 if success and test.errors.is_empty() else 1)
