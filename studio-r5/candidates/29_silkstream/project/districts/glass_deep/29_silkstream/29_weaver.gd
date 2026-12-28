extends RefCounted
## 一份织单只占一双手。挂布、取回、换色均移动原物编号。

const PREFIX := "29_silkstream/"
const SITES := ["spring", "dye", "reel", "loom", "hall", "inn", "ferry", "market", "return"]
const RACKS := ["hall", "inn", "ferry", "market"]
const PATTERNS := ["涟漪眼", "双枣菱", "垂麦穗", "燕回巢", "藕花心", "如意云"]
const FORMS := ["穿堂帘", "食盒包巾", "挑檐店旗"]
const DYES := ["蓝草 · 霁青", "茜根 · 朱砂", "栀子 · 杏黄", "紫草 · 葡紫"]
const BATHS := [
	["煮灰水，滤去草屑", "浸入蓝靛，轻提经丝", "提出见风，青色渐深"],
	["温浸碎茜根", "滤出红汤，转动丝束", "离火浸透，清泉洗浮色"],
	["捣裂栀子果", "煎汁取黄，分次浸染", "拧水晾凉，留一缕金"],
	["切开紫草根", "隔水温浸，轻按取色", "趁温复浸，阴干定色"]
]
const SECONDS := [6.0, 5.4, 4.8, 6.6]
const WEAVE_TIME := 4.8
const STAGES := ["empty", "fiber", "bath", "dyed", "spool", "weaving", "carrying"]
const VERSION := 3
const FIELDS := ["schema","stage","dye","motif","form","progress","paused","next_id","hand","hung","read","receipts","finished","brought_back","wet"]

var s: Dictionary
var error_path := ""
var revision := 0
var beat := -1

func _init() -> void:
	s = fresh()

func fresh() -> Dictionary:
	return {"schema":VERSION,"stage":"empty","dye":0,"motif":0,"form":0,
		"progress":0.0,"paused":false,"next_id":1,"hand":{},"hung":{},"read":[],
		"receipts":[],"finished":0,"brought_back":false,"wet":0.0}

func _whole(x: Variant, a: int, b: int) -> bool:
	return (typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT) and is_finite(float(x)) and x == floor(float(x)) and x >= a and x <= b

func _fraction(x: Variant) -> bool:
	return (typeof(x) == TYPE_FLOAT or typeof(x) == TYPE_INT) and is_finite(float(x)) and x >= 0 and x <= 1

func _check_item(item: Variant, key: String, used: Dictionary, next_id: int) -> String:
	if not item is Dictionary:
		return key
	for field in ["dye","motif","form","id","wet"]:
		if not item.has(field):
			return key + "." + field
	for spec in [["dye",3],["motif",5],["form",2]]:
		if not _whole(item[spec[0]], 0, spec[1]):
			return key + "." + spec[0]
	if not _fraction(item.wet):
		return key + ".wet"
	if not _whole(item.id, 1, next_id - 1) or used.has(int(item.id)):
		return key + ".id"
	used[int(item.id)] = true
	return ""

func validate(x: Dictionary) -> String:
	for k in FIELDS:
		if not x.has(k):
			return "weaver." + k
	if x.schema != VERSION:
		return "weaver.schema"
	if not x.stage in STAGES:
		return "weaver.stage"
	for spec in [["dye",3],["motif",5],["form",2],["finished",999999],["next_id",1000000]]:
		if not _whole(x[spec[0]], 0, spec[1]):
			return "weaver." + spec[0]
	if x.next_id != x.finished + 1:
		return "weaver.next_id"
	for k in ["wet","progress"]:
		if not _fraction(x[k]):
			return "weaver." + k
	if not x.paused is bool or not x.brought_back is bool:
		return "weaver.paused/brought_back"
	if not x.stage in ["bath","weaving"] and (x.paused or x.progress != 0):
		return "weaver.progress"
	if not x.hand is Dictionary or not x.hung is Dictionary:
		return "weaver.hand/hung"
	if (x.hand.is_empty() and x.stage == "carrying") or (not x.hand.is_empty() and not x.stage in ["carrying","bath"]):
		return "weaver.hand"
	var used := {}
	if not x.hand.is_empty():
		var path := _check_item(x.hand, "weaver.hand", used, x.next_id)
		if not path.is_empty():
			return path
	for k in x.hung:
		if not k in RACKS:
			return "weaver.hung." + str(k)
		var path := _check_item(x.hung[k], "weaver.hung." + k, used, x.next_id)
		if not path.is_empty():
			return path
	if used.size() != int(x.finished):
		return "weaver.finished"
	for field in ["read","receipts"]:
		if not x[field] is Array or x[field].size() > 256:
			return "weaver." + field
		for key in x[field]:
			if not key is String or key.length() > 96:
				return "weaver." + field
	return ""

