extends RefCounted

const T=preload("39_topology.gd")
const VESSELS:=["青梅盏","绯莲钵","杏黄提杯","玄羽浅釜","雾蓝深盅","竹影温盘","葡萄耳盏","月魄小盏","碧鳞双耳釜","琥珀回口钵","桃瓣汤盏","潮生行钵"]
const HERBS:=["青梅","莲子","松仁","桂花","脆藕","紫苏","栗子","陈皮","山笋"]
const SAY:=["梅子眨眼，『只酸一下，叫醒舌头。』","莲子翻了个身，藏好那点苦心。","松仁一碰热气，悄悄抖开油花。","桂花跑得最快，香气先到席上。","藕片数着小孔，每一孔都盛满清泉。","紫苏叮嘱你，别把春天煮得太久。","栗子挤开硬壳，把软糯的心递给你。","陈皮伸了个长长的懒腰。","山笋应声入汤，『走吧，别让人久等。』"]
const FIRE:=[69.,76.,79.,65.,82.,71.,88.,75.,84.]
const TEMPERATURES:=[29.,42.,55.,68.,81.]
const RATES:=[0.,132.,212.]
const CAPACITY:=320.
const ALL:=511
const PREFIX:="39_bronzespring/"
var state:Dictionary
var active:=""
var hot_index:=-1
var active_time:=0.
var last_field:=""
var feedback:=""
var sound:=""
var tick:int=0
var damp:=false
var glow:=.0

func _init() -> void:
	state=fresh()

static func fresh() -> Dictionary:
	return {"owner":T.OWNER,"schema":5,"mix":0,"flow":0,"selected":0,"vessel":-1,
		"water_ml":0.,"water_c":0.,"flavors":0,"fires":[22.,22.,22.,22.,22.,22.,22.,22.,22.],
		"touched":0,"stories":0,"courts":0,"delivered":false,"servings":0,"wet":false}

func temp() -> float:
	return TEMPERATURES[int(state.mix)]

func rate() -> float:
	return RATES[int(state.flow)]

func heat_ok() -> bool:
	return temp()>=42. and temp()<=68.

func carried() -> bool:
	return state.vessel>=0 and not state.delivered

func amount() -> float:
	return state.water_ml/CAPACITY

func steam() -> float:
	return clampf((temp()-30.)/47.,0.,1.)*clampf(rate()/160.,0.,1.)

func bowl_steam() -> float:
	return clampf((state.water_c-32.)/57.,0.,1.)*amount()

func taste_count() -> int:
	var n:=0
	for i in 9:
		if int(state.flavors)&(1<<i):n+=1
	return n

func wanted() -> String:
	if active=="fill":return "pour"
	if active=="heat":return "cook%d"%hot_index
	if state.delivered:return "home"
	if state.water_ml<CAPACITY:
		if not heat_ok():return "mix"
		if rate()==0.:return "flow"
		if not carried():return "shelf"
		return "pour"
	for i in 9:
		if not (int(state.flavors)&(1<<i)):return "cook%d"%i
	return "seat"

func invitation() -> String:
	if active=="fill":return "接泉中 · %d / 320 毫升"%roundi(state.water_ml)
	if active=="heat":return "%s煨汤 · %d ℃"%[HERBS[hot_index],roundi(state.fires[hot_index])]
	match wanted():
		"mix":return "转左轮 · 调到 42 至 68 ℃"
		"flow":return "转右轮 · 开泉"
		"shelf":return "向右借一只铜盏"
		"pour":return "回到兽首前接泉"
		"seat":return "九味齐了 · 给池畔的旅人送汤"
		"home":return "一席已暖 · 循灯归去或继续漫游"
	var j:=wanted().trim_prefix("cook").to_int()
	return "添一味%s · 任一灶都可先用"%HERBS[j]

func describe(id:String) -> String:
	if id.begins_with("cook"):
		var j:=id.trim_prefix("cook").to_int()
		if int(state.flavors)&(1<<j):return "%s已入汤 · %d ℃"%[HERBS[j],roundi(state.fires[j])]
		return "%s灶 · %d ℃"%[HERBS[j],roundi(state.fires[j])]
	if id.begins_with("story"):return T.STORY[id.trim_prefix("story").to_int()][0]
	if id.begins_with("bath"):
		var k:=id.trim_prefix("bath").to_int()
		return ["梅烟 · 浸足","听雨 · 温巾","松风 · 熏香","桂露 · 试泉","归帆 · 解乏","踏露 · 烘衣"][k]
	if id.begins_with("gate"):return "旅途终点 · 标出返程"
	match id:
		"mix":return "调温 · %d ℃"%roundi(temp())
		"flow":return "流量 · "+["关","细流","畅流"][int(state.flow)]
		"shelf":return "借用 "+VESSELS[int(state.selected)]+"  ‹ %02d / 12 ›"%(int(state.selected)+1)
		"pour":return "接一盏泉 · %d 毫升"%roundi(state.water_ml)
		"seat":return "听旅人道谢" if state.delivered else "池畔席 · 送上热汤"
		"home":return "归灯 · 存档与结束"
	return ""

