extends "res://tests/verify.gd"
## 仅接收复测器生成的本次双进程随机键。首进程由主场景的结束键真正退出。
var exiting := false

func _finalize() -> void:
	if exiting and issues.is_empty():
		print("20_saffron 首进程归灯退出完成")

func _save_road() -> bool:
	if not await _craft():
		return false
	# 携带最初三包的去向走进下层染坊，染布和香簿的两个系统一起过进程边界。
	demo.nav.visit(9)
	demo.refresh()
	if not _guide_walk("石青染坊"):
		return false
	tap()
	check(area.snapshot().stories==[9] and "visit_9" in area.active_tags() and "indigo" in area.active_tags(),"染坊与屋顶联动")
	demo.nav.set_mode(1)
	demo.refresh()
	if not _guide_walk("石青染坊至归灯"):
		return false
	tap()
	tap()
	return check(demo.menu=="finished" and demo.store.generation==15,"选择留档进入结束页")

func _run() -> void:
	start_time = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0].length()!=32 or not args[0].is_valid_hex_number(false) or args[1] not in ["save","load"]:
		print("请用本组复测脚本的 -Restart 参数串行运行。")
		quit(2)
		return
	test_key = "20_process_"+args[0]
	var writing := args[1]=="save"
	var private_store = STORE.new(test_key)
	for i in 2:
		var path: String = private_store.filename(i)
		if not path.begins_with(STORE.TEST_DIR+"20_saffron_test_") or FileAccess.file_exists(path)==writing:
			print("测试键已被使用或待验槽不完整，保留原物。")
			quit(2)
			return
	scene = load(DEMO)
	if not await _open():
		await _finish()
		return
	if writing:
		if not await _save_road() or not issues.is_empty():
			check(false,"首进程退出前验证")
			await _finish()
			return
		var view: Dictionary = area.snapshot()
		print("首进程 · 实际完成 ",checks," 项断言，失败 ",issues.size(),"；归灯第 ",demo.store.generation," 版，票号 ",view.serial,"，染坊 ",view.stories,"，3 批 2 尝 1 售，按 E 结束")
		exiting = true
		tap()
		# quit 会结束整个 SceneTree。若结束键失效，这一帧之后必须报错。
		await process_frame
		exiting = false
		check(false,"归灯结束键没有退出进程")
		await _finish()
		return
	var now: Dictionary = area.snapshot()
	check(demo.store.generation==15 and demo.store.diagnostics.is_empty(),"第二个进程取到最新一代")
	check(now.stories==[9] and "visit_9" in area.active_tags() and "indigo" in area.active_tags(),"跨进程恢复青绸与台面")
	check(now.batches.size()==3 and now.tastes.size()==2 and now.trades.size()==1 and now.coins==7 and now.perfect==1 and now.guest==1,"跨进程试吃和库存守恒")
	check("served" in area.active_tags() and "perfect" in area.active_tags() and "sale_1" in area.active_tags(),"跨进程恢复上菜、灯串和换铺")
	check(area.ledger.count()==0 and demo.menu.is_empty() and demo.feet.position==area.ORIGIN,"重启可自由走动，独立起点不漂移")
	var prior: Dictionary = private_store.decode(FileAccess.get_file_as_string(private_store.filename(1)))
	check(prior.get("generation",-1)==14 and prior.get("state",{})==now,"归灯版与前一自动档内容逐字段相等")
	_input_key(KEY_W,true)
	for i in 10:
		await physics_frame
	_input_key(KEY_W,false)
	var dist: float = demo.feet.position.distance_to(area.ORIGIN)
	check(dist>.02 and area.snapshot()==now,"新进程第一步不重新结算")
	print("新进程 · 第 ",demo.store.generation," 版，票号 ",now.serial,"，走访 ",now.stories,"；实走 %.3f 米，原有茶钱 %d" % [dist,now.coins])
	if issues.is_empty():
		print("20_saffron 新进程读回完成")
	await _finish()
