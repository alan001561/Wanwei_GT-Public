extends RefCounted
## 街坊的可逆变化。地形与外口始终不受送餐进度和读档影响。
const Paths=preload("40_paths.gd")
const TAG:="40_bluecloth/"
const STOPS:=[
	# 吊钩平面 x,z, 承托朝向（从灯芯到灯柱）、吊高
	[-3.62,-9.45,-1.,3.62],[3.71,-9.68,1.,3.48],[3.68,-18.1,1.,3.71],[-3.47,-20.4,-1.,3.51],
	[-3.68,-30.2,-1.,3.6],[3.56,-31.5,1.,3.55],[-3.59,-43.85,-1.,3.68],[3.71,-45.68,1.,3.63],
	[-31.34,-9.6,-1.,3.51],[-23.35,-12.,1.,3.72],[-31.07,-20.3,-1.,3.42],[-23.79,-32.5,1.,3.6],
	[-31.72,-46.,-1.,3.54],[-23.78,-54.65,1.,3.42],
	[31.07,-10.32,1.,3.48],[23.61,-13.,-1.,3.69],[31.26,-20.72,1.,3.51],[23.34,-32.47,-1.,3.67],
	[31.32,-46.88,1.,3.63],[23.7,-51.42,-1.,3.5]
]
const FABRICS:=[
	[-5.74,3.06,-5.,1.],[4.75,.485,-6.22,-1.],[-5.72,3.62,-13.48,1.],[5.8,3.11,-36.,-1.],
	[-33.69,3.87,-4.,1.],[33.63,3.97,-7.12,-1.],[-33.8,3.34,-39.,1.],[33.72,4.03,-38.,-1.]
]
const FOOD := Vector3(-4.28,0.,-16.88)
const TEA := Vector3(10.91,0.,-36.)
const RACK := Vector3(24.24,0.,-42.36)
const POST := Vector3(2.48,0.,8.57)
const TALES:=[
	[-9.35,-8.42,"染记","同一匹绢，沿竹杆的那寸没落雨，蓝得浅一重。","reel"],
	[10.07,-1.59,"借伞签","伞签只写归来那日的天气。最旧的一枚写着雪。","paper"],
	[-9.42,-38.87,"盐罐结","三匝麻线，照顾口味淡的客人。两匝的放在另一头。","pot"],
	[10.27,-40.3,"留座","第二双筷子总是先烫好。桥口的人，今天也会回来。","bowl"],
	[-37.96,-43.78,"错经","织错的一段，恰好成了一条小鲤鱼。灯匠留下了。","reel"],
	[37.84,-42.85,"听瓷","这只瓮口薄，雨一落就能听出东风还是西风。","jar"],
	[-38.03,-7.94,"晒信","草纸上的水痕像一条路，从西头的石脊通到南渡。","paper"],
	[37.33,-8.5,"活结","风大的日子，船家解这一头，篷就贴住船舷了。","knot"],
	[-11.4,-56.16,"末筐","卖枇杷的收摊前，总留一筐给夜里挑水的人。","basket"],
	[15.6,-45.12,"归舟壶","壶嘴朝巷里，主人去了东街。朝外的时候才是出船。","pot"],
	[-46.5,-17.48,"退水线","石墙上三道湿痕，是三次涨水后重新砌过的线。","mark"],
	[46.28,-13.65,"苔阶","脚下这蓬蕨，顺着旧伞漏下的水长了六年。","fern"]
]
const ROLES:=[
	["拧去积水","风穿过了染线，布架下的水缸多了半寸。"],
	["整理伞签","把归期写在竹片背面，等一个晴天。"],
	["盛一盏藕圆","藕圆挤在一起，小声说，别把我和同伴分开。"],
	["温一壶老茶","壶底响了一声，茶香从窗棂间散出去。"],
	["收一锭丝","线绕成了小团，织灯局今晚赶得上开灯。"],
	["接住檐水","青瓮又响了一拍。"],
	["压好回信","纸角压进竹编里，风再大也带不走了。"],
	["绞紧篷绳","船结落定，绳头不再拖在石板上。"]
]
const STAGE_LABELS:=["晒蓝棚 · 收起绢帘","对街 · 撑开长伞","檐下外摊 · 提走热食","过桥进茶馆 · 送上热食","送汤里 · 取回晾干的伞","避雨坪 · 放下回礼","已同席 · 随意漫游"]
const GOALS:=["silk/01","silk/02","meal","tea","rack","return","return"]

