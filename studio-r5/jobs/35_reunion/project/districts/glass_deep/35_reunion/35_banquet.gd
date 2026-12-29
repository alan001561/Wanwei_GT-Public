extends RefCounted

## 只有房主调用 apply。席签在房间内稳定，网络号只存在于传输层。
const PREFIX := "35_reunion/"
const OWNER := "35_reunion"
const VERSION := 5
const HOST := "35_reunion/guest_1"
const MENUS := ["金桂初逢", "青荷听雨", "琥珀归舟"]
const DISHES := [
	"双层桂花糕","浮玉小圆羹","雪衣米串",
	"荷叶青团","莲子清露","碧芽糍粑",
	"焦糖酥饼","赤蜜汤圆","琥珀米签"
]
const HERBS := ["桂花","糯米","清露","麦芽糖"]
const PRICES := [
	[1,2,0,0],[2,1,0,0],[1,1,0,0],
	[1,2,1,0],[1,1,2,0],[2,1,1,0],
	[1,1,0,2],[1,2,1,1],[2,1,0,1]
]
const SPIRITS := ["桂圆儿","莲舟客","糖舟婆婆"]
const LETTERS := [
	"“我原是锅边最小的那颗圆子。你数了四双筷子，又给迟来的我添了碗。听，远廊的灯也醒了。”",
	"“我从裂隙捎来一瓢雨。桂叶合起时，娘说那是我的小船。今夜有人替我系好了缆。”",
	"“从前一勺糖要分给整条街。我把灶火藏进这颗米团，想家的路上，含着它慢慢走。”"
]
const JOBS := {"pick":0, "rice":1, "spring":2, "malt":3}
const SITES := {"pick":"pick","rice":"rice","spring":"spring","malt":"malt",
	"lay":"table","seat":"table","stand":"table","cook":"stove",
	"serve":"table","letter":"letter","ring":"bell","clear":"table"}
const GUESTS := ["35_reunion/guest_1","35_reunion/guest_2","35_reunion/guest_3","35_reunion/guest_4"]
const NAMES := ["东家","松烟","暮雪","秋岚"]
const KEYS := ["schema","owner","players","chairs","menu","plates","completed","reply",
	"ending","serial","deals","harvest","made","served","requests","revision"]
var data: Dictionary

func _init() -> void:
	data = {
		"schema":VERSION, "owner":OWNER,
		"players":{}, "chairs":["","","",""], "menu":-1, "plates":[false,false,false],
		"completed":[0,0,0], "reply":false, "ending":false, "serial":0, "deals":{},
		"harvest":[0,0,0,0], "made":_empty_dishes(), "served":_empty_dishes(),
		"requests":{}, "revision":0
	}
	join(HOST)

func _empty_dishes() -> Array:
	return [0,0,0,0,0,0,0,0,0]

static func display(id: String) -> String:
	return NAMES[GUESTS.find(id)] if GUESTS.has(id) else "空席"

static func formula(dish: int) -> String:
	var parts := PackedStringArray()
	if dish >= 0 and dish < DISHES.size():
		for i in 4:
			if PRICES[dish][i] > 0:
				parts.append(HERBS[i]+str(PRICES[dish][i]))
	return "　".join(parts)

func join(who: String) -> bool:
	if who not in GUESTS:
		return false
	if not data.players.has(who):
		data.players[who] = {"bag":[0,0,0,0],"dishes":_empty_dishes(),"online":true,"last":-1}
		data.requests[who] = {"sequence":0,"response":{}}
	data.players[who].online = true
	data.revision += 1
	return true

## 仅给无原签的新来客使用。旧昵称可重用，旧食盒仍属原席，不能转赠给新人。
func join_new(who: String) -> bool:
	if who not in GUESTS or who==HOST:return false
	if not data.players.has(who):return join(who)
	var old: Dictionary=data.players[who]
	if old.online or ticket_for(who)!="":return false
	if not data.has("sealed"):data.sealed={}
	var archive: Dictionary=data.sealed.get(who,{"bag":[0,0,0,0],"dishes":_empty_dishes(),"visits":0})
	for j in 4:archive.bag[j]+=old.bag[j]
	for j in 9:archive.dishes[j]+=old.dishes[j]
	archive.visits+=1
	data.sealed[who]=archive
	_release(who)
	data.players.erase(who)
	data.requests.erase(who)
	return join(who)

