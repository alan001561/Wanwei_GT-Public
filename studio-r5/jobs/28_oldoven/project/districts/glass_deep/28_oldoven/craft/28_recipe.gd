extends RefCounted

const Frame=preload("28_joinery.gd")
const PROOF_SECONDS:=14.0
const HEAT_SECONDS:=18.0
const CRUSH_SECONDS:=2.45
const NAMES:=["双手空空","带壳麦粒","新磨麦粉","揉好的面团","醒面中","发足的面团","麦叶割包","窑烤中","炉里的脆皮包","头炉两份","留给自己的折饼","已把折饼带回"]
const NEXT:=["cart","mill","knead","proof","wait","cut","bake","wait","take","give","return","home"]
const INVITES:=["去双轮谷车领木石和麦粒","转动磨盘，让麦粒脱衣","把粉抱到长案上揉匀","送进醒面架，静候面团鼓起","面团在歇气，可以去看看麦田","回长案，斜割三道麦叶","把割好的面坯送进自己的窑","炉口渐亮，听一会儿柴火","打开窑膛，接住第一炉","带两份面包去邻灶圆桌","带着余饼回入口的归窑门","折饼已放好。留下逛逛，或结束旅程"]
const VERBS:={
	"cart":"借一车木石和麦粒","plot":"选址搭窑房","mill":"磨麦","knead":"揉面","proof":"送去醒面",
	"cut":"斜割麦叶","bake":"送入自己的窑","take":"取出两份面包","give":"把第一炉分给邻灶",
	"return":"存下旅程","door":"推开木门","trip":"看返程路","story":"细看旧物",
	"rest":"听一会儿风","supper":"分一碗热汤","loom":"系回最后一根纬线","cellar":"翻看窑房余料",
	"water":"舀一盏山泉","dine":"摆开一碟薄饼","dry":"收拢晾绳","sit":"坐一会儿","granary":"取一把麦粒","lamp":"拨亮灯芯","sample":"看看试火窑的折饼"
}
var phase:=0
var time_left:=0.
var grinding:=0.
var oven:=0
var served:=0
var homecoming:=false
var seen:Dictionary={}
var visited:Dictionary={}
var brew_at:=""
var busy:=0.
var sequence:=0

func advance(delta:float) -> String:
	if not is_finite(delta) or delta<=0:return ""
	busy=maxf(0.,busy-delta)
	if grinding>0.:grinding=maxf(0.,grinding-delta)
	if phase not in [4,7]:return ""
	time_left=maxf(0.,time_left-delta)
	if time_left>0.:return ""
	phase+=1
	sequence+=1
	return "醒好了，轻轻一按还会回弹" if phase==5 else "闻到焦香了，取出头炉面包吧"

func objective(frame) -> String:
	if phase in [1,2,3,4,5,6] and frame.ready_oven().is_empty():return "plot"
	return NEXT[phase]

func hint(frame) -> String:
	if objective(frame)=="plot":return "去麦田旁的晒场，搭一间有墙、有顶的烤房"
	if grinding>0:return "麦粒正沿着磨沟滑下"
	if time_left>0:return INVITES[phase]+"　%d 秒"%ceili(time_left)
	return INVITES[phase]

func action_name(action:String) -> String:
	if action=="knead" and phase==5:action="cut"
	if action=="bake" and phase==8:action="take"
	if action=="cart" and phase!=0:return "查看谷车" if phase<10 else "再领一把麦粒"
	if action=="give" and served>0 and phase!=9:return "看看邻灶的长桌"
	if action=="return" and phase==10:return "带折饼回家并留档"
	return VERBS.get(action,"看看")

func _success(text:String,sound:String,extra:="") -> Dictionary:
	sequence+=1
	return {"ok":true,"message":text,"sound":sound,"event":extra,"sequence":sequence}

