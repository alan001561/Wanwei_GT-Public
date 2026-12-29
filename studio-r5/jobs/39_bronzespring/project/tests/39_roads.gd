extends SceneTree

const Play=preload("res://tests/39_guest.gd")
const Traverse=preload("res://tests/39_traverse.gd")
func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var user=Play.new(self)
	await user.start()
	var walk=Traverse.new(user)
	walk.prepare()
	var ok:bool=walk.courts() if "--courts" in OS.get_cmdline_user_args() else walk.gates()
	walk.save_trace()
	await user.close()
	print("三口独立实走检查 %d，失败 %d"%[user.checks,user.errors.size()])
	quit(0 if ok and user.errors.is_empty() else 1)
