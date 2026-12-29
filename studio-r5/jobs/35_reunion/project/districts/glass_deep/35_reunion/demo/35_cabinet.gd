extends RefCounted

## 仅供本区独立演示使用。双页轮写，坏页不覆盖唯一好页。
const STORE="res://.35_local/"
const TEST="res://.35_test/"
const FORMAT="35_reunion/record_5"
var folder: String
var report: Array=[]
var source_page: String=""
var generation:=0
var issue: String=""

func _init(test_case: String="") -> void:
	folder=STORE
	if test_case!="" and test_case.is_valid_identifier():
		folder=TEST+test_case+"/"

func validate_record(module,row: Dictionary) -> String:
	for key in ["format","revision","state","feet","yaw","pitch"]:
		if not row.has(key):return key
	if row.format!=FORMAT:return "format"
	if typeof(row.revision) not in [TYPE_FLOAT,TYPE_INT] or row.revision<0 or row.revision!=floor(row.revision):return "revision"
	if typeof(row.state)!=TYPE_DICTIONARY:return "state"
	var bad: String=module.validation_problem(row.state)
	if bad!="":return "state."+bad
	if typeof(row.feet)!=TYPE_ARRAY or row.feet.size()!=3:return "feet"
	for value in row.feet+[row.yaw,row.pitch]:
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value):return "feet/angle"
	var p:=Vector3(row.feet[0],row.feet[1],row.feet[2])
	if not is_finite(module.floor_height(p)):return "feet.floor"
	return ""

func _read(module,path: String) -> Dictionary:
	if not FileAccess.file_exists(path):return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>1048576:
		report.append(path.get_file()+" 文件不可读")
		return {}
	var parser:=JSON.new()
	var code:=parser.parse(f.get_as_text())
	f.close()
	if code!=OK or typeof(parser.data)!=TYPE_DICTIONARY:
		report.append(path.get_file()+" JSON 第 "+str(parser.get_error_line())+" 行")
		return {}
	var row: Dictionary=parser.data
	var bad:=validate_record(module,row)
	if bad!="":
		report.append(path.get_file()+" "+bad)
		return {}
	return row

func read_latest(module) -> Dictionary:
	generation=0
	source_page=""
	report.clear()
	var best: Dictionary={}
	for page in ["35_a.json","35_b.json"]:
		var row:=_read(module,folder+page)
		if row.has("revision") and row.revision>generation:
			best=row
			generation=int(row.revision)
			source_page=page
	return best

func write(module,p: Vector3,yaw: float,pitch: float) -> bool:
	issue=""
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		issue="本地隔离目录不可写"
		return false
	read_latest(module)
	var page: String="35_b.json" if source_page=="35_a.json" else "35_a.json"
	if module.blocked(p):p=module.get_node("Return").position
	var row={"format":FORMAT,"revision":generation+1,"state":module.snapshot(),"feet":[p.x,p.y,p.z],
		"yaw":yaw,"pitch":pitch}
	var problem:=validate_record(module,row)
	if problem!="":
		issue="写入前检查 "+problem
		return false
	var out:=FileAccess.open(folder+page,FileAccess.WRITE)
	if out==null:
		issue="不能打开本地存档页"
		return false
	out.store_string(JSON.stringify(row,"",true,true))
	out.flush()
	out.close()
	var readback:=_read(module,folder+page)
	if readback.get("revision",0)!=generation+1:
		issue="未能回读刚写入的存档页"
		return false
	generation+=1
	source_page=page
	return true

func load_into(module) -> Dictionary:
	var row:=read_latest(module)
	if row.is_empty():return {}
	module.restore(row.state)
	if module.last_restore_problem!="":return {}
	var p:=Vector3(row.feet[0],row.feet[1],row.feet[2])
	if module.blocked(p):p=module.get_node("Return").position
	p.y=module.floor_height(p)
	return {"feet":p,"yaw":float(row.yaw),"pitch":clampf(row.pitch,-1.04,.41)}

func album() -> String:
	var path:=folder+"35_album/"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))!=OK:return ""
	return path
