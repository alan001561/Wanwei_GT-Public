extends SceneTree

# 此进程只读验收脚本刚建立的隔离档。用户演示档不参与。
const Play=preload("res://tests/39_guest.gd")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	# 与正式演示层相同，先处理关闭动作，再由本进程确认文件和混音器都已收束。
	auto_accept_quit=false
	var args:=OS.get_cmdline_user_args()
	var key:=RegEx.create_from_string("^v[0-9]+_[0-9]+$")
	if args.size()!=1 or key.search(args[0])==null:
		print("需使用同一副本本轮 verify.gd 生成的测试通道。")
		quit(2)
		return
	var user:=Play.new(self)
	user.channel=args[0]
	await user.start()
	var app=user.app
	var store=app.store
	var where:Vector3=app.walk.position
	var s:Dictionary=app.part.snapshot()
	user.expect(store.generation==5 and store._entries().size()==5,"本进程从最新好代进入")
	user.expect(s.servings==1 and s.delivered and s.flavors==511 and s.vessel==9,"已交付的九味与器具保留")
	user.expect(where.distance_to(T.BASE+T.RETURN_POS)<.178 and app.part.nearby()=="home","重新进入位于归灯旁")
	user.expect(app.part.palace.dining.visible and app.part.palace.wet.visible,"重开保留灯和水痕")
	var before:Dictionary={}
	for name in store._entries():before[name]=FileAccess.get_sha256(store.directory.path_join(name))
	if before.size()==5:
		var error:Dictionary=store.read_slot("39_progress_000000004.json")
		user.expect(not error.ok and error.reason.contains("water_ml"),"第四代仍可精确定位")
	user.key(KEY_W,true)
	user.tick(33)
	user.expect(app.walk.position.distance_to(where)>1.,"关窗前曾离开归灯")
	print("重进后关窗前 · 已读第 ",store.generation," 代，记录 ",before.size()," 份")
	root.close_requested.emit()
	root.close_requested.emit()
	var limit:=Time.get_ticks_msec()+2200
	while not app.departed and Time.get_ticks_msec()<limit:await process_frame
	user.expect(app.closing and app.departed and not app.session_ready,"双次关闭只清理一次")
	user.expect(app.walk.keys.is_empty() and app.walk.velocity==Vector3.ZERO,"关窗释放按键和移动")
	user.expect(store._entries().size()==before.size(),"关窗不静默写入新档")
	for name in before:
		user.expect(FileAccess.get_sha256(store.directory.path_join(name))==before[name],"原始记录摘要未变 "+name)
	print("独立进程重进 · 第 %d 代，坐标 %s，交付 %d 份。重复关窗信号，混音器已释放 %s，回读 %d 代摘要"%[store.generation,where,s.servings,app.departed,before.size()])
	await user.close()
	print("跨进程检查 %d，失败 %d"%[user.checks,user.errors.size()])
	if user.errors.is_empty():print("39_REOPEN_PASS")
	quit(0 if user.errors.is_empty() else 1)
