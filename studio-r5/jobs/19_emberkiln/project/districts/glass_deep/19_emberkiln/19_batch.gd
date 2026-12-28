extends RefCounted

# 每炉只有一件在制品。抬离冷却台是唯一入账处，落席只改变摆设。
const Plan = preload("19_plan.gd")
enum Phase {EMPTY, CLAY, TURN, SHAPED, DIPPED, DRY, GLOW, SOAK, REST, READY, HELD, FULL}
const TIMES := [0,0,2350,0,0,2800,3850,2900,4800,0,0,0]
const WORDS := ["循青釉线去淘土", "带土去转手轮", "收足 · 提壁 · 敛口", "去釉室浸釉", "送入首窑",
	"一候 · 赶潮", "二候 · 见红", "三候 · 保温", "退火亭 · 等余温散", "在退火亭取盅", "去邻铺盛汤", "带汤到小满席"]
const NEXT := [0,1,1,2,3,3,3,3,4,4,5,6]
const KEYS := ["schema", "owner", "phase", "form", "glaze", "elapsed", "revision", "issued", "served", "shelf", "seen", "last"]
const LIMITS := {"phase":11, "form":11, "glaze":1, "elapsed":4800, "revision":900000000,
	"issued":9999999, "served":9999999, "seen":4095, "last":23}

var phase := Phase.EMPTY
var form := 0
var glaze := 0
var elapsed := 0
var revision := 0
var issued := 0
var served := 0
var seen := 0
var last := 0
var shelf: Array[int] = []
var fraction := 0.0
var diagnostic := ""

func _init() -> void:
	shelf.resize(24)
	shelf.fill(0)

func item() -> int:
	return form * 2 + glaze

func choose_shape(direction: int) -> bool:
	if phase > Phase.CLAY or direction == 0:
		return false
	form = posmod(form + signi(direction), Plan.FORMS.size())
	revision += 1
	return true

func choose_glaze() -> bool:
	if phase > Phase.SHAPED:
		return false
	glaze = 1 - glaze
	revision += 1
	return true

func inspect(index: int) -> bool:
	if index < 0 or index >= 12 or (seen & (1 << index)) != 0:
		return false
	seen |= 1 << index
	revision += 1
	return true

func progress() -> float:
	return float(elapsed) / TIMES[phase] if TIMES[phase] else 0.0

func intensity() -> float:
	match phase:
		Phase.DRY: return lerpf(0.20, 0.55, progress())
		Phase.GLOW: return lerpf(0.55, 1.0, progress())
		Phase.SOAK: return lerpf(1.0, 0.58, smoothstep(0.52, 1.0, progress()))
		Phase.REST: return lerpf(0.58, 0.07, sqrt(progress()))
	return 0.07

func _next() -> void:
	elapsed = 0
	revision += 1
	phase = (int(phase) + 1) % WORDS.size() as Phase

func commit(station: String, expect: int) -> bool:
	if expect != revision or TIMES[phase] > 0 or station != Plan.PREFIX + Plan.WORK[NEXT[phase]][0]:
		return false
	match phase:
		Phase.READY:
			shelf[item()] += 1
			issued += 1
		Phase.FULL:
			served += 1
			last = item()
	_next()
	return true

# 只消耗本实例明确收到的时间。重载不会用系统时钟补烧，长帧也不会自动取件。
func advance(delta: float) -> bool:
	if not is_finite(delta) or delta <= 0.0 or TIMES[phase] == 0:
		return false
	var milliseconds := minf(delta, 60.0) * 1000.0 + fraction
	var rest := floori(milliseconds + 0.0000001)
	fraction = maxf(0.0, milliseconds - rest)
	var before := revision
	while rest > 0 and TIMES[phase] != 0:
		var step := mini(TIMES[phase] - elapsed, rest)
		elapsed += step
		rest -= step
		if elapsed == TIMES[phase]:
			_next()
	if TIMES[phase] == 0:
		fraction = 0.0
	return before != revision

func snapshot() -> Dictionary:
	return {"schema":1, "owner":"19_emberkiln", "phase":int(phase), "form":form, "glaze":glaze,
		"elapsed":elapsed, "revision":revision, "issued":issued, "served":served,
		"shelf":shelf.duplicate(), "seen":seen, "last":last}

static func valid_integer(v: Variant, maximum: int) -> bool:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return false
	return is_finite(float(v)) and v >= 0 and v <= maximum and floorf(float(v)) == v

static func issue(s: Dictionary) -> String:
	for k in KEYS:
		if not s.has(k):
			return "缺字段 /" + k
	if not s.owner is String or s.owner != "19_emberkiln" or not valid_integer(s.schema, 1) or s.schema != 1:
		return "归属或版本 /owner /schema"
	for k in LIMITS:
		if not valid_integer(s[k], LIMITS[k]):
			return "数值越界 /" + k
	if not s.shelf is Array or s.shelf.size() != 24:
		return "数量错误 /shelf"
	var total := 0
	for i in range(24):
		if not valid_integer(s.shelf[i], 9999999):
			return "数值越界 /shelf/%d" % i
		total += int(s.shelf[i])
	var p := int(s.phase)
	if int(s.elapsed) >= maxi(TIMES[p], 1):
		return "阶段超时 /elapsed"
	if total != s.issued or s.issued != s.served + int(p >= Phase.HELD):
		return "件数不守恒 /issued /served"
	var holding := int(s.form) * 2 + int(s.glaze)
	if p >= Phase.HELD and s.shelf[holding] == 0:
		return "持物不存在 /shelf/%d" % holding
	if s.served > 0 and s.shelf[int(s.last)] <= int(p >= Phase.HELD and holding == int(s.last)):
		return "席上器物不存在 /last"
	var bits := 0
	for i in range(12):
		bits += (int(s.seen)>>i)&1
	if (int(s.seen)&2048) and s.served==0:
		return "未落席的回礼 /seen /served"
	if int(s.revision) < int(s.served) * 12 + p + bits:
		return "时序错误 /revision"
	return ""

func restore(s: Dictionary) -> bool:
	diagnostic = issue(s)
	if not diagnostic.is_empty():
		return false
	if int(s.revision) < revision or (revision == int(s.revision) and int(s.elapsed) < elapsed):
		diagnostic = "旧快照 /revision /elapsed"
		return false
	if (int(s.seen) & seen) != seen:
		diagnostic = "已看痕迹回退 /seen"
		return false
	if int(s.served)<served:
		diagnostic = "已落席回退 /served"
		return false
	# 同一操作号只能推进正在计时的毫秒，不能替换器、釉、记忆或入账项。
	if revision==int(s.revision) and (int(s.phase)!=int(phase) or int(s.form)!=form or int(s.glaze)!=glaze or int(s.seen)!=seen or int(s.last)!=last or int(s.issued)!=issued or int(s.served)!=served):
		diagnostic = "同号异物 /revision"
		return false
	for i in range(24):
		if s.shelf[i] < shelf[i]:
			diagnostic = "已领件回退 /shelf/%d" % i
			return false
	phase = int(s.phase) as Phase
	form = int(s.form)
	glaze = int(s.glaze)
	elapsed = int(s.elapsed)
	revision = int(s.revision)
	issued = int(s.issued)
	served = int(s.served)
	seen = int(s.seen)
	last = int(s.last)
	for i in range(24):
		shelf[i] = int(s.shelf[i])
	fraction = 0.0
	return true
