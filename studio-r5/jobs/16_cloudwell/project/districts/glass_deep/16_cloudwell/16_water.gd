extends RefCounted

const Plan = preload("16_plan.gd")
const OWNER := "16_cloudwell"
const LIMIT := 4 * Plan.PERIOD
const COOK_TIME := 4200
const KEYS := ["owner", "version", "joined", "elapsed_ms", "wet", "clipped", "grain", "meal", "steam_ms", "seen"]
enum Crop { GREEN, RIPE, STUBBLE }
enum Meal { EMPTY, COOKING, DONE, CARRIED, SHARED }

var joined := false
var elapsed_ms := 0
var wet := PackedInt32Array([0,0,0,0,0,0,0,0,0,0,0,0])
var clipped := 0
var grain := 0
var meal := 0
var steam_ms := 0
var seen := 0
var problem := ""

# 各槽由本级横渠接水，按槽口距离延迟，按蓄水体积充满。
# 上一级最慢的一块在 6200 毫秒内充满，余量留给过坎。
static func humidity(i: int, t: int) -> int:
	var f: Dictionary = Plan.FIELDS[i]
	var incoming: int = t - f.level * Plan.PERIOD - f.lag
	return clampi(floori(1000.0 * incoming / f.fill), 0, 1000)

func tier() -> int:
	if not joined:
		return 0
	return mini(4, 1 + floori(float(elapsed_ms) / Plan.PERIOD))

func crop(i: int) -> int:
	if clipped & (1 << i):
		return Crop.STUBBLE
	return Crop.RIPE if wet[i] == 1000 else Crop.GREEN

func advance(ms: int) -> void:
	if ms <= 0 or not joined:
		return
	if elapsed_ms < LIMIT:
		elapsed_ms = mini(LIMIT, elapsed_ms + ms)
		for i in 12:
			wet[i] = humidity(i, elapsed_ms)
	if meal == Meal.COOKING:
		steam_ms = mini(COOK_TIME, steam_ms + ms)
		if steam_ms == COOK_TIME:
			meal = Meal.DONE

func join() -> bool:
	if joined:
		return false
	joined = true
	return true

func harvest(i: int) -> bool:
	if i < 0 or i >= 12 or crop(i) != Crop.RIPE:
		return false
	clipped |= 1 << i
	grain += 1
	return true

func cook() -> bool:
	if meal != Meal.EMPTY or grain < 1:
		return false
	grain -= 1
	meal = Meal.COOKING
	return true

func take() -> bool:
	if meal != Meal.DONE:
		return false
	meal = Meal.CARRIED
	return true

func share() -> bool:
	if meal != Meal.CARRIED:
		return false
	meal = Meal.SHARED
	return true

func save_state() -> Dictionary:
	return {
		"owner": OWNER, "version": 1, "joined": joined, "elapsed_ms": elapsed_ms,
		"wet": Array(wet), "clipped": clipped, "grain": grain, "meal": meal,
		"steam_ms": steam_ms, "seen": seen
	}

static func whole(v: Variant, hi: int) -> bool:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return false
	return is_finite(float(v)) and v >= 0 and v <= hi and floorf(v) == v

static func validate(s: Dictionary) -> String:
	for key in KEYS:
		if not s.has(key):
			return "缺少字段 " + key
	if s.owner != OWNER or not whole(s.version, 1) or s.version != 1:
		return "owner 或 version 不符"
	if typeof(s.joined) != TYPE_BOOL:
		return "joined 类型不符"
	var limits := {"elapsed_ms": LIMIT, "clipped": 4095, "grain": 12, "meal": 4,
		"steam_ms": COOK_TIME, "seen": (1 << Plan.STORIES.size()) - 1}
	for key in limits:
		if not whole(s[key], limits[key]):
			return key + " 范围不符"
	if not s.joined and s.elapsed_ms != 0:
		return "断槽状态 elapsed_ms 异常"
	if not (s.wet is Array) or s.wet.size() != 12:
		return "wet 长度不符"
	var cuts := 0
	for i in 12:
		if not whole(s.wet[i], 1000) or s.wet[i] != humidity(i, int(s.elapsed_ms)):
			return "wet[%d] 与水序不符" % i
		if int(s.clipped) & (1 << i):
			if s.wet[i] < 1000:
				return "clipped[%d] 未成熟" % i
			cuts += 1
	if s.grain != cuts - int(s.meal > 0):
		return "grain 与收割、蒸饭数量不符"
	if (s.meal == 0 and s.steam_ms != 0) or (s.meal == 1 and s.steam_ms >= COOK_TIME) or (s.meal >= 2 and s.steam_ms != COOK_TIME):
		return "steam_ms 与蒸制状态不符"
	return ""

func load_state(s: Dictionary) -> bool:
	# 整本校验完成再替换，损坏的部分数据不能污染当前农田。
	problem = validate(s)
	if not problem.is_empty():
		return false
	joined = s.joined
	elapsed_ms = int(s.elapsed_ms)
	wet = PackedInt32Array(s.wet)
	clipped = int(s.clipped)
	grain = int(s.grain)
	meal = int(s.meal)
	steam_ms = int(s.steam_ms)
	seen = int(s.seen)
	return true
