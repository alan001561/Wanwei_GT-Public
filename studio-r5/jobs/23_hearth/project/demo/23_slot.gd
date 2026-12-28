extends RefCounted

## 两册轮写，读回成功后才承认新版本。不会触及用户主机存档。
const LIVE := "res://.h23_local"
const TEST := "res://.h23_test"
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
var folder := LIVE
var slot := "23_guest"
var serial := -1
var error := ""
var diagnostics := PackedStringArray()
var active := ""
var series := ""
var previous := ""
var observed := ""

func configure(testing: bool, key: String) -> void:
	folder = TEST if testing else LIVE
	slot = "23_" + key.validate_filename()
	series = ""
	previous = ""
	serial = -1
	active = ""
	observed = ""
	diagnostics.clear()
	error = ""

func _valid_book(book: String) -> bool:
	var prefix := series + "_fresh_"
	return book == series or (book.begins_with(prefix) and book.trim_prefix(prefix).is_valid_int() and book.length() <= prefix.length() + 22)

func resume_series(testing: bool, key: String) -> void:
	configure(testing, key)
	series = slot
	var file := folder + "/" + series + ".index23"
	if FileAccess.file_exists(file):
		var pointer := FileAccess.open(file, FileAccess.READ)
		if pointer != null and pointer.get_length() < 256:
			var last := pointer.get_as_text()
			if _valid_book(last) and (FileAccess.file_exists(folder + "/" + last + "_0.save23") or FileAccess.file_exists(folder + "/" + last + "_1.save23")):
				slot = last
	previous = slot

func fresh_book() -> void:
	if series.is_empty():
		series = slot
	var number := int(Time.get_unix_time_from_system() * 1000)
	slot = series + "_fresh_" + str(number)
	while FileAccess.file_exists(path(0)) or FileAccess.file_exists(path(1)):
		number += 1
		slot = series + "_fresh_" + str(number)
	serial = -1
	active = ""
	observed = ""

func _remember_book() -> bool:
	if series.is_empty() or previous == slot:
		return true
	if not _valid_book(slot):
		error = "旅笺名不属于本区"
		return false
	var target := folder + "/" + series + ".index23"
	var f := FileAccess.open(target + ".next", FileAccess.WRITE)
	if f == null:
		error = "旅笺已存，暂时无法记住册名"
		return false
	f.store_string(slot)
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(target + ".next"), ProjectSettings.globalize_path(target)) != OK:
		error = "旅笺已存，切换续读册失败"
		return false
	previous = slot
	return true

func other_book(region) -> bool:
	if series.is_empty() or not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		error = "还没有可换的旅笺。"
		return false
	var names := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with("_0.save23") and not file.ends_with("_1.save23"):
			continue
		var key := file.left(-9)
		if _valid_book(key) and not key in names:
			names.append(key)
	names.sort()
	var start := names.find(slot)
	var old_slot := slot
	var old_active := active
	var old_serial := serial
	var old_observed := observed
	for i in range(1, names.size() + 1):
		slot = names[(start + i) % names.size()]
		if slot != old_slot and not read(region).is_empty() and _remember_book():
			return true
	slot = old_slot
	active = old_active
	serial = old_serial
	observed = old_observed
	error = "没有其他可读的旅笺。"
	return false

func path(i: int) -> String:
	return folder + "/" + slot + "_" + str(i % 2) + ".save23"

func _revision() -> String:
	var sums := PackedStringArray()
	for i in range(2):
		var file := path(i)
		if not FileAccess.file_exists(file):
			sums.append("-")
			continue
		var f := FileAccess.open(file, FileAccess.READ)
		if f == null or f.get_length() > 98304:
			sums.append("!")
			continue
		f.close()
		sums.append(FileAccess.get_sha256(file))
	return "/".join(sums)

func _bad(file: String, note: String) -> Dictionary:
	diagnostics.append(file.get_file() + "　" + note)
	return {}

