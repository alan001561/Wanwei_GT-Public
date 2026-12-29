extends RefCounted
## 蜂场的唯一结算处。时间只来自有意运行的物理步，画面换档、相机和离线时长均不传入。

const NS := "30_honeyreef/"
const FORMAT := 3
const KEEP := 4
const CAP := 18
const SEASONS := ["初春", "盛夏", "暮秋", "暖冬"]
const FLOWERS := ["金盏葵", "青瓷兰", "朱铃藤", "雪绒蔷", "暮月堇", "暖绡荷"]
const STYLES := ["循香群", "守株群", "接力群"]
const RULES := ["走最短的花路", "守住盛产的同一畦", "轮换花畦，给少访的花传粉"]
const YIELDS := [[3,2,0,2,1,1],[2,3,3,1,2,2],[1,2,2,0,3,3],[0,0,1,3,1,2]]
const SPAN := [64,80,56]
const REACH := [16.0,21.0,24.0]
const SEAL_TICKS := 22
# 每个 0.1 秒分成六百万份，60 Hz 的一步恰好一百万份。对外仍保留原小数进度字段。
const SUBDIVISIONS:=6000000

var places: Dictionary = {}
var boxes: Array = []
var gardens: Array = []
var s: Dictionary = {}
var last_error := ""
var change := 0
var events: Array = []
var _origin_honey := 0
var _initial_groups := 0
var _origin_styles: Array[int] = []

func setup(sites: Dictionary) -> void:
	places=sites
	boxes.clear()
	gardens.clear()
	for key in places:
		match places[key].kind:
			"bed": gardens.append(key)
			"box": boxes.append(key)
	reset()

func reset() -> void:
	s={
		"format":FORMAT, "season":0, "variety":0, "season_count":0, "bed":{},
		"colonies":[], "carrying":"", "soothed":false, "seen":[],
		"honey":0, "sweet":0, "shared":0, "batch":0, "gathered":0,
		"made":0, "split":0, "replants":0, "migrations":0, "last":0, "subtick":0.0
	}
	for key in gardens:
		var species := int(places[key].get("seed",-1))
		s.bed[key]={"plant":species,"visits":0,"left":6 if species>=0 else 0,"revision":0}
	_origin_styles.clear()
	for key in boxes:
		if places[key].has("style"):
			var style:=int(places[key].style)
			_origin_styles.append(style)
			s.colonies.append(_family(key,style,s.colonies.size()))
	_initial_groups=s.colonies.size()
	_origin_honey=KEEP*_initial_groups
	last_error=""
	events.clear()
	change+=1

func _family(site: String, style: int, number: int) -> Dictionary:
	return {
		"uid":NS+"colony_%02d"%number,"site":site,"style":style,"stock":KEEP,
		"pending":0,"trips":0,"stage":0,"tick":0,"target":"","revision":0,
		"last_bed":"","last_flower":-1,"yield":0
	}

func resident(box: String) -> Dictionary:
	for g in s.colonies:
		if g.site==box and g.uid!=s.carrying: return g
	return {}

func in_hand() -> Dictionary:
	if s.carrying!="":
		for g in s.colonies:
			if g.uid==s.carrying: return g
	return {}

func total_honey() -> int:
	var n: int = s.honey + s.batch*2
	for g in s.colonies: n+=g.stock+g.pending
	return n

func blooming(bed: Dictionary) -> bool:
	return bed.plant>=0 and bed.left>0 and YIELDS[s.season][bed.plant]>0

func choose_bed(g: Dictionary) -> String:
	var best := ""
	var best_cost := INF
	var home: Vector3 = places[g.site].p
	for key in gardens:
		var bed: Dictionary=s.bed[key]
		if not blooming(bed): continue
		var amount: int=YIELDS[s.season][bed.plant]
		var dist := home.distance_to(places[key].p)
		if dist>REACH[g.style]: continue
		var cost := dist
		match int(g.style):
			1: cost-=float(amount)*24.+(100. if g.last_bed==key else 0.)
			2: cost+=float(bed.visits)*25.+(46. if g.last_bed==key else 0.)
		if cost<best_cost:
			best_cost=cost
			best=key
	return best