var state:Dictionary={}
var stops:Array=[]
var by_id:Dictionary={}
var last_error:=""
var last_event:=""
var lamp_names:=PackedStringArray()
var silk_names:=PackedStringArray()
var revision:=0

func _init(collection:Dictionary) -> void:
	reset()
	for i in 20:
		var spec:Array=STOPS[i]
		var lamp:String=collection["lamp%02d"%(i+1)].title
		lamp_names.append(lamp)
		_add("lamp/%02d"%(i+1),lamp,Vector3(spec[0],0,spec[1]),"lamp",i,2.08)
	for i in 8:
		var spec:Array=FABRICS[i]
		var label:String=collection["cloth%02d"%(i+1)].title
		silk_names.append(label)
		var pos:=Vector3(spec[0],0.,spec[2])
		if i in [2,4,5,7]:pos.x+=spec[3]*1.15
		_add("silk/%02d"%(i+1),label,pos,"silk",i,2.47)
	for i in Paths.ROOMS.size():
		var r:Array=Paths.ROOMS[i]
		var p:=Vector3(r[0]+r[2]*(r[6]-1.18),0.,r[1]+2.37)
		_add("craft/%02d"%(i+1),r[4],p,"craft",i,2.16)
	for i in TALES.size():
		var r:Array=TALES[i]
		_add("story/%02d"%(i+1),r[2],Vector3(r[0],0.,r[1]),"story",i,2.28)
	_add("meal","外街食摊",FOOD,"meal",0,2.39)
	_add("tea","并盏茶馆",TEA,"tea",0,2.63)
	_add("rack","东街晾伞架",RACK,"rack",0,2.48)
	_add("return","避雨坪",Vector3(0,0,7),"return",0,2.38)
	for gate in Paths.GATES:
		var g:Array=Paths.GATES[gate]
		_add("end/"+gate,g[3],g[0]-g[1]*11.5,"end",0,3.18)

func _add(id:String,label:String,p:Vector3,kind:String,index:int,d:float) -> void:
	var data:={"id":TAG+id,"key":id,"title":label,"pos":p,"kind":kind,"index":index,"range":d}
	stops.append(data)
	by_id[id]=data

func reset() -> void:
	var lights:=[]
	var tales:=[]
	var work:=[]
	for i in 20:lights.append(i not in [2,8,14,18])
	for i in 12:tales.append(false)
	for i in 8:work.append(false)
	state={"contract":"GT-D1.1-N","owner":"40_bluecloth","schema":4,"stage":0,
		"lamps":lights,"cloth":[true,false,true,false,true,true,true,true],"notes":tales,"craft":work,
		"rain":.88,"raining":true,"damp":.76,"jar":.43,"pots":[.27,.33,.58],"dry":0.,"night":.86,"servings":0,"gifts":0}
	last_error=""
	last_event=""
	revision+=1

func _number(q:Variant) -> bool:
	return (q is float or q is int) and is_finite(float(q))

func _upgrade(record:Dictionary) -> Dictionary:
	# 只接续本组较早的单水位格式。新版缺字段绝不补填。
	if _number(record.get("schema")) and record.schema==3 and not record.has("pots") and _number(record.get("jar")):
		var upgraded:=record.duplicate(true)
		upgraded.pots=[record.jar,record.jar,record.jar]
		upgraded.schema=4
		return upgraded
	return record

