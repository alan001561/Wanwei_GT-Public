extends RefCounted
## 演示层增量留档。每次提交创建新序号，不覆盖任何已有存档。

const District = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const BASE := "res://.local_22"
var folder: String
var problem := ""
var picked := ""
var rejected: Array[String] = []

func _init(slot: String) -> void:
	if slot not in ["guest","solo"] and not (slot.begins_with("test_") and slot.is_valid_identifier()):
		slot = "test_unsafe"
	folder = BASE+"/"+slot

func _files() -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return out
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("22_") and file.ends_with(".sav") and file.substr(3,file.length()-7).is_valid_int():
			out.append(file)
	out.sort()
	out.reverse()
	return out

func _decode(path: String) -> Dictionary:
	problem = ""
	var handle := FileAccess.open(path,FileAccess.READ)
	if not handle or handle.get_length()>65536:
		problem = "文件不可读或超限"
		return {}
	var parser := JSON.new()
	if parser.parse(handle.get_as_text())!=OK or not parser.data is Dictionary:
		problem = "档案格式损坏"
		return {}
	var envelope: Dictionary = parser.data
	if not envelope.get("body") is String or not envelope.get("sha256") is String or envelope.body.sha256_text()!=envelope.sha256:
		problem = "档案摘要不匹配"
		return {}
	if parser.parse(envelope.body)!=OK or not parser.data is Dictionary:
		problem = "内容不可解析"
		return {}
	var state: Dictionary = parser.data
	problem = District.check_state(state)
	return state if problem=="" else {}

func recover() -> Dictionary:
	rejected.clear()
	picked = ""
	for filename in _files():
		var state := _decode(folder+"/"+filename)
		if not state.is_empty():
			picked = filename
			return state
		rejected.append(filename+" "+problem)
	problem = "没有存档" if rejected.is_empty() else "未找到完整档案"
	return {}

func commit(state: Dictionary) -> bool:
	problem = District.check_state(state)
	if problem!="":
		return false
	var status := DirAccess.make_dir_recursive_absolute(folder)
	if status!=OK:
		problem = "无法创建本组存档目录"
		return false
	var all := _files()
	var seq := 1 if all.is_empty() else int(all[0].get_basename().substr(3))+1
	var name := "22_%012d.sav"%seq
	var target := folder+"/"+name
	var staging := target+"."+str(Time.get_ticks_usec())+".new"
	if FileAccess.file_exists(staging) or FileAccess.file_exists(target):
		problem = "已有同号档，保留原件"
		return false
	var f := FileAccess.open(staging,FileAccess.WRITE)
	if not f:
		problem = "独立档不可写"
		return false
	var body := JSON.stringify(state,"",true,true)
	f.store_string(JSON.stringify({"body":body,"sha256":body.sha256_text()}))
	f.flush()
	f.close()
	if _decode(staging).is_empty() or DirAccess.rename_absolute(staging,target)!=OK:
		if problem=="":
			problem = "存档回读或封存失败"
		return false
	picked = name
	return true