func _event(site: String, name: String) -> void:
	events.append([site,name])
	if events.size()>24: events.pop_front()
	change+=1

func _stop(g: Dictionary) -> void:
	g.stage=0
	g.tick=0
	g.target=""
	g.yield=0
	g.revision=0

func advance(seconds: float) -> void:
	if seconds<=0 or not is_finite(seconds): return
	var units:=roundi(s.subtick*SUBDIVISIONS)+roundi(seconds*10.*SUBDIVISIONS)
	var steps:=floori(float(units)/SUBDIVISIONS)
	s.subtick=float(units%SUBDIVISIONS)/SUBDIVISIONS
	for i in steps:
		for g in s.colonies:
			if g.uid==s.carrying: continue
			match int(g.stage):
				0:
					if g.stock>=CAP: continue
					var key:=choose_bed(g)
					if key.is_empty(): continue
					g.stage=1
					g.target=key
					g.revision=s.bed[key].revision
					g.yield=YIELDS[s.season][s.bed[key].plant]
					g.tick=0
					_event(g.site,"depart")
				1:
					g.tick+=1
					if g.tick<SPAN[g.style]: continue
					var bed: Dictionary=s.bed[g.target]
					if bed.revision!=g.revision or bed.left<=0:
						_stop(g)
						continue
					var bonus:=0
					if g.style==2 and g.last_bed!="" and g.last_bed!=g.target: bonus=1
					g.pending=mini(CAP-g.stock,g.yield+bonus)
					bed.visits+=1
					bed.left-=1
					g.last_bed=g.target
					g.last_flower=bed.plant
					g.trips+=1
					_stop(g)
					g.stage=2
					_event(g.site,"return")
				2:
					g.tick+=1
					if g.tick<SEAL_TICKS: continue
					g.stock+=g.pending
					s.made+=g.pending
					g.pending=0
					_stop(g)
					_event(g.site,"seal")

func _result(ok: bool, text: String, event: String="tap") -> Dictionary:
	if ok: change+=1
	return {"ok":ok,"message":text,"event":event if ok else "soft"}

func _choice(site: String) -> String:
	var best:=""
	var d:=26.
	for k in boxes:
		if k==site or not resident(k).is_empty(): continue
		var dist: float=places[k].p.distance_to(places[site].p)
		if dist<d:
			best=k
			d=dist
	return best

func _collect(site: String) -> Dictionary:
	var g:=resident(site)
	if g.is_empty(): return _result(false,"空台等着新巢。带一箱来，就能在这里安家。")
	if places[site].get("guard",false) and not s.soothed:
		return _result(false,"小獾竖起了背甲。去旁边的石碟，给它留块桂花糕。")
	if g.stock<=KEEP:
		if g.stage==2: return _result(false,"蜂蜜还在脱水。等巢口变成乳金色再取。")
		if g.stage==1: return _result(false,"看那对花粉囊。等工蜂回家，把这趟蜜封好。")
		return _result(false,"这四份是过季粮。看看附近哪一畦还能开花。")
	var amount:int=g.stock-KEEP
	g.stock=KEEP
	s.honey+=amount
	s.gathered+=amount
	return _result(true,"收好 %d 份熟蜜，给蜂群留了 %d 份。"%[amount,KEEP],"gather")

func _move(site: String) -> Dictionary:
	var g:=resident(site)
	if s.carrying=="":
		if g.is_empty(): return _result(false,"这里只有空台。")
		if places[site].get("guard",false) and not s.soothed: return _result(false,"先去旁边的石碟安抚守巢的小獾。")
		if g.stage==1: _stop(g)
		s.carrying=g.uid
		return _result(true,"轻轻拢回全群，连封到一半的蜜也一起带走了。","lift")
	if not g.is_empty(): return _result(false,"这台已有住户。请挑空台，原来的台子也可以。")
	var carried:=in_hand()
	if carried.site!=site: s.migrations+=1
	carried.site=site
	s.carrying=""
	return _result(true,"揭开巢帘。新家安稳，蜂群会自行认路。","place")

