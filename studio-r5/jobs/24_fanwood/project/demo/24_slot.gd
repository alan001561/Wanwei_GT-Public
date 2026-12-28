extends RefCounted
## 仅限本区演示。两份交替提交，读到破损新页时保留旧页和可定位原因。
const Pantry=preload("res://districts/glass_deep/24_fanwood/24_pantry.gd")
var root:String
var epoch:=0
var report:=PackedStringArray()
const MAX_PAGE:=65536
const MAX_EPOCH:=9007199254740991

func _init(name_:String="guest") -> void:
	var name_safe:=name_ if name_.is_valid_identifier() and name_.length()<56 else "guest"
	if name_safe.begins_with("verify24_") and DisplayServer.get_name()=="headless":
		root=ProjectSettings.globalize_path("res://").path_join("../.scratch/slots/"+name_safe).simplify_path()
		return
	var folder:="res://.24_isolated/"+name_safe
	root=ProjectSettings.globalize_path(folder)

func file(i:int) -> String:
	return root.path_join("24_page_%d.json"%(i%2))

func load_page() -> Dictionary:
	report.clear()
	var best:={}
	var newest:=-1
	var pantry:=Pantry.new()
	for j in 2:
		var path:=file(j)
		if not FileAccess.file_exists(path): continue
		var f:=FileAccess.open(path,FileAccess.READ)
		if f==null or f.get_length()>MAX_PAGE:
			report.append("页%d 无法读取"%j)
			continue
		var json:=JSON.new()
		if json.parse(f.get_as_text())!=OK or not json.data is Dictionary:
			report.append("页%d 外层格式有误"%j)
			continue
		var wrap:Dictionary=json.data
		if not wrap.get("data") is String or not wrap.get("hash") is String or not Pantry.valid_num(wrap.get("epoch")):
			report.append("页%d 缺少摘要或序号"%j)
			continue
		if wrap.epoch<1 or wrap.epoch>MAX_EPOCH or floorf(wrap.epoch)!=wrap.epoch or int(wrap.epoch)%2!=j:
			report.append("页%d 序号与页位不符"%j)
			continue
		var header:=str(int(wrap.epoch))+"|"+str(wrap.data)
		if header.sha256_text()!=wrap.hash:
			report.append("页%d 摘要不符"%j)
			continue
		if json.parse(wrap.data)!=OK or not json.data is Dictionary:
			report.append("页%d 内容格式有误"%j)
			continue
		var errors:=pantry.validate(json.data)
		if not errors.is_empty():
			for line in errors: report.append("页%d "%j+line)
			continue
		if int(wrap.epoch)>newest:
			newest=int(wrap.epoch)
			best=json.data.duplicate(true)
	epoch=maxi(0,newest)
	if newest<0 and report.is_empty(): report.append("缺档，使用炊烟埠新旅程")
	return best

static func envelope(state:Dictionary,index:int) -> String:
	var data:=JSON.stringify(state,"",true,true)
	return JSON.stringify({"epoch":index,"data":data,"hash":(str(index)+"|"+data).sha256_text()})

func store(state:Dictionary) -> Error:
	var model:=Pantry.new()
	report=model.validate(state)
	if not report.is_empty(): return ERR_INVALID_DATA
	var err:=DirAccess.make_dir_recursive_absolute(root)
	if err!=OK: return err
	var next:=epoch+1
	var buf:=envelope(state,next)
	if next>MAX_EPOCH or buf.to_utf8_buffer().size()>MAX_PAGE:
		report.append("24_fanwood 新页超出可读范围，保留原页")
		return ERR_INVALID_DATA
	var f:=FileAccess.open(file(next),FileAccess.WRITE)
	if f==null: return FileAccess.get_open_error()
	f.store_string(buf)
	f.flush()
	err=f.get_error()
	f.close()
	if err!=OK: return err
	if FileAccess.get_file_as_string(file(next))!=buf: return ERR_FILE_CORRUPT
	epoch=next
	return OK
