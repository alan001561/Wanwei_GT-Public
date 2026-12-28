extends RefCounted

# 试玩层独占。模块没有访问文件的职责，宿主只接收纯数据。
const ROOT := "res://isolated_17/"
const FORMAT := "17_glassvine/5"
var slot:String
var info := ""
var generation := 0
var recovered := false
var detail := ""
var private_probe:=""

func _init(test_only:=false) -> void:
	if test_only:
		private_probe="17_probe_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	slot=private_probe if test_only else "17_guest"

func _file(which:int) -> String:
	return ROOT+slot+("_a.json" if which==0 else "_b.json")

func _read(path:String,checker:Callable) -> Dictionary:
	detail=""
	if not FileAccess.file_exists(path):
		detail="缺档"
		return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:
		detail="读取失败"
		return {}
	if f.get_length()>524288:
		detail="文件体积异常"
		return {}
	var json:=JSON.new()
	var parse_error:=json.parse(f.get_as_text())
	f.close()
	if parse_error!=OK or not json.data is Dictionary:
		detail="格式错误"
		return {}
	var d:Dictionary=json.data
	if d.get("format")!=FORMAT or not d.get("snapshot") is Dictionary:
		detail="档头不符"
		return {}
	var stamp=d.get("seq")
	if not (stamp is float or stamp is int) or stamp<1 or stamp!=floorf(stamp) or stamp>2147483647:
		detail="序号不符"
		return {}
	detail=checker.call(d.snapshot)
	if not detail.is_empty():return {}
	var line:=JSON.stringify(d.snapshot,"",true,true)
	if d.get("sum","")!=line.sha256_text():
		detail="内容校验不符"
		return {}
	return d

func load_newest(checker:Callable) -> Dictionary:
	var best:Dictionary={}
	generation=0
	recovered=false
	info=""
	for i in 2:
		var d:=_read(_file(i),checker)
		if d.is_empty():
			if detail!="缺档":
				info+="%s %s "%[slot+("_a" if i==0 else "_b"),detail]
			continue
		if d.seq>generation:
			generation=int(d.seq)
			best=d.snapshot
	if best.is_empty():
		info="缺档，新建独立旅程" if info.is_empty() else info+"，无可用副本"
	elif not info.is_empty():
		recovered=true
		info+="，回退至副本 %d"%generation
	else:info="已载入独立旅程 %d"%generation
	return best

func save_state(state:Dictionary,checker:Callable) -> bool:
	detail=checker.call(state)
	if not detail.is_empty():
		info=detail
		return false
	# 统一 JSON 往返后的整数和小数表示，再算内容摘要。
	var clean:Dictionary=JSON.parse_string(JSON.stringify(state,"",true,true))
	var next:=generation+1
	var payload={"format":FORMAT,"seq":next,"snapshot":clean,
		"sum":JSON.stringify(clean,"",true,true).sha256_text()}
	var path:=_file(next%2)
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		info="独立目录不可写，保留前一档"
		return false
	f.store_string(JSON.stringify(payload,"",true,true))
	f.flush()
	f.close()
	var check:=_read(path,checker)
	if check.is_empty() or int(check.seq)!=next:
		info="回读不符 "+detail
		return false
	generation=next
	info="本地存档 %d"%generation
	return true

func corrupt_probe(field:String) -> bool:
	# 故障注入只允许隔离测试档，不能命中演示档。
	if private_probe.is_empty() or slot!=private_probe or generation<1:return false
	var path:=_file(generation%2)
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d.snapshot.cellar.erase(field):return false
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(d,"",true,true))
	f.close()
	return true