func _say(line:String,kind:="note") -> bool:
	feedback=line
	sound=kind
	tick+=1
	return kind!="deny"

func cancel() -> void:
	active=""
	hot_index= -1
	active_time=0.

func use(id:String,direction:=0) -> bool:
	if active!="":
		return _say("正在接泉，移开便会停下。" if active=="fill" else "先等这一味煨好，离灶可中止。","deny")
	if id=="mix" or id=="flow":
		var v:=1 if direction==0 else signi(direction)
		var limit:=5 if id=="mix" else 3
		state[id]=posmod(int(state[id])+v,limit)
		if rate()>0.:state.wet=true
		if id=="mix":
			var suffix:=" · 可入汤" if heat_ok() else (" · 太热，再转一格" if temp()>68. else " · 尚凉，转至暖泉")
			return _say("泉温 %d ℃"%roundi(temp())+suffix,"turn")
		return _say(["泉闸已合","泉开细流 · 132 毫升 / 秒","泉开畅流 · 212 毫升 / 秒"][int(state.flow)],"turn")
	if id=="shelf":
		if state.delivered:return _say("那只盏在池畔，留给旅人慢慢喝。","note")
		if state.water_ml>0.:return _say("盏已盛泉，先把这份汤做好。","deny")
		if direction!=0:
			state.selected=posmod(int(state.selected)+signi(direction),12)
			return _say(VESSELS[int(state.selected)]+" · 确认借用","select")
		if state.vessel==state.selected:return _say("已捧着"+VESSELS[int(state.vessel)]+"。","note")
		state.vessel=state.selected
		return _say("借得"+VESSELS[int(state.vessel)]+"，去兽首下接泉。","lift")
	if id=="pour":
		if not carried():return _say("先去一旁的架上借盏。","deny")
		if state.water_ml>=CAPACITY:return _say("这盏泉已经盛足。","note")
		if rate()<=0.:return _say("右边的铜轮管水量，转一格便能出水。","deny")
		if not heat_ok():return _say("左轮选温，42 至 68 ℃ 的泉最合适。","deny")
		active="fill"
		state.wet=true
		return _say("把盏放到兽首下。","pour")
	if id.begins_with("cook"):
		var j:=id.trim_prefix("cook").to_int()
		if j<0 or j>=9 or id!="cook%d"%j:return false
		if not carried() or state.water_ml<CAPACITY:return _say("要先接满一盏暖泉。","deny")
		if int(state.flavors)&(1<<j):return _say(HERBS[j]+"已经入汤，无需再添。","note")
		hot_index=j
		state.touched=int(state.touched)|(1<<j)
		active="heat"
		return _say("%s灶起火，盏口微微腾汽时便好。"%HERBS[j],"fire")
	if id=="seat":
		if state.delivered:return _say("旅人轻声说，『这盏还暖，你也坐一会儿吧。』","note")
		if int(state.flavors)!=ALL:return _say("席上还留着空位。九灶已过 %d 处。"%taste_count(),"deny")
		state.delivered=true
		state.servings=1
		return _say("帘后有人接过汤，『九种味道都在。一路辛苦了，来，同席。』","serve")
	if id.begins_with("story"):
		var j:=id.trim_prefix("story").to_int()
		if j<0 or j>=12 or id!="story%d"%j:return false
		state.stories=int(state.stories)|(1<<j)
		return _say(T.STORY[j][1],"read")
	if id.begins_with("bath"):
		var j:=id.trim_prefix("bath").to_int()
		if j<0 or j>=6 or id!="bath%d"%j:return false
		state.courts=int(state.courts)|(1<<j)
		return _say(["温泉漫过脚背，青梅香从池边散开。","把巾子浸透，拧去雨夜的一身凉意。","添一撮松针，窗棂间浮起淡淡清香。","温尺停在第二格，桂花刚好漂到岸边。","水波轻轻推背，船上的颠簸也停了。","一条干巾递到手边，鞋跟的水痕慢慢浅了。"][j],"bath")
	if id.begins_with("gate"):return _say("前程暂歇。沿来时的灯火走，地图已记下归途。","read")
	if id=="home":return _say("归灯仍亮，随时能从这里回来。","note")
	return false

