extends RefCounted

## 所有事务按整批追溯。一批生谷对应两份糕，装篮后只有一个在途所有者。
const OWNER := "43_hearthwheel"
const TOTAL := 8
const NAMES := {"":"空手", "rice":"净米", "meal":"米粉", "cakes":"一笼双糕", "home":"留给归人的糕"}
const LINES := ["石脊快索", "榆檐回索", "水亭缓索"]
const PROCESS := {
	"catch":["", "rice", 1, 2.35, "碓下接米"], "foot":["", "rice", -1, 3.8, "脚碓舂米"],
	"grind":["rice", "meal", 3, 2.7, "石磨出粉"], "stone":["rice", "meal", -1, 4.1, "手转石磨"],
	"steam":["meal", "cakes", 2, 3.6, "灶上蒸糕"], "fire":["meal", "cakes", -1, 4.4, "柴火蒸糕"]
}
const TURNS := [0.62, 1.28, 1.94, 1.06]
const RATE := [0.74, 0.50, 0.43, 0.35]
const FIELDS := ["owner","schema","request","sluice","speed","phase","reserve","hand","work","progress","line","travel","shared","taken","finished","stories"]
const FLAVOUR := [
	"磨眼旁多了一道浅痕。师傅每年用新米给它开刃。",
	"两根踏杆，一高一低。小时候踩不动的人，后来把矮的也留下了。",
	"壶里浸着昨夜的米，明早会有微酸的香气。",
	"一束麻绳沾了灶灰，黑的那股专门记回程。",
	"篾筐底补了三道新篾。第一炉米是它从山下背来的。",
	"瓦下摆着双碗。来试新粉的邻居总会晚到一会儿。",
	"柴垛里留了短枝，好让隔壁冷灶也能借到火。",
	"封篮的小红扣刻着一轮月。送到夜里的人凭它认门。",
	"歇脚凳边有米粒。先到的送饭人撒给了岩雀。",
	"锚桩上缆痕交叠。水停的时候，靠这根回索也能送热饭。",
	"这里能听见头顶的脚步。空笼归来，绳上的铜圈会轻轻撞响。",
	"一双小碗挪到了窗下，特地给最后回来的那个人看灯。"
]
var state: Dictionary
var last_error := ""
var last_event := ""
var event_serial := 0

func _init() -> void:
	reset()

func reset() -> void:
	state = {
		"owner":OWNER, "schema":2, "request":0, "sluice":false,
		"speed":[0.0,0.0,0.0,0.0], "phase":[0.0,0.0,0.0,0.0],
		"reserve":TOTAL, "hand":"", "work":"", "progress":0.0, "line":-1, "travel":0.0,
		"shared":0, "taken":0, "finished":false, "stories":[], "rewind":[0.0,0.0,0.0]
	}
	last_error = ""
	last_event = ""

func copy() -> Dictionary:
	return state.duplicate(true)

func mass(s: Dictionary) -> int:
	var in_process: int = 2 if s.work != "" or s.line >= 0 or s.hand in ["rice","meal","cakes"] else 0
	return int(s.reserve) * 2 + in_process + int(s.hand == "home") + int(s.shared) + int(s.taken)

func _num(x: Variant, lo: float, hi: float, integral:=false) -> bool:
	if typeof(x) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	return is_finite(float(x)) and x >= lo and x <= hi and (not integral or x == floor(x))

