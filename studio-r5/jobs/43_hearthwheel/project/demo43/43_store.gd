extends RefCounted

## 独立档保存在本组 work 中；不走宿主 user://，无窗口默认禁止读写玩家档。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
var folder: String
var reason := ""
var sequence := 0
var recovered := false

static func work_root() -> String:
	var base := ProjectSettings.globalize_path("res://project.godot").get_base_dir().get_base_dir()
	# 固定版本内直接复跑也回到本组临时目录，保持版本内容只读。
	if base.get_base_dir().get_file()=="handoff" and base.get_base_dir().get_base_dir().get_file()=="43_hearthwheel":
		base = base.get_base_dir().get_base_dir()
	return base.path_join("work").simplify_path()

func _init(is_test:=false) -> void:
	var base := work_root()
	var isolated := "43_test_readback_%d_%d_%d" % [int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()]
	folder = base.path_join(isolated if is_test else "43_guest")

func _validate(blob: Variant,module: Node3D) -> String:
	if not blob is Dictionary:
		return "档案不是字典"
	for k in ["tag","seq","feet","view","mill"]:
		if not blob.has(k):
			return "缺字段 "+k
	if typeof(blob.tag)!=TYPE_STRING or blob.tag!="43_hearthwheel/guest/1":
		return "非本区档案"
	if not _number(blob.seq) or blob.seq<1 or blob.seq!=floor(blob.seq) or blob.seq>=2147483646:
		return "存档序号 seq"
	if not (blob.feet is Array) or blob.feet.size()!=3 or not (blob.view is Array) or blob.view.size()!=2:
		return "坐标或视角字段"
	for x in blob.feet+blob.view:
		if not _number(x):
			return "坐标或视角非有限数"
	var p := Vector3(blob.feet[0],blob.feet[1],blob.feet[2])
	if not Road.valid(p) or absf(module.floor_height(p)-p.y)>.15 or module.blocked(p):
		return "落脚点不可达"
	if not (blob.mill is Dictionary):
		return "缺少工位账本"
	if blob.has("outlook"):
		var env: Variant = blob.outlook
		if not env is Dictionary:
			return "行旅设置 outlook"
		for k in ["dusk","wet","low","route","guide"]:
			if not env.has(k):
				return "缺字段 outlook."+k
		for k in ["dusk","wet"]:
			if not _number(env[k]) or env[k]<0.0 or env[k]>1.0:
				return "时雨范围 outlook."+k
		if typeof(env.low)!=TYPE_BOOL:
			return "细节设置 outlook.low"
		if typeof(env.route)!=TYPE_STRING or not (env.route in ["","return"] or env.route in Road.PORTS):
			return "引路对象 outlook.route"
		if typeof(env.guide)!=TYPE_STRING or not (env.guide=="" or env.guide in Road.PORTS):
			return "回程对象 outlook.guide"
	return module.kitchen.validate(blob.mill)

func _number(x: Variant) -> bool:
	return typeof(x) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(x))

func _path(slot: int) -> String:
	return folder.path_join("43_行囊_%d.json" % slot)

func read_best(module: Node3D) -> Dictionary:
	reason = ""
	recovered = false
	var best := {}
	var highest := 0
	for i in 2:
		var path := _path(i)
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path,FileAccess.READ)
		if file==null:
			reason = "档案不可读或过大"
			continue
		if file.get_length()>65536:
			file.close()
			reason = "档案不可读或过大"
			continue
		var json := JSON.new()
		var parsed := json.parse(file.get_as_text())
		file.close()
		if parsed!=OK:
			reason = "档案截断或格式损坏，行 "+str(json.get_error_line())
			continue
		var blob: Variant = json.data
		var error := _validate(blob,module)
		if error!="":
			reason = error
			continue
		if int(blob.seq)>highest:
			best = blob
			highest = int(blob.seq)
	sequence = highest
	recovered = not best.is_empty() and not reason.is_empty()
	return best

func write(module: Node3D,p: Vector3,yaw: float,pitch: float,route:="",guide:="") -> bool:
	read_best(module)
	var n := sequence+1
	var blob := {"tag":"43_hearthwheel/guest/1","seq":n,
		"feet":[p.x,p.y,p.z],"view":[yaw,pitch],"mill":module.snapshot(),
		"outlook":{"route":route,"guide":guide,"dusk":module.darkness,"wet":module.rainfall,"low":module.low}}
	reason = _validate(blob,module)
	if reason!="":
		return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		reason = "无法创建本地行囊目录"
		return false
	# 双槽轮换。写入期间另一个完整代次保留，回读验证成功才推进序号。
	var slot := _path(n%2)
	var dst := FileAccess.open(slot,FileAccess.WRITE)
	if dst==null:
		reason = "行囊写入失败"
		return false
	dst.store_string(JSON.stringify(blob,"",true,true))
	dst.flush()
	var error := dst.get_error()
	dst.close()
	if error!=OK:
		reason = "行囊未落盘"
		return false
	var reread: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot))
	reason = _validate(reread,module)
	if not reason.is_empty() or int(reread.seq)!=n:
		return false
	sequence = n
	return true
