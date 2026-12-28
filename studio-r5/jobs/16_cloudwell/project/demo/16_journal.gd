extends RefCounted

const Water = preload("res://districts/glass_deep/16_cloudwell/16_water.gd")
const Plan = preload("res://districts/glass_deep/16_cloudwell/16_plan.gd")
const LIVE := "res://.cloudwell16/guest/"
const TEST := "res://.cloudwell16/test/"
var folder := LIVE
var notes: Array[String] = []
var can_stand: Callable

func _init(test := false) -> void:
	if test:
		folder = TEST

func filename(slot: int) -> String:
	return folder + "16_journey_%d.json" % (slot & 1)

func decode(text: String) -> Variant:
	# 断电留下的半卷是可恢复情况。由调用处记录坏卷，不让解析器向引擎报错。
	var parser:=JSON.new()
	if parser.parse(text)!=OK:
		return null
	return parser.data

func records() -> Array:
	notes.clear()
	var valid := []
	for i in 2:
		var path := filename(i)
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if not file or file.get_length() > 32768:
			notes.append("卷 %d 不能读取" % i)
			continue
		var text := file.get_as_text()
		file.close()
		var envelope: Variant = decode(text)
		if not (envelope is Dictionary and envelope.get("body") is String) or envelope.body.sha256_text() != envelope.get("digest"):
			notes.append("卷 %d 摘要不符" % i)
			continue
		var item: Variant = decode(envelope.body)
		if not (item is Dictionary and Water.whole(item.get("rev"), 2147483647) and item.get("state") is Dictionary):
			notes.append("卷 %d 缺代次或状态" % i)
			continue
		var why: String = Water.validate(item.state)
		if why:
			notes.append("卷 %d · %s" % [i, why])
			continue
		if not (item.get("p") is Array and item.p.size() == 3 and item.p.all(func(n): return (n is int or n is float) and is_finite(n))):
			notes.append("卷 %d 缺有效位置" % i)
			continue
		item.p = Vector3(item.p[0], item.p[1], item.p[2])
		if not Plan.inside(item.p):
			notes.append("卷 %d 位置越界" % i)
			continue
		if can_stand.is_valid() and not can_stand.call(item.p):
			notes.append("卷 %d 位置没有落脚面" % i)
			continue
		valid.append(item)
	valid.sort_custom(func(a,b): return a.rev > b.rev)
	return valid

func store(state: Dictionary, p: Vector3) -> bool:
	if not Water.validate(state).is_empty() or not Plan.inside(p) or (can_stand.is_valid() and not can_stand.call(p)):
		return false
	var prev := records()
	var rev := 1 if prev.is_empty() else int(prev.front().rev) + 1
	var dir := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var body := JSON.stringify({"rev": rev, "p": [p.x,p.y,p.z], "state": state}, "", true, true)
	var text := JSON.stringify({"digest": body.sha256_text(), "body": body})
	# 交替两卷。即使写到一半中断，也保留上一卷。
	var file := FileAccess.open(filename(rev), FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	var fresh := records()
	return not fresh.is_empty() and int(fresh.front().rev) == rev
