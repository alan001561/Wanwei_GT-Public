extends RefCounted

const Kitchen=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const ROOT:="res://.guest39"
const MAX_BYTES:=16384
var directory:=""
var last_problem:=""
var last_file:=""
var generation:=0

func _init(test_channel:="") -> void:
	# 测试只允许专属通道，演示不访问其他 Godot 项目的 user://。
	var leaf:="39_bronzespring_local"
	if not test_channel.is_empty():
		assert(test_channel.is_valid_identifier())
		leaf="39_test_"+test_channel.validate_filename()
	directory=ROOT.path_join(leaf)

func _entries() -> Array[String]:
	var all:Array[String]=[]
	if not DirAccess.dir_exists_absolute(directory):return all
	for f in DirAccess.get_files_at(directory):
		if f.begins_with("39_progress_") and f.ends_with(".json"):
			var serial:=f.trim_prefix("39_progress_").trim_suffix(".json")
			if serial.length()==9 and serial.is_valid_int():all.append(f)
	all.sort()
	all.reverse()
	return all

func _fail(reason:String) -> Dictionary:
	return {"ok":false,"reason":reason,"data":{}}

func _parse(text:String) -> Variant:
	var json:=JSON.new()
	if json.parse(text)!=OK:return null
	return json.data

func read_slot(filename:String) -> Dictionary:
	if filename.get_file()!=filename or not filename.begins_with("39_progress_"):
		return _fail("文件名越界")
	var file:=FileAccess.open(directory.path_join(filename),FileAccess.READ)
	if file==null:return _fail("无法只读打开")
	if file.get_length()<10 or file.get_length()>MAX_BYTES:
		file.close()
		return _fail("文件长度异常")
	var text:=file.get_as_text()
	file.close()
	var envelope:Variant=_parse(text)
	if typeof(envelope)!=TYPE_DICTIONARY:return _fail("外层 JSON 无效")
	for k in ["payload","sha256"]:
		if not envelope.has(k) or typeof(envelope[k])!=TYPE_STRING:return _fail("文件外层缺少 "+k)
	if envelope.payload.sha256_text()!=envelope.sha256:return _fail("文件摘要不符")
	var d:Variant=_parse(envelope.payload)
	if typeof(d)!=TYPE_DICTIONARY:return _fail("记录 JSON 无效")
	for k in ["progress","where","yaw","sky","detail"]:
		if not d.has(k):return _fail("缺字段 "+k)
	if typeof(d.progress)!=TYPE_DICTIONARY:return _fail("progress 类型错误")
	var error:=Kitchen.validate(d.progress)
	if error!="":return _fail("progress."+error)
	if typeof(d.where)!=TYPE_ARRAY or d.where.size()!=3:return _fail("where 坐标数量")
	for k in 3:
		if not Kitchen._value(d.where[k],-15000.,15000.):return _fail("where[%d] 坐标非法"%k)
	var p:=Vector3(d.where[0],d.where[1],d.where[2])
	if not T.in_bounds(p):return _fail("where 岛内越界")
	if not Kitchen._value(d.yaw,-PI-.01,PI+.01):return _fail("yaw 越界")
	if not Kitchen._integer(d.sky,0,4):return _fail("sky 越界")
	if typeof(d.detail)!=TYPE_BOOL:return _fail("detail 类型错误")
	return {"ok":true,"reason":"","data":d}

func load_latest(area) -> Dictionary:
	last_problem=""
	last_file=""
	var entries:=_entries()
	var rejected:Array[String]=[]
	for name in entries:
		var test:=read_slot(name)
		if not test.ok:
			rejected.append(name+" · "+test.reason)
			continue
		var d:Dictionary=test.data
		var p:=Vector3(d.where[0],d.where[1],d.where[2])
		var y:float=area.floor_height(p)
		if not is_finite(y) or absf(p.y-y)>.086 or not area.topology.can_step(p):
			rejected.append(name+" · where 不可站立")
			continue
		last_file=name
		generation=name.trim_prefix("39_progress_").to_int()
		last_problem=" / ".join(rejected)
		return d
	last_problem=" / ".join(rejected)
	return {}

func save(area,p:Vector3,yaw:float,sky:int,low:bool) -> bool:
	var data:={"progress":area.snapshot(),"where":[p.x,p.y,p.z],"yaw":wrapf(yaw,-PI,PI),"sky":sky,"detail":low}
	var error:=Kitchen.validate(data.progress)
	if error!="":
		last_problem="progress."+error
		return false
	if not area.topology.can_step(p) or absf(area.floor_height(p)-p.y)>.086:
		last_problem="where 无法安全落脚"
		return false
	if not is_finite(yaw) or sky<0 or sky>4:
		last_problem="镜头或天色越界"
		return false
	return _write_generation(data)

func _write_generation(data:Dictionary) -> bool:
	# 先写临时文件、回读、校验，再更名提交。旧代始终保留。
	last_problem=""
	var err:=DirAccess.make_dir_recursive_absolute(directory)
	if err!=OK:
		last_problem="隔离目录错误 "+error_string(err)
		return false
	var entries:=_entries()
	var serial:=1 if entries.is_empty() else entries[0].trim_prefix("39_progress_").to_int()+1
	var leaf:="39_progress_%09d.json"%serial
	var tmp:=leaf+".part_"+str(Time.get_ticks_usec())
	var text:=JSON.stringify(data,"",true,true)
	var envelope:=JSON.stringify({"payload":text,"sha256":text.sha256_text()})
	var file:=FileAccess.open(directory.path_join(tmp),FileAccess.WRITE)
	if file==null:
		last_problem="无法写入隔离档 "+error_string(FileAccess.get_open_error())
		return false
	file.store_string(envelope)
	file.flush()
	var valid:=file.get_error()==OK and file.get_length()==envelope.to_utf8_buffer().size()
	file.close()
	if not valid:
		last_problem="存储未完整写入"
		return false
	var reread:=read_slot(tmp)
	if not reread.ok:
		last_problem="回读失败 "+reread.reason
		return false
	if FileAccess.file_exists(directory.path_join(leaf)):
		last_problem="存档代号已存在"
		return false
	err=DirAccess.rename_absolute(directory.path_join(tmp),directory.path_join(leaf))
	if err!=OK:
		last_problem="提交失败 "+error_string(err)
		return false
	generation=serial
	last_file=leaf
	return true