func _normalize(item: Dictionary) -> void:
	for k in ["id","motif","form","dye","next_id","finished"]:
		if item.has(k):
			item[k] = int(item[k])

func restore(x: Dictionary) -> bool:
	error_path = validate(x)
	if not error_path.is_empty():
		return false
	s = x.duplicate(true)
	_normalize(s)
	_normalize(s.hand)
	for item in s.hung.values():
		_normalize(item)
	beat = floori(s.progress * 6.0)
	revision += 1
	return true

func item_name(item: Dictionary) -> String:
	return "%s · %s%s" % [DYES[item.dye].get_slice(" · ",1), PATTERNS[item.motif], FORMS[item.form]]

func next_site() -> String:
	match s.stage:
		"fiber","bath": return "dye"
		"dyed": return "reel"
		"spool","weaving": return "loom"
		"carrying":
			for rack in RACKS:
				if not s.hung.has(rack):
					return rack
			return "return"
	return "return" if s.hung.size() > 0 and not s.brought_back else "spring"

func cycle(field: String, change: int) -> bool:
	if field == "dye" and s.stage in ["empty","fiber","carrying"]:
		s.dye = posmod(s.dye + change, DYES.size())
	elif field in ["motif","form"] and s.stage in ["empty","fiber","dyed","spool"]:
		s[field] = posmod(s[field] + change, PATTERNS.size() if field == "motif" else FORMS.size())
	else:
		return false
	revision += 1
	return true

func status() -> String:
	match s.stage:
		"fiber": return "已收一束泉麻  ·  " + DYES[s.dye]
		"bath": return ("已离火  ·  " if s.paused else "") + BATHS[s.dye][mini(2, floori(s.progress * 3.0))]
		"dyed": return "染丝已凉  ·  去水轮旁收线"
		"spool": return "线轴已满  ·  " + PATTERNS[s.motif] + FORMS[s.form]
		"weaving": return ("已停梭  ·  " if s.paused else "踏织  ·  ") + PATTERNS[s.motif] + FORMS[s.form]
		"carrying": return "携带  " + item_name(s.hand)
	if not s.hung.is_empty():
		return "廊下留有 %d 件  ·  随时可取回换色" % s.hung.size()
	return "沿水声去采一束泉麻"

func verb(key: String) -> String:
	if key in RACKS:
		if s.hung.has(key):
			return "对换廊下织物" if s.stage == "carrying" else "取回 " + item_name(s.hung[key])
		return "在这里挂起" if s.stage == "carrying" else "看廊下留样"
	match key:
		"spring": return "收泉麻"
		"dye":
			if s.stage == "bath":
				return "续染" if s.paused else "离火暂歇"
			return ("重染  " if s.stage == "carrying" else "入缸  ") + DYES[s.dye]
		"reel": return "合轴收线"
		"loom":
			if s.stage == "weaving":
				return "续织" if s.paused else "停梭"
			return "踏织  " + PATTERNS[s.motif] + FORMS[s.form]
		"return": return "存档与返程"
	return "读手记"

func _result(ok: bool, note: String, cue: String = "") -> Dictionary:
	return {"ok":ok, "note":note, "cue":cue}

