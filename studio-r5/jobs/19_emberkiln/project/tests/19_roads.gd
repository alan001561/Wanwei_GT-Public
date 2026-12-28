extends "verify.gd"

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	var ok: bool = await verify_roads()
	await close_guest()
	print("通口回归 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if ok and issues.is_empty():
		print("19_ROADS_OK")
		quit(0)
	else:
		quit(1)
