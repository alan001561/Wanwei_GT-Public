extends RefCounted

## 演示层专用。测试文件和试玩文件分开。两代轮换，写入异常时保留上一代。
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const PATHS:=["res://.42_guest/","res://.42_check/"]
const LIMIT:=24576
var test_mode:=false
var suffix:=""
var error:=""

func _path(generation:int) -> String:
	return PATHS[1 if test_mode else 0]+"42_tide"+(suffix if test_mode and suffix.is_valid_int() else "")+("_a.json" if generation==0 else "_b.json")

func has_slot() -> bool:
	return FileAccess.file_exists(_path(0)) or FileAccess.file_exists(_path(1))

func _parse(generation:int) -> Dictionary:
	var path:=_path(generation)
	if not FileAccess.file_exists(path): return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>LIMIT:
		error="行程文件过大或无法读取"
		return {}
	var json:=JSON.new()
	var parsed:=json.parse(file.get_as_text())
	file.close()
	if parsed!=OK or typeof(json.data)!=TYPE_DICTIONARY:
		error="行程内容损坏"
		return {}
	var state:Dictionary=json.data
	for k in ["seq","position","yaw","pitch","district"]:
		if not state.has(k):
			error="行程缺少字段 "+k
			return {}
	if typeof(state.seq) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(state.seq) or state.seq<1 or state.seq>2147483647 or state.seq!=floorf(state.seq):
		error="行程代号 seq 无效"
		return {}
	if typeof(state.position)!=TYPE_ARRAY or state.position.size()!=3 or typeof(state.district)!=TYPE_DICTIONARY:
		error="行程位置或分区格式不符"
		return {}
	for v in state.position+[state.yaw,state.pitch]:
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v):
			error="行程位置或朝向缺失"
			return {}
	if absf(state.yaw)>PI+.001 or state.pitch<-.511 or state.pitch>1.111:
		error="镜头朝向越界"
		return {}
	if state.has("view"):
		if typeof(state.view)!=TYPE_DICTIONARY:
			error="视听设置格式不符"
			return {}
		for key in ["rain","dark","distance"]:
			if typeof(state.view.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(state.view[key]):
				error="视听设置字段无效 "+key
				return {}
			if state.view[key]<(1.02 if key=="distance" else 0.) or state.view[key]>(5.77 if key=="distance" else 1.):
				error="视听设置越界 "+key
				return {}
		for key in ["muted","lite"]:
			if typeof(state.view.get(key))!=TYPE_BOOL:
				error="视听设置字段无效 "+key
				return {}
		if state.view.get("home","") not in ["","D41_42","D42_43","D37_42"]:
			error="归庭指引无效"
			return {}
	var p:=Vector3(state.position[0],state.position[1],state.position[2])
	if not L.in_bounds(p):
		error="行程位置越过本区"
		return {}
	state.position=p
	return state

func _safe(district,p:Vector3) -> bool:
	var y:float=district.floor_height(p)
	return is_finite(y) and absf(y-p.y)<.38 and not district.blocked(p)

func _valid(district,i:int) -> Dictionary:
	var state:=_parse(i)
	if state.is_empty(): return {}
	if not _safe(district,state.position):
		error="行程落点不能安全站立"
		return {}
	var issue:String=district._validate(state.district)
	if not issue.is_empty():
		error=issue
		return {}
	return state

func write_slot(district,p:Vector3,yaw:float,pitch:float,view:Dictionary={}) -> String:
	if not _safe(district,p): return "先在可站立的位置停稳。"
	var dir_name:=ProjectSettings.globalize_path(PATHS[1 if test_mode else 0])
	if DirAccess.make_dir_recursive_absolute(dir_name)!=OK: return "无法创建本区独立行程目录"
	var a:=_valid(district,0)
	var b:=_valid(district,1)
	var seq_a:=int(a.get("seq",0))
	var seq_b:=int(b.get("seq",0))
	var seq:=maxi(seq_a,seq_b)+1
	var dst:=0 if seq_a<=seq_b else 1
	var data:={"seq":seq,"position":[p.x,district.floor_height(p),p.z],"yaw":yaw,"pitch":pitch,"district":district.snapshot()}
	if not view.is_empty(): data.view=view.duplicate()
	var stream:=FileAccess.open(_path(dst),FileAccess.WRITE)
	if stream==null: return "行程未写入，请检查本组目录"
	stream.store_string(JSON.stringify(data,"",true,true))
	stream.flush()
	stream.close()
	if _valid(district,dst).get("seq",-1)!=seq: return "写入后回读失败 "+error
	error=""
	return ""

func read_slot(district) -> Dictionary:
	error="还没有本地行程。"
	var a:=_valid(district,0)
	var b:=_valid(district,1)
	var s:=a if a.get("seq",0)>b.get("seq",0) else b
	if s.is_empty(): return {}
	district.restore(s.district)
	error=district.last_restore_error
	return s if error.is_empty() else {}