func leave(who: String,release := false) -> void:
	if not data.players.has(who):
		return
	if not data.players[who].online and (not release or who not in data.chairs):
		return
	data.players[who].online = false
	for ticket in data.deals.keys():
		var offer: Dictionary = data.deals[ticket]
		if who in [offer.giver,offer.receiver]:
			data.deals.erase(ticket)
	if release:
		_release(who)
	data.revision += 1

func _release(who: String) -> void:
	var old: int=data.chairs.find(who)
	if old >= 0:
		data.chairs[old] = ""

func snapshot() -> Dictionary:
	return data.duplicate(true)

static func _number(value: Variant,lo: int,hi: int) -> bool:
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	return is_finite(value) and value == floor(value) and value >= lo and value <= hi

static func _array_error(value: Variant,n: int,field: String,cap := 100000000) -> String:
	if typeof(value)!=TYPE_ARRAY or value.size()!=n:
		return field
	for i in n:
		if not _number(value[i],0,cap):
			return field+"["+str(i)+"]"
	return ""

## 账本不变量。已做成品等于所有人的随身餐盒与累计上桌之和。
static func audit(s: Dictionary) -> String:
	var raw := [0,0,0,0]
	var food: Array = s.served.duplicate()
	for old in s.get("sealed",{}).values():
		for j in 4:raw[j]+=int(old.bag[j])
		for j in 9:food[j]+=int(old.dishes[j])
	for who in s.players:
		for j in 4:
			raw[j]+=int(s.players[who].bag[j])
		for j in 9:
			food[j]+=int(s.players[who].dishes[j])
	for j in 9:
		if food[j]!=s.made[j]:
			return "made["+str(j)+"]"
		for k in 4:
			raw[k]+=int(PRICES[j][k])*int(s.made[j])
	for j in 4:
		if raw[j]!=s.harvest[j]:
			return "harvest["+str(j)+"]"
	for m in 3:
		for k in 3:
			var pending: int = 1 if s.menu==m and s.plates[k] and not s.reply else 0
			if s.served[m*3+k]!=s.completed[m]+pending:
				return "served["+str(m*3+k)+"]"
	return ""

