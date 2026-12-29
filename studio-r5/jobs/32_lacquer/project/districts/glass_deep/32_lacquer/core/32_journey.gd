extends RefCounted

const C = preload("32_chart.gd")
const K = preload("32_keel.gd")
const VERSION := 3
const TIMBER := ["轻桐","赤榉","香樟"]
const JOINTS := ["燕尾榫","夹头榫","穿带榫"]
const VARNISH := ["深绛","松黛","金茶"]
const PLACES := {
	"slip":[Vector3(0,0,-16.15),"南坞 · 下水架"],
	"north":[Vector3(0,0,-145.85),"北岸 · 系木桩"],
	"end":[Vector3(0,0,8),"归程铜灯"]
}
var boat := K.new()
var fleet := []
var index := 0
var gear_slot := 0
var delivery := 0
var consumed := 0
var voyages := 0
var bill := 0
var settled := 0
var meals := 0
var revision := 0
var step_count := 0
var found := 0
var landings := 0
var changed := false
var notice := ""
var sound := ""
var locations := {}
var last_error := ""
var pos := Vector3.ZERO
var seen_end := false
var saved_time := 0.
var selected_joint := 0
var selected_lacquer := 0

func _init() -> void:
	for i in 3:
		var k=K.new()
		k.kind=i
		k.tie(0)
		fleet.append({"stage":0,"joint":0,"lacquer":0,"pattern":0,"stored":false,"boat":k.pack()})
	boat.unpack(fleet[0].boat)
	for room: Array in C.HOUSES:
		locations[room[2]]=[room[0]+Basis(Vector3.UP,room[1])*Vector3(0,0,-.85),room[3]]
	for id: String in PLACES:
		locations[id]=PLACES[id].duplicate()
	for i in C.STORY.size():
		locations["story_%02d"%i]=C.STORY[i].slice(0,2)
	for id: String in C.GATES:
		var g: Array=C.GATES[id]
		locations[id]=[g[0]-g[1]*12.,g[3]]

func entry() -> Dictionary:
	return fleet[index]

func aboard() -> bool:
	return boat.moored==-1

func update_pos() -> void:
	if aboard():
		pos=Vector3(boat.pos.x,C.WATER+.49-float(K.TYPES[index][4])*boat.load_ratio(),boat.pos.y)

func step_boat(dt: float, drive: float, helm: float, brake: bool) -> void:
	var old := boat.health
	boat.integrate(dt,drive,helm,brake)
	if old!=boat.health:
		sound="impact"
		notice="%s擦碰 · 舟况 %d　倒桨脱开或召回" % [boat.last_contact,boat.health]
		revision+=1
	update_pos()

func nearest(p: Vector3) -> String:
	if aboard():
		return "aboard"
	var result := ""
	var best := INF
	for id: String in locations:
		var point: Vector3=locations[id][0]
		var d := p.distance_to(point)
		var r := 2.55 if id.begins_with("story") else 2.7
		if id.begins_with("D"):
			r=6.2
		if d<=r and d<best and absf(p.y-point.y)<1.24:
			best=d
			result=id
	return result

func next_stop() -> String:
	if aboard():
		return "slip" if boat.cargo>0 else "north"
	if entry().stored:
		return "store"
	match int(entry().stage):
		0: return "wood"
		1: return "joint"
		2: return "slip"
		3: return "coat"
		4: return "slip"
	if boat.moored==1:
		return "north" if boat.cargo>0 else "load"
	if boat.cargo>0:
		return "slip"
	if voyages==0:
		return "slip"
	if boat.health<100:
		return "repair"
	if meals<voyages:
		return "meal"
	if entry().pattern==0:
		return "sail"
	return "end"

func invitation() -> String:
	match next_stop():
		"wood": return "挑一段合适的木料"
		"joint": return "到隔壁试榫"
		"coat": return "给船腹髹一层漆"
		"store": return "取出收藏的舟"
		"slip":
			if entry().stage==2: return "去水边拼舷"
			if entry().stage==4: return "松绞盘，放船入水"
			if boat.cargo>0: return "南坞靠岸卸香木"
			return "从南坞出发"
		"load": return "进沉香栈装木"
		"north": return "登舟回南坞" if boat.cargo>0 else "穿低桥，北岸靠桩"
		"repair": return "到补缝坊补好舟身"
		"meal": return "用香木熏一席晚饭"
		"sail": return "换一幅帆纹作纪念"
	return "回归灯存档，或再走一程"