func act(key: String, receipt: String = "") -> Dictionary:
	if receipt.length() > 96:
		return _result(false, "织单号过长")
	if not receipt.is_empty() and receipt in s.receipts:
		return _result(false, "此单已记在册")
	var result := _commit(key)
	if result.ok:
		revision += 1
		if not receipt.is_empty():
			s.receipts.append(receipt)
			if s.receipts.size() > 256:
				s.receipts.pop_front()
	return result

func _commit(key: String) -> Dictionary:
	if key in RACKS:
		if s.stage == "carrying":
			var old: Dictionary = s.hung.get(key, {})
			s.hung[key] = s.hand
			s.hand = old
			s.stage = "empty" if old.is_empty() else "carrying"
			s.brought_back = false
			return _result(true, "廊下挂好了  ·  " + item_name(s.hung[key]), "hang")
		if s.stage != "empty":
			return _result(false, "先把手中这一单织完")
		if s.hung.has(key):
			s.hand = s.hung[key]
			s.hung.erase(key)
			s.stage = "carrying"
			s.dye = s.hand.dye
			return _result(true, "已取回，可到染房换色", "thread")
		return _result(false, "留给你的空架  ·  帘、巾和店旗都可挂")
	match key:
		"spring":
			if s.stage != "empty":
				return _result(false, "两手正忙  ·  " + status())
			if s.hung.size() == RACKS.size():
				return _result(false, "四廊已满，可先取一件换色")
			s.stage = "fiber"
			return _result(true, "泉麻沥净了水  ·  去对面的染房", "fiber")
		"dye":
			if s.stage == "bath":
				s.paused = not s.paused
				return _result(true, status(), "kettle")
			if not s.stage in ["fiber","carrying"]:
				return _result(false, "染房收泉麻，也收要换色的成品")
			if s.stage == "carrying" and s.dye == s.hand.dye:
				return _result(false, "这件已是此色，换一味草木吧")
			s.stage = "bath"
			s.progress = 0.0
			s.paused = false
			beat = 0
			return _result(true, status(), "kettle")
		"reel":
			if s.stage != "dyed":
				return _result(false, "先把染好的丝束带过来")
			s.stage = "spool"
			return _result(true, "踏板已松  ·  经丝卷上木轴", "thread")
		"loom":
			if s.stage == "weaving":
				s.paused = not s.paused
				return _result(true, status(), "wood")
			if s.stage != "spool":
				return _result(false, "织机等着一轴染线")
			s.stage = "weaving"
			s.progress = 0.0
			s.paused = false
			beat = 0
			return _result(true, status(), "wood")
		"return":
			s.brought_back = s.finished > 0
			return _result(true, "泉埠留灯，回来还认得这匹布", "hang")
	return _result(false, "没有这座工位")

func advance(delta: float, attended: bool, breeze: float = 0.5) -> Dictionary:
	var dt := clampf(delta, 0.0, 0.2)
	for item in s.hung.values():
		item.wet = maxf(0.0, item.wet - dt * (0.004 + 0.013 * absf(breeze)))
	if not s.stage in ["bath","weaving"] or s.paused:
		return {}
	if not attended:
		s.paused = true
		revision += 1
		return _result(true, "工序已停，回来可接着做", "wood")
	var bath: bool = s.stage == "bath"
	s.progress = minf(1.0, s.progress + dt / (SECONDS[s.dye] if bath else WEAVE_TIME))
	if s.progress < 1.0:
		var next := floori(s.progress * (3 if bath else 6))
		if next != beat:
			beat = next
			return _result(true, status() if bath else "", "kettle" if bath else "wood")
		return {}
	s.progress = 0.0
	revision += 1
	if bath:
		s.wet = 1.0
		if not s.hand.is_empty():
			s.hand.dye = s.dye
			s.hand.wet = 1.0
			s.stage = "carrying"
			return _result(true, "原纹还在，已换 " + DYES[s.dye], "hang")
		s.stage = "dyed"
		return _result(true, "出缸  ·  " + DYES[s.dye], "thread")
	s.stage = "carrying"
	s.hand = {"id":s.next_id,"dye":s.dye,"motif":s.motif,"form":s.form,"wet":0.68}
	s.next_id += 1
	s.finished += 1
	return _result(true, "下机  ·  " + item_name(s.hand), "hang")
