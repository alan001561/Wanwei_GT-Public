extends RefCounted
## 一桶三撮盐、九盏水。盐在锅、仓、菜和摊面间流转，水只进桶、池、锅和蒸汽。
## 每四分之一秒推进一次；反向倒卤连同剩余水量一起转移。请求号按本地档严格递增。

const ID := "26_saltchime"
const SCHEMA := 5
const BINS := 6
const FRUIT_BIN := 4
const FOODS := ["脆雪瓜", "梅心雪", "细雨瓜", "白霜梅"]
const FRUIT := ["霜瓜", "青梅"]
const SALT := ["大粒", "细雪"]
const POOL_NAMES := ["燕尾", "半月", "琴叶", "荷包", "云阶", "雁翅", "石榴", "折扇", "螺眼"]
const STEP := 0.25
const FILL := 12
const DRY := 72
const END := FILL + DRY
const ERROR_PREFIX := "26_saltchime/"

var s: Dictionary
var fraction := 0.0
var fault := ""

func _init() -> void:
	s = fresh()

func fresh() -> Dictionary:
	var ponds: Array = []
	for i in 9:
		ponds.append({"cut":false, "load":false, "age":0, "mark":0, "yield":0})
	return {"owner":ID,"schema":SCHEMA,"serial":0,"draws":0,"vapour":0,
		"pail":-1,"pan":-1,"roast":0,"heat":0,"built":false,"raw":0,"salt":[0,0],
		"fruit":[0,0],"picked":[0,0],"food":[0,0,0,0],"sold":[0,0,0,0],
		"seen":0,"ponds":ponds,"served":-1,"clock":0}

func snapshot() -> Dictionary:
	return s.duplicate(true)

func restore(data: Dictionary) -> bool:
	fault = validate(data)
	if not fault.is_empty():
		return false
	# JSON 中的整数读回为浮点数，验证后统一转回整数，便于之后精确结算。
	s = _integers(data)
	fraction = 0.0
	return true

func _integers(value: Variant) -> Variant:
	if value is Dictionary:
		var fields := {}
		for key in value:
			fields[key] = _integers(value[key])
		return fields
	if value is Array:
		var items := []
		for item in value:
			items.append(_integers(item))
		return items
	if value is float:
		return int(value)
	return value

