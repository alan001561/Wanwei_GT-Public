# 演示层独立存退。只接收本组在归程点生成的进度，不从档案写回角色坐标或宿主权限。
extends RefCounted

var directory := ""
var report := ""
var recovered := false
var version := 0
var restored_from := ""
var options:={}

static func workspace() -> String:
	var base:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var outer:=base.get_base_dir().get_base_dir()
	if base.get_file()=="R5.41.2" and base.get_base_dir().get_file()=="handoff" and outer.get_file()=="41_cedarpiazza":
		return outer
	return base

func _bounded(value:Variant,top:int) -> bool:
	if typeof(value) not in [TYPE_FLOAT,TYPE_INT]:return false
	return is_finite(float(value)) and value>=0 and value<=top and floorf(value)==value

func _settings_ok(value:Variant) -> bool:
	if not value is Dictionary:return false
	if not _bounded(value.get("weather"),5) or typeof(value.get("low"))!=TYPE_BOOL or typeof(value.get("muted"))!=TYPE_BOOL:return false
	if not value.get("levels") is Array or value.levels.size()!=3:return false
	for entry in value.levels:
		if not _bounded(entry,5):return false
	return true

func setup(testing := false, guest := false) -> void:
	var job:=workspace()
	var leaf := "41_guest_visits" if guest else "41_visits"
	if testing:
		leaf = "41_checks/%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	directory = job.path_join("scratch").path_join(leaf)

func _slot(which: int) -> String:
	return directory.path_join("41_return_%d.json" % which)

func _read(path: String, meal) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 32768:
		report = "无法读取或文件过大"
		return {}
	var json:=JSON.new()
	if json.parse(f.get_as_text())!=OK:
		report="错误 JSON 行 %d"%json.get_error_line()
		return {}
	var parsed = json.data
	if not parsed is Dictionary or not parsed.has("state") or not parsed.state is Dictionary:
		report = "缺少字段 state"
		return {}
	if not parsed.has("revision") or typeof(parsed.revision) not in [TYPE_INT, TYPE_FLOAT]:
		report = "缺少有效序号 revision"
		return {}
	if not is_finite(float(parsed.revision)) or parsed.revision < 1 or parsed.revision > 100000000 or floorf(parsed.revision) != parsed.revision:
		report = "无效序号 revision"
		return {}
	var problem: String = meal.validate(parsed.state)
	if problem != "":
		report = problem
		return {}
	if parsed.has("scene"):
		if not _settings_ok(parsed.scene):
			report="场景参数错误 scene"
			return {}
		parsed.scene.weather=int(parsed.scene.weather)
		for j in 3:parsed.scene.levels[j]=int(parsed.scene.levels[j])
	# JSON 会把整数解析成浮点数。先校验取值，再还原快照的确切字段类型。
	for field in ["format","coins","step"]:
		parsed.state[field]=int(parsed.state[field])
	parsed.state.seconds_left=float(parsed.state.seconds_left)
	var notes: Array[String]=[]
	var visited: Array[String]=[]
	notes.assign(parsed.state.notes)
	visited.assign(parsed.state.visited)
	parsed.state.notes=notes
	parsed.state.visited=visited
	return parsed

func latest(meal) -> Dictionary:
	recovered = false
	report = ""
	restored_from = ""
	options={}
	version = 0
	var good := {}
	for i in 2:
		var path := _slot(i)
		var parsed := _read(path, meal)
		if not parsed.is_empty() and int(parsed.revision) > version:
			version = int(parsed.revision)
			restored_from = path
			good = parsed.state
			options=parsed.get("scene",{})
	if good.is_empty():
		if report == "": report = "尚无归程记录"
	else:
		recovered = report != ""
	return good

func save(meal,settings:={}) -> bool:
	var state: Dictionary = meal.snapshot()
	if not settings.is_empty() and not _settings_ok(settings):
		report="场景参数错误 scene"
		return false
	var error: String = meal.validate(state)
	if error != "":
		report = error
		return false
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		report = "无法建立本组存档目录"
		return false
	latest(meal)
	if version>=100000000:
		report="归程序号已满"
		return false
	var target := _slot(0) if restored_from != _slot(0) else _slot(1)
	report = ""
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		report = "未能写入归程记录"
		return false
	var record:={"revision":version+1,"state":state}
	if not settings.is_empty():record.scene=settings
	f.store_string(JSON.stringify(record, "", true, true))
	f.flush()
	f.close()
	var check := _read(target, meal)
	if check.is_empty() or int(check.revision) != version + 1 or check.state != state or check.get("scene",{})!=settings:
		if report == "": report = "归程记录回读不符"
		return false
	version += 1
	restored_from = target
	options=settings.duplicate(true)
	return true
