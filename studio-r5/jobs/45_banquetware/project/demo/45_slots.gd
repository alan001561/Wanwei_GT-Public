extends RefCounted
## 仅演示层调用。双槽交替写入，先验完整性和业务约束，再接纳为当前档。
## 源码试玩档与自测档都固定在本子工程的隐藏目录。宿主复用模块时不加载本文件。
const Service = preload("res://districts/glass_deep/45_banquetware/45_service.gd")
const BASE := "res://.45_local/"
const LIMIT := 32768
var folder := ""
var report: Array[String] = []
var revision := 0
var slot := -1
var recovered := false

func _init(is_test := false):
	folder = BASE + ("test_" + str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec()) if is_test else "guest") + "/"

func filename(i: int) -> String:
	return folder + ("45_first.json" if i == 0 else "45_second.json")

func validate(data: Dictionary, yard) -> String:
	for key in ["seq", "trip", "foot", "yaw", "night", "rain", "low"]:
		if not data.has(key):
			return "缺字段 " + key
	if not Service._whole(data.seq, 1, 2147483646):
		return "seq 不是有效的存档序号"
	if not data.trip is Dictionary:
		return "trip 类型不符"
	var problem := Service.validate(data.trip)
	if not problem.is_empty():
		return problem
	if not data.foot is Array or data.foot.size() != 3:
		return "foot 需要三个分量"
	for x in data.foot + [data.yaw, data.night, data.rain]:
		if not (x is float or x is int) or not is_finite(float(x)):
			return "位置与明暗必须为有限数字"
	if not data.low is bool or data.night < 0 or data.night > 1 or data.rain < 0 or data.rain > 1 or absf(data.yaw) > PI + .00001:
		return "显示档位或视角超界"
	# 旧档没有本地偏好。新字段有一项错就整槽回退，不把部分设置带入当前实例。
	if data.has("options"):
		if not data.options is Dictionary:
			return "options 格式错误"
		var opts:Dictionary=data.options
		for flag in ["muted","contrast","reverse"]:
			if not opts.get(flag) is bool:
				return "options."+flag+" 需开关"
		for pair in [["choice",0,14],["story",-1,11],["zoom",0,3]]:
			if not Service._whole(opts.get(pair[0]),pair[1],pair[2]):
				return "options."+pair[0]+" 越界"
		if opts.choice and opts.story>=0:
			return "options.story 与目的地冲突"
		for k in ["room","action","music","tilt"]:
			var x=opts.get(k)
			if not (x is float or x is int) or not is_finite(float(x)) or (
					(x< -1.27 or x>1.03) if k=="tilt" else (x<0 or x>1)):
				return "options."+k+" 超出范围"
	var world: Vector3 = yard.art.vec(data.foot)
	if not world.is_finite() or absf(yard.floor_height(world)-world.y)>.035 or yard.blocked(world):
		return "foot 不在本侧可达地面"
	# 演示解除终点后可走完整条接应段，重进时门仍关闭，档位必须在内侧。
	for g in yard.yard.gates:
		var off: Vector3=world-yard.HOME-yard.art.vec(g.point)
		if off.dot(yard.art.vec(g.inward))<10.52 and absf(off.dot(yard.art.vec(g.along)))<6.2:
			return "foot 在端屏外侧，退回柿灯内侧再存"
	return ""

func envelope(data: Dictionary) -> String:
	var body := JSON.stringify(data, "", true, true)
	return JSON.stringify({"body": body, "sha256": body.sha256_text()})

func _read(path: String, yard) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "打不开档案"}
	if file.get_length() > LIMIT:
		file.close()
		return {"error": "档案过长"}
	var raw := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return {"error": "文档不完整"}
	var outer: Dictionary = json.data
	if not outer.get("body") is String or not outer.get("sha256") is String:
		return {"error": "封套缺 body 或 sha256"}
	if outer.body.sha256_text() != outer.sha256:
		return {"error": "内容校验不符"}
	if json.parse(outer.body) != OK or not json.data is Dictionary:
		return {"error": "档案内容损坏"}
	var d: Dictionary = json.data
	var warning := validate(d,yard)
	if not warning.is_empty():
		return {"error": warning}
	return {"data": d}

func read(yard) -> Dictionary:
	report.clear()
	revision = 0
	slot = -1
	recovered = false
	var result := {}
	for i in 2:
		var path := filename(i)
		if not FileAccess.file_exists(path):
			continue
		var found := _read(path, yard)
		if found.has("error"):
			report.append(path.get_file() + " · " + found.error)
			continue
		if int(found.data.seq) > revision:
			revision = int(found.data.seq)
			slot = i
			result = found.data
	recovered = not result.is_empty() and not report.is_empty()
	return result

func write(yard, foot: Vector3, yaw: float, options:Dictionary={}) -> bool:
	read(yard)
	var data := {
		"seq": revision + 1,
		"trip": yard.snapshot(),
		"foot": [foot.x, foot.y, foot.z],
		"yaw": wrapf(yaw,-PI,PI), "night": yard.night, "rain": yard.rain, "low": yard.low
	}
	if not options.is_empty():
		data.options=options.duplicate(true)
	var why := validate(data,yard)
	if not why.is_empty():
		report.append(why)
		return false
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		report.append("无法建立本组隔离档目录")
		return false
	var target := 0 if slot != 0 else 1
	var path := filename(target)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		report.append("无法新写存档")
		return false
	file.store_string(envelope(data))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	var verified := _read(path, yard)
	if not ok or not verified.has("data") or int(verified.data.seq) != revision + 1:
		report.append("新档回读失败，旧槽仍可用")
		return false
	revision += 1
	slot = target
	return true