func _split(site: String) -> Dictionary:
	if s.carrying!="": return _result(false,"先把手里的巢箱安顿好。")
	var g:=resident(site)
	if g.is_empty(): return _result(false,"空箱没有可分出的蜂群。")
	if places[site].get("guard",false) and not s.soothed: return _result(false,"先去石碟安抚小獾。")
	if g.stock<2*KEEP or g.trips<2: return _result(false,"要有两趟访花、八份封蜜，才能给两家都留足口粮。")
	var dest:=_choice(site)
	if dest=="": return _result(false,"附近没有空台，先迁走一箱腾地方。")
	g.stock-=KEEP
	s.colonies.append(_family(dest,(int(g.style)+1)%3,s.colonies.size()))
	s.split+=1
	return _result(true,"分出一群住进%s，各家都留足了过季粮。"%places[dest].label,"split")

func _next_seed() -> Dictionary:
	s.variety=(int(s.variety)+1)%FLOWERS.size()
	return _result(true,"手心换作%s种子，%s每趟可酿 %d 份。"%[FLOWERS[s.variety],SEASONS[s.season],YIELDS[s.season][s.variety]],"seed")

func act(command: String, site: String="", sequence: int=-1) -> Dictionary:
	# 宿主可以给同一请求传相同的序号。单机直接由这一处递增。
	if sequence<0: sequence=s.last+1
	if sequence<=s.last: return _result(false,"这次操作已经处理过。")
	s.last=sequence
	if command=="choose": return _next_seed()
	if not places.has(site): return _result(false,"找不到那件器物。")
	var spot: Dictionary=places[site]
	if spot.kind=="box":
		match command:
			"move": return _move(site)
			"split": return _split(site)
			"use": return _move(site) if s.carrying!="" else _collect(site)
	if command!="use": return _result(false,"走近巢箱再试。")
	match spot.kind:
		"bed":
			var bed:Dictionary=s.bed[site]
			if bed.plant==s.variety and bed.left>0: return _result(false,"这畦还有花。让蜜蜂先访，或换一种种子。")
			for g in s.colonies:
				if g.target==site and g.stage==1: _stop(g)
			if bed.plant!=-1: s.replants+=1
			bed.plant=s.variety
			bed.left=6
			bed.visits=0
			bed.revision+=1
			if YIELDS[s.season][s.variety]==0: return _result(true,"%s此季休花。可以补种%s，不损失蜂群。"%[FLOWERS[s.variety],FLOWERS[YIELDS[s.season].find(3)]],"plant")
			return _result(true,"%s开了。留意花间飞回木箱的工蜂。"%FLOWERS[s.variety],"plant")
		"guard":
			if s.soothed: return _result(false,"小獾已经把下巴搁在石碟边了。")
			s.soothed=true
			return _result(true,"留一块桂花糕。小獾收起背甲，给你让出采蜜口。","soothe")
		"cook":
			if s.honey<2: return _result(false,"小锅要两份熟蜜。巢口乳金色的蜡盖是熟透的记号。")
			s.honey-=2
			s.batch+=1
			s.sweet+=2
			return _result(true,"熬好两份花蜜软糖。带回入口共食桌，留一份给晚归的人。","cook")
		"table":
			if s.sweet<2 or s.shared>=s.batch: return _result(false,"桌上有两双筷。带两份软糖回来，就能分食。")
			s.sweet-=1
			s.shared+=1
			return _result(true,"一份装进行囊，一份留在桌上。花礁为你留了座。","share")
		"season":
			s.season=(int(s.season)+1)%4
			s.season_count+=1
			return _result(true,"%s到了。已出发的工蜂按原花期归巢，存蜜完整保留。"%SEASONS[s.season],"season")
		"seed": return _next_seed()
		"story":
			if not s.seen.has(site): s.seen.append(site)
			return _result(true,spot.note,"read")
	return _result(false,"这里可以慢慢看看。")

