extends "verify.gd"

# 所有故障都只写这一次运行新建的两个测试册。历史样本只读，绝不枚举试玩目录。
const Store = preload("res://19_demo/19_store.gd")
const Zone = preload("res://districts/glass_deep/19_emberkiln/module.tscn")
var production: Dictionary
var legacy := "res://tests/19_lamp_v1/19_fire_1.json"
var legacy_digest := ""
var malformed := 0
var test_store: RefCounted
var owner_before := ""
var owner_after := ""

func _write_invalid(n: int, body: String) -> bool:
	if not test_store.folder.begins_with("res://.19_local/proof/19_entry_") or not test_store.folder.ends_with(key+"/"):
		return false
	var f := FileAccess.open(test_store.path(n),FileAccess.WRITE)
	if not f:
		return false
	f.store_string(body)
	f.close()
	return true

func _wrong_state(z: Node3D) -> void:
	var valid: Dictionary = z.snapshot()
	for name in Batch.KEYS:
		var damaged := valid.duplicate(true)
		damaged.erase(name)
		z.restore(damaged)
		expect(z.last_error.contains("/"+name) and z.snapshot()==valid,"逐字段缺失 "+name)
		malformed += 1
	for pair in [["schema",2],["owner","19_别区"],["owner",true],["owner",[]],["phase",-1],["phase",1.1],
			["glaze",3],["seen",4096],["last",24],["form",NAN],["elapsed",INF],["revision",false],
			["shelf",null],["issued",77],["served",43],["elapsed",4800]]:
		var bad := valid.duplicate(true)
		bad[pair[0]] = pair[1]
		z.restore(bad)
		expect(z.last_error!="" and z.snapshot()==valid,"无效值不污染 "+str(pair))
		malformed += 1
	var alien := valid.duplicate(true)
	alien.glaze = 1-int(alien.glaze)
	z.restore(alien)
	expect(z.last_error.contains("同号异物") and z.snapshot()==valid,"同序号不能换釉")
	var stale := valid.duplicate(true)
	stale.elapsed -= 1
	z.restore(stale)
	expect(z.last_error.contains("旧快照") and z.batch.elapsed==2899,"保温同号旧时间拒绝")
	z.restore(valid)
	expect(z.last_error=="" and z.snapshot()==valid,"同号同物安全重放")
	print("缺字段与恶值 ",malformed," 组，同号异物和毫秒回退均拒绝，收火前保持 ",z.batch.elapsed," ms")

func _reenter() -> bool:
	var z = guest.district
	var b := Batch.new()
	for i in range(4):
		b.commit(P.PREFIX+P.WORK[i][0],b.revision)
		if i==1:
			b.advance(2.35)
	b.advance(9.549)
	z.restore(b.snapshot())
	production = z.snapshot()
	_wrong_state(z)
	tap(KEY_F5)
	var number: int = guest.store.generation
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(z.sound.asleep and not z.is_processing() and guest.store.generation==number,"失焦不改同一册")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(not z.sound.asleep and z.batch.elapsed==2899,"回焦未补烧")
	var node_count := z.get_child_count() as int
	for turn in range(3):
		guest.remove_child(z)
		await physics_frame
		expect(not z.is_inside_tree() and z.sound.stopped and z.snapshot()==production,"卸载时不改账")
		guest.add_child(z)
		z.restore(production)
		await physics_frame
		await physics_frame
		expect(z.get_child_count()==node_count and z.snapshot()==production and not z.sound.stopped,"同一实例再次入树不多建节点")
		for stream in z.sound.beds:
			expect(stream.playing and not stream.stream_paused,"换区恢复床声 "+stream.name)
	z.advance_local(0.001)
	expect(z.batch.phase==Batch.Phase.REST and z.batch.issued==0,"复入后一毫秒只转余温")
	z.advance_local(4.8)
	z.set_focus(P.site(P.WORK[4])*Vector3(0,0,1.43))
	var ticket: int = z.batch.revision
	var successes := 0
	for attempt in range(120):
		if z.act(P.PREFIX+"cool",ticket if attempt%2==0 else z.batch.revision):
			successes += 1
	expect(z.batch.phase==Batch.Phase.HELD and successes==1 and z.batch.issued==1,"取盅 120 次只入账一次")
	# 只测挂点矩阵。复用本区 Marker 的坐标作为无外形测试面，不生成或冒用角色。
	var holder := Marker3D.new()
	holder.name = "19_承托矩阵核验"
	guest.add_child(holder)
	var offset := Transform3D(Basis(Vector3.UP,0.26),Vector3(0.012,0.003,0.042))
	z.tray_pose(Transform3D(Basis.IDENTITY,P.O+Vector3.UP),true)
	z.bind_hand(holder,offset)
	var max_error := 0.0
	for step in range(24):
		holder.transform = Transform3D(Basis(Vector3.UP,step*0.186),P.O+Vector3(0.12,1.05+0.018*cos(step),-0.7))
		z.advance_local(DT)
		var expected := holder.global_transform*offset
		max_error = maxf(max_error,expected.origin.distance_to(z.workpiece.global_position))
		expect(not z.carry.visible and z.workpiece.visible and z.workpiece.global_transform.is_equal_approx(expected),"仅挂点跟随 "+str(step))
	holder.free()
	z.advance_local(DT)
	expect(z.carry.visible and z.batch.issued==1,"挂点释放后回托盘")
	print("同实例卸载重挂三次，取盅请求 120 次，成功 ",successes,"。24 个无外形矩阵最大位置差 %.6f m，角色未验。" % max_error)
	test_store = guest.store
	return issues.is_empty()

