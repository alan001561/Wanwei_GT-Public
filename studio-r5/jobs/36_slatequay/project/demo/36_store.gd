extends RefCounted

## 仅本独立演示调用。包内两个交替提交槽，不访问 user:// 或宿主存档。
const ROOT := "res://.slatequay36/"
const OWNER := "36_slatequay"
var folder := ROOT+"guest/"
var last_issue := ""
var generation := 0
var good_slot := -1
var district

static func test_name(label:String) -> String:
	return "test36_"+label+"_"+str(int(Time.get_unix_time_from_system()*1000000.))+"_"+str(Time.get_ticks_usec())

func attach(owner, group := "guest") -> void:
	district=owner
	folder=""
	if group.is_valid_identifier() and group.begins_with("test36_"):
		folder=ROOT+group+"/"
	elif group in ["local","guest"]:
		folder=ROOT+group+"/"
	last_issue=""
	generation=0
	good_slot=-1

func slot(i: int) -> String:
	return folder+"36_%d.json"%i

func _refuse(label: String) -> Dictionary:
	last_issue=label
	return {}

func decode(raw: String) -> Dictionary:
	if raw.length()>65536:
		return _refuse("档案过大")
	var doc := JSON.new()
	if doc.parse(raw)!=OK or not doc.data is Dictionary:
		return _refuse("JSON 截断或类型错误")
	var packet: Dictionary = doc.data
	for field in ["owner","serial","payload","sha256"]:
		if not packet.has(field):
			return _refuse("缺字段 "+field)
	if not packet.owner is String or packet.owner!=OWNER:
		return _refuse("归属错误 owner")
	var serial: Variant=packet.serial
	if not (serial is float or serial is int) or not is_finite(serial) or serial<1 or serial>2147483646 or serial!=floorf(serial):
		return _refuse("序号错误 serial")
	if not packet.payload is String or not packet.sha256 is String:
		return _refuse("封套类型无效")
	if (str(int(serial))+"|"+packet.payload).sha256_text()!=packet.sha256:
		return _refuse("封套校验不符 sha256")
	if doc.parse(packet.payload)!=OK or not doc.data is Dictionary:
		return _refuse("档体错误 payload")
	var data: Dictionary=doc.data
	for key in ["feet","heading","state"]:
		if not data.has(key):
			return _refuse("缺字段 "+key)
	if not data.state is Dictionary:
		return _refuse("进度类型无效")
	var error: String=district.validate(data.state)
	if not error.is_empty():
		return _refuse(error)
	if not data.feet is Array or data.feet.size()!=3:
		return _refuse("落脚字段 feet")
	for scalar in data.feet+[data.heading]:
		if not (scalar is int or scalar is float) or not is_finite(scalar) or absf(scalar)>20000:
			return _refuse("落脚值无效")
	var feet := Vector3(data.feet[0],data.feet[1],data.feet[2])
	var h: float=district.floor_height(feet)
	if h==-INF or absf(h-feet.y)>.24 or district.blocked(feet):
		return _refuse("落脚点不可达 feet")
	data.feet=Vector3(feet.x,h,feet.z)
	data.serial=int(serial)
	return data

func encode(state: Dictionary, feet: Vector3, heading: float, serial: int) -> String:
	var body:=JSON.stringify({"feet":[feet.x,feet.y,feet.z],"heading":heading,"state":state},"",true,true)
	return JSON.stringify({"owner":OWNER,"serial":serial,"payload":body,
		"sha256":(str(serial)+"|"+body).sha256_text()})

func _read(path: String) -> Dictionary:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return _refuse("无法读取本组档案")
	if f.get_length()>65536:
		f.close()
		return _refuse("档案过大")
	var s:=f.get_as_text()
	f.close()
	return decode(s)

func find_latest() -> Dictionary:
	var best := {}
	var issues := PackedStringArray()
	generation=0
	good_slot=-1
	if folder.is_empty():return _refuse("隔离目录名无效")
	for i in [0,1]:
		if not FileAccess.file_exists(slot(i)):
			continue
		var data := _read(slot(i))
		if data.is_empty():
			issues.append("槽%d "%i+last_issue)
		elif data.serial>generation:
			best=data
			generation=data.serial
			good_slot=i
	last_issue=" · ".join(issues)
	return best

func load_latest() -> Dictionary:
	var best:=find_latest()
	if not best.is_empty():
		district.restore(best.state)
	return best

func save(feet: Vector3, heading: float) -> bool:
	last_issue=""
	if folder.is_empty():
		last_issue="隔离目录名无效"
		return false
	var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if err!=OK:
		last_issue="本组目录不可写"
		return false
	var n:=generation+1
	var dest:=0 if good_slot!=0 else 1
	var raw:=encode(district.snapshot(),feet,heading,n)
	if decode(raw).is_empty():
		return false
	var tmp:=slot(dest)+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		last_issue="临时档写入失败"
		return false
	f.store_string(raw)
	f.flush()
	f.close()
	if _read(tmp).is_empty():
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(slot(dest)))!=OK:
		last_issue="提交失败，保留上一个完整槽"
		return false
	good_slot=dest
	generation=n
	return true
