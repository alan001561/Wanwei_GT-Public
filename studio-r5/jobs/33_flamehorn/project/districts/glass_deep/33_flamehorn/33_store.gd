extends RefCounted
## 只有演示层持有这个文件对象。每次保存新增一代，读档失败逐代回退，绝不覆盖用户旧档。
const ROOT:="res://.33_saves"
const RESERVE:=".reserve"
var directory: String
var report:=PackedStringArray()
var last_path:=""
var serial:=0
var last_micros:=0
var milestone:=""

func _init(test_id:=""):
	directory=ROOT+"/guest" if test_id.is_empty() else ROOT+"/tests/"+test_id.sha256_text().left(20)

func _milestone(data:Dictionary) -> String:
	if not data.get("result") is String or not data.result in ["meal","skill"] or not data.get("lit") is bool:return ""
	return data.result+("/lit" if data.lit else "/coal")

func write(data: Dictionary) -> bool:
	report.clear()
	var err:=DirAccess.make_dir_recursive_absolute(directory)
	if err!=OK:report.append("无法创建隔离档目录，错误 %d"%err);return false
	serial+=1
	# 同一毫秒内多次存档或本机时钟回拨时，新代次仍排在当前已读代次之后。
	last_micros=maxi(last_micros+1,int(Time.get_unix_time_from_system()*1000000))
	var key:="33_%016d_%06d"%[last_micros,serial]
	var path:=directory+"/"+key+".json"
	var line:=JSON.stringify(data,"",true,true)
	var text:=JSON.stringify({"payload":line,"integrity":line.sha256_text()})
	var next:=_milestone(data)
	if not _commit(path,text):return false
	last_path=path
	# 仅在首次拿炭、首次复燃时另存同一份完整快照，不单独拼接物品或改写旧档。
	if not next.is_empty() and next!=milestone:
		if not _commit(path+RESERVE,text):
			report.append("主记录已写入，同代保护记录未写入")
			return false
		milestone=next
	return true

func _commit(path:String,text:String) -> bool:
	var stage:=path+".part"
	if FileAccess.file_exists(stage) or FileAccess.file_exists(path):report.append("已有同名代次");return false
	var stream:=FileAccess.open(stage,FileAccess.WRITE)
	if stream==null:report.append("隔离档不可写");return false
	stream.store_string(text)
	stream.flush();stream.close()
	if _decode(stage).is_empty():return false
	if DirAccess.rename_absolute(stage,path)!=OK:report.append("提交新一代档失败");return false
	return true

func _decode(path: String) -> Dictionary:
	var parser:=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK or not parser.data is Dictionary:
		report.append(path.get_file()+" 外层损坏");return {}
	var envelope: Dictionary=parser.data
	if not envelope.get("payload") is String or not envelope.get("integrity") is String or envelope.integrity!=envelope.payload.sha256_text():
		report.append(path.get_file()+" 内容校验不符");return {}
	if parser.parse(envelope.payload)!=OK or not parser.data is Dictionary or parser.data.is_empty():
		report.append(path.get_file()+" 正文无效");return {}
	return parser.data

func read_into(module: Node3D) -> bool:
	report.clear();last_path=""
	if not DirAccess.dir_exists_absolute(directory):report.append("没有本区隔离档，从入口开始");return false
	var records:={}
	for file in DirAccess.get_files_at(directory):
		var base:=file.trim_suffix(RESERVE)
		if base.ends_with(".json") and base.begins_with("33_"):records[base]=true
	var ordered:=records.keys();ordered.sort();ordered.reverse()
	for base in ordered:
		var when:String=base.get_slice("_",1)
		if when.length()==16 and when.is_valid_int():last_micros=maxi(last_micros,int(when))
		for suffix in ["",RESERVE]:
			var file:String=base+suffix
			var path:=directory+"/"+file
			if not FileAccess.file_exists(path):
				if suffix=="":report.append(file+" 主记录缺失")
				continue
			var data:=_decode(path)
			if data.is_empty():continue
			module.restore(data)
			if not module.journey.faults.is_empty():
				report.append(file+" "+"、".join(module.journey.faults))
				continue
			last_path=path
			milestone=_milestone(data)
			if suffix==RESERVE:report.append("已恢复同代保护记录 "+file)
			elif not report.is_empty():report.append("已退回完整代次 "+file)
			return true
	report.append("没有完整隔离档，保留当前状态")
	return false