func validate(s: Dictionary) -> String:
	for key in FIELDS:
		if not s.has(key):
			return "缺字段 " + key
	if typeof(s.owner)!=TYPE_STRING or s.owner != OWNER or not _num(s.schema,1,2,true):
		return "归属或版本 owner/schema"
	if s.schema==2 and not s.has("rewind"):
		return "缺字段 rewind"
	if not _num(s.request,0,2147483646,true):
		return "动作序号 request"
	if typeof(s.sluice) != TYPE_BOOL or typeof(s.finished) != TYPE_BOOL:
		return "开关 sluice/finished"
	for key in ["phase","speed"]:
		if not (s[key] is Array) or s[key].size() != 4:
			return "四级传动 " + key
		for i in 4:
			if not _num(s[key][i],0.0,TAU*4.0+0.00001 if key == "phase" else 1.0):
				return "%s[%d] 越界" % [key,i]
	for key in ["reserve","shared","taken"]:
		if not _num(s[key],0,TOTAL,true):
			return "库存 " + key
	if typeof(s.hand) != TYPE_STRING or not NAMES.has(s.hand):
		return "随身物 hand"
	if typeof(s.work) != TYPE_STRING or (s.work != "" and not PROCESS.has(s.work)):
		return "工位 work"
	if not _num(s.progress,0,1) or (s.work == "" and s.progress != 0):
		return "进度 progress"
	if not _num(s.line,-1,2,true) or not _num(s.travel,0,1) or (s.line < 0 and s.travel != 0):
		return "运篮 line/travel"
	if s.has("rewind"):
		if not (s.rewind is Array) or s.rewind.size()!=3:
			return "空篮回程 rewind"
		for i in 3:
			if not _num(s.rewind[i],0,1) or (i==s.line and s.rewind[i]>0) or (s.rewind[i]>0 and s.shared==0):
				return "空篮回程 rewind[%d]" % i
	if int(s.work != "") + int(s.hand != "") + int(s.line >= 0) > 1:
		return "一批多主 hand/work/line"
	if s.shared != s.taken + int(s.hand == "home") or mass(s) != TOTAL*2:
		return "材料不守恒 reserve/shared/taken"
	if not (s.stories is Array) or s.stories.size() > FLAVOUR.size():
		return "回忆 stories"
	var seen := {}
	for item in s.stories:
		if not _num(item,0,FLAVOUR.size()-1,true) or seen.has(int(item)):
			return "回忆编号 stories"
		seen[int(item)] = true
	return ""

func load_checked(s: Dictionary) -> bool:
	last_error = validate(s)
	if last_error != "":
		return false
	var clean := {}
	for k in FIELDS:
		clean[k] = s[k]
	# 上个独立入口版本没有空篮回程字段，按三台均停在下站读取。
	clean.rewind = s.get("rewind",[0.0,0.0,0.0])
	clean.schema = 2
	state = clean.duplicate(true)
	for k in ["schema","request","reserve","shared","taken","line"]:
		state[k] = int(state[k])
	for i in state.stories.size():
		state.stories[i] = int(state.stories[i])
	last_event = ""
	return true

func _emit(what: String) -> void:
	last_event = what
	event_serial += 1

func _reply(success: bool, text: String, sound: String="") -> Dictionary:
	if not sound.is_empty():
		_emit(sound)
	return {"ok":success, "text":text, "event":sound, "request":state.request}

func ready_factor(where: String) -> float:
	if not PROCESS.has(where):
		return 0.0
	var drive: int = PROCESS[where][2]
	if drive == -1:
		return 1.0
	# 落闸时先收料闩，槽中余料随惯性吃完。空转的末级轴不能继续接一批新活。
	if not state.sluice:
		return float(state.speed[drive])*.19 if state.work==where else 0.0
	return float(state.speed[drive])

func act(where: String, serial: int) -> Dictionary:
	if serial <= state.request or serial >= 2147483647:
		return _reply(false,"这次动作已记下")
	state.request = serial
	if where == "return":
		if state.hand == "home":
			state.hand = ""
			state.taken += 1
			state.finished = true
			return _reply(true,"糕还热着。留一份给下个归人，灯也为你多亮了一盏。","home")
		state.finished = true
		return _reply(true,"行囊与工位已记下，随时可以回来。","home")
	if where == "sluice":
		state.sluice = not state.sluice
		return _reply(true,"闸起，等木轮把水声传进碓房。" if state.sluice else "落闸了，下游还会转上几息。", "gate")
	if where.begins_with("note"):
		var tag := where.trim_prefix("note")
		if not tag.is_valid_int() or int(tag)<0 or int(tag)>=FLAVOUR.size():
			return _reply(false,"没有这处旧物")
		var n := int(tag)
		if not state.stories.has(n):
			state.stories.append(n)
		return _reply(true,FLAVOUR[n],"note")
	if PROCESS.has(where):
		var recipe: Array = PROCESS[where]
		if state.work != "":
			if PROCESS[state.work][1] == recipe[1] and state.work != where:
				if ready_factor(where) < 0.08:
					return _reply(false,"水力还不够，原先那一批已留在工位。")
				state.work = where
				return _reply(true, "接过原先那一批，进度保留。", "wood")
			return _reply(false,"这一批已经上工，不能再投一份。")
		if state.line >= 0:
			return _reply(false,"先去高处饭铺接篮吧。")
		if state.hand != recipe[0]:
			return _reply(false, "这一手需要" + str(NAMES[recipe[0]]) + "。")
		if recipe[0] == "" and state.reserve <= 0:
			return _reply(false,"今天的谷都舂好了，席上还亮着灯。")
		if ready_factor(where) < 0.08:
			return _reply(false,"轮子还未带起来。对面的手作坊也能做。")
		if recipe[0] == "":
			state.reserve -= 1
		state.hand = ""
		state.work = where
		state.progress = 0.0
		state.finished = false
		return _reply(true, str(recipe[4]) + "，可以到旁边转转。","wood" if recipe[1]!="cakes" else "steam")
	if where in ["send0","send1","send2"]:
		if state.hand != "cakes" or state.line >= 0:
			return _reply(false,"篮里要有一笼新蒸的糕。")
		if state.rewind[int(where.right(1))]>0:
			return _reply(false,"这条索的空篮还在下行，可以等一会儿或换一条。")
		state.line = int(where.right(1))
		state.hand = ""
		state.travel = 0.0
		return _reply(true,LINES[state.line]+"已挂篮。去北坡上的饭铺等它。","bell")
	if where == "inn":
		if state.line < 0:
			return _reply(false,"桌边留了位。把蒸好的糕挂上任一条运索吧。")
		if state.travel < 1.0:
			return _reply(false,"还在路上，听见铜铃就能开笼。")
		state.hand = "home"
		state.shared += 1
		state.rewind[state.line] = 1.0
		state.line = -1
		state.travel = 0.0
		return _reply(true,"一只雪团挨着碗坐下，另一只挤进你的行囊。带它回南边的栈口吧。","share")
	return _reply(false,"这附近没有可用工位。")

