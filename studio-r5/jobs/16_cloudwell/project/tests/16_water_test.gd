extends SceneTree

const Root := "res://districts/glass_deep/16_cloudwell/"
const Water = preload(Root+"16_water.gd")
const Plan = preload(Root+"16_plan.gd")
const Journal = preload("res://demo/16_journal.gd")
var errors := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("失败 · " + label)

func _initialize() -> void:
	call_deferred("perform")

func perform() -> void:
	var j := Journal.new(true)
	# 单次测试使用新子目录，保留先前的故障样本。
	j.folder+="16_run_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	check(j.records().is_empty(), "新客缺档")
	var a := Water.new()
	check(not a.harvest(0) and not a.cook() and not a.share(), "未开水")
	check(a.join() and not a.join(), "接槽恰好一次")
	var last_tier := 0
	var first := []
	for t in Water.LIMIT + 1:
		if a.tier() != last_tier:
			first.append([a.tier(),t])
			last_tier = a.tier()
		var old := a.wet.duplicate()
		if t == 8250:
			check(a.tier() == 2 and a.wet[3] > 0 and a.wet[6] == 0, "二级未越流")
			check(a.harvest(1) and not a.harvest(1), "首次割谷")
			check(j.store(a.save_state(), Plan.SPAWN), "二级落盘")
			var b := Water.new()
			var r := j.records()
			if r.is_empty():
				quit(2)
				return
			check(b.load_state(r[0].state) and b.save_state() == a.save_state(), "二级重载")
			check(not b.harvest(1) and b.grain == 1, "读档不可重复得谷")
			a = b
			print("二级重入 · ",a.save_state())
		a.advance(1)
		for i in 12:
			check(a.wet[i] >= old[i], "湿度倒流")
			if i >= 3 and a.wet[i] > 0:
				check(a.wet[(i/3)*3 - 1] == 1000, "上游未满")
	print("四级到达 [级,毫秒] · ", first)
	check(a.cook() and not a.cook() and not a.take(), "蒸饭消耗一份")
	a.advance(1600)
	var before := a.save_state()
	var broken := before.duplicate(true)
	broken.erase("steam_ms")
	check(not a.load_state(broken) and a.problem.contains("steam_ms") and before == a.save_state(), "损坏不污染内存")
	check(j.store(before, Plan.SPAWN), "蒸到一半落盘")
	var path := j.filename(2)
	var txt := FileAccess.get_file_as_string(path)
	var wrap: Dictionary = JSON.parse_string(txt)
	var page: Dictionary = JSON.parse_string(wrap.body)
	page.state = broken
	wrap.body = JSON.stringify(page)
	wrap.digest = wrap.body.sha256_text()
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(JSON.stringify(wrap))
	out.close()
	var old_roll := j.records()
	print("故障注入 · ", j.notes)
	check(old_roll.size()==1 and old_roll.front().rev == 1 and j.notes[0].contains("steam_ms"), "坏卷回退")
	check(j.store(before, Plan.SPAWN) and j.records().size()==2 and j.notes.is_empty(), "恢复坏卷")
	check(a.load_state(j.records().front().state), "蒸饭续接")
	a.advance(2599)
	check(not a.take(), "不能提前取饭")
	a.advance(1)
	check(a.take() and not a.take() and a.share() and not a.share(), "取饭、递饭各一次")
	for i in 12:
		check(a.harvest(i) == (i != 1) and not a.harvest(i), "余田 %d" % i)
	check(a.grain == 11 and not a.cook() and Water.validate(a.save_state()) == "", "守恒")
	print("水序与读写 · 校验 ", checks, "，失败 ", errors)
	quit(1 if errors else 0)