static func validate(s: Dictionary) -> String:
	for key in KEYS:
		if not s.has(key):
			return key
	if s.schema!=VERSION:return "schema"
	if s.owner!=OWNER:return "owner"
	for k in ["players","requests","deals"]:
		if typeof(s[k])!=TYPE_DICTIONARY:return k
	if not s.players.has(HOST) or s.players.size()>4:return "players"
	if s.requests.size()!=s.players.size():return "requests"
	for k in ["revision","serial"]:
		if not _number(s[k],0,2147483600):return k
	if not _number(s.menu,-1,2):return "menu"
	for k in ["plates","chairs"]:
		if typeof(s[k])!=TYPE_ARRAY or s[k].size()!=(3 if k=="plates" else 4):return k
	if typeof(s.ending)!=TYPE_BOOL:return "ending"
	if typeof(s.reply)!=TYPE_BOOL:return "reply"
	for k in ["harvest","made","served","completed"]:
		var err := _array_error(s[k],{"harvest":4,"made":9,"served":9,"completed":3}[k],k)
		if err!="":return err
	for b in s.plates:
		if typeof(b)!=TYPE_BOOL or (b and s.menu==-1):return "plates"
	if s.reply and (s.menu<0 or s.plates.has(false) or s.completed[int(s.menu)]==0):return "reply"
	if s.ending and s.completed.max()==0:return "ending"
	if s.has("sealed"):
		if typeof(s.sealed)!=TYPE_DICTIONARY or s.sealed.size()>3:return "sealed"
		for who in s.sealed:
			if who not in GUESTS or who==HOST:return "sealed.id"
			var old: Variant=s.sealed[who]
			if typeof(old)!=TYPE_DICTIONARY or not _number(old.get("visits"),1,2147483600):return "sealed."+who+".visits"
			for field in ["bag","dishes"]:
				var issue:=_array_error(old.get(field),4 if field=="bag" else 9,"sealed."+who+"."+field)
				if issue!="":return issue
	for who in s.players:
		if who not in GUESTS:return "players.id"
		var p: Variant=s.players[who]
		if typeof(p)!=TYPE_DICTIONARY:return "players."+who
		for k in ["bag","dishes","online","last"]:
			if not p.has(k):return "players."+who+"."+k
		var err := _array_error(p.bag,4,"players."+who+".bag",24)
		if err!="":return err
		err=_array_error(p.dishes,9,"players."+who+".dishes",99)
		if err!="":return err
		if typeof(p.online)!=TYPE_BOOL or not _number(p.last,-1,8):return "players."+who
		# 旧档允许没有交付记录。最多保留一笔，避免历史消息无限增长。
		if p.has("delivery"):
			var sent: Variant=p.delivery
			var where: String="players."+who+".delivery"
			if typeof(sent)!=TYPE_DICTIONARY or not _number(sent.get("dish"),0,8):return where+".dish"
			if typeof(sent.get("ticket"))!=TYPE_STRING or not sent.ticket.begins_with(PREFIX+"gift_"):return where+".ticket"
			var serial_string: String=sent.ticket.trim_prefix(PREFIX+"gift_")
			if not serial_string.is_valid_int() or int(serial_string)<1 or int(serial_string)>s.serial or s.deals.has(sent.ticket):return where+".ticket"
			if sent.get("giver") not in GUESTS or sent.get("receiver") not in GUESTS:return where+".participants"
			if sent.giver==sent.receiver or who not in [sent.giver,sent.receiver]:return where+".participants"
		var r: Variant=s.requests.get(who)
		if typeof(r)!=TYPE_DICTIONARY or not _number(r.get("sequence"),0,2147483600) or typeof(r.get("response"))!=TYPE_DICTIONARY:
			return "requests."+who
		if r.sequence>0:
			if typeof(r.response.get("ok"))!=TYPE_BOOL or typeof(r.response.get("text"))!=TYPE_STRING:
				return "requests."+who+".response"
			if r.response.get("sequence")!=r.sequence or typeof(r.response.get("action"))!=TYPE_STRING:
				return "requests."+who+".response.sequence"
			if r.has("choice") and typeof(r.choice)!=TYPE_STRING:
				return "requests."+who+".choice"
	for who in s.chairs:
		if who=="":
			continue
		if not s.players.has(who) or s.chairs.count(who)>1 or s.menu<0:return "chairs"
	var involved := []
	for ticket in s.deals:
		if typeof(ticket)!=TYPE_STRING or not ticket.begins_with(PREFIX+"gift_"):return "deals.id"
		var d: Variant=s.deals[ticket]
		if typeof(d)!=TYPE_DICTIONARY or not _number(d.get("dish"),0,8):return "deals.dish"
		for k in ["giver","receiver"]:
			if not s.players.has(d.get(k)) or d[k] in involved or not s.players[d[k]].online:return "deals."+k
			involved.append(d[k])
		for k in ["sent","accepted"]:
			if typeof(d.get(k))!=TYPE_BOOL:return "deals."+k
		if d.sent and d.accepted:return "deals.done"
		if s.players[d.giver].dishes[int(d.dish)]<=0:return "deals.stock"
	return audit(s)

func restore(s: Dictionary,local := true) -> String:
	var problem := validate(s)
	if problem!="":
		return problem
	var fresh := s.duplicate(true)
	# JSON 读回的整数可能为浮点，先归一化，避免数组下标及票号改变。
	for k in ["revision","serial","menu","schema"]:
		fresh[k]=int(fresh[k])
	for k in ["harvest","made","served","completed"]:
		for i in fresh[k].size():fresh[k][i]=int(fresh[k][i])
	for old in fresh.get("sealed",{}).values():
		old.visits=int(old.visits)
		for k in ["bag","dishes"]:
			for i in old[k].size():old[k][i]=int(old[k][i])
	for who in fresh.players:
		var p: Dictionary=fresh.players[who]
		for k in ["bag","dishes"]:
			for i in p[k].size():p[k][i]=int(p[k][i])
		p.last=int(p.last)
		if p.has("delivery"):p.delivery.dish=int(p.delivery.dish)
		fresh.requests[who].sequence=int(fresh.requests[who].sequence)
		if fresh.requests[who].sequence>0:
			fresh.requests[who].response.sequence=fresh.requests[who].sequence
		if local:p.online=who==HOST
	for d in fresh.deals.values():
		d.dish=int(d.dish)
	if local:fresh.deals.clear()
	data=fresh
	return ""

func next(who: String) -> int:
	return int(data.requests[who].sequence)+1 if data.requests.has(who) else 1