func _whole(value: Variant, lo: int, hi: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= lo and value <= hi and int(value) == value

func _check(value: Variant, sample: Variant, path: String) -> String:
	if sample is Dictionary:
		if not value is Dictionary:
			return path + " 需要字典"
		for key in sample:
			if not value.has(key):
				return path + "/" + key + " 缺字段"
			var err := _check(value[key], sample[key], path + "/" + key)
			if err != "":
				return err
		if value.size() != sample.size():
			return path + " 出现未知字段"
	elif sample is Array:
		if not value is Array or value.size() != sample.size():
			return path + " 数目不符"
		for i in sample.size():
			var err := _check(value[i], sample[i], path + "/" + str(i))
			if err != "":
				return err
	elif sample is int:
		if not _whole(value, mini(0, sample), 1000000000):
			return path + " 数量异常"
	elif sample is bool:
		if not value is bool:
			return path + " 需要布尔"
	elif typeof(value)!=typeof(sample) or value != sample:
		return path + " 归属错误"
	return ""

static func water(age: int) -> int:
	if age < 0:
		return 0
	return 9 - clampi(floori(float(age - FILL) / 8.0), 0, 9)

static func stage(pool: Dictionary) -> String:
	if not pool.cut:
		return "未开"
	if not pool.load:
		return "池底"
	if pool.age < FILL:
		return "积液"
	if pool.age < END:
		return "蒸发"
	return "结晶"

static func total(list: Array) -> int:
	var result := 0
	for item in list:
		result += int(item)
	return result

static func inventory(state: Dictionary) -> int:
	return state.raw + total(state.salt) + total(state.food)

static func balance(state: Dictionary) -> Dictionary:
	var salt: int = inventory(state) + total(state.sold)
	var wet: int = state.vapour
	for t in [state.pail,state.pan]:
		salt += 3 if t >= 0 else 0
		wet += water(t)
	for pond in state.ponds:
		if pond.load:
			salt += 3
			wet += water(pond.age)
	return {"salt":salt, "water":wet, "salt_in":state.draws * 3, "water_in":state.draws * 9}

func validate(data: Dictionary) -> String:
	var err := _check(data, fresh(), ID)
	if err != "":
		return err
	if data.schema != SCHEMA:
		return ERROR_PREFIX + "schema 版本不符"
	if data.pail >= END or data.pan > END or data.heat > 1 or (data.pan >= 0 and not data.built):
		return ERROR_PREFIX + "pail/pan/heat 余量或火候异常"
	if data.roast > 32 or (data.roast > 0 and data.pan != END):
		return ERROR_PREFIX + "roast 焙盐热程异常"
	if data.seen > 4095 or data.served > 3 or int(data.raw) % 3 != 0:
		return ERROR_PREFIX + "seen/served/raw 数值异常"
	if inventory(data) > BINS or total(data.fruit) > FRUIT_BIN:
		return ERROR_PREFIX + "仓位越界"
	for i in 9:
		var p: Dictionary = data.ponds[i]
		if (p.load and not p.cut) or p.age > END or (not p.load and p.age != 0) or p.mark > 9 or (p.load and (p.mark==0 or water(p.age) > p.mark)) or (not p.cut and (p.mark or p.yield)) or p.yield>data.draws:
			return ERROR_PREFIX + "ponds/" + str(i) + " 池记录异常"
	if (data.served == -1) != (total(data.sold) == 0) or (data.served >= 0 and data.sold[int(data.served)] < 1):
		return ERROR_PREFIX + "served 摊面不符"
	for f in 2:
		if data.picked[f] != data.fruit[f] + data.food[f] + data.food[f+2] + data.sold[f] + data.sold[f+2]:
			return ERROR_PREFIX + "fruit/" + str(f) + " 采收不守恒"
	var money := balance(data)
	if money.salt != money.salt_in:
		return ERROR_PREFIX + "salt 盐量不守恒"
	if money.water != money.water_in:
		return ERROR_PREFIX + "water 水量不守恒"
	return ""

func advance(delta: float) -> bool:
	if delta <= 0.0 or not is_finite(delta):
		return false
	fraction += delta
	var steps := floori(fraction / STEP)
	if steps <= 0:
		return false
	fraction -= steps * STEP
	var changed := false
	for p in s.ponds:
		if p.load and p.age < END:
			var before := water(p.age)
			p.age = mini(END, p.age + steps)
			s.vapour += before - water(p.age)
			changed = true
	if s.pan >= 0 and s.pan < END:
		var before := water(s.pan)
		s.pan = mini(END, s.pan + steps * (2 if s.heat == 0 else 4))
		s.vapour += before - water(s.pan)
		changed = true
	if s.roast > 0:
		s.roast = maxi(0, s.roast - steps * (2 if s.heat == 0 else 4))
		changed = true
	if changed:
		s.clock = mini(1000000000, s.clock + steps)
	return changed

func _reply(ok: bool, message: String) -> Dictionary:
	return {"ok":ok,"message":message,"serial":s.serial}

func transact(action: String, index: int, request: int) -> Dictionary:
	if request != s.serial + 1:
		return _reply(false, "这笔已处理或已过期")
	var old := snapshot()
	var result := _apply(action, index)
	if not result.ok:
		s = old
		return result
	s.serial += 1
	fault = validate(s)
	if not fault.is_empty():
		s = old
		return _reply(false, fault)
	result.serial = s.serial
	return result

func _apply(action: String, i: int) -> Dictionary:
	var p: Dictionary = s.ponds[i] if i >= 0 and i < 9 else {}
	if action in ["cut","pour","reverse","rake"] and p.is_empty():
		return _reply(false, "没有这方池")
	match action:
		"draw":
			if s.pail >= 0:
				return _reply(false, "木桶里还有卤，先倒入空池或锅中")
			s.draws += 1
			s.pail = 0
			return _reply(true, "接满一桶浓卤  ·  三撮盐，九盏水")
		"cut":
			if p.cut:
				return _reply(false, "这方池已开好")
			p.cut = true
			return _reply(true, "疏通了%s池的引槽" % POOL_NAMES[i])
		"pour":
			if not p.cut or p.load or s.pail < 0:
				return _reply(false, "要有一桶卤和一方空池")
			p.age = s.pail
			p.load = true
			p.mark = maxi(p.mark,water(s.pail))
			s.pail = -1
			return _reply(true, "卤水漫开了  ·  等盐花浮白，或先取回浓卤")
		"reverse":
			if not p.load or p.age >= END or s.pail >= 0:
				return _reply(false, "只可用空桶舀回尚未结晶的卤")
			s.pail = p.age
			p.age = 0
			p.load = false
			return _reply(true, "舀回三撮盐、%d 盏水  ·  湿线留在原处" % water(s.pail))
		"rake":
			if not p.load or p.age < END:
				return _reply(false, "还没到收晶的时候")
			if inventory(s) + 3 > BINS:
				return _reply(false, "仓里放不下三撮  ·  盐花留在池底，摆摊后再收")
			p.age = 0
			p.load = false
			p.yield += 1
			s.raw += 3
			return _reply(true, "刮起三撮原晶  ·  去朱檐下的煎台选火")
		"build":
			if s.built:
				return _reply(false, "灶眼已经通了")
			s.built = true
			return _reply(true, "支起盐锅  ·  文火留大粒，旺火成细雪")
		"cook","boil":
			if i < 0 or i > 1 or not s.built or s.pan >= 0:
				return _reply(false, "先支灶，锅里有盐就先收起")
			if action == "cook":
				if s.raw < 3:
					return _reply(false, "还差一份晒好的原晶")
				s.raw -= 3
				# 原晶已干，焙至定粒只计热程，不重复计水。
				s.pan = END
				s.roast = 32
			else:
				if s.pail < 0:
					return _reply(false, "先从盐壁接卤")
				s.pan = s.pail
				s.pail = -1
			s.heat = i
			return _reply(true, "文火慢焙  ·  留住大粒" if i == 0 else "旺火翻雪  ·  取细粒")
		"turn":
			if s.pan < 0 or (s.pan >= END and s.roast == 0):
				return _reply(false, "只可在起晶前换火")
			s.heat = 1 - s.heat
			return _reply(true, "调成文火" if s.heat == 0 else "添柴至旺火")
		"lift":
			if s.pan != END or s.roast > 0:
				return _reply(false, "还没有起晶")
			if inventory(s) + 3 > BINS:
				return _reply(false, "仓满  ·  用原晶续焙就能腾出仓位" if s.raw>=3 else "仓满  ·  先摆几份菜，锅里留着盐")
			s.pan = -1
			s.salt[s.heat] += 3
			return _reply(true, "收下三撮%s盐  ·  去菜架挑一味搭档" % SALT[s.heat])
		"relay":
			# 满仓原晶与占锅成盐可互换，收走上一锅、送入下一锅只做一次结算。
			if i<0 or i>1 or s.pan!=END or s.roast!=0 or s.raw<3 or inventory(s)+3<=BINS:
				return _reply(false, "锅已起晶且仓中有三撮放不下的原晶时，才需要续焙")
			var grain: int=s.heat
			s.raw-=3
			s.salt[grain]+=3
			s.heat=i
			s.roast=32
			return _reply(true,"已收三撮%s盐  ·  取出三撮原晶续焙%s盐"%[SALT[grain],SALT[i]])
		"pick":
			if i < 0 or i > 1 or total(s.fruit) >= FRUIT_BIN:
				return _reply(false, "竹篮装满了，先去陶瓮腌一份")
			s.fruit[i] += 1
			s.picked[i] += 1
			return _reply(true, "霜瓜说，咬我可要听那一声脆！" if i == 0 else "青梅说，替我留一小撮雪吧。")
		"pickle":
			if i < 0 or i > 3:
				return _reply(false, "没有这一味")
			var grain := floori(i / 2.0)
			var f := i % 2
			if s.salt[grain] < 1 or s.fruit[f] < 1:
				return _reply(false, "这一瓮需要%s盐和%s" % [SALT[grain],FRUIT[f]])
			s.salt[grain] -= 1
			s.fruit[f] -= 1
			s.food[i] += 1
			return _reply(true, "封好一份%s  ·  路口还留着一副碗筷" % FOODS[i])
		"serve":
			if i < 0 or i > 3 or s.food[i] < 1:
				return _reply(false, "篮里没有这一味")
			s.food[i] -= 1
			s.sold[i] += 1
			s.served = i
			return _reply(true, "摆上%s  ·  盐钟响了，大家来吃饭吧" % FOODS[i])
		"read":
			if i < 0 or i >= 12 or s.seen & (1 << i):
				return _reply(false, "这段旧事已记下")
			s.seen |= 1 << i
			return _reply(true, "记入盐路手札")
	return _reply(false, "没有这一道工序")