func prompt(id: String) -> Array:
	var e := entry()
	match id:
		"wood":
			if e.stage==0: return ["取%s · %s"%[TIMBER[index],K.TYPES[index][0]],"换木与舟型"]
			return ["看选料记",""]
		"joint":
			if e.stage==1: return ["凿"+JOINTS[selected_joint],"换榫"]
			return ["对照榫样",""]
		"coat":
			if e.stage==3: return ["髹"+VARNISH[selected_lacquer],"换漆"]
			return ["查看漆色",""]
		"slip":
			if e.stored: return ["查看收舟库方位",""]
			if e.stage==2: return ["拼合两舷",""]
			if e.stage==4: return ["放舟下水",""]
			if e.stage<5 or boat.moored!=0: return ["看船架",""]
			if boat.cargo>0: return ["卸香木 × %d"%boat.cargo,""]
			return ["登舟",""]
		"north": return ["登舟" if boat.moored==1 else "看系缆",""]
		"load": return ["装香木 × %d"%boat.capacity() if boat.cargo==0 else "核对扎数",""]
		"gear":
			var slot: Array=K.GEAR[gear_slot]
			return ["换装 · "+slot[2-int(boat.fittings[gear_slot])],"选船具 · "+slot[0]]
		"repair": return ["修补舟身 · %d / 100"%boat.health,""]
		"sail": return ["换帆纹 · "+K.PATTERNS[(int(e.pattern)+1)%3],""]
		"store": return ["取回"+K.TYPES[index][0] if e.stored else "收纳"+K.TYPES[index][0],"换另一艘"]
		"meal": return ["香木熏鱼 · 开席" if meals<voyages else "看看灶席",""]
		"end": return ["存档并结束本段旅程","仅保存"]
		"aboard":
			var dock := "南坞" if boat.nearest_port()==0 else "北岸"
			return ["系缆上"+dock if boat.can_land() else "近桩减速上岸","张帆" if boat.manual_fold else "收帆"]
	if id.begins_with("D"):
		return ["查看归途",""]
	if id.begins_with("story"):
		return ["细看"+str(locations[id][1]),""]
	return ["",""]

func deny(text: String) -> bool:
	notice=text
	sound="soft"
	return false

func accept(text: String, cue := "confirm") -> bool:
	notice=text
	sound=cue
	revision+=1
	changed=true
	return true

func select_next() -> bool:
	if boat.moored!=0 or boat.cargo!=0 or (entry().stage>0 and not entry().stored):
		return deny("先在南坞卸货并把完工的船收好。")
	entry().boat=boat.pack()
	index=(index+1)%3
	boat.unpack(entry().boat)
	gear_slot=0
	return accept("%s · %s，长 %.2f 米"%( [TIMBER[index],K.TYPES[index][0],K.TYPES[index][1]]))

func tow() -> bool:
	if not aboard():
		return deny("舟已系稳。")
	# 救援只回出发岸，不越桥运货。保留运单和受损情况。
	var port := 1 if boat.cargo>0 else 0
	boat.tie(port)
	pos=K.LAND[port]
	return accept("绞索牵回出发岸，货单保留。","rope")

