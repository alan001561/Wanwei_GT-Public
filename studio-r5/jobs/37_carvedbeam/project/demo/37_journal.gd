extends RefCounted
## 本工程运行档与验证档分离。两个轮替槽只覆写经校验的较旧版本。

const Walk := preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const LOCAL := "res://demo/.37_guest"
const CHECK := "res://tests/.37_verify"
const FORMAT := "37_carvedbeam/guest.1"
var base := LOCAL
var message := ""
var serial := 0
var source_slot := -1
var rejected: Array[String] = []

func _init(test_id: String="") -> void:
	if not test_id.is_empty():
		base=CHECK+"/"+test_id.validate_filename()

func path(slot: int) -> String:
	return base+"/37_"+("maple" if slot==0 else "cedar")+".json"

func _pose_error(data: Dictionary, district) -> String:
	if not data.has_all(["format","serial","area","position","heading","pitch"]):
		return "旅程记录缺字段"
	if typeof(data.format)!=TYPE_STRING or data.format!=FORMAT or not district._integer(data.serial) or data.serial<1 or data.serial>9007199254740991:
		return "旅程记录版本或序号不符"
	if not data.area is Dictionary: return "区域记录不完整"
	var reason: String=district.validate_state(data.area)
	if not reason.is_empty(): return reason
	if not data.position is Array or data.position.size()!=3: return "位置字段损坏"
	for val in data.position+[data.heading,data.pitch]:
		if typeof(val) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(val)):
			return "位置或转角不是有限数值"
	var p:=Walk.vec(data.position)
	var floor_y:float=district.floor_height(p)
	if not is_finite(floor_y) or absf(floor_y-p.y)>.024: return "脚下没有可达层"
	if absf(float(data.pitch))>1.1 or absf(float(data.heading))>TAU: return "镜头转角超界"
	if not district.saved_pose_clear(p,data.area.doors): return "记录落点被实体或门扇挡住"
	return ""

func _slot(i: int, district) -> Dictionary:
	var file:=path(i)
	if not FileAccess.file_exists(file): return {}
	if FileAccess.get_size(file)>32768:
		rejected.append("槽%d 长度异常"%i)
		return {}
	var text:=FileAccess.get_file_as_string(file)
	var parse:=JSON.new()
	if parse.parse(text)!=OK or not parse.data is Dictionary or not parse.data.has_all(["body","sha256"]):
		rejected.append("槽%d 封套残缺"%i)
		return {}
	var env: Dictionary=parse.data
	if not env.body is String or not env.sha256 is String or env.body.sha256_text()!=env.sha256:
		rejected.append("槽%d 摘要不符"%i)
		return {}
	if parse.parse(env.body)!=OK or not parse.data is Dictionary:
		rejected.append("槽%d 内容截断"%i)
		return {}
	var rec:Dictionary=parse.data
	var error:=_pose_error(rec,district)
	if not error.is_empty():
		rejected.append("槽%d "%i+error)
		return {}
	return rec

func read(district) -> Dictionary:
	rejected.clear()
	var best:={}
	source_slot=-1
	serial=0
	for i in range(2):
		var rec:=_slot(i,district)
		if not rec.is_empty() and rec.serial>serial:
			best=rec
			source_slot=i
			serial=int(rec.serial)
	message="无存档，自前坊启程" if best.is_empty() else "旅程已续"
	if not rejected.is_empty():
		message="、".join(rejected)+("，已回读另一槽" if not best.is_empty() else "，保留旧记录")
	return best

func resume(district,driver) -> bool:
	var rec:=read(district)
	if rec.is_empty(): return false
	var old: Dictionary=district.snapshot()
	if not district.restore(rec.area): return false
	var pos:=Walk.vec(rec.position)
	if district.blocked(pos):
		district.restore(old)
		message="读入位置被挡，已保留当前行程"
		return false
	driver.teleport_pose(pos,rec.heading,rec.pitch)
	return true

func save(district,driver) -> bool:
	read(district)
	if source_slot<0 and rejected.size()>1:
		message="两槽损坏，未覆写任何旧记录"
		return false
	if serial>=9007199254740991:
		message="记录序号超出可用范围，原记录已保留"
		return false
	var rec:={"format":FORMAT,"serial":serial+1,"area":district.snapshot(),
		"position":[driver.position.x,driver.position.y,driver.position.z],"heading":driver.yaw,"pitch":driver.pitch}
	message=_pose_error(rec,district)
	if not message.is_empty() or district.blocked(driver.position):
		if message.is_empty(): message="让出门槛后再记录"
		return false
	var next:=1-source_slot if source_slot>=0 else (1 if FileAccess.file_exists(path(0)) else 0)
	var text:=JSON.stringify(rec,"",true,true)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))!=OK:
		message="不能建立本组隔离目录"
		return false
	var fp:=FileAccess.open(path(next),FileAccess.WRITE)
	if fp==null:
		message="记录写入失败，上一槽保留"
		return false
	fp.store_string(JSON.stringify({"body":text,"sha256":text.sha256_text()}))
	fp.flush()
	fp.close()
	var check:=_slot(next,district)
	if check.is_empty() or check.serial!=serial+1:
		message="写后回读失败，上一槽保留"
		return false
	source_slot=next
	serial+=1
	message="已记下第 %d 次行程"%serial
	return true
