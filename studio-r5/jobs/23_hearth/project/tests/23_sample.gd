extends SceneTree

## 用演示层本身执行首段路线，沿用同一台第三人称相机。这里不申请图形输出。
const Visit = preload("res://demo/23_visit.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Slot = preload("res://demo/23_slot.gd")
var visit
var r
var failed := []
var steps := 0
var meters := 0.0
var peaks := 0.0
var shortest := 10.0
var original_camera: int
var worst := ""

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		printerr("23 首菜往返只允许在无窗口隔离演示中执行。")
		quit(2)
		return
	call_deferred("_begin")

func require(ok: bool, detail: String) -> void:
	if not ok:
		print("23 中断检查 ",detail)
		failed.append(detail)

func _go(target: Vector3) -> bool:
	var from_point: Vector3 = visit.p
	var count := maxi(1,ceili(target.distance_to(from_point)/.086))
	var direct := target - from_point
	var head := atan2(-direct.x,-direct.z)
	for i in range(1,count+1):
		var at := from_point.lerp(target,float(i)/count)
		var old: Vector3 = visit.p
		var next: Vector3 = r.walk(old,at-old)
		if at.distance_to(next)>.022:
			require(false,"脚步偏离 %s -> %s 目标 %s 障碍 %s" % [str(old),str(next),str(at),r.walker.obstruction(at)])
			return false
		steps += 1
		meters += old.distance_to(next)
		visit.p = next
		visit.socket.position = next
		r.set_focus(next)
		visit.yaw = lerp_angle(visit.yaw,head,.118)
		var prev: Vector3 = visit.cam.position
		visit._camera(1.0/60)
		if prev.distance_to(visit.cam.position) > peaks:
			worst = "脚点 %s　机位 %s 至 %s　目标 %s" % [visit.p,prev,visit.cam.position,visit.aim]
		peaks = maxf(peaks,prev.distance_to(visit.cam.position))
		shortest = minf(shortest,visit.distance)
		if visit.cam.get_instance_id() != original_camera:
			require(false,"中途更换相机")
			return false
		if steps % 12 == 0:
			var q := PhysicsRayQueryParameters3D.create(visit.aim,visit.cam.position,1)
			var hit: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				require(false,"相机穿阻挡 %s" % str(next))
				return false
	return true

func _begin() -> void:
	visit = Visit.instantiate()
	root.add_child(visit)
	visit.test_mode = true
	visit.forced_stop = true
	visit.slot.configure(true,"sample_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	r = visit.region
	original_camera = visit.cam.get_instance_id()
	await physics_frame
	await physics_frame
	require(visit.p == Vector3(-32,-228,116),"起点")
	require(visit.slot.read(r).is_empty() and visit.slot.error=="尚无本地档","新档未隔离")
	var route := []
	for e in r.atlas.links:
		if e[1]=="main":
			route = e[2]
	for i in range(1,route.size()):
		if not _go(Walk.vec(route[i])):
			break
		if i == 1:
			visit.command("act")
			require(r.table.ledger.pantry==1 and not r.gallery.samples[0].visible,"取藕后篮边食材未改变")
			visit.command("act")
			require(r.table.ledger.pantry==1,"重复取材")
	visit.command("act")
	require(r.table.ledger.phase=="simmer","未能开锅")
	r.advance(1.25)
	require(visit.save_visit(false),"火中存档")
	r.advance(3.0)
	visit._load()
	require(absf(r.table.ledger.heat-1.25)<.001 and r.table.ledger.phase=="simmer","火候重载")
	r.advance(1.57)
	require(r.table.ledger.phase=="ready" and r.gallery.serving.visible,"出锅表现")
	print("23 路线 A　取藕、开灶、火中重读、出锅　",snappedf(meters,.01)," 米")
	var chair: Dictionary = r.atlas.seats[15]
	_go(Walk.vec(chair.approach))
	visit.command("act")
	require(visit.seat==15 and r.table.ledger.phase=="feast","入席")
	require(visit.save_visit(false),"开宴中存退")
	var path: String = visit.slot.active
	visit.command("rise")
	require(visit.seat==-1 and r.table.ledger.phase=="ready","离席暂存餐食")
	visit._load()
	require(visit.seat==15 and visit.socket.position.distance_to(Walk.vec(chair.position))<.002 and r.table.ledger.phase=="feast","开宴重进坐标")
	visit.command("pack")
	var receipt: Dictionary = r.snapshot()
	for i in range(11):
		visit.command("pack")
	require(receipt==r.snapshot() and r.table.packed()==1,"重复打包")
	require(visit.save_visit(false),"打包存档")
	var clean: Dictionary = visit.slot.read(r)
	if not clean.is_empty():
		var broken := clean.duplicate(true)
		broken.n = clean.n+1
		broken.hearth.erase("seat")
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(Slot.envelope(broken))
		f.close()
		visit._load()
		var why: String = " ".join(visit.slot.diagnostics)
		require(why.contains("23_hearth.seat") and r.snapshot()==receipt,"缺字段定位或恢复滞后")
		print("23 故障注入　删去 seat 后重算外层校验　",why.get_slice("　",1),"　回读完整册 ",visit.slot.serial)
	else:
		require(false,"缺字段前置档缺失")
	visit.pitch = .12
	_go(Walk.vec(route.back()))
	for i in range(route.size()-2,-1,-1):
		if not _go(Walk.vec(route[i])):
			break
	_go(Walk.vec(r.by_id["23_hearth_share"].position))
	visit.command("act")
	visit.command("act")
	require(r.table.packed()==0 and r.table.ledger.shared==1 and r.gallery.gift.visible and r.gallery.returns[0].visible,"带回留灯/重复留菜")
	_go(Vector3(-32,-228,124))
	visit.command("act")
	require(visit.overlay=="finished" and not visit.slot.active.is_empty(),"返回点存退")
	visit.command("accept")
	visit._load()
	require(r.table.ledger.shared==1 and r.gallery.returns[0].visible and visit.p==Vector3(-32,-228,124),"重进后留灯")
	# 以每次 0.086 米、每秒 60 次和 4.25 弧度每秒的上限检查，另留收镜缓冲。
	require(peaks <= .60 and shortest > 1.2,"首菜固定路线上出现异常急缩或近距遮挡")
	print("23 路线 B　同一相机跟随　采样步 ",steps,"　距离 ",snappedf(meters,.01)," 米　最大相邻机位变化 ",snappedf(peaks,.001)," 米　最短镜距 ",snappedf(shortest,.01)," 米")
	print("23 最大变化处　",worst)
	print("23 结果　错误 ",failed.size(),"　无窗口相机射线检查，不含彩色画面")
	visit.queue_free()
	await process_frame
	quit(0 if failed.is_empty() else 1)
