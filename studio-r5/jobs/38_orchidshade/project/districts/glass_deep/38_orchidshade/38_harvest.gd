extends RefCounted

const NS:="38_orchidshade/"
const FORMAT:="38_orchidshade/果笺1"
const DRY_TIME:=4.8
const LOW:=NS+"peach"
const HIGH:=NS+"pear"
const SPECIES:=["绯桃","秋梨","朱柿","青梅","紫李","金杏","灯榴","香橘"]
const SMALL:=["persimmon","plum","damson","apricot","garnet","citron"]
const DELIGHTS:=[
	"朱柿摊在掌心，薄皮下面像藏了一盏灯。留一枚做柿饼。",
	"青梅还带着凉意。把它埋进盐中，过冬也有酸香。",
	"紫李有一层白霜。轻轻拭开，露出紫得发亮的一弯月。",
	"金杏一掰就分成两半，空下的小窝刚好盛一滴蜜。",
	"灯榴籽挤得热闹。拣几颗搁到席上，给梨儿做颗小印。",
	"橘皮一折，指尖沾了香。晒干后收进茶罐。"]
const SEASONS:=["秋熟","春花"]
const CHAPTERS:=["寻果","清泉洗选","薄切","入屉晒蜜","收脯","留客一碟"]
const NOTES:=[
	["花印",Vector3(4.54,0,-5.5),"果筐边那一圈粉，是桃儿摇落的花。它托蜂儿带话，先尝朝东的一枝。"],
	["秤砣",Vector3(8.45,0,-9.2),"秤星磨平了两颗。旧掌柜每包总多添两片，算是山路上的脚钱。"],
	["双结",Vector3(-7.72,0,-10.4),"扶手缠两道麻结。低的一道，留给第一次上架的孩子。"],
	["护根",Vector3(-10.6,0,-17.7),"梨根上抹的湿苔挡过三次旱。只掬水，别揭它的绿被。"],
	["花信",Vector3(-16.7,0,-11.9),"春来第一封花信总夹在茶盏里。看完，翻过花历，秋梨还会在原处等你。"],
	["鸣瓮",Vector3(19.7,0,11.3),"山水入瓮，有细小的回响。蜜铺凭这声音辨出哪道渠又堵了。"],
	["旧种",Vector3(-17.4,0,19.2),"老枝只剩三寸，仍能借砧木过冬。园里歪着冠的几棵，都是同一位祖母。"],
	["归雁",Vector3(3.1,0,7.7),"过路的雁叼走过最后一片梨脯。自那以后，归途总另放一碟。"],
	["桥钉",Vector3(-12.2,4.65,-32),"桥钉换成了木楔。涨水时先让出半寸，旧桥便能多留一年。"],
	["泉眼",Vector3(1.96,0,-37.3),"洞顶漏下一缕金光，桃根拦了一半，余下那一半刚够照亮水纹。"],
	["落青",Vector3(30.6,0,-6.4),"风口先落的青梅，留给盐坛。路上有酸，蜜才不会显得太满。"],
	["合席",Vector3(-9.4,0,27.5),"席上少一双筷子，是梨儿特意借走的。它说，下回请桃儿同来。"]
]

var data:Dictionary={}
var error:=""

func _init():
	data=fresh()

func fresh() -> Dictionary:
	return {"format":FORMAT,"picked":[],"phase":0,"season":0,"dry":0.,"pouch":0,"shared":false,"letters":[],"tasted":[]}

func validate(s:Dictionary) -> String:
	for key in fresh().keys():
		if not s.has(key):
			return "果笺缺字段 /"+key
	if not s.format is String or s.format!=FORMAT:
		return "果笺版式 /format"
	for item in ["picked","letters","tasted"]:
		if not s[item] is Array:
			return "果笺列表 /"+item
		var unique:={}
		for id in s[item]:
			if not id is String or unique.has(id):
				return "果笺重复 /"+item
			unique[id]=true
			if item=="picked" and id not in [LOW,HIGH]:
				return "果笺采收来源 /picked"
			if item=="letters" and not id in note_ids():
				return "果笺来信 /letters"
			if item=="tasted" and id not in [NS+"tea",NS+"nectar",NS+"seeds",NS+"feast",NS+"springwell"] and id not in tasting_ids():
				return "果笺停留 /tasted"
	for key in ["season","phase","pouch","dry"]:
		if not (s[key] is int or s[key] is float) or not is_finite(s[key]):
			return "果笺数值 /"+key
		if key!="dry" and s[key]!=floorf(s[key]):
			return "果笺整数 /"+key
	if not s.shared is bool:
		return "果笺共享 /shared"
	if s.season<0 or s.season>1:
		return "果笺时节越界 /season"
	if s.pouch<0 or s.pouch>1:
		return "果笺重复结算 /pouch"
	if s.phase<0 or s.phase>5:
		return "果笺阶段越界 /phase"
	if (s.picked.size()==2)!=(s.phase>0):
		return "果笺采收与工序冲突 /picked"
	if s.dry<0 or s.dry>DRY_TIME or (s.phase<4 and s.dry!=0):
		return "果笺晒时 /dry"
	if s.phase==5 and s.dry<DRY_TIME:
		return "果笺晒时不足 /dry"
	if (s.phase==5)!=s.shared or (s.phase==5)!=(s.pouch==1):
		return "果笺重复结算 /pouch"
	return ""

