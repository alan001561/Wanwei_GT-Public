extends SceneTree
const Trial=preload("res://tests/30_travel_case.gd")
func _initialize() -> void:
	call_deferred("test")

func test() -> void:
	var phase:=""
	var series:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="): phase=arg.trim_prefix("--phase=")
		if arg.begins_with("--series="): series=arg.trim_prefix("--series=")
	if not series.is_valid_ascii_identifier() or phase not in ["write","read"]:
		printerr("需指定 --phase=write 或 --phase=read 以及独立测试分册 --series=t编号")
		quit(2)
		return
	var t:=Trial.new(self,series)
	print("真实分册重启  ",phase,"  进程 ",OS.get_process_id(),"  测试册 ",series)
	if phase=="write": await t.write_phase()
	else: await t.read_phase()
	await t.leave()
	print("本进程实走 %.3f 米  检查 %d  失败 %d"%[t.walked,t.checks,t.fails])
	quit(1 if t.fails>0 or t.checks<15 else 0)