func check(record:Dictionary) -> String:
	var candidate:=_upgrade(record)
	for key:String in state:
		if not candidate.has(key):return "40_bluecloth/"+key+" 缺字段"
	for key in candidate:
		if not state.has(key):return "40_bluecloth/"+str(key)+" 未识别字段"
	for key in ["contract","owner"]:
		if not candidate[key] is String or candidate[key]!=state[key]:return "40_bluecloth/"+key+" 来源或版本不符"
	if not _number(candidate.schema) or candidate.schema!=4:return "40_bluecloth/schema 版本不符"
	for key in ["stage","servings","gifts"]:
		var v:Variant=candidate[key]
		if not _number(v) or float(v)!=floor(float(v)) or v<0 or v>(6 if key=="stage" else 1):
			return "40_bluecloth/"+key+" 非法计数"
	for key in ["lamps","cloth","notes","craft"]:
		if not candidate[key] is Array or candidate[key].size()!=state[key].size(): return "40_bluecloth/"+key+" 数量不符"
		for i in candidate[key].size():
			if not candidate[key][i] is bool:return "40_bluecloth/%s[%d] 应为开关"%[key,i]
	for key in ["rain","damp","jar","night","dry"]:
		var v:Variant=candidate[key]
		if not _number(v) or v<0. or v>1.:return "40_bluecloth/"+key+" 非法范围"
	if not candidate.pots is Array or candidate.pots.size()!=3:return "40_bluecloth/pots 数量不符"
	for i in 3:
		var v:Variant=candidate.pots[i]
		if not _number(v) or v<0. or v>1.:return "40_bluecloth/pots[%d] 非法水位"%i
	if not candidate.raining is bool:return "40_bluecloth/raining 应为开关"
	var stage:=int(candidate.stage)
	if int(candidate.servings)!=(1 if stage>=4 else 0):return "40_bluecloth/servings 与送餐状态矛盾"
	if int(candidate.gifts)!=(1 if stage>=6 else 0):return "40_bluecloth/gifts 与回礼状态矛盾"
	if stage<2 and candidate.cloth[1]:return "40_bluecloth/cloth[1] 尚未领伞"
	if stage<4 and candidate.dry>0.:return "40_bluecloth/dry 尚未晾伞"
	if stage>=5 and candidate.dry<.999:return "40_bluecloth/dry 取伞时尚未干透"
	return ""

func restore(data:Dictionary) -> bool:
	last_error=check(data)
	if not last_error.is_empty():return false
	var next:=_upgrade(data).duplicate(true)
	for key in ["schema","stage","servings","gifts"]:next[key]=int(next[key])
	for key in ["rain","damp","jar","night","dry"]:next[key]=float(next[key])
	state=next
	last_event=""
	revision+=1
	return true

func advance(dt:float) -> void:
	state.rain=move_toward(state.rain,1. if state.raining else 0.,dt*.235)
	state.damp=move_toward(state.damp,state.rain,dt*(.085 if state.raining else .039))
	if state.cloth[2]:state.jar=minf(1.,state.jar+dt*state.rain*.0028)
	for i in 3:
		if state.cloth[[4,5,7][i]]:
			state.pots[i]=minf(1.,state.pots[i]+dt*state.rain*[.0022,.0026,.0024][i])
	if state.stage==4:
		if state.rain<.1:state.dry=minf(1.,state.dry+dt*.11)
		elif state.rain>.57:state.dry=maxf(0.,state.dry-dt*.035)

func goal() -> Dictionary:return by_id[GOALS[state.stage]]

func near(p:Vector3) -> Array:
	var found:=[]
	if not p.is_finite():return []
	for item:Dictionary in stops:
		if absf(item.pos.y-p.y)>.84:continue
		var dist:=p.distance_to(item.pos)
		if dist>item.range:continue
		if item.kind=="rack" and state.stage<4:continue
		if item.key=="silk/02" and state.stage>=2:continue
		var score:=dist
		if item.key==GOALS[state.stage]:score-=5.
		if item.kind in ["story","craft"]:score+=.12
		found.append([score,item])
	found.sort_custom(func(a,b):return a[0]<b[0])
	var result:=[]
	for row in found:result.append(row[1])
	return result

func prompt(q:Dictionary) -> String:
	if q.is_empty():return ""
	var i:int=q.index
	match q.kind:
		"lamp":return ("熄灭" if state.lamps[i] else "点亮")+" · "+q.title
		"silk":
			if i==1:return "借一把长伞"
			if i==3:return ("分开" if state.cloth[i] else "合上")+" · "+q.title
			return ("收起" if state.cloth[i] else "展开")+" · "+q.title
		"story":return "细看 · "+q.title
		"craft":return ("回看 · "+q.title) if state.craft[i] else ROLES[i][0]
		"meal":return "提起食盒" if state.stage==2 else "看看外摊"
		"tea":return "送上热食" if state.stage==3 else "并盏茶馆"
		"rack":return "取回干伞" if state.stage==4 and state.dry>=1. else "查看晾伞架"
		"return":return "放下回礼" if state.stage==5 else "保存并结束旅程"
		"end":return q.title+" · 标出回程"
	return ""