func note_ids() -> Array:
	var a:=[]
	for i in NOTES.size():
		a.append(NS+"note%02d"%i)
	return a

func tasting_ids() -> Array:
	var ids:=[]
	for kind in SMALL:
		ids.append(NS+kind)
	return ids

func tried() -> int:
	var num:=0
	for id in tasting_ids():
		if data.tasted.has(id):
			num+=1
	return num

func restore(s:Dictionary) -> bool:
	error=validate(s)
	if not error.is_empty():
		return false
	data=s.duplicate(true)
	for key in ["phase","season","pouch"]:
		data[key]=int(data[key])
	return true

func snapshot() -> Dictionary:
	return data.duplicate(true)

func tick(delta:float) -> bool:
	if data.phase==4 and data.dry<DRY_TIME:
		data.dry=minf(DRY_TIME,data.dry+maxf(0,delta))
		return data.dry>=DRY_TIME
	return false

func lead() -> String:
	if data.season==1:
		return "看花去　·　再翻花历回到秋熟"
	if data.phase==0:
		if data.picked.has(LOW):
			return "沿左边的木阶登高，摘一枚梨"
		if data.picked.has(HIGH):
			return "顺着落花，去绯露铺檐下找桃"
		return "沿落花走，看看檐下的熟桃"
	if data.phase==4 and data.dry<DRY_TIME:
		return "等蜜色浮起　%0.1f 秒"%(DRY_TIME-data.dry)
	return ["","回绯露铺，在左边清泉洗选","往右一步，在青砧薄切","将果片铺进右手晒屉","收起蜜脯，给来客留一碟","蜜脯已装好　·　去谷口留档或继续赏园"][data.phase]

func action(id:String) -> Dictionary:
	var text:=""
	var changed:=false
	var effect:="touch"
	if id in [LOW,HIGH]:
		if data.picked.has(id):
			text="这根枝条已经收过果了。"
		elif data.season==1:
			text="枝头刚开花。翻到秋熟再来采吧。"
		else:
			data.picked.append(id)
			data.phase=1 if data.picked.size()==2 else 0
			text="绯桃入篓　·　果皮还带着霜" if id==LOW else "秋梨入篓　·　高处的风很甜"
			changed=true
			effect="pluck"
	elif id in [NS+"wash",NS+"cut",NS+"sun"]:
		var expect:int={NS+"wash":1,NS+"cut":2,NS+"sun":3}[id]
		if data.phase==expect:
			data.phase+=1
			text=["","清水把桃绒轻轻带走了","三分薄，两分厚，厚的留给梨儿","桃梨相间，铺在暖风里"][expect]
			effect=["","wash","cut","tray"][expect]
			changed=true
		elif id==NS+"sun" and data.phase==4 and data.dry>=DRY_TIME:
			data.phase=5
			data.pouch=1
			data.shared=true
			changed=true
			text="带走一包蜜脯，留一碟给桃儿和梨儿。"
			effect="give"
		elif data.phase<expect:
			text=lead()
		elif data.phase==4:
			text=lead()
		elif data.phase==5:
			text="一碟留客，一包在身。"
		else:
			text="这道工序做过了。"+lead()
	elif id==NS+"calendar":
		data.season=1-data.season
		text="花历翻到"+SEASONS[data.season]+"，果篓里的收成还在。"
		effect="turn"
		changed=true
	elif id in tasting_ids():
		if data.season==0 and not data.tasted.has(id):
			var idx:=tasting_ids().find(id)
			data.tasted.append(id)
			text=DELIGHTS[idx]
			effect="pluck"
			changed=true
		else:
			text="留待下一季。"
	elif id in note_ids():
		text=NOTES[note_ids().find(id)][2]
		effect="turn"
		if not data.letters.has(id):
			data.letters.append(id)
			changed=true
	elif id in [NS+"tea",NS+"nectar",NS+"seeds",NS+"feast",NS+"springwell"]:
		text={NS+"tea":"归燕茶温。花历挂在窗旁，翻一页，就又是春天。",NS+"nectar":"金桂蜜有一点酸，最合晚熟的梨。",NS+"seeds":"留一把种，明年还有新树可看。",NS+"feast":"桃儿和梨儿来过了，盘底压着一片花瓣。" if data.shared else "树下空着两副碗筷。晒好蜜脯再来。",NS+"springwell":"低头听泉，头顶有人过桥。"}[id]
		if not data.tasted.has(id):
			data.tasted.append(id)
			changed=true
	return {"id":id,"text":text,"changed":changed,"sound":effect}
