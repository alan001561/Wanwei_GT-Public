extends RefCounted
## 本区惟一结算点。交易预览不冻结库存，递增票号随存档持久化。

const OWNER := "20_saffron"
const FLAVORS := ["金蕊", "青橘", "焙茴"]
const GUESTS := ["小金汤", "青皮饭", "暖豆羹"]
const TARGETS := [[3, 2, 1], [1, 3, 2], [2, 1, 3]]
const GOODS := ["铜铃茶钱", "晒橘茶钱", "锦囊茶钱"]
const PRICE := [7, 9, 12]
const DRY_TIME := [5.0, 3.5, 6.0, 4.5]
var data: Dictionary
var error := ""

func _init() -> void:
	data = fresh_state()

func fresh_state() -> Dictionary:
	return {
		"owner": OWNER, "schema": 5, "serial": 0, "picked": 0, "cooldown": 0.0,
		"fresh": 0, "dried": 0, "powder": 0, "racks": [-1.0, -1.0, -1.0, -1.0],
		"batches": [], "tastes": [], "trades": [], "stories": [], "stamps": [], "guest": 0,
		"coins": 0, "rotation": 0, "perfect": 0, "last_mix": [2, 2, 2]
	}

func _whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(v) and floorf(v) == v and v >= lo and v <= hi

func valid_mix(parts: Variant) -> bool:
	if not (parts is Array) or parts.size() != 3:
		return false
	var sum := 0
	for q in parts:
		if not _whole(q, 1, 4):
			return false
		sum += int(q)
	return sum == 6

func _portions(parts: Array) -> Array:
	# 只在 valid_mix 确认是整勺后转换。Godot 的 JSON 数字回读为浮点，
	# 直接比较整个数组会把 [3.0,2.0,1.0] 与 [3,2,1] 当作不同配方。
	return [int(parts[0]),int(parts[1]),int(parts[2])]

func validate(s: Dictionary) -> String:
	for k in fresh_state():
		if not s.has(k) and k!="stamps":
			return "20_saffron.%s 缺字段" % k
	if s.owner != OWNER or s.schema != 5:
		return "20_saffron.owner / schema 区号或版本错误"
	for k in ["serial","picked","fresh","dried","powder","coins","rotation","guest","perfect"]:
		if not _whole(s[k], 0, 2147483646):
			return "20_saffron.%s 非法数量" % k
	for k in ["racks","batches","tastes","trades","stories"]:
		if not s[k] is Array:
			return "20_saffron.%s 非列表" % k
	if s.guest >= 3 or s.rotation >= 3 or s.racks.size() != 4 or not valid_mix(s.last_mix):
		return "20_saffron.guest / rotation / racks / last_mix 越界"
	if not (s.cooldown is int or s.cooldown is float) or not is_finite(s.cooldown) or s.cooldown < 0 or s.cooldown > 6.0:
		return "20_saffron.cooldown 非法"
	var waiting := 0
	for i in 4:
		var t = s.racks[i]
		if not (t is int or t is float) or not is_finite(t) or (t < 0 and t != -1) or t > DRY_TIME[i]:
			return "20_saffron.racks[%d] 非法计时" % i
		if t >= 0:
			waiting += 1
	if s.picked != s.fresh + s.dried + waiting + (s.powder + s.batches.size())/3.0:
		return "20_saffron.picked 库存与批次不守恒"
	var seen := {}
	for i in s.batches.size():
		var b = s.batches[i]
		if not b is Dictionary or not b.has_all(["id","mix","state"]) or not valid_mix(b.mix) or b.id != i + 1 or b.state not in ["bag","taste","trade"]:
			return "20_saffron.batches[%d] 批号或配方错误" % i
	var exact := 0
	for i in s.tastes.size():
		var t = s.tastes[i]
		if not t is Dictionary or not t.has_all(["batch","guest","exact","note"]) or not _whole(t.batch,1,s.batches.size()) or not _whole(t.guest,0,2) or not t.exact is bool or not t.note is String:
			return "20_saffron.tastes[%d] 记录不全" % i
		var b = s.batches[int(t.batch)-1]
		var correct: bool = _portions(b.mix) == TARGETS[exact%3]
		if int(t.guest) != exact%3 or seen.has(int(t.batch)) or b.state != "taste" or t.exact != correct or t.note != feedback(b.mix, exact%3):
			return "20_saffron.tastes[%d] 试味与批次不符" % i
		seen[int(t.batch)] = true
		exact += int(correct)
	var cash := 0
	for i in s.trades.size():
		var sale = s.trades[i]
		if not sale is Dictionary or not sale.has_all(["batch","price"]) or not _whole(sale.batch,1,s.batches.size()) or sale.price != PRICE[i%3]:
			return "20_saffron.trades[%d] 票据错误" % i
		if seen.has(int(sale.batch)) or s.batches[int(sale.batch)-1].state != "trade":
			return "20_saffron.trades[%d] 重复结算" % i
		cash += int(sale.price)
		seen[int(sale.batch)] = true
	for b in s.batches:
		if (b.state == "bag") == seen.has(int(b.id)):
			return "20_saffron.batches[%d] 去向不符" % int(b.id)
	if s.guest != exact%3 or s.perfect != exact or cash != s.coins or s.rotation != s.trades.size()%3:
		return "20_saffron.guest / coins 结算不平"
	var visited := {}
	for shop in s.stories:
		if not _whole(shop,0,23) or visited.has(int(shop)):
			return "20_saffron.stories 店号错误"
		visited[int(shop)] = true
	# 初版 schema 5 没有商道记录。只为这一个新增字段提供缺省值，原必需字段仍严格检查。
	var stamps: Variant = s.get("stamps",[])
	if not stamps is Array:
		return "20_saffron.stamps 非列表"
	var routes := {}
	for i in stamps.size():
		if not _whole(stamps[i],0,11) or routes.has(int(stamps[i])):
			return "20_saffron.stamps[%d] 驿记错误" % i
		routes[int(stamps[i])] = true
	return ""

