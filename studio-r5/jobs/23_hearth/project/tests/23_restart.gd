extends "res://tests/23_pilgrim.gd"

## 每个阶段由新进程单独运行。进程间只有本组 .h23_test 的两册与续读指针。
## 输入投给真实视口，行走、转向、存读、器具与账本均由演示层实现。
const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const STAGES := ["simmer","feast","pack","share","resume"]
const NAMES := ["访遍四坊后留火","续火开席","原席打包","带回留灯","重进验收"]
var stage := -1
var series_key := ""
var room_count := 0
var gift_count := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--h23-stage="):
			stage = STAGES.find(arg.trim_prefix("--h23-stage="))
		if arg.begins_with("--h23-series="):
			series_key = arg.trim_prefix("--h23-series=")
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in args or stage < 0 \
			or series_key.is_empty() or series_key.length() > 42 or not ("case"+series_key.replace("-","_")).is_valid_ascii_identifier():
		printerr("23 冷启动需无窗口、隔离参数、阶段与独立系列名。")
		quit(2)
		return
	call_deferred("_run")

func _store(expected: int) -> bool:
	_tap(KEY_F5)
	if v.slot.serial != expected or v.slot.active != v.slot.path(expected) or not v.slot.error.is_empty():
		return _fail("旅笺没有换入第 %d 次记录 %s" % [expected, v.slot.error])
	return true

func _rooms() -> bool:
	if v.slot.slot != v.slot.series or not v.slot.read(r).is_empty() or not v.slot.diagnostics.is_empty() \
			or FileAccess.file_exists(v.slot.folder+"/"+v.slot.series+".index23"):
		return _fail("本标签已有旅笺，拒绝复写")
	_tap(KEY_H)
	_tap(KEY_J)
	if v.slot.serial != 0 or v.slot.slot == v.slot.series or v.p != v.START or v.overlay != "":
		return _fail("另起旅笺失败")
	for i in range(12):
		_tap(KEY_V)
		if v.overlay != "map" or not v.story_page or v.selection != i:
			return _fail("旧事页未选中下一间 %d" % i)
		_tap(KEY_ENTER)
		if not _follow("story"):
			return false
		var id := "23_hearth_story_%02d" % i
		var shop = r.gallery.workshop
		if v.context.id != id or not shop.active.has(i):
			return _fail("实走到达的店或器具不符 " + id)
		var tool: MeshInstance3D = shop.active[i]
		var initial := tool.transform
		_tap(KEY_E)
		if not _tick(92):
			return false
		if v.reading != i or v.toast != r.by_id[id].line or r.snapshot().stories != (1 << (i+1))-1 \
				or not r.gallery.keepsakes[i].visible or tool.transform == initial or shop.running.has(i):
			return _fail("未完成案前动作、旧事或点灯 " + id)
		var idx: int = Workshop.GIFTS[i]
		if idx >= 0:
			var before: int = r.snapshot().pantry
			_tap(KEY_G)
			var claimed: Dictionary = r.snapshot()
			_tap(KEY_G)
			if r.snapshot() != claimed or claimed.pantry != (before | (1<<idx)) or claimed.pantry == before \
					or r.gallery.offers[i].visible or r.gallery.samples[idx].visible:
				return _fail("案上赠礼重复或未取 " + id)
			gift_count += 1
		room_count += 1
		print("23 按键入室　%02d　%s　%ss　案灯 %d　公厨 %d" % [
			i,v.gallery_names[i],str(Workshop.DURATION[i]),room_count,r.snapshot().pantry])
	if room_count != 12 or gift_count != 8 or r.snapshot().pantry != 255:
		return _fail("案灯或馈赠未齐")
	_tap(KEY_1)
	if not _follow("stove"):
		return false
	_tap(KEY_E)
	if not _tick(105):
		return false
	if r.snapshot().phase != "simmer" or absf(r.snapshot().heat - 1.75) > .0001 or not r.gallery.cookware.broth.visible:
		return _fail("留火时的食材或汤面不符")
	return _store(1)

