extends RefCounted

## 双代果笺。每次只改旧一代，写完回读；有一代损坏时保留另一代。
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const Harvest=preload("res://districts/glass_deep/38_orchidshade/38_harvest.gd")
const BASE:="res://.38_isolated/"
var directory:=""
var error:=""
var diagnostics:=[]
var slot:=""

func _init(is_test:bool=false):
	directory=BASE+("qa/%s_%s/"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()] if is_test else "guest/")

func _check(zone,path:String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error":"缺档"}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:
		return {"error":"读取失败"}
	if file.get_length()>65536:
		return {"error":"果笺过大"}
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK or not parser.data is Dictionary:
		return {"error":"果笺文本损坏"}
	var wrapper:Dictionary=parser.data
	if not (wrapper.get("body") is String and wrapper.get("hash") is String):
		return {"error":"果笺外封缺字段"}
	if wrapper.hash!=wrapper.body.sha256_text():
		return {"error":"果笺摘要不符"}
	if parser.parse(wrapper.body)!=OK or not parser.data is Dictionary:
		return {"error":"果笺内页损坏"}
	var body:Dictionary=parser.data
	for name in ["seq","state","foot"]:
		if not body.has(name):
			return {"error":"果笺缺字段 /"+name}
	if typeof(body.seq) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(body.seq) or body.seq<1 or body.seq>99999999 or floorf(body.seq)!=body.seq:
		return {"error":"果笺序列 /seq"}
	if not body.state is Dictionary:
		return {"error":"果笺字段 /state"}
	var problem:String=zone.harvest.validate(body.state)
	if problem!="":
		return {"error":problem}
	# JSON 的整数在 Godot 读回时为双精度数。验证后再恢复业务字段类型。
	for k in ["phase","season","pouch"]:
		body.state[k]=int(body.state[k])
	body.state.dry=float(body.state.dry)
	body.seq=int(body.seq)
	if not body.foot is Array or body.foot.size()!=3:
		return {"error":"果笺位置 /foot"}
	for f in body.foot:
		if typeof(f) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(f):
			return {"error":"果笺坐标 /foot"}
	var p:=Vector3(body.foot[0],body.foot[1],body.foot[2])
	if zone.blocked(p) or absf(zone.floor_height(p)-p.y)>.055:
		return {"error":"果笺位置不可达 /foot"}
	body.foot=p
	return body

func read(zone) -> Dictionary:
	diagnostics.clear()
	slot=""
	error=""
	var best:={}
	for name in ["38_a","38_b"]:
		var path:String=directory+name+".json"
		var entry:=_check(zone,path)
		if entry.has("error"):
			diagnostics.append(name+" · "+str(entry.error))
		elif int(entry.seq)>int(best.get("seq",0)):
			best=entry
			slot=path
	if best.is_empty():
		error="；".join(diagnostics)
	return best

func resume(zone) -> Dictionary:
	var data:=read(zone)
	if data.is_empty():
		return {}
	if not zone.restore(data.state):
		error=zone.last_error
		return {}
	return data

func store(zone,p:Vector3) -> bool:
	if zone.blocked(p) or absf(zone.floor_height(p)-p.y)>.055:
		error="这里不能留档，请回到路面。"
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))!=OK:
		error="隔离目录不可写"
		return false
	var prior:=read(zone)
	var seq:=int(prior.get("seq",0))+1
	var path:=directory+("38_b.json" if slot.ends_with("38_a.json") else "38_a.json")
	var payload:=JSON.stringify({"seq":seq,"state":zone.snapshot(),"foot":[p.x,p.y,p.z]},"",true,true)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		error="果笺未写入"
		return false
	file.store_string(JSON.stringify({"body":payload,"hash":payload.sha256_text()}))
	file.flush()
	file.close()
	var check:=_check(zone,path)
	if check.has("error") or check.seq!=seq:
		error=check.get("error","果笺回读失败")
		return false
	error=""
	slot=path
	return true