func restore(s: Dictionary) -> bool:
	error = validate(s)
	if not error.is_empty():
		return false
	data = s.duplicate(true)
	for k in ["schema","serial","picked","fresh","dried","powder","coins","rotation","guest","perfect"]:
		data[k] = int(data[k])
	for i in data.stories.size():
		data.stories[i] = int(data.stories[i])
	if not data.has("stamps"):
		data.stamps = []
	for i in data.stamps.size():
		data.stamps[i] = int(data.stamps[i])
	data.cooldown = float(data.cooldown)
	for i in 4:
		data.racks[i] = float(data.racks[i])
	data.last_mix = _portions(data.last_mix)
	for b in data.batches:
		b.id = int(b.id)
		b.mix = _portions(b.mix)
	for t in data.tastes:
		t.batch = int(t.batch)
		t.guest = int(t.guest)
	for sale in data.trades:
		sale.batch = int(sale.batch)
		sale.price = int(sale.price)
	return true

func advance(seconds: float) -> bool:
	if seconds <= 0 or not is_finite(seconds):
		return false
	var changed: bool = data.cooldown > 0 and seconds >= data.cooldown
	data.cooldown = maxf(0.0, data.cooldown - seconds)
	for j in 4:
		var old: float = data.racks[j]
		if old > 0:
			data.racks[j] = maxf(0.0, old-seconds)
			changed = changed or data.racks[j] == 0
	return changed

func pack() -> Dictionary:
	for b in data.batches:
		if b.state == "bag":
			return b
	return {}

func count() -> int:
	return data.batches.size() - data.tastes.size() - data.trades.size()

func quote() -> Dictionary:
	var b := pack()
	if b.is_empty():
		return {}
	return {"batch":int(b.id), "serial":int(data.serial)+1, "price":PRICE[data.rotation], "goods":GOODS[data.rotation]}