func _resume() -> bool:
	if v.slot.slot == v.slot.series or not v.slot.active.is_empty() or r.snapshot().stamp != 0 or v.p != v.START:
		return _fail("重进未从空场或原系列启动")
	_tap(KEY_F9)
	var s: Dictionary = r.snapshot()
	if v.slot.serial != stage or v.slot.active != v.slot.path(stage) or not v.slot.diagnostics.is_empty() \
			or s.stories != 4095 or s.pantry != 255 or r.gallery.workshop.seen != 4095 or not r.gallery.workshop.running.is_empty():
		return _fail("磁盘续读不符 " + v.slot.error)
	for lamp in r.gallery.keepsakes:
		if not lamp.visible:
			return _fail("室内回访灯丢失")
	for sample in r.gallery.samples:
		if sample.visible:
			return _fail("已领取的摊位重生")
	for i in r.gallery.offers:
		if r.gallery.offers[i].visible:
			return _fail("馈赠重生")
	var phase: String = ["","simmer","feast","idle","idle"][stage]
	if s.phase != phase or s.made != int(stage >= 3) or s.shared != int(stage >= 4) or r.gallery.rise != 0:
		return _fail("重启阶段、上菜动作或收据异常")
	print("23 从磁盘续读　记录 %d　阶段 %s　脚点 %s　座 %d　火候 %.3f　打包 %d　已留 %d" % [
		v.slot.serial,s.phase,v.p,s.seat,s.heat,s.made,s.shared])
	match stage:
		1:
			var pan = r.gallery.cookware
			if s.dish != 0 or absf(pan.elapsed-1.75) > .0001 or not pan.broth.visible or not pan.ingredients[0].visible \
					or v.context.get("kind") != "stove":
				return _fail("锅中读回后丢失原火候")
			if not _tick(60) or r.snapshot().phase != "simmer" or not _tick(37) or r.snapshot().phase != "ready":
				return _fail("续火提前结算或未出锅")
			if not _follow("seat"):
				return false
			_tap(KEY_E)
			if not _tick(64) or v.seat < 0 or r.snapshot().phase != "feast" or not pan.coaster.visible:
				return _fail("开席时没有托碟或座位")
			return _store(2)
		2:
			if s.dish != 0 or v.seat < 0 or v.seat != s.seat or not r.gallery.serving.visible or not r.gallery.cookware.coaster.visible \
					or v.socket.position != v.Walk.vec(r.atlas.seats[v.seat].position) \
					or r.gallery.serving.position != v.Walk.vec(r.atlas.seats[v.seat].serving):
				return _fail("重启后原席、挂点或上菜有误")
			for i in range(4):
				_tap(KEY_R)
			if v.seat >= 0 or r.table.packed() != 1 or r.snapshot().stamp != s.stamp + 1 or r.gallery.serving.visible:
				return _fail("重启后多次打包")
			return _store(3)
		3:
			if r.table.packed() != 1 or v.seat != -1 or r.gallery.gift.visible:
				return _fail("重启丢失剩菜或提前留菜")
			if not _follow("home_table"):
				return false
			_tap(KEY_E)
			_tap(KEY_E)
			if not _tick(42) or r.snapshot().shared != 1 or r.table.packed() != 0 or not r.gallery.returns[0].visible:
				return _fail("留菜防重失败")
			if not _follow("return"):
				return false
			_tap(KEY_E)
			if completed != 1 or v.overlay != "finished" or v.slot.serial != 4:
				return _fail("存退未结束或未落盘")
		4:
			if v.context.get("kind") != "return" or not r.gallery.gift.visible or r.gallery.gift.mesh != r.gallery.objects.obj_dish_0 \
					or r.table.packed() != 0 or not r.gallery.returns[0].visible:
				return _fail("接引台、菜或灯未恢复")
			for i in range(1,8):
				if r.gallery.returns[i].visible:
					return _fail("多出未结算的灯")
			_tap(KEY_R)
			if r.snapshot() != s:
				return _fail("重进接引台重复打包")
			_tap(KEY_V)
			_tap(KEY_ENTER)
			if not _follow("story"):
				return false
			_tap(KEY_E)
			_tap(KEY_G)
			if r.snapshot() != s or not r.gallery.workshop.running.is_empty() or not r.offered_at(v.context).is_empty():
				return _fail("旧店重进重复领物")
			_tap(KEY_T)
			if not _follow("return") or r.snapshot() != s:
				return _fail("旧店返程丢失原收据")
	return true

func _run() -> void:
	v = Visit.instantiate()
	v.get_node("H23_Wanzao").low = true
	root.add_child(v)
	v.set_physics_process(false)
	r = v.region
	camera = v.cam.get_instance_id()
	r.journey_end.connect(func(): completed += 1)
	await physics_frame
	await physics_frame
	if not v.test_mode or not r.initialized or not g_ok():
		printerr("23 启动条件不符")
		quit(2)
		return
	v.slot.resume_series(true, "restart"+series_key)
	var ok := _rooms() if stage == 0 else _resume()
	print("23 重启结果　%d/5　%s　记录 %d　步数 %d　%.3f 米　镜头射线 %d　异常 %d　%s" % [
		stage+1,NAMES[stage],v.slot.serial,frames,meters,rays,errors,"本阶段通过" if ok and errors==0 else "此后未跑"])
	v.queue_free()
	await process_frame
	quit(0 if ok and errors == 0 else 1)