func act(target:Dictionary,frame) -> Dictionary:
	var action:String=target.action
	var key:String=target.id
	if busy>.0001:return Frame.fail("等手里的动作落稳")
	if action=="plot":return _success("转动图样，确认第一块台面","wood","build")
	if action=="trip":return _success("这一程在此歇脚。回头循麦穗标记，沿原路回窑乡。","bell","turn_back")
	if action=="return":
		if phase==10:
			phase=11
			homecoming=true
		return _success("归窑门记下了你的来路","bell","save")
	if action=="story":
		seen[key]=true
		return _success(target.body,"paper","read")
	if action=="sample":
		visited[key]=true
		return _success(target.body,"crack","read")
	if action=="cart" or action=="granary":
		if phase==0:
			frame.supplied=true
			phase=1
			return _success("车夫留了一把麦、整车木石。晒场西边的第一块木台等你安放。","wood","supply")
		if phase>=10:
			phase=1
			brew_at=""
			return _success("再舀一把麦粒，这回换个地方烤吧","grain")
		var left:Vector3i=frame.inventory()
		return Frame.fail("车上木 %d　石 %d　陶 %d。拆下的材料会原数归还。"%[left.x,left.y,left.z])
	if action in ["supper","loom","cellar","rest","water","dine","dry","sit","lamp"]:
		visited[key]=true
		var wallet:Vector3i=frame.inventory()
		match action:
			"cellar":return _success("工坊余料　木 %d　石 %d　陶 %d"%[wallet.x,wallet.y,wallet.z],"wood")
			"loom":return _success("最后一纬补好了，蓝布又能在峡风里晒一季。","paper","weave")
			"water":return _success("冰凉的山泉把手边余粉冲得干净。","water")
			"supper":return _success("留给夜归人的汤，浮着烤脆的麦皮。","water","soup")
			"dine":return _success("沿折痕揭开，酥边还带一点窑炭香。","crack")
			"dry":return _success("把麦穗移到背风的一边。","grain")
			"lamp":return _success("灯芯噼啪响了一声。","crack")
			_:return _success("在风里坐一会儿。起身随时能走。","paper","rest")
	if phase==0:return Frame.fail("拿一把麦粒，双轮谷车就在入口")
	if action=="mill" and phase==1:
		if frame.ready_oven().is_empty():return Frame.fail("先安木台、砌墙、盖顶和落灶，让新粉有个避风的去处")
		phase=2
		grinding=CRUSH_SECONDS
		brew_at=key
		busy=.31
		return _success("沿石沟转三圈，接住刚落下的细粉","mill","flour")
	if action=="knead" and phase==2:
		if grinding>0.:return Frame.fail("磨盘还在走，等等新粉")
		phase=3
		busy=.398
		brew_at=key
		return _success("折、压、再折。小面团抱住最后一捧面粉。","knead","knead")
	if action=="proof" and phase==3:
		phase=4
		time_left=PROOF_SECONDS
		brew_at=key
		return _success("扣好麻布，给这团面留些长大的空隙","paper","proof")
	if action in ["knead","cut"] and phase==5:
		phase=6
		brew_at=key
		busy=.352
		return _success("斜刀绽出麦叶纹，入炉后会沿着刀口长高","cut","cut")
	if action in ["bake","take"]:
		var serial:int=target.get("serial",0)
		var r:Dictionary=frame.by_id(serial)
		if r.is_empty() or r.kind!=18:return Frame.fail("请回自己的烤房安灶")
		if not frame.shelter(r):return Frame.fail("窑背需有承重，头顶还得能遮风")
		if phase==6:
			oven=serial
			phase=7
			time_left=HEAT_SECONDS
			return _success("落铲、合火。退后一步，等窑口透出金色。","fire","heat")
		if phase==8 and oven==serial:
			oven=0
			phase=9
			return _success("左手麦叶包，右手焦边饼。给邻灶带去一份吧。","crack","take")
		if phase in [7,8] and serial!=oven:return Frame.fail("面包还在先前那座窑里")
	if action=="give" and phase==9:
		phase=10
		served+=1
		return _success("邻灶的灯一盏盏亮起。麦叶包请大家分，给你留了一张热折饼。","shared","serve")
	if action=="give" and served>0:return Frame.fail("碗还温着，邻灶已经收下 %d 炉面包。"%served)
	return Frame.fail(hint(frame))

func pack_state() -> Dictionary:
	return {"phase":phase,"time_left":time_left,"grinding":grinding,"busy":busy,"oven":oven,"served":served,"home":homecoming,"seen":seen.keys(),"visited":visited.keys(),"bench":brew_at,"sequence":sequence}

func decode(raw:Variant,frame) -> String:
	if not raw is Dictionary:return "bake 类型"
	for k in ["phase","time_left","grinding","oven","served","home","seen","visited","bench","sequence"]:
		if not raw.has(k):return "bake."+k+" 缺失"
	for k in ["phase","oven","served","sequence"]:
		if not Frame.number(raw[k]) or raw[k]!=int(raw[k]) or raw[k]<0 or raw[k]>10000000:return "bake."+k
	for k in ["time_left","grinding"]:
		if not Frame.number(raw[k]) or raw[k]<0.:return "bake."+k
	if not Frame.number(raw.get("busy",0.)) or raw.get("busy",0.)<0. or raw.get("busy",0.)>.4:return "bake.busy"
	if not raw.home is bool or not raw.bench is String:return "bake.home 或 bench"
	# JSON 读回的整数字段是浮点型。先核对整数性，再做枚举成员判断。
	var stage:=int(raw.phase)
	if stage>11 or (stage>0)!=frame.supplied:return "bake.phase 或材料来历"
	if stage in [7,8]:
		var live=frame.by_id(int(raw.oven))
		if live.is_empty() or live.kind!=18 or not frame.shelter(live):return "bake.oven 已无支撑"
	elif raw.oven!=0:return "bake.oven 余火"
	if stage in [4,7]:
		if raw.time_left<=0 or raw.time_left>(PROOF_SECONDS if stage==4 else HEAT_SECONDS):return "bake.time_left"
	elif raw.time_left>0.:return "bake.time_left 残余"
	if raw.grinding>CRUSH_SECONDS or raw.grinding>0 and raw.phase!=2:return "bake.grinding"
	if raw.bench!="" and not raw.bench.begins_with("28_oldoven_"):return "bake.bench 非本区物件"
	if stage==0 and (raw.served!=0 or raw.home or raw.bench!=""):return "bake.phase 非新档"
	if raw.phase>=10 and raw.served<1 or raw.home and raw.served<1 or raw.phase==11 and not raw.home:return "bake.served"
	for k in ["seen","visited"]:
		if not raw[k] is Array or raw[k].size()>512:return "bake."+k
		for id in raw[k]:
			if not id is String or not id.begins_with("28_oldoven_"):return "bake."+k+" 标识"
			if k=="seen":seen[id]=true
			else:visited[id]=true
	phase=stage
	time_left=raw.time_left
	grinding=raw.grinding
	busy=raw.get("busy",0.)
	oven=int(raw.oven)
	served=int(raw.served)
	homecoming=raw.home
	brew_at=raw.bench
	sequence=int(raw.sequence)
	return ""
