extends "res://tests/verify.gd"
## 独立复用主场景、按键、步进与测试槽回收。只跑花期和共桌读档这一条路径。
const PROBE = preload("20_mother_probe.gd")
const TO_BED := [[0,0,-4.71]]
const TO_TABLE := [[.52,0,-17.08],[.52,0,-11.64]]
const FROM_TABLE := [[.52,0,-11.64],[0,0,-4.71]]
var models := PROBE.new()
var checkpoints := 0

func _fresh_key(key: String) -> bool:
	var pair = STORE.new(key)
	for i in 2:
		var path: String = pair.filename(i)
		if not check(path.begins_with(STORE.TEST_DIR+"20_saffron_test_") and not FileAccess.file_exists(path),"仅使用本次全新测试槽"):
			return false
	test_key = key
	return true

func _observe(label: String,cut: bool,served: bool,perfect: bool) -> bool:
	var reason := models.inspect(area,cut,served,perfect)
	if not check(reason.is_empty(),label+" · "+reason):
		return false
	checkpoints += 1
	var d: Dictionary = area.snapshot()
	print(label," · ",models.measured," · 留档 ",demo.store.generation," 票号 ",d.serial," 余时 %.3f 秒" % d.cooldown)
	return true

func _first_meal() -> bool:
	if not _observe("初到",false,false,false) or not _reach("harvest",TO_BED):
		return false
	tap()
	if not _observe("头采",true,false,false) or not _reach("dry_0"):
		return false
	tap()
	var first: int = demo.store.generation
	var serial: int = area.snapshot().serial
	# 与实玩共用的计时器。所有步长单位为游戏秒，期间不调用保存接口。
	for i in 19:
		area._process(.25)
	check(area.snapshot().racks[0]>0 and demo.store.generation==first,"筛未干时不逐帧写盘")
	area._process(.25)
	check(area.snapshot().racks[0]==0 and area.snapshot().cooldown>0 and demo.store.generation==first+1,"风干完成只存一次，花仍在冷却")
	var disk = STORE.new(test_key)
	check(disk.read()==area.snapshot() and disk.generation==first+1,"风干到点的中间档保留未结束的花期")
	for i in 5:
		area._process(.25)
	check(demo.store.generation==first+2 and area.snapshot().serial==serial,"花开和收筛就绪各保存一次，票号不变")
	if not _observe("首筛就绪",false,false,false):
		return false
	tap()
	if not _reach("mill",[[-13.42,0,-9.28],[-13.42,0,-16.87]]):
		return false
	tap()
	if not _reach("blend"):
		return false
	tap()
	tap()
	if not _reach("taste",TO_TABLE):
		return false
	tap()
	var served: Dictionary = area.snapshot()
	if not check(served.tastes.size()==1 and not served.tastes[0].exact and served.perfect==0 and area.ledger.count()==0,"首尝均分配方，只添共桌灯"):
		return false
	var edition: int = demo.store.generation
	tap()
	check(area.snapshot()==served and demo.store.generation==edition,"空手再试味不增加留档和试味次数")
	return _observe("首尝未合味",false,true,false)

func _flower_cycle() -> bool:
	if not _reach("harvest",FROM_TABLE):
		return false
	tap()
	var picked: Dictionary = area.snapshot()
	var gen: int = demo.store.generation
	if not check(picked.fresh==1 and picked.cooldown==6.0 and picked.tastes.size()==1,"同一份档案同时包含新采红蕊和已添桌灯"):
		return false
	if not _observe("再采",true,true,false) or not await _open():
		return false
	var loading: Dictionary = area.snapshot()
	check(demo.store.generation==gen and demo.store.diagnostics.is_empty(),"正常冷却档未退回旧代")
	check(loading.cooldown>5.5 and loading.cooldown<=picked.cooldown,"冷却读回只扣实际运行的游戏帧")
	picked.cooldown = loading.cooldown
	check(loading==picked,"重进后的鲜蕊、试味、配方和票号一致")
	if not _observe("冷却中重进",true,true,false) or not _reach("harvest",TO_BED):
		return false
	tap()
	check(area.snapshot()==loading and demo.store.generation==gen,"冷却中重按采摘无收益、无写盘")
	area._process(loading.cooldown-.125)
	check(area.snapshot().cooldown>0 and demo.store.generation==gen,"花开前八分之一秒没有提前存档")
	area._process(.25)
	var ready: Dictionary = area.snapshot()
	var saved: int = demo.store.generation
	check(ready.cooldown==0 and ready.fresh==1 and ready.serial==loading.serial,"自动复花不发货、不消耗票号")
	check(saved==gen+1,"复花时自动保存一次")
	for i in 12:
		area._process(.125)
	check(demo.store.generation==saved,"复花后空闲不连续写盘")
	if not _observe("复花后未动手",false,true,false) or not await _open():
		return false
	var reload: Dictionary = area.snapshot()
	print("复花读回 · 存前余时 %.3f 秒，重进余时 %.3f 秒，代际 %d → %d" % [ready.cooldown,reload.cooldown,gen,demo.store.generation])
	check(ready==reload and demo.store.generation==gen+1 and demo.store.diagnostics.is_empty(),"无后续操作重进时不能回到采后冷却")
	return _observe("复花后重进",false,true,false)

