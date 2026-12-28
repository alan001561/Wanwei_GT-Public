extends RefCounted
## 独立工程专用。只用工程内的隐藏子目录。测试、访客、试玩相互隔离。

const Cell = preload("res://districts/glass_deep/18_snowcell/18_cell.gd")
const ROOT := "res://.18_private/"
const MAX_BYTES := 16384
var slot := "guest"
var note := ""
var serial := 0

func _init(which: String = "guest") -> void:
	if which in ["guest","local"] or (which.begins_with("check_") and which.trim_prefix("check_").is_valid_int()):
		slot = which

func file_at(index: int) -> String:
	return ROOT + "18_" + slot + ("_a.json" if index==0 else "_b.json")

static func pack_record(payload: Dictionary, generation: int) -> String:
	var s := JSON.stringify(payload,"",true,true)
	return JSON.stringify({"n":generation,"body":s,"sha256":(str(generation)+"|"+s).sha256_text()})

static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text)!=OK or not json.data is Dictionary:
		return {}
	return json.data

func _read(index: int, place: Cell) -> Dictionary:
	var path := file_at(index)
	if not FileAccess.file_exists(path):
		return {"error":"缺档","n":0}
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length()>MAX_BYTES:
		return {"error":"大小或读权限异常","n":0}
	var record := _parse(f.get_as_text())
	f.close()
	var n = record.get("n",0)
	if not (n is int or n is float) or n<1 or n>2147483647 or floorf(n)!=n:
		return {"error":"序号损坏","n":0}
	var body = record.get("body")
	if not body is String or (str(int(n))+"|"+body).sha256_text()!=record.get("sha256",""):
		return {"error":"摘要不符","n":int(n)}
	var state := _parse(body)
	return {"error":place.validate_state(state),"n":int(n),"state":state}

func save(place: Cell) -> bool:
	var state := place.snapshot()
	note = place.validate_state(state)
	if not note.is_empty():
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))!=OK:
		note = "本组隔离目录不可写"
		return false
	var a := _read(0,place)
	var b := _read(1,place)
	var an := int(a.n) if a.error=="" else 0
	var bn := int(b.n) if b.error=="" else 0
	var index := 0 if an<=bn else 1
	var generation := maxi(an,bn)+1
	var path := file_at(index)
	# 永远只写空槽、坏槽或较旧的一本，写完再读回验证。
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		note = "无法写入本组隔离档"
		return false
	f.store_string(pack_record(state,generation))
	f.flush()
	var err := f.get_error()
	f.close()
	var check := _read(index,place)
	if err!=OK or check.error!="" or check.n!=generation:
		note = "回读失败，旧档保留 "+String(check.error)
		return false
	serial = generation
	note = "已保存 · 第 %d 本" % serial
	return true

func load_trip(place: Cell) -> bool:
	var a := _read(0,place)
	var b := _read(1,place)
	var current := a if int(a.n)>=int(b.n) else b
	var prior := b if int(a.n)>=int(b.n) else a
	note = ""
	if current.error!="":
		note = "第 %d 本%s" % [current.n,current.error]
		if prior.error!="":
			note = "尚无旅程，仍在原地。" if a.error=="缺档" and b.error=="缺档" else note+"，另一本"+String(prior.error)
			return false
		current = prior
		note += "，已回退。"
	elif prior.error!="" and prior.error!="缺档":
		note = "跳过损坏的副本（%s）。" % prior.error
	place.restore(current.state)
	if not place.restore_note.is_empty():
		note = place.restore_note
		return false
	serial = current.n
	note += "读回第 %d 本" % serial
	return true
