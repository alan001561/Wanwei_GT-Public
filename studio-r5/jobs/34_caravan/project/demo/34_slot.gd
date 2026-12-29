extends RefCounted
## 只供可写源码版演示。两个交替的小记录，保持上一份可恢复的回灯状态。
## 不读写 user://，不参与可移植模块的宿主存档。
const Module=preload("res://districts/glass_deep/34_caravan/34_module.gd")
const PREFIX:="res://.34_caravan_guest/34_entry"
var _stem:=PREFIX
var note:=""

func _init(isolated_test:=false) -> void:
	if isolated_test:
		_stem="res://tests/.34_slots/34_test_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]

func path(index: int) -> String:
	return _stem+("_a.json" if index==0 else "_b.json")

func _read(index: int) -> Dictionary:
	var file:=path(index)
	if not FileAccess.file_exists(file): return {}
	var input:=FileAccess.open(file,FileAccess.READ)
	if not input or input.get_length()>4096: return {"problem":"读档失败或长度异常"}
	var raw:=input.get_as_text()
	input.close()
	var parsed=JSON.parse_string(raw)
	if typeof(parsed)!=TYPE_DICTIONARY: return {"problem":"存档格式损坏"}
	for k in ["record","generation","seal"]:
		if not parsed.has(k): return {"problem":"缺字段 "+k}
	if typeof(parsed.record)!=TYPE_DICTIONARY: return {"problem":"记录类型错误"}
	var problem:=Module.state_problem(parsed.record)
	if not problem.is_empty(): return {"problem":problem}
	if typeof(parsed.generation) not in [TYPE_FLOAT,TYPE_INT] or parsed.generation<1. or parsed.generation>1e9 or int(parsed.generation)!=parsed.generation:
		return {"problem":"序号错误"}
	if typeof(parsed.seal)!=TYPE_STRING or parsed.seal!=_seal(parsed.record,int(parsed.generation)):
		return {"problem":"记录校验不符"}
	parsed["slot"]=index
	return parsed

func _seal(record: Dictionary,n: int) -> String:
	# JSON 加载后整数可能变成浮点数。按存档字段统一编码。
	return ("%s/%d/%d/%s/%.9f/%s"%[record.id,int(record.version),n,record.parcel,record.night,str(record.low)]).sha256_text()

func _latest() -> Dictionary:
	var best:={}
	note=""
	for i in 2:
		var candidate:=_read(i)
		if candidate.has("problem"):
			note=("甲档" if i==0 else "乙档")+" · "+candidate.problem
		elif candidate.get("generation",0)>best.get("generation",0):
			best=candidate
	return best

func recover() -> Dictionary:
	var best:=_latest()
	if best.is_empty():
		if note.is_empty(): note="尚未在回灯石保存。"
		return {}
	if not note.is_empty(): note+="，已回退至完好的记录。"
	return best.record.duplicate(true)

func save(record: Dictionary) -> bool:
	note=Module.state_problem(record)
	if not note.is_empty(): return false
	var best:=_latest()
	var index:=1-int(best.get("slot",1))
	var generation:=1+int(best.get("generation",0))
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_stem.get_base_dir()))!=OK:
		note="无法创建本组演示档目录。"
		return false
	var output:=FileAccess.open(path(index),FileAccess.WRITE)
	if not output:
		note="回灯记录未能写入。"
		return false
	output.store_string(JSON.stringify({"generation":generation,"record":record,"seal":_seal(record,generation)}, "",true,true))
	output.close()
	var readback:=_read(index)
	if readback.get("generation",-1)!=generation:
		note=readback.get("problem","回读失败，上一份记录已保留。")
		return false
	note="已在回灯石保存。"
	return true