func snapshot() -> Dictionary:
	return s.duplicate(true)

func _int_fields(obj: Dictionary, rules: Dictionary, prefix: String) -> String:
	for key in rules:
		if not obj.has(key): return prefix+"."+key+" 缺字段"
		var n: Variant=obj[key]
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(n)) or n!=int(n) or n<rules[key][0] or n>rules[key][1]:
			return prefix+"."+key+" 整数越界"
		obj[key]=int(n)
	return ""

func _types(obj: Dictionary, rules: Dictionary, prefix: String) -> String:
	for key in rules:
		if not obj.has(key): return prefix+"."+key+" 缺字段"
		if typeof(obj[key])!=rules[key]: return prefix+"."+key+" 类型错误"
	return ""

func _max_pollen(plant: int, season_count: int) -> int:
	if plant<0 or plant>=FLOWERS.size(): return 0
	var maximum:=0
	for season in mini(season_count+1,SEASONS.size()):
		maximum=maxi(maximum,YIELDS[season][plant])
	return maximum

func _validate(v: Dictionary) -> String:
	var count:=[0,2000000000]
	var err:=_int_fields(v,{"format":[FORMAT,FORMAT],"season":[0,3],"variety":[0,5],"season_count":count,
		"honey":count,"sweet":count,"shared":count,"batch":count,"gathered":count,"made":count,
		"split":[0,boxes.size()-_initial_groups],"replants":count,"migrations":count,"last":[0,9007199254740991]},"ecology")
	if not err.is_empty(): return err
	err=_types(v,{"colonies":TYPE_ARRAY,"carrying":TYPE_STRING,"bed":TYPE_DICTIONARY,
		"soothed":TYPE_BOOL,"seen":TYPE_ARRAY},"ecology")
	if not err.is_empty(): return err
	if not v.has("subtick") or typeof(v.subtick) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v.subtick) or v.subtick<0 or v.subtick>=1:
		return "ecology.subtick 异常"
	v.subtick=float(mini(SUBDIVISIONS-1,roundi(v.subtick*SUBDIVISIONS)))/SUBDIVISIONS
	if v.season_count%4!=v.season: return "ecology.season 与换季次数不符"
	if v.seen.size()>places.size(): return "ecology.seen 数量异常"
	var ids:={}
	for key in v.seen:
		if typeof(key)!=TYPE_STRING or not places.has(key) or places[key].kind!="story" or ids.has(key): return "ecology.seen 出现未知或重复记录"
		ids[key]=true
	if v.bed.size()!=gardens.size(): return "ecology.bed 花畦数不符"
	var visits:=0
	var possible_visits:=0
	var replants:=0
	for key in gardens:
		var prefix:="ecology.bed."+str(key)
		if not v.bed.has(key) or typeof(v.bed[key])!=TYPE_DICTIONARY: return prefix+" 缺花畦"
		var b:Dictionary=v.bed[key]
		err=_int_fields(b,{"plant":[-1,5],"left":[0,6],"visits":[0,6],"revision":count},prefix)
		if not err.is_empty(): return err
		if b.left+b.visits!=(0 if b.plant<0 else 6): return prefix+" 花期账不平"
		var initial:=int(places[key].get("seed",-1))
		if (b.revision==0 and b.plant!=initial) or (b.revision>0 and b.plant<0):
			return prefix+".revision 与种植记录不符"
		visits+=b.visits
		# 每次换种只能替换一次六趟花期，初始空畦没有上一轮。
		replants+=maxi(0,b.revision-(1 if initial<0 else 0))
	if replants!=v.replants: return "ecology.replants 与花畦换种总数不符"
	possible_visits=visits+6*replants
	if v.colonies.size()!=_initial_groups+v.split: return "ecology.colonies 群数不符"
	var occupied:={}
	var stock:=0
	var trips:=0
	var lower:=0
	var upper:=0
	var found:bool=v.carrying==""
	for i in v.colonies.size():
		var prefix:="ecology.colonies[%d]"%i
		if typeof(v.colonies[i])!=TYPE_DICTIONARY: return prefix+" 记录错误"
		var g:Dictionary=v.colonies[i]
		err=_types(g,{"uid":TYPE_STRING,"site":TYPE_STRING,"target":TYPE_STRING,"last_bed":TYPE_STRING},prefix)
		if not err.is_empty(): return err
		err=_int_fields(g,{"style":[0,2],"stock":[KEEP,CAP],"pending":[0,4],"trips":count,
			"stage":[0,2],"tick":[0,79],"revision":count,"last_flower":[-1,5],"yield":[0,3]},prefix)
		if not err.is_empty(): return err
		if g.uid!=NS+"colony_%02d"%i: return prefix+".uid 群号不符"
		if i<_initial_groups and g.style!=_origin_styles[i]: return prefix+".style 初始群型不符"
		if not boxes.has(g.site) or occupied.has(g.site): return prefix+".site 非法或重复"
		occupied[g.site]=true
		if g.uid==v.carrying:
			if g.stage==1: return prefix+" 搬迁时仍在飞行"
			found=true
		if g.last_bed!="" and not gardens.has(g.last_bed): return prefix+".last_bed 花畦不存在"
		if g.trips==0 and (g.last_bed!="" or g.last_flower!=-1 or g.pending>0): return prefix+".pending 无访花记录"
		if g.trips>0 and (g.last_bed=="" or g.last_flower<0): return prefix+".last_flower 缺访花来源"
		var bonus_limit:=1 if g.style==2 and g.trips>1 else 0
		if g.pending>_max_pollen(g.last_flower,v.season_count)+bonus_limit: return prefix+".pending 超过已历花期与群型的单趟上限"
		if g.stock+g.pending>CAP: return prefix+".pending 超过巢容量"
		if g.stage==1:
			if not gardens.has(g.target) or v.bed[g.target].revision!=g.revision or g.tick>=SPAN[g.style] or g.yield<1:
				return prefix+".target 飞行记录不符"
			if g.yield>_max_pollen(v.bed[g.target].plant,v.season_count): return prefix+".yield 无对应花期"
			if places[g.site].p.distance_to(places[g.target].p)>REACH[g.style]: return prefix+".target 超出访花距离"
		elif g.target!="" or g.yield!=0 or (g.stage==0 and g.tick!=0): return prefix+".stage 状态不符"
		if (g.stage==2)!=(g.pending>0) or (g.stage==2 and g.tick>=SEAL_TICKS): return prefix+".pending 封盖记录不符"
		# trips 在回巢时已经加一，made 则要等封盖。未封的这一趟不可再为熟蜜作证。
		var sealed:=int(g.trips)-(1 if g.stage==2 else 0)
		var max_sealed:=sealed*3+(maxi(0,sealed-1) if g.style==2 else 0)
		if g.stock-KEEP>max_sealed: return prefix+".stock 超出已封访花趟数"
		lower+=maxi(sealed,g.stock-KEEP)
		upper+=max_sealed
		stock+=g.stock
		trips+=g.trips
	if not found: return "ecology.carrying 缺搬迁群"
	if trips<visits or trips>possible_visits: return "ecology.colonies 访花趟数与各畦记录不符"
	if v.made<lower or v.made>upper: return "ecology.made 存蜜超出已封访花收支界限"
	if stock+v.gathered!=_origin_honey+v.made: return "ecology.made 封蜜账不平"
	if v.honey+v.batch*2!=v.gathered: return "ecology.honey 收取账不平"
	if v.sweet+v.shared!=v.batch*2 or v.shared>v.batch: return "ecology.sweet 分食账不平"
	return ""

func restore(state: Dictionary) -> bool:
	var candidate:=state.duplicate(true)
	last_error=_validate(candidate)
	if not last_error.is_empty(): return false
	s=candidate
	events.clear()
	change+=1
	return true
