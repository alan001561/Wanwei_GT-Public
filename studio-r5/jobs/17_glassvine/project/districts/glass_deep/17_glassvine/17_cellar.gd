extends RefCounted

# 一个随行果篮，一次只结算一批果。所有变化使用已模拟的秒数。
const VERSION := 5
const PRESS_TIME := 2.7
const SEAL_TIME := 2.35
const SERVE_TIME := 1.34
const CUT_TIME := 126.0
const HEAT_NEEDED := 428.0
const GRADES := ["青露", "霞转", "紫蜜"]
const NOTES := ["「我还有点酸，留一口给爱皱眉的客人。」", "「半边酸，半边甜。分我一只小杯吧。」", "「我熟透啦，替我请一桌朋友来。」"]
const FLAVORS := ["原味", "岩蜜", "薄盐", "泉薄荷"]
const CELLARS := ["背阴石槽", "树脂暖阁", "泉眼瓮房", "晚照风台"]
const PROFILES := [[16.5,1.9,31.0,0.0], [25.4,3.2,20.0,0.85], [13.7,1.1,45.0,2.34], [21.0,4.2,26.0,3.6]]
const TYPES := ["empty","fruit","pressing","juice","sealing","rest","ready","fresh","vinegar","serving"]
const GRADE_BY_RACK := [1,2,0,1,2,0,2,0,1,2,0,1]

var s:Dictionary
var problem := ""
var event := ""
var message := ""

func _init() -> void:
	s = initial()

func initial() -> Dictionary:
	return {"schema":VERSION,"stage":"empty","grade":-1,"spice":0,"press":-1,"vat":-1,
		"picked":[0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0],
		"elapsed":0.0,"age":0.0,"batch":0,"served":0,"cups":[],"press_marks":[false,false],
		"serial":0,"drinking":"fresh","viewed":[],"dye":0}

func temperature(vat:int, age:float) -> float:
	var profile:Array=PROFILES[vat]
	return profile[0]+profile[1]*sin(TAU*age/profile[2]+profile[3])

func exposure(vat:int, age:float) -> float:
	# 四窖的温差使用解析积分，存退后不会因帧数或机器时钟而改变。
	var p:Array=PROFILES[vat]
	var u:float=TAU/p[2]
	return (p[0]-7.0)*age+p[1]*(cos(p[3])-cos(p[3]+u*age))/u

func progress() -> float:
	match s.stage:
		"pressing": return s.elapsed/PRESS_TIME
		"sealing": return s.elapsed/SEAL_TIME
		"serving": return s.elapsed/SERVE_TIME
		"rest","ready": return clampf(exposure(s.vat,s.age)/HEAT_NEEDED,0,1)
	return 0.

func _integer(v,lo:int,hi:int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)==floorf(v) and v>=lo and v<=hi