func _faults() -> bool:
	var z = guest.district
	var newest: int = test_store.generation
	var number := newest+1
	var good: Dictionary = z.snapshot()
	var pristine := FileAccess.get_sha256(test_store.path(newest))
	var missing := good.duplicate(true)
	missing.erase("elapsed")
	var bad := JSON.stringify({"n":number,"state":missing})
	var invalid := [
		["{}", "摘要不符"],
		[JSON.stringify({"data":"ok","sha256":1}),"摘要不符"],
		[JSON.stringify({"data":bad,"sha256":"错误"}),"摘要不符"],
		[JSON.stringify({"data":bad,"sha256":bad.sha256_text()}),"/elapsed"],
		["x".repeat(32769),"无法读取"],
	]
	for row in invalid:
		if not expect(_write_invalid(number,row[0]),"只写本次故障册"):
			return false
		var recovered: Dictionary = test_store.read_best()
		expect(test_store.generation==newest and recovered.get("issued")==1 and str(test_store.messages).contains(row[1]),"损坏单册恢复 "+row[1])
		expect(FileAccess.get_sha256(test_store.path(newest))==pristine,"完整上册未动")
		print("坏册 ",number," · ",row[1],"，恢复 ",newest)
	expect(test_store.save(good) and test_store.read_best().issued==1 and test_store.messages.is_empty(),"回退修复可读")
	# 两份都坏时由入口识别并保持只读。仅破坏本次自测新建的两页。
	for slot in range(2):
		expect(_write_invalid(slot,JSON.stringify({"data":str(slot)+"_损坏","sha256":"_"})),"构造双坏册")
	owner_before = FileAccess.get_sha256(test_store.path(0))+FileAccess.get_sha256(test_store.path(1))
	return issues.is_empty()

func _readonly() -> bool:
	expect(guest.damaged and guest.store.generation==0,"拒绝覆盖两册皆坏")
	tap(KEY_F5)
	expect(guest.note.contains("保留"),"明确提示保留")
	if not go(0):
		return false
	tap(KEY_E)
	expect(guest.district.batch.phase==Batch.Phase.CLAY,"只读时仍可游览")
	tap(KEY_R)
	if not go(7):
		return false
	tap(KEY_E)
	owner_after = FileAccess.get_sha256(test_store.path(0))+FileAccess.get_sha256(test_store.path(1))
	expect(guest.completed and guest.store.generation==0 and owner_before==owner_after,"两坏册保留，离开不写")
	print("双坏册首尾摘要一致 ",owner_before==owner_after,"，保留原测试样本，不新开试玩档")
	return issues.is_empty()

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	legacy_digest = FileAccess.get_sha256(legacy)
	var ok: bool = await boot() and await _reenter()
	if ok:
		ok = _faults()
	await close_guest()
	if ok:
		ok = await boot() and _readonly()
		await close_guest()
	expect(FileAccess.get_sha256(legacy)==legacy_digest and legacy_digest.length()==64,"旧册仍只读")
	print("存退回归 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if ok and issues.is_empty():
		print("19_BOOKS_OK")
		quit(0)
	else:
		quit(1)
