extends RefCounted
## 独立演示专用。只保存已结算的账本。双档轮换，写完回读后才认可新一代。
## 主场景、访客、验收三种档分目录。迁入宿主的区块没有这个脚本的依赖。

const OWNER := "31_jadefalls"
const LIMIT := 16384
var folder: String
var current:=-1
var revision:=0
var notes: Array[String]=[]

func _init(guest: bool, isolated: bool=false) -> void:
	var base:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var name:="31_guest" if guest else "31_solo"
	if isolated:
		name="31_test_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	folder=base.path_join("_local").path_join(name)

func path(index: int) -> String:
	return folder.path_join("31_spring_"+str(index)+".json")

func _read(index: int) -> Dictionary:
	var file:=FileAccess.open(path(index),FileAccess.READ)
	if not file or file.get_length()>LIMIT:
		return {}
	var raw:=file.get_as_text()
	file.close()
	var parser:=JSON.new()
	if parser.parse(raw)!=OK or not (parser.data is Dictionary):
		return {}
	var record: Dictionary=parser.data
	var payload: Variant=record.get("payload",null)
	if not payload is String or payload.sha256_text()!=record.get("checksum",""):
		return {}
	if parser.parse(payload)!=OK or not (parser.data is Dictionary):
		return {}
	var d: Dictionary=parser.data
	if not d.get("state",null) is Dictionary or d.state.get("owner","")!=OWNER or d.state.get("schema",0)!=1:
		return {}
	var rev: Variant=d.get("revision",null)
	if typeof(rev) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(rev) or rev<1 or rev>2147483647 or floor(rev)!=rev:
		return {}
	return d

func read() -> Dictionary:
	notes.clear()
	revision=0
	current=-1
	var result: Dictionary={}
	for i in 2:
		if not FileAccess.file_exists(path(i)):
			continue
		var d:=_read(i)
		if d.is_empty():
			notes.append("档位 %d 无法校验"%i)
		elif d.revision>revision:
			revision=int(d.revision)
			current=i
			result=d.state
	if current<0:
		notes.append("没有有效的本区档案")
	return result

func write(state: Dictionary) -> bool:
	if state.get("owner","")!=OWNER or state.get("schema",0)!=1:
		return false
	read()
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return false
	var dest:=0 if current<0 else 1-current
	var payload:=JSON.stringify({"state":state,"revision":revision+1})
	var content:=JSON.stringify({"checksum":payload.sha256_text(),"payload":payload})
	if content.to_utf8_buffer().size()>LIMIT:
		return false
	var f:=FileAccess.open(path(dest),FileAccess.WRITE)
	if not f:
		return false
	f.store_string(content)
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	var checked:=_read(dest)
	if not ok or checked.get("revision",0)!=revision+1:
		return false
	current=dest
	revision+=1
	return true
