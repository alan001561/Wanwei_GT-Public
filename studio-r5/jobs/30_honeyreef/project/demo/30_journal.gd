extends RefCounted
## 独立演示专用。每次提交都保留上一卷，半写的 .part 不参与读取。
const Colony=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const FORMAT:=1
const LIMIT:=98304
const PREFIX:="30_journey_"
const SOLO:="res://.30_solo"
const TEST:="res://.30_tests/"
var directory:=SOLO
var rejected:PackedStringArray=[]
var opened:=""
var error:=""

func _init(test_id: String="") -> void:
	if test_id!="":
		# 只接受单层标识，不能将测试输出重定向到正式存档或其他目录。
		if not test_id.is_valid_ascii_identifier() or test_id.length()>58:
			directory=""
			error="无效的测试分册"
			return
		directory=TEST+test_id

func _files() -> PackedStringArray:
	var saved:=PackedStringArray()
	if directory=="" or not DirAccess.dir_exists_absolute(directory): return saved
	for file in DirAccess.get_files_at(directory):
		if not file.begins_with(PREFIX) or not file.ends_with(".json"): continue
		var index:=file.trim_prefix(PREFIX).trim_suffix(".json")
		if index.length()==12 and index.is_valid_int() and int(index)>0: saved.append(file)
	saved.sort()
	saved.reverse()
	return saved

func _bad(message: String) -> Dictionary:
	error=message
	return {}

func _finite(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value))

func validate(record: Dictionary, region: Node3D) -> String:
	if record.get("format")!=FORMAT: return "format 版本不符"
	if typeof(record.get("district"))!=TYPE_DICTIONARY: return "district 缺字段"
	var district:Dictionary=record.district
	if district.get("owner")!="30_honeyreef" or district.get("version")!=1: return "district.owner 或版本不符"
	if typeof(district.get("ecology"))!=TYPE_DICTIONARY: return "district.ecology 缺字段"
	var check:=Colony.new()
	check.setup(region.places)
	if not check.restore(district.ecology): return check.last_error
	if typeof(record.get("feet"))!=TYPE_ARRAY or record.feet.size()!=3: return "feet 坐标缺字段"
	for v in record.feet:
		if not _finite(v): return "feet 坐标非数"
	var p:=Vector3(record.feet[0],record.feet[1],record.feet[2])
	var h:float=region.floor_height(p)
	if not is_finite(h) or absf(p.y-h)>.15 or region.blocked(p): return "feet 落点不可达"
	for prop in ["yaw","pitch","arm","night"]:
		if not _finite(record.get(prop)): return prop+" 缺字段或非有限值"
	if absf(record.yaw)>TAU+.001 or record.pitch< -1.121 or record.pitch>.551: return "镜头角度越界"
	if record.arm<1.7 or record.arm>7.51 or record.night<0. or record.night>1.: return "镜头距离或昼夜越界"
	for prop in ["cheap","quiet"]:
		if typeof(record.get(prop))!=TYPE_BOOL: return prop+" 缺字段或类型不符"
	return ""

func _read(file: String, region: Node3D) -> Dictionary:
	var fd:=FileAccess.open(directory.path_join(file),FileAccess.READ)
	if fd==null: return _bad("无法打开")
	var length:=fd.get_length()
	if length<2 or length>LIMIT:
		fd.close()
		return _bad("字节数异常")
	var text:=fd.get_as_text()
	fd.close()
	var json:=JSON.new()
	if json.parse(text)!=OK: return _bad("JSON 第 %d 行损坏"%maxi(1,json.get_error_line()))
	if typeof(json.data)!=TYPE_DICTIONARY: return _bad("缺卷首")
	var state:Dictionary=json.data
	var payload:Dictionary
	var original:String
	if typeof(state.get("payload"))==TYPE_STRING:
		original=state.payload
		var inner:=JSON.new()
		if inner.parse(original)!=OK or typeof(inner.data)!=TYPE_DICTIONARY: return _bad("payload 内容损坏")
		payload=inner.data
	elif typeof(state.get("payload"))==TYPE_DICTIONARY:
		# 接续前期使用字典载荷的试卷。
		payload=state.payload
		original=JSON.stringify(payload,"",true,true)
	else: return _bad("payload 缺字段")
	error=validate(payload,region)
	if error!="": return {}
	if state.get("sha256")!=original.sha256_text(): return _bad("sha256 回读摘要不符")
	return payload

func read_latest(region: Node3D) -> Dictionary:
	rejected.clear()
	opened=""
	if directory=="": return _bad("测试分册不可用")
	for file in _files():
		var state:=_read(file,region)
		if not state.is_empty():
			opened=file
			error=""
			return state
		rejected.append(file+" · "+error)
	return _bad("没有存档" if rejected.is_empty() else rejected[0])

func write(record: Dictionary, region: Node3D) -> bool:
	if directory=="": return false
	error=validate(record,region)
	if error!="": return false
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		error="本组演示目录不可写"
		return false
	var entries:=_files()
	var number:=1
	if not entries.is_empty(): number=int(entries[0].trim_prefix(PREFIX).trim_suffix(".json"))+1
	if number>=1000000000000:
		error="分册编号超出范围"
		return false
	var name:=PREFIX+"%012d.json"%number
	var staging:=name+".%d_%d.part"%[OS.get_process_id(),Time.get_ticks_usec()]
	var fd:=FileAccess.open(directory.path_join(staging),FileAccess.WRITE)
	if fd==null:
		error="无法创建暂存卷"
		return false
	# 摘要覆盖磁盘内原文。浮点解析后再格式化时可能存在末位差异。
	var payload:=JSON.stringify(record,"",true,true)
	var bytes:=JSON.stringify({"payload":payload,"sha256":payload.sha256_text()},"",true,true).to_utf8_buffer()
	var ok:=fd.store_buffer(bytes)
	fd.flush()
	var status:=fd.get_error()
	fd.close()
	if not ok or status!=OK:
		error="本卷写入不完整，保留上卷"
		return false
	var checked:=_read(staging,region)
	if checked.is_empty(): return false
	var dir:=DirAccess.open(directory)
	if dir==null or dir.file_exists(name) or dir.rename(staging,name)!=OK:
		error="提交分册失败，保留上卷"
		return false
	opened=name
	error=""
	return true