func _prior_meal(before: Dictionary,after: Dictionary,gen: int) -> bool:
	# 从本次产生的真实前一代取字节。只在新键下构造校验完整、合味记录矛盾的后一代。
	var prior := PackedByteArray()
	for i in 2:
		var raw := FileAccess.get_file_as_bytes(demo.store.filename(i))
		var decoded: Dictionary = demo.store.decode(raw.get_string_from_utf8())
		if decoded.get("generation",-1)==gen and decoded.get("state",{})==before:
			prior = raw
	if not check(not prior.is_empty(),"找回合味前的真实档案") or not _fresh_key(test_key+"_rollback"):
		return false
	var pair = STORE.new(test_key)
	var damaged := after.duplicate(true)
	damaged.tastes[-1].exact = false
	var files := [prior,pair.encode(damaged,gen+1).to_utf8_buffer()]
	for i in 2:
		var path: String = pair.filename(i)
		var file := FileAccess.open(path,FileAccess.WRITE)
		if not check(file!=null,"可写独立回退槽 "+str(i)):
			return false
		temps.append(path)
		file.store_buffer(files[i])
		file.close()
	return true

func _second_meal() -> bool:
	if not _reach("blend",[[0,0,-4.71],[.52,0,-11.64],[.52,0,-17.08]]):
		return false
	tap()
	tap(KEY_RIGHT)
	tap()
	var before: Dictionary = area.snapshot()
	var gen: int = demo.store.generation
	if not check(area.ledger.count()==1 and before.last_mix==[3,2,1],"依照试味反馈调好第二包") or not _reach("taste",TO_TABLE):
		return false
	tap()
	var served: Dictionary = area.snapshot()
	if not check(served.tastes.size()==2 and served.perfect==1 and area.ledger.count()==0 and demo.store.generation==gen+1,"第二次试味合味，灯串只添一次"):
		return false
	if not _observe("合味",false,true,true):
		return false
	var healthy_key := test_key
	if not _prior_meal(before,served,gen) or not await _open():
		return false
	check(demo.store.generation==gen and demo.store.diagnostics.size()==1 and "tastes[1]" in demo.store.diagnostics[0],"合味标记错误时定位到第二次试味并选中前一代")
	check(area.snapshot()==before and area.ledger.count()==1,"回退一代只还原尚未送出的香囊")
	if not _observe("坏档退回首尝",false,true,false):
		return false
	test_key = healthy_key
	if not await _open():
		return false
	check(area.snapshot()==served and demo.store.diagnostics.is_empty(),"故障测试未改另一组好档")
	if not _observe("合味后重进",false,true,true):
		return false
	tap(KEY_L)
	tap(KEY_N)
	check(demo.lite and area._low and area._night==1.0,"切至轻装夜间后再核对灯体")
	if not _observe("轻装夜间",false,true,true):
		return false
	tap(KEY_N)
	tap(KEY_L)
	if not _reach("return"):
		return false
	tap()
	tap()
	if not check(demo.menu=="finished" and demo.store.generation==gen+2,"归灯台确认后成功写入下一代") or not await _open():
		return false
	check(area.snapshot()==served and demo.store.diagnostics.is_empty() and demo.store.generation==gen+2,"归灯重进没有丢失或重复发放")
	return _observe("归灯后重进",false,true,true)

func _joint_ready() -> bool:
	# 采摘后隔一个游戏秒装筛，使 6 秒的花期与 5 秒的风干期同一帧结束。
	if not _reach("harvest",TO_BED):
		return false
	tap()
	area._process(1.0)
	if not _reach("dry_0"):
		return false
	tap()
	var state: Dictionary = area.snapshot()
	var gen: int = demo.store.generation
	if not check(state.cooldown==5.0 and state.racks[0]==5.0,"让两处实物同时到点"):
		return false
	area._process(4.75)
	check(demo.store.generation==gen,"共同到点前未写入")
	area._process(.25)
	var done: Dictionary = area.snapshot()
	check(done.cooldown==0 and done.racks[0]==0 and done.serial==state.serial and done.fresh==state.fresh,"同帧复花与可收筛不结算库存")
	check(demo.store.generation==gen+1,"同帧两处变化合并为一次留档")
	if not await _open():
		return false
	check(demo.store.generation==gen+1 and area.snapshot()==done and "dry_0" in area.active_tags(),"同帧完成的两处变化均已读回")
	print("同帧到点 · 花期与风干一同归零，代际 %d → %d，票号 %d → %d" % [gen,demo.store.generation,state.serial,area.snapshot().serial])
	return _observe("同帧到点后重进",false,true,true)

func _run() -> void:
	start_time = Time.get_ticks_msec()
	var configured: String = ProjectSettings.get_setting("application/run/main_scene","")
	if not check(DisplayServer.get_name()=="headless" and configured==DEMO,"限定无窗口和本区真实主场景"):
		await _finish()
		return
	var reason := models.read_masters()
	if not check(reason.is_empty(),"两件母件的三角化源数据 "+reason) or not _fresh_key("20_flower_%s_%s_%s" % [OS.get_process_id(),Time.get_unix_time_from_system(),Time.get_ticks_usec()]):
		await _finish()
		return
	scene = load(configured)
	if check(scene!=null,"主场景可加载") and await _open():
		if _first_meal() and await _flower_cycle() and await _second_meal() and await _joint_ready():
			check(models.control_checked,"已在花瓣和灯罩副本上确认测量能检测错误")
			if issues.is_empty():
				print("20_saffron 花灯专项完成 · ",checkpoints," 处实物复核。")
		else:
			check(false,"花期与桌灯联合读档流程未完成")
	await _finish()