func act(id: String, alternate: bool, expected: int) -> bool:
	changed=false
	sound=""
	if expected!=revision:
		return deny("这一步已办妥。")
	if id=="tow":
		return tow()
	if id.is_empty() or id!=nearest(pos):
		return deny("走近一些再动手。")
	var e := entry()
	if alternate:
		match id:
			"wood","store": return select_next()
			"joint":
				if e.stage!=1: return deny("先选木。")
				selected_joint=(selected_joint+1)%3
				return accept(JOINTS[selected_joint],"wood")
			"coat":
				if e.stage!=3: return deny("先拼舷。")
				selected_lacquer=(selected_lacquer+1)%3
				return accept(VARNISH[selected_lacquer])
			"gear":
				gear_slot=(gear_slot+1)%6
				return accept("选中"+K.GEAR[gear_slot][0]+" · 现用"+K.GEAR[gear_slot][int(boat.fittings[gear_slot])+1])
			"aboard":
				boat.manual_fold=not boat.manual_fold
				return accept("系帆绳" if boat.manual_fold else "松帆绳 · 过梁仍自动收帆","rope")
			"end": return accept("归灯留记。")
		return false
	match id:
		"wood":
			if e.stage!=0: return deny("取过了。%s的年轮细，适宜做这艘%s。"%[TIMBER[index],K.TYPES[index][0]])
			e.stage=1
			return accept("剖出左右两片舷材，木心留作船骨。","wood")
		"joint":
			if e.stage!=1: return deny("三种榫样都挂在背板上。先在桐木栈取材。")
			e.stage=2
			e.joint=selected_joint
			return accept(JOINTS[selected_joint]+"入槽。去水边拼舷。","joint")
		"coat":
			if e.stage!=3: return deny("薄髹三遍。先把两舷拼好，漆才不进榫眼。")
			e.stage=4
			e.lacquer=selected_lacquer
			return accept(VARNISH[e.lacquer]+"漆包住船腹，去绞盘放舟。","brush")
		"north","slip":
			if boat.moored!=(0 if id=="slip" else 1): return deny("船系在对岸，桥上可以步行过去。")
			if e.stored: return deny("船已入库，在西侧绳架下取出。")
			if e.stage==2:
				e.stage=3
				return accept("细铜铆钉收紧两舷，木胎已合。","joint")
			if e.stage==4:
				e.stage=5
				boat.tie(0)
				return accept("绳索一松，轻舟下水。","launch")
			if e.stage<5: return deny(invitation())
			if id=="slip" and boat.cargo>0:
				if bill<=settled: return deny("这一单已收。")
				settled=bill
				voyages+=1
				delivery+=boat.cargo
				boat.cargo=0
				boat.health=maxi(25,boat.health-5)
				return accept("香木已码上南岸，船底有些磨损。","wood")
			boat.moored=-1
			update_pos()
			return accept("解缆 · 桥下自动收帆，近桩刹停上岸。","rope")
		"aboard":
			if not boat.can_land(): return deny("离桩 3.6 米内，降到 0.55 米每秒以下再系缆。")
			var port := boat.nearest_port()
			boat.tie(port)
			pos=K.LAND[port]
			landings+=1
			return accept("系缆稳妥，已上岸。","rope")
		"load":
			if boat.moored!=1 or e.stage!=5: return deny("把自己的船系在北岸再装木。")
			if boat.cargo>0 or bill>settled: return deny("已经满载，木捆都扎紧了。")
			bill+=1
			boat.cargo=boat.capacity()
			return accept("装好 %d 捆 · 吃水 %.2f 米，留意东侧浅滩。"%[boat.cargo,boat.draft()],"rope")
		"repair","sail","gear":
			if e.stage!=5 or e.stored or boat.moored!=0 or boat.cargo>0:
				return deny("把船空载系在南坞，再来做这道工。")
			if id=="repair":
				if boat.health==100: return deny("补缝整齐，舟身完好。")
				boat.health=100
				return accept("细麻填缝，桐油封口。","joint")
			if id=="sail":
				e.pattern=(int(e.pattern)+1)%3
				return accept("新帆纹 · "+K.PATTERNS[e.pattern],"brush")
			boat.fittings[gear_slot]=1-int(boat.fittings[gear_slot])
			return accept("已换 "+K.GEAR[gear_slot][int(boat.fittings[gear_slot])+1],"joint")
		"store":
			if e.stage!=5 or boat.moored!=0 or boat.cargo>0: return deny("请先完工、靠南岸并卸货。")
			e.stored=not e.stored
			return accept("绞盘收舟上架，船具随船入库。" if e.stored else "松缆归水，船具齐全。","rope")
		"meal":
			if meals>=voyages or consumed>=delivery:
				return deny("灶边留有米团、枣糕和你的碗。" if meals>0 else "灶火很小，等香木上岸再开席。")
			meals+=1
			consumed+=1
			return accept("一缕香木烟，米团让出中间的位置。添一双筷子，开饭。","meal")
		"end":
			seen_end=true
			return accept("归灯已记下这段旅程。","meal")
	if id.begins_with("story_"):
		var i := int(id.trim_prefix("story_"))
		found|=1<<i
		return accept(C.STORY[i][1]+"　"+C.STORY[i][2],"soft")
	if C.GATES.has(id):
		return deny("本段止步。背向闸帘，沿铜灯原路回到悬舟下的归灯。")
	return false

func pack() -> Dictionary:
	entry().boat=boat.pack()
	return {"schema":VERSION,"owner":"32_lacquer","fleet":fleet.duplicate(true),
		"selected":index,"gear_slot":gear_slot,"delivery":delivery,"consumed":consumed,
		"voyages":voyages,"bill":bill,"settled":settled,"meals":meals,"revision":revision,
		"found":found,"landings":landings,"ended":seen_end,"joint_choice":selected_joint,
		"paint_choice":selected_lacquer,"foot":[pos.x,pos.y,pos.z],"seconds":saved_time}

static func number(v: Variant, low: float, high: float, whole := false) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and v>=low and v<=high and (not whole or v==floorf(v))

static func check_fields(d: Dictionary, fields: Dictionary, path: String) -> String:
	for key in fields:
		var name: String=path+"."+key
		if not d.has(key): return name+" 缺字段"
		var f: Variant=fields[key]
		if f is Array:
			if not number(d[key],f[0],f[1],f.size()==2): return name+" 范围错误"
		elif typeof(d[key])!=f: return name+" 类型错误"
	return ""