func _number(v,limit:float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v>=0 and v<=limit

func assess(d:Dictionary) -> String:
	for key in initial():
		if not d.has(key):return "cellar."+key+" 缺字段"
	if d.schema!=VERSION:return "cellar.schema 版本不符"
	if not d.stage is String or not TYPES.has(d.stage):return "cellar.stage 阶段无效"
	for k in ["serial","batch","served"]:
		if not _integer(d[k],0,2147483647):return "cellar."+k+" 数量无效"
	for k in ["spice","dye"]:
		if not _integer(d[k],0,3):return "cellar."+k+" 编号无效"
	if not _integer(d.grade,-1,2):return "cellar.grade 果熟度无效"
	if (d.stage=="empty")!=(d.grade==-1):return "cellar.grade 与阶段冲突"
	if not _integer(d.press,-1,1) or (d.stage not in ["empty","fruit"] and d.press<0):return "cellar.press 压坊无效"
	if not _integer(d.vat,-1,3) or (d.stage in ["sealing","rest","ready","vinegar"] and d.vat<0):return "cellar.vat 窖号无效"
	if not _number(d.elapsed,PRESS_TIME) or not _number(d.age,100.):return "cellar.age 计时越界"
	if d.stage in ["fruit","pressing","juice","sealing","fresh","empty"] and d.age!=0:return "cellar.age 尚未封坛"
	if d.stage in ["ready","vinegar"] and exposure(d.vat,d.age)<HEAT_NEEDED-.001:return "cellar.age 未熟"
	if d.stage=="rest" and exposure(d.vat,d.age)>=HEAT_NEEDED:return "cellar.age 未结算"
	if d.drinking not in ["fresh","vinegar"]:return "cellar.drinking 无效"
	if not d.picked is Array or d.picked.size()!=12:return "cellar.picked 果架数不符"
	for i in 12:
		if not _number(d.picked[i],CUT_TIME):return "cellar.picked[%s] 越界"%i
	if not d.press_marks is Array or d.press_marks.size()!=2:return "cellar.press_marks 痕迹无效"
	for mark in d.press_marks:
		if not mark is bool:return "cellar.press_marks 类型无效"
	if d.served>d.batch or not d.cups is Array or d.cups.size()!=mini(5,d.served):return "cellar.cups 杯数不符"
	for cup in d.cups:
		if not _integer(cup,0,23):return "cellar.cups 配方无效"
	if not d.viewed is Array or d.viewed.size()>12:return "cellar.viewed 条目数无效"
	for i in d.viewed:
		if not _integer(i,0,11) or d.viewed.count(i)>1:return "cellar.viewed 条目无效"
	return ""

func apply(d:Dictionary) -> bool:
	problem=assess(d)
	if not problem.is_empty():return false
	s=d.duplicate(true)
	for k in ["schema","grade","press","spice","vat","batch","served","serial","dye"]:s[k]=int(s[k])
	for k in ["cups","viewed"]:
		for i in s[k].size():s[k][i]=int(s[k][i])
	event=""
	message=""
	return true

func flavor_name() -> String:
	return FLAVORS[s.spice]+GRADES[s.grade]+("醋" if s.drinking=="vinegar" else "饮")

func describe() -> String:
	match s.stage:
		"empty":return "桥头已分 %d 杯"%s.served if s.served else "果篮空着"
		"fruit":return GRADES[s.grade]+"果串"
		"pressing":return "木榨下压"
		"juice":return GRADES[s.grade]+"新汁"
		"sealing":return "抹泥封坛"
		"rest":return "%s  %.1f°C  %d%%" % [CELLARS[s.vat],temperature(s.vat,s.age),floori(100*progress())]
		"ready":return CELLARS[s.vat]+" · 可开坛"
		"serving":return "分杯中"
	return flavor_name()

func _say(text:String,code:String,yes:bool) -> bool:
	message=text
	event=code
	return yes

func command(verb:String,index:int,serial:int) -> bool:
	# 单一权威处理交互号，重放旧请求不换果、不多加一杯。
	event=""
	message=""
	if serial<=s.serial:return false
	s.serial=serial
	if verb=="press" and s.stage=="juice" and s.press==index:verb="fresh"
	match verb:
		"season":
			if s.stage=="serving":return _say("杯子端稳再调味。","",false)
			s.spice=(s.spice+1)%4
			return _say("下一口 · "+FLAVORS[s.spice],"taste",true)
		"spice":
			if index<0 or index>3 or s.stage=="serving":return false
			s.spice=index
			return _say("已添"+FLAVORS[index]+"，随时能改。","taste",true)
		"loom":
			s.dye=(s.dye+1)%4
			return _say("桌旗染作"+["素藤","霞红","藤青","金盏"][s.dye]+"。","cloth",true)
		"story":
			if index<0 or index>11:return false
			if not s.viewed.has(index):s.viewed.append(index)
			return _say("","paper",true)
		"pick":
			if index<0 or index>=12:return false
			if s.stage!="empty":return _say("篮里有一批果，先把它带到席上吧。","",false)
			if s.picked[index]>0:return _say("这一枝已剪过，旁边还有果。","",false)
			s.picked[index]=CUT_TIME
			s.batch+=1
			s.grade=GRADE_BY_RACK[index]
			s.stage="fruit"
			return _say(NOTES[s.grade],"snip",true)
		"press":
			if index not in [0,1]:return false
			if s.stage!="fruit":return _say("带一串果来，木榨才开工。","",false)
			s.press=index
			s.stage="pressing"
			s.elapsed=0.
			return _say("把果串摊匀，留住第一道香。","crank",true)
		"fresh":
			if s.stage!="juice" or index!=s.press:return false
			s.stage="fresh"
			s.drinking="fresh"
			return _say("装好"+flavor_name()+"了，带回桥头吧。","pour",true)
		"vat":
			if index<0 or index>=4:return false
			if s.stage=="ready" and index==s.vat:
				s.stage="vinegar"
				s.drinking="vinegar"
				return _say("开坛，"+flavor_name()+"正好。","pop",true)
			if s.stage=="juice":
				s.vat=index
				s.elapsed=0.
				s.age=0.
				s.stage="sealing"
				return _say("封在"+CELLARS[index]+"，可先去别处走走。","seal",true)
			if s.stage in ["rest","sealing","ready"]:return _say(describe(),"",false)
			return _say("这里能把新汁慢慢酿成果醋。","",false)
		"serve":
			if s.stage not in ["fresh","vinegar"]:return _say("等一杯从峡谷那边带回来的饮子。","",false)
			s.stage="serving"
			s.elapsed=0.
			return _say("给等在桥头的人留一杯。","pour",true)
	return false

func advance(dt:float) -> String:
	if not is_finite(dt) or dt<=0:return ""
	var step:=minf(.1,dt)
	for i in 12:s.picked[i]=maxf(0.,s.picked[i]-step)
	var before:float=s.elapsed
	if s.stage in ["pressing","sealing","serving"]:s.elapsed+=step
	match s.stage:
		"pressing":
			if s.elapsed>=PRESS_TIME:
				s.stage="juice"
				s.press_marks[s.press]=true
				s.elapsed=0.
				return "juice"
			if before<1.06 and s.elapsed>=1.06:return "drip"
		"sealing":
			if s.elapsed>=SEAL_TIME:
				s.stage="rest"
				s.elapsed=0.
				return "rest"
			if before<1.48 and s.elapsed>=1.48:return "pat"
		"rest":
			s.age+=step
			if exposure(s.vat,s.age)>=HEAT_NEEDED:
				s.stage="ready"
				return "ready"
		"serving":
			if s.elapsed>=SERVE_TIME:
				s.served+=1
				s.cups.append(s.grade*8+s.spice*2+int(s.drinking=="vinegar"))
				if s.cups.size()>5:s.cups.pop_front()
				s.stage="empty"
				s.grade=-1
				s.vat=-1
				s.press=-1
				s.elapsed=0.
				s.age=0.
				return "shared"
	return ""
