extends SceneTree

const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const Store = preload("res://19_demo/19_store.gd")
const Plan = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
var errors: Array[String] = []
var probes := 0

func _initialize() -> void:
	quit(run())

func check(ok: bool, note: String) -> void:
	probes += 1
	if not ok:
		errors.append(note)
		printerr("未通过 · ", note)

func op(b: RefCounted, name: String) -> void:
	var ticket: int = b.revision
	check(b.commit(Plan.PREFIX + name, ticket), "顺序 " + name)
	check(not b.commit(Plan.PREFIX + name, ticket), "旧请求 " + name)
	check(not b.commit(Plan.PREFIX + name, b.revision), "连按 " + name)

func run() -> int:
	var b := Batch.new()
	for i in range(24):
		if i % 2 == 0 and i > 0:
			check(b.choose_shape(1), "换器形")
		if i > 0:
			if b.glaze != i % 2:
				check(b.choose_glaze(), "换窑气")
		check(b.item() == i, "选中 " + str(i))
		check(not b.commit(Plan.PREFIX + "cool", b.revision), "空手逆序取件")
		op(b, "clay")
		op(b, "wheel")
		check(not b.choose_shape(-1), "转轮后锁定器形")
		b.advance(2.349)
		check(b.phase == Batch.Phase.TURN and b.elapsed == 2349, "手轮时间边界")
		b.advance(0.001)
		op(b, "dip")
		check(not b.choose_glaze(), "挂釉后锁定")
		op(b, "kiln")
		b.advance(2.8)
		check(b.phase == Batch.Phase.GLOW, "见红")
		b.advance(3.85)
		b.advance(2.899)
		check(b.phase == Batch.Phase.SOAK and b.elapsed == 2899, "保温末一毫秒")
		var frozen := b.snapshot()
		var next := Batch.new()
		check(next.restore(JSON.parse_string(JSON.stringify(frozen))), "切出切入")
		b = next
		check(not b.commit(Plan.PREFIX + "cool", b.revision), "熄火前拒取")
		b.advance(0.001)
		check(b.phase == Batch.Phase.REST and b.elapsed == 0, "开始退火")
		b.advance(4.799)
		check(not b.commit(Plan.PREFIX + "cool", b.revision), "余温拒取")
		b.advance(0.001)
		check(b.phase == Batch.Phase.READY, "可取")
		op(b, "cool")
		check(not b.restore(frozen), "拒绝回退旧快照")
		for j in range(50):
			check(not b.commit(Plan.PREFIX + "cool", b.revision), "持物连点 %d" % j)
		check(b.issued == i+1 and b.shelf[i] == 1, "持有总数")
		op(b, "soup")
		op(b, "share")
		check(b.served == i+1 and b.last == i, "有席可查")
		check(Batch.issue(b.snapshot()).is_empty(), "落席档校验")
	for i in range(12):
		check(b.inspect(i) and not b.inspect(i), "记忆不重复")
	var damaged := b.snapshot()
	damaged.shelf[7] = 55
	check(not b.restore(damaged) and b.shelf[7] == 1, "件数污染")
	damaged = b.snapshot()
	damaged.erase("elapsed")
	check(not b.restore(damaged) and b.diagnostic.contains("/elapsed"), "缺字段定位")
	print("故障注入 · ", b.diagnostic, "，仍有 ", b.issued, " 件")
	var store := Store.new(true)
	store.folder += "19_%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(store.read_best().is_empty() and store.messages.size() == 2, "缺档可开局")
	check(store.save(b.snapshot()), "落盘一")
	var stable := b.snapshot()
	check(store.save(b.snapshot()), "落盘二")
	var poison := JSON.stringify({"n":2, "state":damaged})
	var bad := FileAccess.open(store.path(2), FileAccess.WRITE)
	if bad != null:
		bad.store_string(JSON.stringify({"data":poison, "sha256":poison.sha256_text()}))
		bad.close()
	else:
		check(false, "隔离档写入故障样本")
	var recovered := store.read_best()
	var clean := Batch.new()
	check(clean.restore(recovered) and clean.snapshot() == stable, "损档回退")
	print("真实文件回读 · ", store.messages, "，恢复到第 ", store.generation, " 代")
	check(store.save(clean.snapshot()) and not store.read_best().is_empty() and store.messages.is_empty(), "损档修复再读")
	print("制陶 · ", probes, " 项，失败 ", errors.size(), "，已领 ", b.issued, "，已盛 ", b.served, "，藏器 ", b.shelf)
	if errors.is_empty():
		print("19_KILN_OK")
	return int(not errors.is_empty())
