extends RefCounted

# 仅演示层可写档。两个世代轮替，写入失败时保留另一本，测试槽与试玩槽分开。
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const LOCAL := "res://.19_local/"
var folder: String
var messages: PackedStringArray = []
var generation := 0

func _init(is_test: bool = false, slot: int = 1) -> void:
	folder = LOCAL + ("proof/" if is_test else "guest_%02d/" % clampi(slot, 1, 9))

func path(number: int) -> String:
	return folder + "19_fire_%d.json" % posmod(number, 2)

func _read(number: int) -> Dictionary:
	var filename := path(number)
	if not FileAccess.file_exists(filename):
		messages.append("缺档 " + filename)
		return {}
	var file := FileAccess.open(filename, FileAccess.READ)
	if not file or file.get_length() > 32768:
		messages.append("无法读取 " + filename)
		return {}
	var envelope: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not envelope is Dictionary or not envelope.get("data") is String or not envelope.get("sha256") is String or envelope.data.sha256_text() != envelope.get("sha256"):
		messages.append("摘要不符 " + filename)
		return {}
	var body: Variant = JSON.parse_string(envelope.data)
	if not body is Dictionary or not Batch.valid_integer(body.get("n"), 900000000) or int(body.n) % 2 != number % 2 or not body.get("state") is Dictionary:
		messages.append("坏档 /n /state " + filename)
		return {}
	var problem := Batch.issue(body.state)
	if not problem.is_empty():
		messages.append(problem + " " + filename)
		return {}
	return body

func read_best() -> Dictionary:
	messages.clear()
	var a := _read(0)
	var b := _read(1)
	var best := a if a.get("n", -1) > b.get("n", -1) else b
	generation = int(best.get("n", 0))
	return best.get("state", {})

func save(state: Dictionary) -> bool:
	var problem := Batch.issue(state)
	if not problem.is_empty():
		messages.append(problem)
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		messages.append("无法建立隔离目录")
		return false
	var n := generation + 1
	var data := JSON.stringify({"n":n, "state":state})
	var out := FileAccess.open(path(n), FileAccess.WRITE)
	if out == null:
		messages.append("写入失败 " + path(n))
		return false
	out.store_string(JSON.stringify({"data":data, "sha256":data.sha256_text()}))
	out.flush()
	out.close()
	if _read(n).get("n", -1) != n:
		return false
	generation = n
	return true