func tick(seconds: float) -> void:
	if not is_finite(seconds) or seconds <= 0:
		return
	# 从末端向上游积分，保留各轴启动延迟。低于静摩擦阈值完全停住。
	var left := minf(seconds,60.0)
	while left > 0.0000001:
		var dt := minf(left,1.0/60.0)
		left -= dt
		for j in 4:
			var k := 3-j
			var target := float(state.sluice) if k==0 else float(state.speed[k-1])
			var before := float(state.speed[k])
			var after := move_toward(before,target,dt*float(RATE[k])*(1.0 if target>before else 0.77))
			if k>0:
				after = lerpf(before,target,1.0-exp(-dt*(1.53-0.14*k)))
			if after < 0.001 and target==0.0:
				after = 0.0
			state.speed[k] = after
			state.phase[k] = fposmod(float(state.phase[k])+dt*float(TURNS[k])*(after+before)*0.5,TAU*4.0)
		if state.work != "":
			var r: Array = PROCESS[state.work]
			var rate := ready_factor(state.work)
			if rate >= 0.08:
				state.progress = minf(1.0,state.progress+dt*rate/r[3])
			if state.progress >= 1.0:
				state.hand = r[1]
				state.work = ""
				state.progress = 0.0
				_emit("done")
		if state.line >= 0 and state.travel < 1.0:
			# 无水时由回程坠砣牵引，只有这一篮走完有限行程。
			var speed := 0.62+0.38*float(state.speed[2])
			state.travel = minf(1.0,state.travel+dt*speed/[9.8,11.7,14.2][state.line])
			if state.travel >= 1.0:
				_emit("bell")
		for i in 3:
			if state.rewind[i]>0:
				state.rewind[i] = maxf(0.0,state.rewind[i]-dt/[12.1,13.7,10.8][i])

func suggestion() -> String:
	if state.work != "":
		if ready_factor(state.work) < 0.08:
			return {"catch":"foot","grind":"stone","steam":"fire"}.get(state.work,state.work)
		return state.work
	if state.line >= 0:
		return "inn"
	match state.hand:
		"rice": return "grind" if state.sluice else "stone"
		"meal": return "steam" if state.sluice else "fire"
		"cakes": return "send0"
		"home": return "return"
	if state.reserve == 0 or state.finished:
		return "return"
	return "catch" if state.sluice else "sluice"

func status() -> String:
	if state.work != "":
		var verb := "停水，可接手作" if ready_factor(state.work)<0.08 else str(PROCESS[state.work][4])
		return "%s  %d%%" % [verb,floori(state.progress*100)]
	if state.line >= 0:
		return "%s  %s" % [LINES[state.line],"已到饭铺" if state.travel>=1 else "%d%%" % floori(state.travel*100)]
	return "%s   共席 %d" % [NAMES[state.hand],state.shared]
