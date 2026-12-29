extends RefCounted

# 两格交替，写新格失败仍可恢复上一格。无自动扫描、跨工程目录或宿主存档。
const ROOT := "res://demo/32_saves/"
const MAX_BYTES := 98304
var token := "guest"
var diagnostics := PackedStringArray()
var loaded_slot := -1
var generation := 0

func _init(testing := false) -> void:
	if testing:
		token="test_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]

func path(slot: int) -> String:
	return ROOT+"32_"+token+"_%d.sav"%slot

func encode(d: Dictionary,serial: int) -> String:
	var payload := JSON.stringify(d,"",true,true)
	return JSON.stringify({"sequence":serial,"data":payload,"sha256":(str(serial)+"\n"+payload).sha256_text()})

func reject(slot: int, message: String) -> Dictionary:
	diagnostics.append("格 %d %s"%[slot,message])
	return {}

func read_slot(slot: int,journey,walk) -> Dictionary:
	if not FileAccess.file_exists(path(slot)):
		return reject(slot,"缺档")
	var f := FileAccess.open(path(slot),FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:
		return reject(slot,"文件过大或不可读")
	var text := f.get_as_text()
	f.close()
	var parser := JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary:
		return reject(slot,"文件结构损坏")
	var env: Dictionary=parser.data
	if not env.get("data") is String or not env.get("sha256") is String or not journey.number(env.get("sequence"),1,1000000000,true):
		return reject(slot,"外层缺字段")
	var sequence := int(env.sequence)
	if (str(sequence)+"\n"+env.data).sha256_text()!=env.sha256:
		return reject(slot,"摘要不同")
	if parser.parse(env.data)!=OK or not parser.data is Dictionary:
		return reject(slot,"内层结构损坏")
	var detail: String=journey.validate(parser.data,walk)
	if detail!="":
		return reject(slot,detail)
	return {"sequence":sequence,"slot":slot,"data":parser.data}

func latest(journey,walk) -> Dictionary:
	diagnostics.clear()
	var choice := {}
	for slot in 2:
		var d := read_slot(slot,journey,walk)
		if not d.is_empty() and d.sequence>choice.get("sequence",0):
			choice=d
	generation=choice.get("sequence",0)
	loaded_slot=choice.get("slot",-1)
	return choice

func load_into(journey,walk) -> bool:
	var best := latest(journey,walk)
	if best.is_empty():
		return false
	return journey.unpack(best.data,walk)

func store(journey,walk) -> bool:
	latest(journey,walk)
	var d: Dictionary=journey.pack()
	var detail: String=journey.validate(d,walk)
	if detail!="":
		diagnostics.append(detail)
		return false
	if not DirAccess.dir_exists_absolute(ROOT):
		if DirAccess.make_dir_recursive_absolute(ROOT)!=OK:
			diagnostics.append("无法建立本组独立档案目录")
			return false
	var slot := 1 if loaded_slot==0 else 0
	var f := FileAccess.open(path(slot),FileAccess.WRITE)
	if not f:
		diagnostics.append("无法写入演示层独立档")
		return false
	f.store_string(encode(d,generation+1))
	f.flush()
	f.close()
	var fresh := read_slot(slot,journey,walk)
	if fresh.get("sequence",0)!=generation+1:
		return false
	generation+=1
	loaded_slot=slot
	return true
