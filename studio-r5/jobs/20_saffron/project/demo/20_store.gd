extends RefCounted
## 独立试玩只用项目内隐藏子目录，不创建或修改宿主存档。双槽逐代轮流写，读取先验内容再选代际。
const LEDGER = preload("res://districts/glass_deep/20_saffron/20_ledger.gd")
const DIR := "res://.20_saffron_runs/"
const TEST_DIR := "res://.20_saffron_tests/"
var folder := DIR
var slot := "20_saffron_guest"
var status := ""
var diagnostics := []
var generation := 0
var _side := 0

func _init(test_key: String="") -> void:
	if not test_key.is_empty():
		folder = TEST_DIR
		slot = "20_saffron_test_"+test_key.sha256_text().left(16)

func filename(i: int) -> String:
	return folder+slot+("_a.sav" if i==0 else "_b.sav")

func encode(state: Dictionary, gen: int) -> String:
	var payload := JSON.stringify({"generation":gen,"state":state},"",true,true)
	return JSON.stringify({"payload":payload,"sha256":payload.sha256_text()})

func decode(text: String) -> Dictionary:
	var shell = JSON.parse_string(text)
	if not shell is Dictionary or not shell.has_all(["payload","sha256"]) or not shell.payload is String:
		return {"error":"档案外壳缺失"}
	if shell.payload.sha256_text()!=shell.sha256:
		return {"error":"档案字节校验不符"}
	var value = JSON.parse_string(shell.payload)
	if not value is Dictionary or not value.has_all(["state","generation"]) or not value.state is Dictionary:
		return {"error":"缺少 state 或 generation"}
	var check = LEDGER.new()
	if not check._whole(value.generation,1,2147483647):
		return {"error":"代际错误"}
	if not check.restore(value.state):
		return {"error":check.error}
	return {"generation":int(value.generation),"state":check.data}

func read() -> Dictionary:
	status = "新档"
	diagnostics.clear()
	generation = 0
	_side = 0
	var newest := {}
	for i in 2:
		if not FileAccess.file_exists(filename(i)):
			continue
		var r := decode(FileAccess.get_file_as_string(filename(i)))
		if r.has("error"):
			diagnostics.append(filename(i).get_file()+" · "+r.error)
			continue
		if int(r.generation)>generation:
			generation = int(r.generation)
			_side = 1-i
			newest = r.state
	if not newest.is_empty():
		status = "已读回第 %d 版" % generation if diagnostics.is_empty() else "已从完好副本恢复"
	elif not diagnostics.is_empty():
		status = "原档有误，保留原件并暂停写入"
	return newest

func write(state: Dictionary) -> bool:
	var check = LEDGER.new()
	var why: String = check.validate(state)
	if not why.is_empty():
		status = why
		return false
	if generation==0:
		read()
	if generation==0 and not diagnostics.is_empty():
		return false
	var mk := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if mk!=OK and mk!=ERR_ALREADY_EXISTS:
		status = "隔离目录不可写"
		return false
	var name := filename(_side)
	var file := FileAccess.open(name,FileAccess.WRITE)
	if file==null:
		status = "隔离档无法打开"
		return false
	file.store_string(encode(state,generation+1))
	file.flush()
	file.close()
	var result := decode(FileAccess.get_file_as_string(name))
	if result.has("error") or int(result.generation)!=generation+1:
		status = "回读失败，保留前一版"
		return false
	generation += 1
	_side = 1-_side
	status = "归灯已亮 · 第 %d 版留档" % generation
	return true