func feedback(mix: Array, guest: int) -> String:
	var want: Array = TARGETS[guest]
	var more := -1
	var less := -1
	for i in 3:
		if mix[i] < want[i]:
			more = i
		elif mix[i] > want[i]:
			less = i
	if less < 0:
		return ["金蕊浮在汤上，正是我想念的味道。坐下分一碗吧！","橘香刚好翻过米饭的甜。多给旁边添一双筷子。","茴籽的暖意到碗底还在，给夜路留一盏灯吧。"][guest]
	return "%s有些重，匀一份给%s，再来尝一碗吧。" % [FLAVORS[less], FLAVORS[more]]

func result(ok: bool, note: String) -> Dictionary:
	return {"ok":ok, "message":note, "serial":int(data.serial)}

func act(point: Dictionary, options: Dictionary, ticket: int) -> Dictionary:
	if ticket != int(data.serial)+1:
		return result(false,"这张票已经用过或已过期，行囊不变。")
	var text := ""
	match point.kind:
		"harvest":
			if data.cooldown > 0:
				return result(false, "还要等 %.1f 秒，新蕊才开。" % data.cooldown)
			if data.fresh >= 4:
				return result(false, "手上的花够满四筛了，先去晾香吧。")
			data.picked += 1
			data.fresh += 1
			data.cooldown = 6.0
			text = "拈下一握红蕊。左前方的风匣还空着。"
		"dry":
			var r := int(point.rack)
			if data.racks[r] == 0:
				data.dried += 1
				data.racks[r] = -1.0
				text = "收好一筛干蕊。到石臼把花气磨开。"
			elif data.racks[r] > 0:
				return result(false,"还差 %.1f 秒风候，香气才稳。" % data.racks[r])
			elif data.fresh > 0:
				data.fresh -= 1
				data.racks[r] = DRY_TIME[r]
				text = "已摊开红蕊，%.1f 秒后在此收取。" % DRY_TIME[r]
			else:
				return result(false,"先去归灯台前方的花圃采一握新蕊。")
		"mill":
			if data.dried < 1:
				return result(false,"石臼等着干蕊。晾好后记得收筛。")
			data.dried -= 1
			data.powder += 3
			text = "一筛研出三份蕊粉，足够试味和再调。"
		"blend":
			if data.powder < 1 or not valid_mix(options.get("mix",null)):
				return result(false,"需一份蕊粉。三味各不少于一勺，共六勺。")
			var parts := _portions(options.mix)
			data.powder -= 1
			data.batches.append({"id":data.batches.size()+1,"mix":parts,"state":"bag"})
			data.last_mix = parts.duplicate()
			text = "第 %d 批香囊已缝好，带去金汤共桌。" % data.batches.size()
		"taste":
			var b := pack()
			if b.is_empty():
				return result(false,"空碗还在等一包三味香。")
			var g := int(data.guest)
			var exact: bool = b.mix == TARGETS[g]
			var note := feedback(b.mix,g)
			data.tastes.append({"batch":int(b.id),"guest":g,"exact":exact,"note":note})
			b.state = "taste"
			if exact:
				data.perfect += 1
				data.guest = (g+1)%3
			text = GUESTS[g] + "说，“" + note + "”"
		"trade":
			var q := quote()
			if q.is_empty() or options.get("quote",{}) != q:
				return result(false,"货签已变，请重新看价。没有扣货。")
			var b := pack()
			b.state = "trade"
			data.trades.append({"batch":int(b.id),"price":q.price})
			data.coins += int(q.price)
			data.rotation = (int(data.rotation)+1)%3
			text = "收好 %d 枚茶钱，货台换上新一批陈设。" % q.price
		"story":
			if int(point.shop) in data.stories:
				return result(false,point.body)
			data.stories.append(int(point.shop))
			text = point.body+"  "+point.after
		"post":
			if int(point.post) in data.stamps:
				return result(false,point.body)
			data.stamps.append(int(point.post))
			text = point.body+"  驿灯已亮，记入香簿。"
		_:
			return result(false,point.get("body","继续逛一逛吧。"))
	data.serial = ticket
	return result(true,text)
