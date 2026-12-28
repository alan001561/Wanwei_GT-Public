extends RefCounted

# 演示存档不写入用户目录，不通过模块访问磁盘。交替两份，后写的一份回读成功才生效。
var root: String
var issue := ""
var revision := 0
var selected := ""
var alerts: Array[String]=[]

func _init(test_only := false) -> void:
	root="res://.25_test/" if test_only else "res://.25_guest/"

func _decode(text: String) -> Variant:
	var parser:=JSON.new()
	if parser.parse(text)!=OK: return null
	return parser.data

func read_slot(name25: String) -> Dictionary:
	var path:=root+name25
	if not FileAccess.file_exists(path): return {}
	var data:=FileAccess.get_file_as_string(path)
	var obj: Variant=_decode(data)
	if not obj is Dictionary or not obj.has("body") or not obj.body is String or not obj.has("digest") or obj.digest!=obj.body.sha256_text():
		alerts.append(name25+" 校验不符")
		return {}
	var body: Variant=_decode(obj.body)
	if not body is Dictionary or not body.get("state") is Dictionary or not body.get("revision") is float or not is_finite(body.revision) or body.revision<1 or body.revision>2147483646:
		alerts.append(name25+" 结构损坏")
		return {}
	body["slot"]=name25
	return body

func candidates() -> Array:
	alerts.clear()
	var list: Array=[]
	for f in ["25_tide_a.json","25_tide_b.json"]:
		var b:=read_slot(f)
		if not b.is_empty(): list.append(b)
	list.sort_custom(func(a,b):return a.revision>b.revision)
	return list

func load_latest(module) -> bool:
	issue=""
	for b in candidates():
		module.restore(b.state)
		if module.last_issue!="":
			alerts.append(b.slot+" "+module.last_issue)
			continue
		selected=b.slot
		revision=int(b.revision)
		issue="；".join(alerts)
		return true
	issue="缺档" if alerts.is_empty() else "；".join(alerts)
	return false

func save_state(state: Dictionary) -> bool:
	issue=""
	var result:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	if result!=OK:
		issue="本组隔离档目录不可写"
		return false
	var old:=candidates()
	var rev:=revision
	if not old.is_empty():
		rev=maxi(rev,int(old[0].revision))
		if selected.is_empty(): selected=old[0].slot
	var dest:="25_tide_a.json" if selected!="25_tide_a.json" else "25_tide_b.json"
	var item:=JSON.stringify({"revision":rev+1,"state":state},"",true,true)
	var file:=FileAccess.open(root+dest,FileAccess.WRITE)
	if file==null:
		issue="无法写入隔离档"
		return false
	file.store_string(JSON.stringify({"body":item,"digest":item.sha256_text()}))
	file.flush()
	var code:=file.get_error()
	file.close()
	var probe:=read_slot(dest)
	if code!=OK or probe.get("revision",-1)!=rev+1:
		issue="回读失败，保留上一份完整档"
		return false
	selected=dest
	revision=rev+1
	return true
