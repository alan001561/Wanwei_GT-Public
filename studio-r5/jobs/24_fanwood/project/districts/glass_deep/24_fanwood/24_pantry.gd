extends RefCounted
## 确认在按键边沿结算。先扣料，转角或炉时足额后一次性出品。
const A=preload("24_atlas.gd")
const P=preload("24_places.gd")
const GRIND:=TAU*2.0
const BOIL:=3.8
const SCHEMA:=5
var grain:=0
var flour:=0
var buns:=0
var ground:=0
var cooked:=0
var served:=false
var picked:Dictionary={}
var read:Dictionary={}
var grinding:=false
var steaming:=false
var turn:=0.0
var heat:=0.0
var wheel:=0.0
var clock:=0.0
var safe:=A.START
var requests:Dictionary={}
var report:PackedStringArray=[]

func wind() -> float:
	return 0.72+0.17*sin(clock*0.63)+0.094*sin(clock*1.84+0.17)

func action(id:String,nonce:String="") -> String:
	if nonce.to_utf8_buffer().size()>140:
		return "这张凭条太长，没动行囊。"
	if nonce!="" and requests.has(nonce):
		return "这一回已记下。"
	if not P.STOPS.has(id):
		return ""
	var line:Array=P.STOPS[id]
	match P.kind(id):
		"harvest":
			if picked.has(id):
				return "青根留下，白穗已收。"
			picked[id]=true
			grain+=2
		"mill":
			if grinding:
				return "磨盘还差 %.1f 圈。"%((GRIND-turn)/TAU)
			if grain<1:
				return "斗里还空着。岩坎的白穗可以入磨。"
			grain-=1
			grinding=true
			turn=0.0
		"steam":
			if steaming:
				return "等笼盖再轻响一声。"
			if flour<1:
				return "要一碗实磨的扇穗粉。沿水声往北进磨坊。"
			flour-=1
			steaming=true
			heat=0.0
		"bench":
			if served:
				return "一双筷，一席饼。灯还给晚归人亮着。"
			if buns==0:
				return line[4]
			buns-=1
			served=true
		_:
			read[id]=true
	if nonce!="":
		requests[nonce]=true
		if requests.size()>192:
			requests.erase(requests.keys()[0])
	return line[5]

func advance(delta:float,drive:float=1.0) -> PackedStringArray:
	var events:=PackedStringArray()
	if not is_finite(delta) or delta<=0.0 or not is_finite(drive):
		return events
	var dt:=minf(delta,1.0)
	clock=fmod(clock+dt,36000.0)
	# 水斗受水流与风帆共同推动。空转、停轮、倒转均不能凭空出粉。
	var arc:=maxf(0.0,drive)*(0.27+0.43*wind())*dt
	wheel=fposmod(wheel+arc,TAU)
	if grinding:
		turn=minf(GRIND,turn+arc*3.8)
		if turn>=GRIND-0.0000001:
			grinding=false
			turn=0
			ground+=1
			flour+=1
			events.append("powder")
	if steaming:
		heat=minf(BOIL,heat+dt)
		if heat>=BOIL-0.0000001:
			steaming=false
			heat=0
			cooked+=1
			buns+=2
			events.append("cooked")
	return events

func goal() -> String:
	if served: return "return"
	if buns>0: return "bench"
	if steaming or flour>0: return "steam"
	if grinding or grain>0: return "mill"
	for id:String in P.STOPS:
		if P.kind(id)=="harvest" and not picked.has(id): return id
	return "return"

func snapshot() -> Dictionary:
	return {"owner":"24_fanwood","schema":SCHEMA,"grain":grain,"flour":flour,"buns":buns,
		"ground":ground,"cooked":cooked,"served":served,"picked":picked.keys(),"read":read.keys(),
		"grinding":grinding,"steaming":steaming,"turn":turn,"heat":heat,"wheel":wheel,
		"clock":clock,"safe":[safe.x,safe.y,safe.z],"requests":requests.keys()}

static func valid_num(v:Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

func validate(state:Dictionary) -> PackedStringArray:
	var errs:=PackedStringArray()
	for field:String in snapshot():
		if not state.has(field):
			errs.append("24_fanwood.%s 缺字段"%field)
	if errs.size()>0: return errs
	if not state.owner is String or state.owner!="24_fanwood" or not valid_num(state.schema) or state.schema!=SCHEMA:
		errs.append("24_fanwood.owner/schema 不识别")
	for key in ["grain","flour","buns","ground","cooked"]:
		var val=state[key]
		if not valid_num(val) or float(val)<0.0 or float(val)>64.0 or floorf(float(val))!=float(val):
			errs.append("24_fanwood.%s 数量异常"%key)
	for key in ["grinding","steaming","served"]:
		if not state[key] is bool: errs.append("24_fanwood.%s 开关异常"%key)
	for key in ["wheel","turn","heat","clock"]:
		if not valid_num(state[key]) or state[key]<0: errs.append("24_fanwood.%s 非有效进度"%key)
	for key in ["read","picked","requests","safe"]:
		if not state[key] is Array: errs.append("24_fanwood.%s 类型异常"%key)
	if errs.size()>0: return errs
	for key in ["read","picked","requests"]:
		var unique:={}
		for v in state[key]:
			if not v is String or v.is_empty() or v.length()>140 or unique.has(v):
				errs.append("24_fanwood.%s 重复或异常"%key)
				break
			if key!="requests" and (not P.STOPS.has(v) or (P.kind(v)=="harvest")!=(key=="picked") or (key=="read" and P.kind(v)!="memory")):
				errs.append("24_fanwood.%s 来历不明"%key)
			unique[v]=true
	if state.safe.size()!=3 or not state.safe.all(valid_num):
		errs.append("24_fanwood.safe 坐标异常")
	if state.requests.size()>192 or state.turn>=GRIND or state.heat>=BOIL or state.wheel>=TAU or state.clock>=36000:
		errs.append("24_fanwood 进度越界")
	if (not state.grinding and state.turn!=0) or (not state.steaming and state.heat!=0):
		errs.append("24_fanwood 闲置时仍有加工进度")
	if state.grain+state.ground+int(state.grinding)!=state.picked.size()*2:
		errs.append("24_fanwood.grain 守恒不符")
	if state.flour+state.cooked+int(state.steaming)!=state.ground:
		errs.append("24_fanwood.flour 守恒不符")
	if state.buns+int(state.served)!=state.cooked*2:
		errs.append("24_fanwood.buns 守恒不符")
	return errs

func restore(state:Dictionary) -> bool:
	report=validate(state)
	if not report.is_empty():
		return false
	for key in ["grain","flour","buns","ground","cooked"]:
		set(key,int(state[key]))
	for key in ["served","grinding","steaming","turn","heat","wheel","clock"]:
		set(key,state[key])
	picked={}
	read={}
	requested_from(state)
	for k in state.picked: picked[k]=true
	for k in state.read: read[k]=true
	safe=Vector3(state.safe[0],state.safe[1],state.safe[2])
	return true

func requested_from(state:Dictionary) -> void:
	requests={}
	for k in state.requests:
		requests[k]=true
