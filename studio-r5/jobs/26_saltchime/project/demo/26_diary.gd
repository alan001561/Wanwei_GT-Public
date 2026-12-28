extends RefCounted
## 本地演示独占的轮换档。未选继续时不会覆盖旧档，损坏的单槽由另一槽恢复。
const Salt = preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
const VERSION := 2
const SAVE_ROOT := "res://.salt26/"
var directory := SAVE_ROOT
var faults := []
var valid := {}
var group := "26_guest"
var generation := 0

func _init(test_key: String = "") -> void:
	if not test_key.is_empty():
		directory = "res://.salt26_tests/"+test_key.validate_filename()+"/"
	var selector:=directory+"26_current.txt"
	if FileAccess.file_exists(selector):
		var key:=FileAccess.get_file_as_string(selector).strip_edges()
		if key.begins_with("26_guest_") and key.substr(9).is_valid_int() and key.length()<=32:
			group=key

func new_group() -> void:
	var seq:=1
	group="26_guest_"+str(seq)
	while FileAccess.file_exists(_path(1)) or FileAccess.file_exists(_path(2)):
		seq+=1
		group="26_guest_"+str(seq)
	generation=0
	valid.clear()
	faults.clear()

func _path(k: int) -> String:
	return directory+group+("_a.sav" if k%2==0 else "_b.sav")

func _read(path: String, district: Node3D) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var source:=FileAccess.open(path,FileAccess.READ)
	if source==null:
		faults.append(path+" 无法打开")
		return {}
	if source.get_length()>131072:
		faults.append(path+" 超长")
		source.close()
		return {}
	var text:=source.get_as_text()
	source.close()
	var json:=JSON.new()
	if json.parse(text)!=OK:
		faults.append(path+" 封套损坏")
		return {}
	var item: Variant=json.data
	if not item is Dictionary or not item.get("data") is String or not item.get("sha256") is String:
		faults.append(path+" 缺少封套")
		return {}
	if item.data.sha256_text() != item.sha256:
		faults.append(path+" 摘要错误")
		return {}
	if json.parse(item.data)!=OK:
		faults.append(path+" 正文损坏")
		return {}
	var data: Variant=json.data
	if not data is Dictionary:
		faults.append(path+" 非字典")
		return {}
	for key in ["v","serial","feet","night","yaw","state"]:
		if not data.has(key):
			faults.append(path+" 缺字段/"+key)
			return {}
	if not (data.v is float or data.v is int) or data.v != VERSION or not data.state is Dictionary or not data.feet is Array or data.feet.size()!=3:
		faults.append(path+" 版本或结构错误")
		return {}
	for n in data.feet+[data.night,data.yaw,data.serial]:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>1000000000:
			faults.append(path+" 非法数值")
			return {}
	if data.night<0. or data.night>1. or data.serial<1 or data.serial!=int(data.serial):
		faults.append(path+" 非法档次")
		return {}
	var probe := Salt.new()
	if not probe.restore(data.state):
		faults.append(path+" "+probe.fault)
		return {}
	var p := Vector3(data.feet[0],data.feet[1],data.feet[2])
	if absf(district.floor_height(p)-p.y)>.18:
		faults.append(path+" 无相符楼层")
		return {}
	data.state = probe.snapshot()
	return data

func inspect(district: Node3D) -> Dictionary:
	faults.clear()
	valid.clear()
	generation = 0
	for k in 2:
		var data := _read(_path(k),district)
		if not data.is_empty() and data.serial>generation:
			generation = int(data.serial)
			valid = data
	return valid.duplicate(true)

func write(district: Node3D, feet: Vector3, yaw: float) -> bool:
	if not feet.is_finite() or district.blocked(feet) or absf(district.floor_height(feet)-feet.y)>.18 or not is_finite(yaw):
		faults.append("脚下无可用楼层或转角无效")
		return false
	var previous:=district.snapshot() as Dictionary
	var problem:=Salt.new().validate(previous)
	if not problem.is_empty():
		faults.append(problem)
		return false
	var err := DirAccess.make_dir_recursive_absolute(directory)
	if err!=OK:
		faults.append("本组隔离档不可写 "+error_string(err))
		return false
	var record := {"v":VERSION,"serial":generation+1,"state":previous,"night":district.night,
		"feet":[feet.x,feet.y,feet.z],"yaw":yaw}
	var body := JSON.stringify(record,"",true,true)
	var packed := JSON.stringify({"data":body,"sha256":body.sha256_text()})
	var file := FileAccess.open(_path(generation+1),FileAccess.WRITE)
	if file == null:
		faults.append("隔离档写入失败 "+error_string(FileAccess.get_open_error()))
		return false
	file.store_string(packed)
	file.flush()
	file.close()
	var read_back := _read(_path(generation+1),district)
	if not read_back.is_empty() and read_back.serial == record.serial and read_back.state == record.state:
		if group!="26_guest":
			var selector:=FileAccess.open(directory+"26_current.txt",FileAccess.WRITE)
			if not selector:
				faults.append("新旅程的索引不可写")
				return false
			selector.store_string(group)
			selector.close()
		valid = read_back
		generation += 1
		return true
	return false

func resume_from_disk(district: Node3D) -> Dictionary:
	var data := inspect(district)
	if data.is_empty():
		return {}
	district.restore(data.state)
	if not district.restore_fault.is_empty():
		faults.append(district.restore_fault)
		return {}
	district.set_night(data.night)
	var p := Vector3(data.feet[0],data.feet[1],data.feet[2])
	if district.blocked(p):
		p = district.get_node("Spawn").position
		faults.append("原位置被占，已回到盐渡")
	return {"feet":p,"yaw":data.yaw}