func ticket_for(who: String) -> String:
	for key in data.deals:
		var d: Dictionary=data.deals[key]
		if who in [d.giver,d.receiver]:return key
	return ""

func delivery_text(who: String,ticket: String) -> String:
	var delivery: Dictionary=data.players.get(who,{}).get("delivery",{})
	if ticket=="" or delivery.get("ticket")!=ticket:return ""
	return "两心相赠　"+DISHES[delivery.dish]+"已交到"+display(delivery.receiver)+"手上"

func available(who: String,dish: int) -> int:
	if not data.players.has(who) or dish<0 or dish>=9:return 0
	var total: int=data.players[who].dishes[dish]
	var key:=ticket_for(who)
	if key!="":
		var g: Dictionary=data.deals[key]
		if g.giver==who and g.dish==dish:total-=1
	return total

func suggested(who: String) -> int:
	if data.menu<0:return 0
	for j in 3:
		var dish: int=int(data.menu)*3+j
		if not data.plates[j] and available(who,dish)==0:return dish
	return int(data.menu)*3

func result(ok: bool,text: String) -> Dictionary:
	return {"ok":ok,"text":text}

## 同一席签和请求号还须对应同一道菜、同一席位或赠笺。
## 只记参与裁决的字段，不保留网络发来的任意附加内容。
static func choice(cmd: String,args: Dictionary) -> String:
	var index: int=int(args.index) if _number(args.get("index"),0,8) else -1
	match cmd:
		"lay","seat","cook","serve":
			return str(index)
		"offer":
			return str(index)+"/"+str(GUESTS.find(args.get("to","")))
		"confirm","cancel":
			var key: Variant=args.get("ticket","")
			return key if typeof(key)==TYPE_STRING and key.length()<=64 else ""
	return ""

static func same_request(last: Dictionary,cmd: String,value: String) -> bool:
	if last.get("response",{}).get("action","")!=cmd:return false
	# 旧版档里没有操作参数。不能把未知参数的历史成功当作新请求成功。
	return last.get("choice",null)==value if value!="" else last.get("choice","")==""

func apply(who: String,sequence: int,cmd: String,args: Dictionary={},reach := true) -> Dictionary:
	if not data.players.has(who) or not data.players[who].online:
		return result(false,"这张席签还没入席")
	var previous: Dictionary=data.requests[who]
	var value:=choice(cmd,args)
	if sequence==previous.sequence and sequence>0:
		if not same_request(previous,cmd,value):
			return {"ok":false,"sequence":sequence,"action":cmd,"conflict":true,
				"text":"这张席签的上一笔内容不同，已按宴簿保留原结算"}
		var cached: Dictionary=previous.response.duplicate(true)
		cached["replay"]=true
		return cached
	if sequence!=previous.sequence+1:
		return {"ok":false,"sequence":sequence,"action":cmd,"conflict":true,
			"text":"席签次序已变，请同步后重试"}
	var res:=_decide(who,cmd,args) if reach else result(false,"再靠近一些，隔着岩层够不到")
	res["sequence"]=sequence
	res["action"]=cmd
	data.revision+=1
	data.requests[who]={"sequence":sequence,"choice":value,"response":res.duplicate(true)}
	return res

