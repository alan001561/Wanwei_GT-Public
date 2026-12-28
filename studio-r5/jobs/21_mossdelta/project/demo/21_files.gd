extends RefCounted
## 演示层本地双代存档。测试只在独立测试目录创建新代，绝不访问宿主或其他工程的用户档。
const Trip = preload("res://districts/glass_deep/21_mossdelta/21_catch.gd")
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const USERS := "res://demo/.21local/"
const TESTS := "res://tests/.21test/"
var folder := USERS
var last_error := ""
var last_read := ""
var generation := 0
var history := []
var mode := "guest"

func testing(tag:String) -> void:
	if not tag.is_valid_identifier() or tag.length()>48: return
	folder=TESTS+tag+"/"
	mode="test"

func path(which:int) -> String:
	return folder+"21_delta_%s.json"%["a","b"][which%2]

func _inspect(slot:int) -> Dictionary:
	var file:=path(slot)
	if not FileAccess.file_exists(file):return {}
	var fd:=FileAccess.open(file,FileAccess.READ)
	if fd==null or fd.get_length()>65536:
		history.append(file.get_file()+" 文件不可读")
		return {}
	var parse:=JSON.new()
	var err:=parse.parse(fd.get_as_text())
	fd.close()
	if err!=OK or not parse.data is Dictionary:
		history.append(file.get_file()+" JSON 第 %d 行"%parse.get_error_line())
		return {}
	var payload:Dictionary=parse.data
	var reason:=_validate(payload)
	if not reason.is_empty():
		history.append(file.get_file()+" "+reason)
		return {}
	return payload

func _validate(entry:Dictionary) -> String:
	for k in ["format","number","state","feet","yaw","pitch","mode","seal"]:
		if not entry.has(k):return "缺字段 "+k
	for k in ["format","mode","seal"]:
		if not entry[k] is String:return "类型错误 "+k
	if entry["format"]!="21_mossdelta.r5.1" or entry.mode!=mode: return "不属于本隔离档"
	if not entry.state is Dictionary:return "state 类型"
	var issue:=Trip.problem(entry.state)
	if not issue.is_empty():return "state · "+issue
	if not entry.feet is Array or entry.feet.size()!=3:return "feet 坐标长度"
	for v in entry.feet+[entry.number,entry.pitch,entry.yaw]:
		if not Trip._number(v): return "非有限数值"
	if entry.number<1 or entry.number>99999999 or entry.number!=floor(entry.number):return "代次 number"
	var p:=Vector3(entry.feet[0],entry.feet[1],entry.feet[2])
	if not Land.inside(p):return "坐标越界"
	if absf(entry.pitch)>1.4 or absf(entry.yaw)>100000.:return "镜头角度越界"
	if entry.seal!=_seal(entry):return "内容校验失败"
	return ""

func _seal(entry:Dictionary) -> String:
	var body:=entry.duplicate(true)
	body.erase("seal")
	# 统一经过 JSON 数字转换，整数、整数值浮点在二次读取时保持同一摘要。
	return JSON.stringify(JSON.parse_string(JSON.stringify(body,"",true,true)),"",true,true).sha256_text()

func read_saved() -> Dictionary:
	last_error=""
	history.clear()
	last_read=""
	generation=0
	var out:={}
	for i in range(2):
		var v:=_inspect(i)
		if not v.is_empty() and v.number>generation:
			generation=int(v.number)
			out=v
			last_read=path(i)
	if out.is_empty():
		last_error="没有本地旅程" if history.is_empty() else "没有可恢复代 · "+" / ".join(history)
	elif not history.is_empty():last_error="已恢复第 %d 代 · "%generation+" / ".join(history)
	return out

func write_save(state:Dictionary,p:Vector3,yaw:float,pitch:float) -> bool:
	var before:=read_saved()
	if before.is_empty() and not history.is_empty():
		last_error="原代均损坏，已保留两份现场。"
		return false
	var next:=generation+1
	var candidate:={"format":"21_mossdelta.r5.1","number":next,"mode":mode,"state":state.duplicate(true),"feet":[p.x,p.y,p.z],"yaw":yaw,"pitch":pitch}
	candidate.seal=_seal(candidate)
	last_error=_validate(candidate)
	if not last_error.is_empty(): return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		last_error="隔离目录不可写"
		return false
	# 即使有人在本地把两代互换过文件名，也总保留刚刚通过校验的那份。
	var slot:=1 if last_read!=path(1) else 0
	var fd:=FileAccess.open(path(slot),FileAccess.WRITE)
	if fd==null: last_error="写入失败，保留上一代";return false
	fd.store_string(JSON.stringify(candidate,"",true,true))
	fd.flush()
	var written:=fd.get_error()==OK
	fd.close()
	var reread:=_inspect(slot)
	if not written or reread.is_empty() or reread.seal!=candidate.seal:
		last_error="写后回读失败，保留上一代。"+" / ".join(history)
		return false
	generation=next
	last_read=path(slot)
	return true

func inject_missing_field(tag:String) -> bool:
	if mode!="test" or not folder.begins_with(TESTS) or last_read.is_empty():return false
	var d:=read_saved()
	if d.is_empty() or not d.state.has(tag):return false
	d.state.erase(tag)
	var f:=FileAccess.open(last_read,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(d,"",true,true))
	f.close()
	return true