func _read(file: String, region) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file,FileAccess.READ)
	if f == null:
		return _bad(file,"打不开")
	if f.get_length() > 98304:
		return _bad(file,"文件过大")
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return _bad(file,"外层文本损坏")
	var outer: Dictionary = j.data
	if typeof(outer.get("body")) != TYPE_STRING or outer.body.sha256_text() != outer.get("check"):
		return _bad(file,"内容校验不符")
	if j.parse(outer.body) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return _bad(file,"内容损坏")
	var state: Dictionary = j.data
	for k in ["n","position","yaw","pitch","hearth","night","low"]:
		if not state.has(k):
			return _bad(file,"23_visit." + k + " 缺字段")
	for k in ["n","yaw","pitch","night"]:
		if typeof(state[k]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(state[k])):
			return _bad(file,"23_visit." + k + " 数值非法")
	if state.n < 0 or state.n != floor(state.n) or state.n > 9007199254740990 or typeof(state.low) != TYPE_BOOL or state.night < 0 or state.night > 1:
		return _bad(file,"23_visit 版本计数或画质非法")
	# 旧册没有分路音量，照常读入。新册中若有则须完整。
	if state.has("mix"):
		if typeof(state.mix) != TYPE_ARRAY or state.mix.size() != 4 or typeof(state.mix[3]) != TYPE_BOOL:
			return _bad(file,"23_visit.mix 分路不全")
		for i in range(3):
			if typeof(state.mix[i]) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(state.mix[i]) or state.mix[i] < 0 or state.mix[i] > 1:
				return _bad(file,"23_visit.mix 级别错误")
	if typeof(state.position) != TYPE_ARRAY or state.position.size() != 3:
		return _bad(file,"23_visit.position 长度错误")
	for c in state.position:
		if typeof(c) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(c)):
			return _bad(file,"23_visit.position 非法坐标")
	if typeof(state.hearth) != TYPE_DICTIONARY:
		return _bad(file,"23_visit.hearth 不是账本")
	var why: String = region.table.validate(state.hearth)
	if not why.is_empty():
		return _bad(file,why)
	var p := Walk.vec(state.position)
	if region.blocked(p) or absf(p.y - region.floor_height(p)) > .05:
		return _bad(file,"23_visit.position 无安全地坪")
	if state.hearth.seat >= 0:
		var seat: Dictionary = region.atlas.seats[int(state.hearth.seat)]
		if p.distance_to(Walk.vec(seat.approach)) > .08:
			return _bad(file,"23_visit.position 不在原席")
	return state

func read(region) -> Dictionary:
	diagnostics.clear()
	error = ""
	serial = -1
	active = ""
	observed = _revision()
	var best := {}
	for i in range(2):
		var candidate := _read(path(i),region)
		if candidate.is_empty():
			continue
		if best.is_empty() or candidate.n > best.n:
			best = candidate
			active = path(i)
	if best.is_empty():
		error = "尚无本地档" if diagnostics.is_empty() else "两册均不可用　" + " / ".join(diagnostics)
		return {}
	serial = int(best.n)
	return best

func _ensure() -> bool:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		error = "无法创建本组隔离目录"
		return false
	return true

static func envelope(value: Dictionary) -> String:
	var text := JSON.stringify(value,"",true,true)
	return JSON.stringify({"body":text,"check":text.sha256_text()})

func save(region, p: Vector3, yaw: float, pitch: float) -> bool:
	error = ""
	if not _ensure():
		return false
	if not observed.is_empty() and observed != _revision():
		error = "旅笺已由别处改动，须重新读取后再写。"
		return false
	if serial < 0:
		read(region)
		if not diagnostics.is_empty() and serial < 0:
			return false
	error = ""
	if not p.is_finite() or not is_finite(yaw) or not is_finite(pitch) or serial >= 9007199254740990:
		error = "位置、视角或旅笺计数非法"
		return false
	var next := serial + 1
	var data := {"n":next,"position":[p.x,p.y,p.z],"yaw":yaw,"pitch":pitch,"night":region.night,"low":region.low,"hearth":region.snapshot()}
	var levels: Vector3 = region.audio.volumes
	data.mix = [levels.x, levels.y, levels.z, region.audio.enabled]
	var file := path(next)
	if file == active:
		error = "拒绝覆盖当前有效档"
		return false
	if region.blocked(p) or absf(region.floor_height(p)-p.y) > .05:
		error = "脚下无安全地坪，不覆盖旧档"
		return false
	var seat := int(data.hearth.seat)
	if not region.table.validate(data.hearth).is_empty() or (seat >= 0 and p.distance_to(Walk.vec(region.atlas.seats[seat].approach)) > .08):
		error = "账本与停步处不符，不覆盖旧档"
		return false
	# 新册先在同卷校验。只替换轮到的副册，保留上一次确认可读的主册。
	var pending := file + "." + str(OS.get_process_id()) + ".next"
	var f := FileAccess.open(pending,FileAccess.WRITE)
	if f == null:
		error = "写档权限或空间不足"
		return false
	f.store_string(envelope(data))
	f.flush()
	f.close()
	var back := _read(pending,region)
	if back.is_empty() or back.n != next:
		error = "写后校验失败　" + " / ".join(diagnostics)
		return false
	if observed != _revision():
		error = "写入时旅笺发生变化，已停写。"
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(file)) != OK:
		error = "未能换入副册，保留原有旅笺。"
		return false
	observed = _revision()
	if _read(file, region) != back:
		error = "副册回读与写入不符，保留上册。"
		return false
	serial = next
	active = file
	return _remember_book()