func _event(id:String,text:String,cue:="chime",changed:=false) -> Dictionary:
	if changed:revision+=1
	last_event=id
	return {"id":id,"text":text,"cue":cue,"changed":changed}

func umbrella() -> Dictionary:
	if state.stage<2:return _event("hint","借伞处在晒棚对面。")
	if state.stage==4:return _event("hint","东街已替你挂起长伞。")
	state.cloth[1]=not state.cloth[1]
	return _event("umbrella","长伞撑开了。" if state.cloth[1] else "收拢伞骨。","silk",true)

func action(q:Dictionary) -> Dictionary:
	if q.is_empty():return {}
	var i:int=q.index
	match q.kind:
		"lamp":
			state.lamps[i]=not state.lamps[i]
			return _event("light",q.title+(" · 燃起" if state.lamps[i] else " · 熄了"),"bell",true)
		"silk":
			if i==1:
				if state.stage==0:return _event("hint","晒棚的湿绢还挂在雨里。先去对街搭把手。")
				if state.stage!=1:return _event("hint","长伞只有一把。")
				state.stage=2
				state.cloth[1]=true
				return _event("borrow","撑开长伞。外摊的食盒正等人送到桥那边。","silk",true)
			state.cloth[i]=not state.cloth[i]
			if i==0 and state.stage==0:
				state.stage=1
				return _event("furl","绢帘离开了积水。对街的伞行留了一把长伞。","silk",true)
			return _event("fold",q.title+(" · 展开" if state.cloth[i] else " · 收起"),"silk",true)
		"meal":
			if state.stage<2:return _event("hint","藕圆轻轻撞着盒盖。给我们借把伞，汤就不会凉。")
			if state.stage!=2:return _event("hint","这一屉已送出，下一锅正慢慢煨着。")
			if not state.cloth[1]:return _event("hint","撑开长伞，护住这盒热汤。")
			state.stage=3
			return _event("carry","提梁暖着手心。过桥后向右，送到并盏茶馆。","lid",true)
		"tea":
			if state.stage<3:return _event("hint","桌上留着两个碗位，外街的藕圆快出锅了。")
			if state.stage>=4:return _event("hint","两盏相对，汤还温着。")
			state.stage=4
			state.servings=1
			state.raining=false
			state.dry=0.
			state.cloth[1]=true
			return _event("served","两颗藕圆碰了碰碗。坐一会吧，伞替你晾在东街了。","tea",true)
		"rack":
			if state.stage!=4:return _event("hint","伞绳还在摇，竹签上只剩一滴水。")
			if state.rain>.1 or state.raining:return _event("hint","雨丝还在落。等雨歇，再来收伞。")
			if state.dry<1.:return _event("hint","伞沿还带着水珠，已晾干 %d%%。"%floori(100.*state.dry))
			state.stage=5
			state.cloth[1]=false
			return _event("collected","取回干伞。茶馆在提盒里放了一份桂花回礼。","silk",true)
		"return":
			if state.stage==5:
				state.stage=6
				state.gifts=1
				return _event("finished","把桂花藕圆留在坪边。今夜迟归的人也有一盏热汤。","tea",true)
			return _event("exit","要在避雨坪歇下吗？")
		"craft":
			var fresh:bool=not state.craft[i]
			state.craft[i]=true
			if i==5 and fresh:state.pots[2]=minf(1.,state.pots[2]+.075)
			return _event("craft",ROLES[i][1],"lid" if i in [2,3,5] else "silk",fresh)
		"story":
			var fresh:bool=not state.notes[i]
			state.notes[i]=true
			return _event("story",TALES[i][2]+"　"+TALES[i][3],"chime",fresh)
		"end":return _event("wayback","此行至此。沿亮起的回程线回避雨坪，随时可以取消。","bell")
	return {}