func _decide(who: String,cmd: String,args: Dictionary) -> Dictionary:
	var me: Dictionary=data.players[who]
	var index: int=int(args.get("index",-1)) if _number(args.get("index"),0,8) else -1
	if JOBS.has(cmd):
		var k: int=JOBS[cmd]
		var qty:=mini(5,24-int(me.bag[k]))
		if qty==0:return result(false,"竹篮已满，先去灶台吧")
		me.bag[k]+=qty
		data.harvest[k]+=qty
		return result(true,HERBS[k]+"入篮　＋"+str(qty))
	match cmd:
		"lay":
			if data.menu!=-1:return result(false,"桌上已有一席")
			if index<0 or index>2:return result(false,"请选择一套宴席")
			data.menu=index
			return result(true,"铺开锦席　"+MENUS[index]+"　四副碗筷都在")
		"seat":
			if data.menu<0:return result(false,"先把桌案摆好")
			if index<0 or index>3:return result(false,"没有这把椅子")
			if data.chairs[index]!="":
				return result(false,"这把椅子已经替"+display(data.chairs[index])+"留着了")
			_release(who)
			data.chairs[index]=who
			return result(true,"留好第 "+str(index+1)+" 席，可起身帮厨")
		"stand":
			if who not in data.chairs:return result(false,"尚未留座")
			_release(who)
			return result(true,"席位已空出")
		"cook":
			if index<0:return result(false,"这一味未记入食谱")
			if me.dishes[index]>=99:return result(false,"食盒已满")
			for j in 4:
				if me.bag[j]<PRICES[index][j]:
					return result(false,"还差"+HERBS[j]+str(PRICES[index][j]-me.bag[j])+"份")
			for j in 4:me.bag[j]-=PRICES[index][j]
			me.dishes[index]+=1
			me.last=index
			data.made[index]+=1
			return result(true,"起锅　"+DISHES[index]+"　装进提篮里了")
		"serve":
			if data.menu<0:return result(false,"先铺一桌锦席")
			if index<0 or int(index/3)!=data.menu:return result(false,"这道菜不在本席，请留给下一桌")
			if data.plates[index%3]:return result(false,"桌上已经有这道菜")
			if available(who,index)<=0:return result(false,"还没带来这道菜，或已留给朋友")
			me.dishes[index]-=1
			data.served[index]+=1
			data.plates[index%3]=true
			return result(true,DISHES[index]+"落席　"+str(data.plates.count(true))+" / 3")
		"letter":
			if data.menu<0 or data.plates.has(false):return result(false,"信笺上还空着，三味齐了再来")
			if data.reply:return result(false,"已收到这桌食灵的回笺")
			data.reply=true
			data.completed[data.menu]+=1
			return result(true,SPIRITS[data.menu]+"　"+LETTERS[data.menu])
		"ring":
			if data.completed.max()<1:return result(false,"风过铜钟，等一封食灵的回笺")
			if data.ending:return result(true,"所有的灯都还为归人留着")
			data.ending=true
			return result(true,"桂火长宴　·　尾声\n最后一盏灯亮在来路。有人把你那副碗筷，一直留到了天明。")
		"clear":
			if who!=HOST:return result(false,"收席由东家决定")
			if data.menu<0:return result(false,"桌案已收")
			if not data.reply and data.plates.has(true):return result(false,"还有客人等着，请先招待完这桌")
			data.chairs=["","","",""]
			data.menu=-1
			data.plates=[false,false,false]
			data.reply=false
			return result(true,"碗筷已收好，随时可以再开一桌")
		"offer":
			var target: Variant=args.get("to","")
			if target==who or not data.players.has(target) or not data.players[target].online:
				return result(false,"请选一位在场的朋友")
			if ticket_for(who)!="" or ticket_for(target)!="":return result(false,"先看完手中的赠笺")
			if available(who,index)<1:return result(false,"食盒里没有可送的这一味")
			data.serial+=1
			var ticket:=PREFIX+"gift_"+str(data.serial)
			data.deals[ticket]={"giver":who,"receiver":target,"dish":index,"sent":false,"accepted":false}
			return {"ok":true,"text":"赠笺已递出，双方各自确认后交付","ticket":ticket}
		"confirm","cancel":
			var ticket: Variant=args.get("ticket","")
			if typeof(ticket)!=TYPE_STRING or ticket=="" or ticket!=ticket_for(who):return result(false,"这张赠笺已失效")
			var g: Dictionary=data.deals[ticket]
			if cmd=="cancel":
				data.deals.erase(ticket)
				return result(true,"已撤回，菜仍在原食盒里")
			var flag: String="sent" if who==g.giver else "accepted"
			if g[flag]:return result(false,"你已确认过，等一等对方")
			if data.players[g.receiver].dishes[g.dish]>=99:return result(false,"收礼人的食盒已满")
			g[flag]=true
			if g.sent and g.accepted:
				data.players[g.giver].dishes[g.dish]-=1
				data.players[g.receiver].dishes[g.dish]+=1
				data.players[g.receiver].last=g.dish
				# 最先签字一方的请求回执只说明自己已签。交付事实在双方食盒同一笔落账。
				var delivery={"ticket":ticket,"dish":g.dish,"giver":g.giver,"receiver":g.receiver}
				data.players[g.giver].delivery=delivery
				data.players[g.receiver].delivery=delivery.duplicate()
				data.deals.erase(ticket)
				return {"ok":true,"text":delivery_text(who,ticket),
					"transferred":true,"ticket":ticket}
			return result(true,"已确认，另一方仍可撤回")
	return result(false,"没有这项席间操作")
