extends RefCounted
## 演示档只写本项目的隐藏目录。每次确认均写新序号，先回读临时文件再改名。
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const CONTRACT:="GT-D1.1-N"
const OWNER:="40_bluecloth"
const PLAY:="res://.40_bluecloth_saves"
const TEST:="res://.40_bluecloth_checks"
const LAST_SEQUENCE:=9999999999
var directory:=PLAY
var last_error:=""
var history:=PackedStringArray()
var last_good:=""
var revision:=0

func _init(suite:=false) -> void:
	if suite:directory=TEST+"/run_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id())

func _ensure() -> bool:
	var error:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if error!=OK:
		last_error="本组隔离目录无法创建，"+error_string(error)
		return false
	return true

func files() -> PackedStringArray:
	var result:=PackedStringArray()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(directory)):return result
	for f in DirAccess.get_files_at(directory):
		if not f.begins_with("40_trip_") or not f.ends_with(".json"):continue
		# 同名前缀的手工副本不参与排序。只接收本组实际发行的十位正序号。
		var serial:=f.trim_prefix("40_trip_").trim_suffix(".json")
		if serial.length()!=10 or not serial.is_valid_int():continue
		var n:=serial.to_int()
		if n>0 and f=="40_trip_%010d.json"%n:result.append(f)
	result.sort()
	result.reverse()
	return result

func pack(district,traveller) -> Dictionary:
	var p:Vector3=traveller.position+Paths.ORIGIN
	return {"contract":CONTRACT,"owner":OWNER,"format":2,
		"position":[p.x,p.y,p.z],"yaw":traveller.yaw,"pitch":traveller.pitch,"view":traveller.distance_mode,
		"state":district.snapshot()}

func _num(v:Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

func check(packet:Dictionary,district) -> String:
	for key in ["contract","owner","format","position","yaw","pitch","view","state"]:
		if not packet.has(key):return "40_trip/"+key+" 缺字段"
	if not packet.owner is String or packet.owner!=OWNER:return "40_trip/owner 来源不符"
	if not packet.contract is String or packet.contract!=CONTRACT:return "40_trip/contract 契约不符"
	if not _num(packet.format) or packet.format!=2:return "40_trip/format 版本不符"
	if not packet.position is Array or packet.position.size()!=3:return "40_trip/position 要求岛内三坐标"
	for value in packet.position:
		if not _num(value):return "40_trip/position 含非法坐标"
	var p:=Vector3(packet.position[0],packet.position[1],packet.position[2])
	if not Paths.contains(p) or district.blocked(p):return "40_trip/position 落在禁入区"
	if absf(district.floor_height(p)-p.y)>.042:return "40_trip/position 离层"
	if not _num(packet.yaw) or absf(packet.yaw)>PI+.0001 or not _num(packet.pitch) or packet.pitch< -1.161 or packet.pitch>.921:return "40_trip/镜头 数值越界"
	if not _num(packet.view) or not float(packet.view) in [0.,1.,2.]:return "40_trip/view 非法档位"
	if not packet.state is Dictionary:return "40_trip/state 需要字典"
	return district.life.check(packet.state)

func inspect(text:String,district) -> Dictionary:
	var parser:=JSON.new()
	if parser.parse(text)!=OK:
		last_error="40_trip/JSON 第 %d 行格式损坏"%(parser.get_error_line()+1)
		return {}
	if not parser.data is Dictionary:
		last_error="40_trip 根对象损坏"
		return {}
	last_error=check(parser.data,district)
	if not last_error.is_empty():return {}
	return parser.data

func _occupied(path:String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path))

func save(district,traveller) -> bool:
	last_error=""
	if not _ensure():return false
	var packet:=pack(district,traveller)
	last_error=check(packet,district)
	if not last_error.is_empty():return false
	var latest:=files()
	if not latest.is_empty():revision=maxi(revision,int(latest[0].get_basename().trim_prefix("40_trip_")))
	# 意外中断留下的临时档也保留。下次提交另取一个未占用的序号。
	var path:=""
	while revision<LAST_SEQUENCE:
		revision+=1
		var proposed:=directory.path_join("40_trip_%010d.json"%revision)
		if _occupied(proposed) or _occupied(proposed+".writing"):continue
		path=proposed
		break
	if path.is_empty():
		last_error="40_trip 隔离档序号已用尽，旧记录均保留"
		return false
	var staging:=path+".writing"
	var file:=FileAccess.open(staging,FileAccess.WRITE)
	if file==null:
		last_error="40_trip 隔离档写入失败，"+error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(packet,"\t",true,true))
	file.flush()
	file.close()
	if inspect(FileAccess.get_file_as_string(staging),district).is_empty():return false
	if _occupied(path):
		last_error="40_trip 提交位置已被占用，保留临时记录"
		return false
	var err:=DirAccess.rename_absolute(ProjectSettings.globalize_path(staging),ProjectSettings.globalize_path(path))
	if err!=OK:
		last_error="40_trip 提交档失败，"+error_string(err)
		return false
	last_good=path.get_file()
	return true

func resume(district,traveller) -> bool:
	history.clear()
	last_error=""
	var all:=files()
	if all.is_empty():
		last_error="本组尚无归程记录"
		return false
	for name in all:
		var packet:=inspect(FileAccess.get_file_as_string(directory.path_join(name)),district)
		if packet.is_empty():
			history.append(name+" · "+last_error)
			continue
		var p:=Vector3(packet.position[0],packet.position[1],packet.position[2])-Paths.ORIGIN
		p.y=district.floor_data.floor_at(p)
		var old:Dictionary=district.snapshot()
		district.restore(packet.state)
		if not district.last_error.is_empty():
			history.append(name+" · "+district.last_error)
			continue
		if not traveller.reset_at(p,packet.yaw,packet.pitch):
			district.restore(old)
			history.append(name+" · 位置恢复失败")
			continue
		traveller.set_view(int(packet.view))
		last_good=name
		last_error=""
		return true
	last_error="找不到完整的本组归程记录"
	return false
