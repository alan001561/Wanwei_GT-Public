extends RefCounted
## 只有独立层可以读写这两个本地槽。无 user://、系统注册表、网络或共享单例。
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var root: String
var sequence := 0
var valid_slot := -1
var report := PackedStringArray()
var repaired := false

func _init(test_name: String="") -> void:
	var folder:=".27_guest"
	if test_name!="":folder=".27_test/slot_"+test_name.validate_filename()
	root=ProjectSettings.globalize_path("res://"+folder)

func path(i: int) -> String:
	return root.path_join("27_journal_%d.json"%i)

func envelope(data: Dictionary,num: int) -> String:
	var raw:=JSON.stringify(data,"",true,true)
	return JSON.stringify({"serial":num,"owner":"27_rootvault","sha256":raw.sha256_text(),"payload":raw})

func parse(text: String) -> Dictionary:
	var reader:=JSON.new()
	if reader.parse(text)!=OK or not reader.data is Dictionary:return {}
	var outer: Dictionary=reader.data
	if outer.get("owner","")!="27_rootvault" or not outer.get("payload") is String:return {}
	if not (outer.get("serial") is int or outer.get("serial") is float):return {}
	var serial:=float(outer.serial)
	if not is_finite(serial) or serial<1. or serial>9007199254740990. or serial!=floorf(serial):return {}
	if outer.payload.sha256_text()!=outer.get("sha256",""):return {}
	var inner:=JSON.new()
	if inner.parse(outer.payload)!=OK or not inner.data is Dictionary:return {}
	var data: Dictionary=inner.data
	if not data.get("garden") is Dictionary or data.garden.get("owner","")!="27_rootvault" or data.garden.get("schema",0)!=3:return {}
	return {"serial":int(outer.serial),"data":data}

func read_slot(i: int) -> Dictionary:
	var source:=path(i)
	if not FileAccess.file_exists(source):return {}
	var stream:=FileAccess.open(source,FileAccess.READ)
	if not stream or stream.get_length()>1048576:
		report.append("槽 %d 长度越界或不可读"%i)
		return {}
	var item:=parse(stream.get_as_text())
	if item.is_empty():report.append("槽 %d 正文或摘要不完整，改查另一槽"%i)
	return item

func read_latest() -> Dictionary:
	report.clear()
	repaired=false
	valid_slot=-1
	sequence=0
	var latest: Dictionary={}
	for i in 2:
		var item:=read_slot(i)
		if item.get("serial",-1)>sequence:
			sequence=item.serial
			latest=item.data
			valid_slot=i
	repaired=not report.is_empty()
	return latest

func load_to(world) -> Dictionary:
	var packet:=read_latest()
	if packet.is_empty():
		return {"exists":false,"p":G.ORIGIN,"yaw":0.,"night":0.,"low":false,"mute":false}
	world.restore(packet.garden)
	report.append_array(world.garden.warnings)
	var pos:=G.ORIGIN
	var v: Variant=packet.get("xyz")
	var numeric:=v is Array
	if numeric:
		numeric=v.size()==3
		for n in v:
			if not (n is int or n is float):numeric=false
	if numeric:pos=G.vec(v)
	if not numeric or world.blocked(pos):
		report.append("xyz 缺失或无可达层，恢复入口")
		pos=G.ORIGIN
	else:pos.y=world.floor_height(pos)
	var yaw: Variant=packet.get("yaw",0.)
	var night: Variant=packet.get("night",0.)
	if not (yaw is int or yaw is float) or not is_finite(yaw):
		yaw=0.
		report.append("yaw 无效，镜头恢复北向")
	if not (night is int or night is float) or not is_finite(night):
		night=0.
		report.append("night 无效，恢复露光")
	for key in ["low","mute"]:
		if not packet.get(key) is bool:
			report.append(key+" 缺失或无效，恢复默认值")
			packet[key]=false
	repaired=not report.is_empty()
	return {"exists":true,"p":pos,"yaw":float(yaw),"night":clampf(night,0.,1.),
			"low":packet.get("low",false)==true,"mute":packet.get("mute",false)==true}

func store(world,p: Vector3,yaw: float,night: float,low: bool,mute: bool) -> bool:
	if not G.contains(p) or world.blocked(p) or not is_finite(yaw) or not is_finite(night):return false
	if DirAccess.make_dir_recursive_absolute(root)!=OK:return false
	if valid_slot==-1:read_latest()
	var target:=1 if valid_slot==0 else 0
	var data:={"garden":world.snapshot(),"xyz":[p.x,p.y,p.z],"yaw":yaw,"night":night,"low":low,"mute":mute}
	var stream:=FileAccess.open(path(target),FileAccess.WRITE)
	if not stream:return false
	stream.store_string(envelope(data,sequence+1))
	stream.flush()
	var error:=stream.get_error()
	stream.close()
	if error!=OK:return false
	var verify:=read_slot(target)
	if verify.get("serial",-1)!=sequence+1:return false
	sequence+=1
	valid_slot=target
	return true