func advance(seconds:float,near:bool) -> void:
	var dt:=clampf(seconds,.0,.12)
	for i in 9:
		if i==hot_index:continue
		var cool_to:=36. if (int(state.touched)&(1<<i)) else 22.
		state.fires[i]=move_toward(state.fires[i],cool_to,dt*2.8)
	if active=="":return
	if not near:
		var msg:="离开泉口，已接的水留在盏里。" if active=="fill" else "已离灶，食材还在箩里，可以重来。"
		cancel()
		_say(msg,"note")
		return
	active_time+=dt
	if active=="fill":
		var prev:float=state.water_ml
		var take:=minf(CAPACITY-prev,rate()*dt)
		state.water_ml=prev+take
		if take>0.:state.water_c=(prev*state.water_c+take*temp())/state.water_ml
		if state.water_ml>=CAPACITY-.0001:
			state.water_ml=CAPACITY
			cancel()
			_say("一盏泉接好了。九味任选先后。","lift")
	elif active=="heat":
		var j:=hot_index
		state.fires[j]=move_toward(state.fires[j],FIRE[j],dt*56.)
		state.water_c=move_toward(state.water_c,FIRE[j],dt*32.)
		if active_time>=1.42 and absf(state.fires[j]-FIRE[j])<.1:
			state.flavors=int(state.flavors)|(1<<j)
			cancel()
			_say(SAY[j]+("  九味齐，送往池畔。" if state.flavors==ALL else ""),"simmer")

func snapshot() -> Dictionary:
	return state.duplicate(true)

static func _integer(v:Variant,lo:int,hi:int) -> bool:
	return (typeof(v)==TYPE_INT or typeof(v)==TYPE_FLOAT) and is_finite(float(v)) and v>=lo and v<=hi and floorf(v)==v

static func _value(v:Variant,lo:float,hi:float) -> bool:
	return (typeof(v)==TYPE_INT or typeof(v)==TYPE_FLOAT) and is_finite(float(v)) and v>=lo and v<=hi

static func validate(d:Dictionary) -> String:
	var required:=fresh()
	for k in required:
		if not d.has(k):return "缺字段 "+k
	for k in d:
		if not required.has(k):return "未知字段 "+str(k)
	if typeof(d.owner)!=TYPE_STRING or d.owner!=T.OWNER:return "owner 归属不符"
	var ranges:={"schema":[5,5],"mix":[0,4],"flow":[0,2],"selected":[0,11],"vessel":[-1,11],"flavors":[0,ALL],"touched":[0,ALL],"stories":[0,4095],"courts":[0,63],"servings":[0,1]}
	for k in ranges:
		if not _integer(d[k],ranges[k][0],ranges[k][1]):return k+" 须为范围内整数"
	for k in ["delivered","wet"]:
		if typeof(d[k])!=TYPE_BOOL:return k+" 须为布尔值"
	if not _value(d.water_ml,0.,CAPACITY):return "water_ml 超出容量"
	if not _value(d.water_c,0.,89.):return "water_c 超出范围"
	if typeof(d.fires)!=TYPE_ARRAY or d.fires.size()!=9:return "fires 数量须为九"
	for j in 9:
		if not _value(d.fires[j],22.,FIRE[j]+.001):return "fires[%d] 火候不符"%j
		if not (int(d.touched)&(1<<j)) and d.fires[j]!=22.:return "fires[%d] 未点火却升温"%j
	if d.vessel<0 and d.water_ml>0.:return "vessel 空手有汤"
	if d.water_ml==0. and d.water_c!=0.:return "water_c 空盏有温"
	if d.water_ml>0. and (d.water_c<41.99 or not d.wet):return "water_c 或 wet 与注水矛盾"
	if d.flow>0 and not d.wet:return "wet 开闸无水痕"
	if d.touched>0 and d.water_ml!=CAPACITY:return "touched 未接满就点火"
	if int(d.flavors)&(~int(d.touched)):return "flavors 未点火就入味"
	if d.delivered and d.flavors!=ALL:return "delivered 缺少九味"
	if d.delivered!=(d.servings==1):return "servings 与席位不符"
	return ""

func restore(d:Dictionary) -> bool:
	last_field=validate(d)
	if last_field!="":return false
	var next:=d.duplicate(true)
	for k in ["schema","mix","flow","selected","vessel","flavors","touched","stories","courts","servings"]:
		next[k]=int(d[k])
	for k in ["water_c","water_ml"]:next[k]=float(d[k])
	for j in 9:next.fires[j]=float(d.fires[j])
	state=next
	cancel()
	feedback=""
	sound=""
	tick+=1
	return true