func validate(d: Dictionary, walk) -> String:
	var large := [0,100000000]
	var err := check_fields(d,{"schema":[VERSION,VERSION],"owner":TYPE_STRING,
		"fleet":TYPE_ARRAY,"selected":[0,2],"gear_slot":[0,5],"delivery":large,
		"consumed":large,"voyages":large,"bill":large,"settled":large,"meals":large,
		"revision":large,"found":[0,4095],"landings":large,"ended":TYPE_BOOL,
		"joint_choice":[0,2],"paint_choice":[0,2],"foot":TYPE_ARRAY,"seconds":[0.,1e10,0]},"32_lacquer")
	if err!="": return err
	if d.owner!="32_lacquer" or d.fleet.size()!=3 or d.foot.size()!=3: return "32_lacquer 归属或数组长度"
	for n in d.foot:
		if not number(n,-2048.,2048.): return "32_lacquer.foot 数值"
	if d.voyages!=d.settled or d.meals!=d.consumed or d.meals>d.voyages or int(d.bill-d.settled) not in [0,1] or d.delivery<2*d.voyages or d.delivery>5*d.voyages: return "32_lacquer.bill 结算账目"
	var foot := Vector3(d.foot[0],d.foot[1],d.foot[2])
	for i in 3:
		var path := "32_lacquer.fleet[%d]"%i
		if not d.fleet[i] is Dictionary: return path+" 类型错误"
		var e: Dictionary=d.fleet[i]
		err=check_fields(e,{"stage":[0,5],"joint":[0,2],"lacquer":[0,2],"pattern":[0,2],"stored":TYPE_BOOL,"boat":TYPE_DICTIONARY},path)
		if err!="": return err
		path+=".boat"
		var b: Dictionary=e.boat
		err=check_fields(b,{"type":[i,i],"gear":TYPE_ARRAY,"load":[0,5],"x":[-24,24,0],
			"z":[-144,-18,0],"yaw":[-3.142,3.142,0],"speed":[-6,10,0],"turning":[-2,2,0],
			"fold":[0,1,0],"manual":TYPE_BOOL,"roll":[-.07,.07,0],"port":[-1,1],
			"health":[25,100],"stroke":[0,6.284,0],"cooldown":[0,1.26,0]},path)
		if err!="": return err
		if b.gear.size()!=6: return path+".gear 长度"
		for item in b.gear:
			if not number(item,0,1,true): return path+".gear 内容"
		var test := K.new()
		test.unpack(b)
		if test.cargo not in [0,test.capacity()]: return path+".load 装载超限"
		if test.constraint(test.pos,test.yaw)!="": return path+" 撞岸或卡桥"
		if b.port>=0 and (test.pos.distance_to(K.PORTS[test.moored])>.002 or b.speed!=0 or b.turning!=0): return path+".port 系缆位置"
		if (e.stored and e.stage<5) or ((e.stored or e.stage<5) and (b.port!=0 or b.load!=0)): return path+" 船架状态"
		if d.selected!=i:
			if b.load!=0 or b.port!=0 or (e.stage>0 and not e.stored): return path+" 未收纳"
			continue
		if (d.bill>d.settled)!=(b.load>0): return path+".load 货单不符"
		if b.port==-1:
			var expected := Vector3(test.pos.x,C.WATER+.49-float(K.TYPES[i][4])*test.load_ratio(),test.pos.y)
			if expected.distance_to(foot)>.01: return "32_lacquer.foot 离舟"
		elif not walk.can_stand(foot) or absf(walk.at_floor(foot,false)-foot.y)>.025:
			return "32_lacquer.foot 无安全地面"
	return ""

func unpack(d: Dictionary, walk) -> bool:
	last_error=validate(d,walk)
	if last_error!="":
		return false
	fleet=d.fleet.duplicate(true)
	for slot: Dictionary in fleet:
		for key in ["stage","joint","lacquer","pattern"]:
			slot[key]=int(slot[key])
	index=int(d.selected)
	boat.unpack(entry().boat)
	gear_slot=int(d.gear_slot)
	delivery=int(d.delivery)
	consumed=int(d.consumed)
	voyages=int(d.voyages)
	bill=int(d.bill)
	settled=int(d.settled)
	meals=int(d.meals)
	revision=int(d.revision)
	found=int(d.found)
	landings=int(d.landings)
	seen_end=d.ended
	selected_joint=int(d.joint_choice)
	selected_lacquer=int(d.paint_choice)
	pos=Vector3(d.foot[0],d.foot[1],d.foot[2])
	saved_time=d.seconds
	notice="从归灯的记录继续。"
	sound="soft"
	changed=true
	return true
