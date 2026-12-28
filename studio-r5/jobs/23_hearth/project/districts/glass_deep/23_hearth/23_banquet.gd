extends RefCounted

## 单人共灶账本。每道菜用一位收据表示，出锅、入席、打包、留灯依顺序推进。
const NS := "23_hearth"
const FIELDS := ["v","owner","pantry","made","shared","phase","dish","seat","heat","stories","choice","last","stamp"]
const FIRE_TIME := 2.8
var ledger: Dictionary
var atlas: Dictionary

func setup(data: Dictionary) -> void:
	atlas = data
	clear()

func clear() -> void:
	ledger = {"v":5, "owner":NS, "pantry":0, "made":0, "shared":0, "phase":"idle", "dish":-1, "seat":-1, "heat":0.0, "stories":0, "choice":0, "last":-1, "stamp":0}

func snapshot() -> Dictionary:
	return ledger.duplicate(true)

func validate(s: Dictionary) -> String:
	for key in FIELDS:
		if not s.has(key):
			return NS + "." + key + " 缺字段"
		if key in ["owner","phase"]:
			if typeof(s[key]) != TYPE_STRING:
				return NS + "." + key + " 应为文本"
		else:
			if typeof(s[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(s[key])):
				return NS + "." + key + " 应为有限数"
			if key != "heat" and float(s[key]) != float(int(s[key])):
				return NS + "." + key + " 应为整数"
	if s.owner != NS or int(s.v) != 5:
		return NS + ".owner/v 归属或版本不符"
	for key in ["pantry","made","shared"]:
		if int(s[key]) < 0 or int(s[key]) > 255:
			return NS + "." + key + " 食谱越界"
	if int(s.shared) & ~int(s.made):
		return NS + ".shared 缺出锅收据"
	if int(s.stories) < 0 or int(s.stories) > 4095 or int(s.stamp) < 0:
		return NS + ".stories/stamp 越界"
	if s.phase not in ["idle","simmer","ready","feast"]:
		return NS + ".phase 未识别"
	if int(s.choice) < 0 or int(s.choice) > 7:
		return NS + ".choice 越界"
	if int(s.last) < -1 or int(s.last) > 7 or (int(s.shared) == 0) != (int(s.last) == -1):
		return NS + ".last 留席记录不符"
	if int(s.last) >= 0 and not (int(s.shared) & (1 << int(s.last))):
		return NS + ".last 该菜尚未留席"
	if int(s.seat) < -1 or int(s.seat) >= atlas.seats.size():
		return NS + ".seat 座号越界"
	if s.phase == "feast" and s.seat == -1:
		return NS + ".seat 宴席缺座号"
	if s.phase in ["ready","simmer"] and int(s.seat) != -1:
		return NS + ".seat 未开宴已入座"
	if s.phase == "idle":
		if int(s.dish) != -1 or float(s.heat) != 0.0:
			return NS + ".dish/heat 空闲炉中有菜"
	else:
		if int(s.dish) < 0 or int(s.dish) > 7 or (int(s.made) & (1 << int(s.dish))):
			return NS + ".dish 错号或重复出锅"
		if float(s.heat) < 0.0 or float(s.heat) > FIRE_TIME + .00001:
			return NS + ".heat 时间越界"
		if s.phase in ["ready","feast"] and absf(float(s.heat) - FIRE_TIME) > .00001:
			return NS + ".heat 尚未出锅"
	for i in range(8):
		if (int(s.made) & (1 << i)) or int(s.dish) == i:
			for item in atlas.recipes[i].ingredients:
				if not (int(s.pantry) & (1 << int(item))):
					return NS + ".pantry 缺少食材凭据"
	return ""

func restore(s: Dictionary) -> String:
	var bad := validate(s)
	if not bad.is_empty():
		return bad
	for key in FIELDS:
		if key in ["phase","owner","heat"]:
			ledger[key] = s[key]
		else:
			ledger[key] = int(s[key])
	return ""

func packed() -> int:
	return int(ledger.made) & ~int(ledger.shared)

func missing(idx: int) -> String:
	var need := PackedStringArray()
	for k in atlas.recipes[idx].ingredients:
		if not ledger.pantry & (1 << int(k)):
			for a in atlas.sites:
				if a.kind == "harvest" and int(a.item) == int(k):
					need.append(a.title)
	return "、".join(need)

func advance(dt: float) -> bool:
	if ledger.phase != "simmer" or dt <= 0 or not is_finite(dt):
		return false
	ledger.heat = minf(FIRE_TIME, ledger.heat + dt)
	if ledger.heat < FIRE_TIME:
		return false
	ledger.phase = "ready"
	ledger.stamp += 1
	return true

func select(index: int) -> void:
	ledger.choice = posmod(index, 8)

func _result(line: String, cue := "", changed := false) -> Dictionary:
	if changed:
		ledger.stamp += 1
	return {"line":line, "sound":cue, "changed":changed}

func stand_up() -> Dictionary:
	if ledger.seat < 0:
		return _result("已经离席。")
	if ledger.phase == "feast":
		ledger.phase = "ready"
	ledger.seat = -1
	return _result("菜还温着，可以换一桌。" if ledger.phase == "ready" else "起身离席。", "move", true)

func act(a: Dictionary) -> Dictionary:
	var name_dish: String = atlas.recipes[ledger.choice].name
	var idx: int = ledger.choice
	var bit := 1 << idx
	if ledger.seat >= 0 and a.kind != "seat":
		return _result("先起身，饭菜会留好。")
	match a.kind:
		"harvest":
			var produce := 1 << int(a.item)
			if ledger.pantry & produce:
				return _result(a.title + "已在公厨，留一份给后来人。")
			ledger.pantry |= produce
			return _result("收下" + a.title + "　" + a.line, "pick", true)
		"stove":
			if ledger.phase == "simmer":
				return _result("锅盖在跳，稍等片刻。")
			if ledger.phase == "ready":
				return _result("请带" + str(atlas.recipes[ledger.dish].name) + "去两侧长席。")
			if ledger.made & bit:
				return _result(name_dish + "已开过席。换一道尝尝。")
			var need := missing(idx)
			if not need.is_empty():
				return _result("还缺" + need + "，沿来路的摊位能取齐。")
			ledger.phase = "simmer"
			ledger.dish = idx
			ledger.heat = 0.0
			return _result(name_dish + "入锅　听，水开了。", "sizzle", true)
		"seat":
			if ledger.phase == "simmer":
				return _result("炉火还旺，先等这一锅。")
			var at := int(a.seat)
			if ledger.seat >= 0 and at != ledger.seat:
				return _result("先离开当前座位。")
			if ledger.phase == "feast":
				return _result("按打包键收起一份，留给接引台。")
			if ledger.seat >= 0:
				return stand_up()
			ledger.seat = at
			if ledger.phase == "ready":
				ledger.phase = "feast"
				return _result("开宴　" + str(atlas.recipes[ledger.dish].voice), "feast", true)
			return _result("借席歇一歇，听两座茶楼对唱。", "move", true)
		"home_table":
			var carry := packed()
			if not carry:
				return _result("空碗等着新的一道菜。")
			for i in range(8):
				if carry & (1 << i):
					ledger.shared |= 1 << i
					ledger.last = i
					return _result("留下" + str(atlas.recipes[i].name) + "。渡口为你添了一盏灯。", "feast", true)
		"story":
			var seen := 1 << int(a.story)
			var fresh: bool = not (ledger.stories & seen)
			ledger.stories |= seen
			return _result(a.line, "pick" if fresh else "", fresh)
		"border":
			return _result("本程到此。转身循灯回城，接引台可存退。", "move")
		"return":
			return _result("旅程已到接引台。")
	return _result("")

func pack() -> Dictionary:
	if ledger.phase != "feast" or ledger.seat < 0 or ledger.dish < 0:
		return _result("暂无可带走的剩菜。")
	var idx: int = ledger.dish
	var key := 1 << idx
	if ledger.made & key:
		return _result("这份菜已装好。")
	ledger.made |= key
	ledger.dish = -1
	ledger.seat = -1
	ledger.heat = 0.0
	ledger.phase = "idle"
	return _result("打包了" + str(atlas.recipes[idx].name) + "。回接引台给后来人留一份。", "pack", true)
