extends RefCounted
## 每次输入都是一次原子操作。宿主给同一操作传同一个票号，重传只回执。
const OWNER := "27_rootvault"
const REV := 3
const CAP := 18
const SOILS := ["松壤","塘泥","砂砾"]
const SHADES := ["向阳","半荫","深荫"]
const BORDERS := ["素木畦","篾编篱","青釉灯篱"]
const AROMAS := ["蜜橘与烤栗","新雪和青梅","雨后松针","荷露与米香","烤枣和赤糖","风铃花和白梨",
	"紫果与桂香","竹青和凉露","山莓与熟杏","嫩豆和新麦","稻穗与干草","蜜瓜和槐花"]
const SOFT_LIMIT := 999
const GROUPS := ["seeds","cuts","leaf","tea"]
const SINGLE := {
	"stock":["inspect","pick","divide"],"wild":["inspect","pick","divide"],
	"plot":["inspect","border","soil","shade","water","lift","plant","reap"],
	"story":["look","use"],"mist":["use"],"soil":["use","mix"],
	"brew":["use"],"seedbank":["use"],"store":["use","put","fetch","fetch_leaf"],
	"share":["use","share"],"return":["share","finish"],"gate":["back"]}
const LOCAL_TICKET := "@27_visit/"

var species: Array
var state: Dictionary
var warnings := PackedStringArray()
var clock_ms := -1
var ticket_count := 0
var receipt_lookup := {}

func _init(flower_table: Array) -> void:
	species=flower_table
	state=initial()

func zeros() -> Array:
	var items := []
	items.resize(12)
	items.fill(0)
	return items

func bag() -> Dictionary:
	return {"seeds":zeros(),"cuts":zeros(),"leaf":zeros(),"tea":zeros()}

func empty_bed(i: int) -> Dictionary:
	return {"herb":-1,"shade":i%3,"soil":i%3,"border":0,"moist":.44+float(i%3)*.14,
		"age":0.0,"care":0.0,"cut":false,"cycles":0,"cross":false,"dry":false}

func initial() -> Dictionary:
	var plots := []
	for i in 8:plots.append(empty_bed(i))
	return {"owner":OWNER,"schema":REV,"clock":0.0,"bag":bag(),"chest":bag(),"plots":plots,
		"held":{},"selected":0,"soil":0,"use_cut":false,"seen":zeros(),"harvests":zeros(),
		"brewed":zeros(),"shared":zeros(),"stories":zeros(),"wait":{},"journal":[],
		"receipt":[],"visit_serial":0,"walked":[],"moved":0,"endings":0,"last_tea":-1,"served_tea":-1,"panel":0}

func snapshot() -> Dictionary:
	return state.duplicate(true)

func _problem(key: String) -> void:
	if warnings.size()<48:warnings.append("27_rootvault."+key+" 缺失或越界，已恢复")

func _number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

func _field(src: Dictionary,k: String,fallback: Variant,prefix: String="",lo: float=0.,hi: float=9999999.) -> Variant:
	if src.has(k):
		var x: Variant=src[k]
		if (fallback is float or fallback is int) and _number(x) and float(x)>=lo and float(x)<=hi:
			if fallback is float:return float(x)
			if float(x)==floorf(float(x)):return int(x)
		elif typeof(x)==typeof(fallback) and (x is bool or x is Dictionary or x is Array or x is String):
			return x
	_problem(prefix+k)
	return fallback

func _restore_plot(src: Variant,i: int,key: String) -> Dictionary:
	var base := empty_bed(i)
	if not src is Dictionary:
		_problem(key)
		return base
	var limits := {"herb":[-1,11],"soil":[0,2],"shade":[0,2],"border":[0,2],"moist":[0,1],
		"age":[0,1],"care":[0,1.001],"cycles":[0,3]}
	for k in base:
		var lim: Array=limits.get(k,[0,1])
		base[k]=_field(src,k,base[k],key+".",lim[0],lim[1])
	if base.herb<0:
		base=clear_crop(base)
	elif base.cycles>=3:base.dry=true
	base.care=minf(base.age,base.care)
	return base

func _counts(src: Variant,key: String,maximum: int=SOFT_LIMIT) -> Array:
	var out := zeros()
	if src is Array and src.size()==12:
		for i in 12:
			var v: Variant=src[i]
			if _number(v) and float(v)>=0 and float(v)<=maximum and int(v)==float(v):
				out[i]=int(v)
			else:_problem("%s[%d]"%[key,i])
	else:_problem(key)
	return out

func restore(raw: Dictionary) -> bool:
	warnings.clear()
	if raw.get("owner","")!=OWNER or raw.get("schema",0)!=REV:
		_problem("owner/schema")
		return false
	var s := initial()
	for key in ["selected","soil","last_tea","panel","clock","moved","endings","use_cut"]:
		var maxs := {"selected":11,"soil":2,"last_tea":11,"panel":4,"clock":1.0e10}
		s[key]=_field(raw,key,s[key],"",-1 if key=="last_tea" else 0,maxs.get(key,9999999))
	for key in ["seen","harvests","brewed","shared","stories"]:
		s[key]=_counts(raw.get(key),key,1 if key=="seen" or key=="stories" else 9999999)
	for k in ["bag","chest"]:
		var source: Dictionary=_field(raw,k,{})
		for group in GROUPS:
			s[k][group]=_counts(source.get(group),k+"."+group,SOFT_LIMIT)
	var left := CAP
	for group in GROUPS:
		for j in 12:
			var qty: int=s.bag[group][j]
			if qty>left:
				_problem("bag."+group+"["+str(j)+"]")
				s.bag[group][j]=left
				s.chest[group][j]=mini(SOFT_LIMIT,s.chest[group][j]+qty-left)
			left-=s.bag[group][j]
	var plots: Array=_field(raw,"plots",[])
	if plots.size()!=8:_problem("plots.length")
	for i in 8:s.plots[i]=_restore_plot(plots[i] if plots.size()>i else null,i,"plots[%d]"%i)
	var ball: Dictionary=_field(raw,"held",{})
	if not ball.is_empty():
		var crop := _restore_plot(ball,0,"held")
		if crop.herb>=0:
			if ball.has("from_bed"):crop.from_bed=_field(ball,"from_bed",-1,"held.",-1,7)
			s.held=crop
	var wait: Dictionary=_field(raw,"wait",{})
	for k in wait:
		if k is String and k.begins_with(OWNER+".") and k.length()<64 and _number(wait[k]):
			s.wait[k]=clampf(wait[k],0.,s.clock+12)
	if raw.has("visit_serial"):
		s.visit_serial=_field(raw,"visit_serial",0,"",0,9007199254740990.)
	if raw.has("served_tea"):
		s.served_tea=_field(raw,"served_tea",-1,"",-1,11)
	if s.served_tea==-1 or s.shared[s.served_tea]==0:
		s.served_tea=-1
		for i in 12:
			if s.shared[i]>0:s.served_tea=i
	receipt_lookup.clear()
	for key in ["journal","receipt","walked"]:
		var items: Array=_field(raw,key,[])
		for item in items:
			if key=="journal" and s.journal.size()>=24:break
			if item is String and item.length()<=144:
				if key=="receipt":
					if receipt_lookup.has(item):continue
					receipt_lookup[item]=true
				if key=="walked" and item in s.walked:continue
				s[key].append(item)
			else:_problem(key)
	state=s
	clock_ms=-1
	return true

func total(pouch: Dictionary={}) -> int:
	var count := 0
	if pouch.is_empty():pouch=state.bag
	for key in GROUPS:
		for amount in pouch[key]:count+=int(amount)
	return count

func sum_of(group: String) -> int:
	var n := 0
	var a: Array=state.bag[group] if group in GROUPS else state[group]
	for v in a:n+=int(v)
	return n

func first(group: String) -> int:
	for k in 12:
		var j := (int(state.selected)+k)%12
		if state.bag[group][j]>0:return j
	return -1

func note(text: String) -> void:
	state.journal.push_front("%02d:%02d　%s"%[int(state.clock/60),int(state.clock)%60,text])
	if state.journal.size()>24:state.journal.pop_back()

func label(i: int) -> String:
	return species[i].name if i>=0 and i<12 else "空畦"

func target(p: Dictionary) -> float:
	var h: int=p.herb
	if h<0:return 0
	return [24.,16.][int(p.cut)] if p.cycles==0 else 19.

func care_at(p: Dictionary) -> float:
	if p.herb<0:return 0.
	var herb: Dictionary=species[p.herb]
	var light := maxf(0.,1.-absf(herb.shade-float(p.shade)*.5))
	var water := maxf(0.,1.-absf(herb.moist-p.moist)*1.12)
	# 两项相乘使同样充足的水在过强光下仍然减产
	return clampf(light*water*(1. if herb.soil==p.soil else .76),0.,1.)

func estimate(p: Dictionary) -> int:
	if p.herb<0 or p.dry:return 0
	var acc: float=p.care+(1.-p.age)*care_at(p)
	return clampi(1+int(floorf(4.59*acc))+(1 if p.cross else 0),1,6)

func stage(p: Dictionary) -> int:
	if p.herb<0:return -1
	if p.dry:return 3
	if p.age>=1.:return 2
	return 1 if p.age>=.32 else 0

func plant_scale(p: Dictionary) -> float:
	match stage(p):
		0:return .82+float(p.age)*.96
		1:return .83+(float(p.age)-.32)*.49
	return 1.

func transfer_reply(p: Dictionary,action: String,line: String,grain: bool=false) -> Dictionary:
	var r:=reply(true,line,action)
	r.crop={"herb":int(p.herb),"stage":stage(p),"factor":plant_scale(p),"grain":grain}
	return r

func tick_ms(stamp: int) -> float:
	if clock_ms<0:
		clock_ms=stamp
		return 0.
	if stamp<=clock_ms:return 0.
	var dt := minf(float(stamp-clock_ms)*.001,.5)
	clock_ms=stamp
	advance(dt)
	return dt

func advance(delta: float) -> void:
	if delta<=0 or not is_finite(delta):return
	var remaining := minf(120.,delta)
	while remaining>0.000001:
		var dt := minf(.25,remaining)
		remaining-=dt
		state.clock+=dt
		for i in 8:
			var p: Dictionary=state.plots[i]
			if p.herb<0 or p.dry or p.age>=1.:continue
			var neighbor: Dictionary=state.plots[i^1]
			if neighbor.herb>=0 and neighbor.herb!=p.herb and neighbor.age>=.32 and not neighbor.dry:
				p.cross=true
			var score := care_at(p)
			var amount := minf(1.-p.age,dt*(.67+.55*score)/target(p))
			p.age=minf(1.,p.age+amount)
			p.care=minf(p.age,p.care+amount*score)
			p.moist=maxf(.06,p.moist-(.0067-.00165*p.shade)*dt*[1.,.68,1.31][p.soil])

func clear_crop(p: Dictionary) -> Dictionary:
	var blank := empty_bed(0)
	for k in ["moist","soil","shade","border"]:blank[k]=p[k]
	return blank

func reply(ok: bool,text: String,fx: String="leaf") -> Dictionary:
	return {"ok":ok,"line":text,"fx":fx if ok else "fail","repeated":false}

func full(n: int) -> Dictionary:
	return reply(false,"还差 %d 格。去阴干楼寄存，枝叶会留在原处。"%maxi(1,total()+n-CAP))

func take_stock(site: Dictionary,action: String) -> Dictionary:
	var i: int=site.get("herb",site.i)
	if action=="inspect":
		state.seen[i]=1
		state.selected=i
		return reply(true,label(i)+"　"+species[i].hint,"paper")
	if action!="pick" and action!="divide":return reply(false,"靠近叶柄可采种或分株。")
	if total()>=CAP:return full(1)
	if state.wait.get(site.id,0)>state.clock:return reply(false,"给根芽一点时间，或去看看旁边那株。")
	var cutting := action=="divide"
	state.selected=i
	state.seen[i]=1
	state.use_cut=cutting
	var group := "cuts" if cutting else "seeds"
	state.bag[group][i]+=1
	state.wait[site.id]=state.clock+(7. if cutting else 3.)
	return reply(true,label(i)+("　分得一丛带根小苗" if cutting else "　收下一粒种子"),"divide" if cutting else "leaf")

func tend(index: int,action: String) -> Dictionary:
	var p: Dictionary=state.plots[index]
	var h: int=p.herb
	var selected: int=state.selected
	match action:
		"inspect":
			if h<0:return reply(false,"这里还没有种苗。")
			var herb: Dictionary=species[h]
			return reply(true,"%s喜%s、%s，适合水分约 %d%%。%s"%[label(h),
				SOILS[herb.soil],SHADES[roundi(herb.shade*2.)],roundi(herb.moist*100.),
				"已经有邻畦花粉。" if p.cross else "邻畦可种另一味。"],"paper")
		"border":
			p.border=(p.border+1)%3
			return reply(true,"搭好"+BORDERS[p.border]+"。草叶和土水都留在原处。","wood")
		"soil":
			p.soil=(p.soil+1)%3
			state.soil=p.soil
			return reply(true,"翻入"+SOILS[p.soil]+"，土色变了。","soil")
		"shade":
			p.shade=(p.shade+1)%3
			return reply(true,"调帘　"+SHADES[p.shade],"shade")
		"water":
			if p.moist>=.999:return reply(false,"畦里已经蓄足水了。")
			p.moist=minf(1.,p.moist+.24)
			return reply(true,"引泉入畦　水分 %d%%"%roundi(p.moist*100),"water")
		"lift":
			if not state.held.is_empty():return reply(false,"手中已有一株，先放进空畦。")
			if h<0:return reply(false,"这里还没有根。")
			if p.dry:return reply(false,"先收起干叶，回填畦土。")
			state.held=p.duplicate(true)
			state.held.from_bed=index
			state.plots[index]=clear_crop(p)
			return transfer_reply(p,"lift","托起"+label(h)+"的根团，选空畦移栽。")
		"plant":
			if h>=0:return reply(false,"已有"+label(h)+"，移栽前先腾出一畦。")
			if not state.held.is_empty():
				var carried: Dictionary=state.held.duplicate(true)
				carried.erase("from_bed")
				for k in ["soil","moist","shade","border"]:carried[k]=p[k]
				state.plots[index]=carried
				state.held={}
				state.moved+=1
				return transfer_reply(carried,"plant",label(carried.herb)+"　舒根落土，长势保留。")
			var group := "cuts" if state.use_cut else "seeds"
			var other := "seeds" if state.use_cut else "cuts"
			if state.bag[group][selected]==0 and state.bag[other][selected]>0:group=other
			if state.bag[group][selected]<=0:return reply(false,"还没有"+label(selected)+"的种苗，去林下采一枚，或换种。")
			state.bag[group][selected]-=1
			p.herb=selected
			p.cut=group=="cuts"
			p.age=.33 if p.cut else 0.
			p.care=p.age*care_at(p)
			return transfer_reply(p,"plant",("移入幼苗　" if p.cut else "落种　")+label(selected),not p.cut)
		"reap":
			if h<0:return reply(false,"还没有种下枝叶。")
			if p.dry:
				if total()>=CAP:return full(1)
				state.bag.seeds[h]+=1
				state.plots[index]=clear_crop(p)
				return reply(true,"翻回枯叶，留下一粒"+label(h)+"种。","soil")
			if p.age<1.:return reply(false,"新叶还在舒展，可以先去院里转转。")
			var n := estimate(p)
			if total()+n>CAP:return full(n)
			state.bag.leaf[h]+=n
			state.selected=h
			state.harvests[h]+=1
			p.cycles+=1
			p.dry=p.cycles>=3
			p.age=0. if p.dry else .33
			p.care=p.age*care_at(p)
			p.cross=false
			return reply(true,"采下 %d 枚%s%s"%[n,label(h),"，留根再生。" if not p.dry else "，可收起干叶留种。"],"harvest")
	return reply(false,"这畦不能这样操作。")

func work(site: Dictionary,action: String) -> Dictionary:
	var h: int=state.selected
	match site.kind:
		"stock","wild":
			return take_stock(site,action)
		"plot":
			return tend(site.i,action)
		"story":
			state.stories[site.i]=1
			return reply(true,site.title+"　"+site.tip,"paper")
		"mist":
			for p in state.plots:
				if p.herb>=0:p.moist=clampf(species[p.herb].moist+.06,.18,1.)
				else:p.moist=.61
			return reply(true,"冷泉循沟而下。八畦按各自的长势受水。","water")
		"soil":
			if action=="mix":
				var n := 0
				for p in state.plots:
					if p.herb<0:
						p.soil=state.soil
						n+=1
				if n==0:return reply(false,"八畦已满，仍可在畦边单独换土。")
				return reply(true,"将%s送到 %d 块空畦。"%[SOILS[state.soil],n],"soil")
			state.soil=(state.soil+1)%3
			return reply(true,"细筛分出"+SOILS[state.soil]+"，可配给空畦。","soil")
		"brew":
			var j := first("leaf")
			if j<0:return reply(false,"还缺一枚叶。采收成熟的植株，或从阴干楼取回。")
			state.bag.leaf[j]-=1
			state.bag.tea[j]+=1
			state.brewed[j]+=1
			state.last_tea=j
			return reply(true,"暖胃茶 · "+label(j)+"　"+AROMAS[j]+"香　「"+species[j].voice+"」","tea")
		"share","return":
			if site.kind=="return" and action=="finish":
				state.endings+=1
				return reply(true,"手记写到这里。归程门会为你留一盏灯。","paper")
			var j := first("tea")
			if j<0:return reply(false,"空位一直留着。带一盏茶回来，或到归程门歇脚。")
			state.bag.tea[j]-=1
			state.shared[j]+=1
			state.last_tea=j
			state.served_tea=j
			return reply(true,"同席添了一盏"+label(j)+"。灯火会等下一位来客。","share")
		"seedbank":
			if state.seen[h]==0 and h!=0:return reply(false,"先去林下认过这枚叶，再来打开对应的屉。")
			if total()>=CAP:return full(1)
			if state.wait.get(site.id,0)>state.clock:return reply(false,"屉里的余籽正在回落。")
			state.wait[site.id]=state.clock+3.
			state.seen[h]=1
			state.bag.seeds[h]+=1
			state.use_cut=false
			return reply(true,"从悬柜补得一枚"+label(h)+"的种子。","drawer")
		"store":
			var count := 0
			if action=="fetch_leaf":
				if total()==CAP:return full(1)
				for n in 12:
					var j: int=(h+n)%12
					if state.chest.leaf[j]<=0:continue
					state.chest.leaf[j]-=1
					state.bag.leaf[j]+=1
					state.selected=j
					return reply(true,"取回一枚"+label(j)+"的叶，余下的留在屉中。","drawer")
				return reply(false,"屉中暂时没有叶。")
			if action=="fetch":
				for key in ["leaf","cuts","seeds","tea"]:
					for n in 12:
						var j := (h+n)%12
						var take := mini(CAP-total(),state.chest[key][j])
						state.chest[key][j]-=take
						state.bag[key][j]+=take
						count+=take
				if not count:return reply(false,"木屉已空，或背篓已满。")
				return reply(true,"取回 %d 件，先取新叶。"%count,"drawer")
			for key in ["leaf","cuts","seeds"]:
				for j in 12:
					var put := mini(SOFT_LIMIT-state.chest[key][j],state.bag[key][j])
					state.chest[key][j]+=put
					state.bag[key][j]-=put
					count+=put
			if not count:return reply(false,"没有可寄存的种苗或枝叶。茶仍带在身上。")
			return reply(true,"木屉收好 %d 件，茶随身携带。"%count,"drawer")
		"gate":
			if site.title not in state.walked:state.walked.append(site.title)
			return reply(true,"已到 "+site.title+"。循引路灯原路返回，途中可随时停下。","chime")
	return reply(false,"尚未找到落手处。")

func perform(site: Dictionary,action: String,ticket: String="") -> Dictionary:
	if action not in SINGLE.get(site.get("kind",""),[]):return reply(false,"这里没有这样的动作。")
	if ticket.length()>96:return reply(false,"这个动作的凭条过长。")
	# 独立试玩逐个送达，可用一个序号保存全部历史。宿主票号允许乱序，随档完整去重。
	var issued:=0
	var local:=ticket.begins_with(LOCAL_TICKET)
	if local:
		var suffix:=ticket.trim_prefix(LOCAL_TICKET)
		if not suffix.is_valid_int():return reply(false,"动作顺序有误。")
		issued=suffix.to_int()
		if issued<=0 or issued>9007199254740990 or str(issued)!=suffix:return reply(false,"动作顺序有误。")
	if (local and issued<=state.visit_serial) or (not local and receipt_lookup.has(ticket)):
		var reject := reply(false,"这次动作已经记录。")
		reject.repeated=true
		return reject
	if local:
		state.visit_serial=issued
	elif not ticket.is_empty():
		state.receipt.append(ticket)
		receipt_lookup[ticket]=true
	ticket_count+=1
	var result := work(site,action)
	if result.ok:
		note(result.line)
	result.index=ticket_count
	return result

func primary(site: Dictionary) -> String:
	match site.kind:
		"stock","wild":return "pick"
		"plot":
			var p: Dictionary=state.plots[site.i]
			return "plant" if p.herb<0 else "reap" if p.dry or p.age>=1. else "inspect"
		"return":return "finish"
		"gate":return "back"
	return "use"

func describe(site: Dictionary) -> Array:
	var h: int=site.get("herb",site.i)
	match site.kind:
		"stock","wild":
			return [label(h),"采种","分株","辨叶",species[h].hint]
		"plot":
			var p: Dictionary=state.plots[site.i]
			var yield_count := estimate(p)
			var word := "移栽" if not state.held.is_empty() else ("分苗" if state.use_cut else "播种")
			if p.herb>=0:word="留种" if p.dry else ("采收" if p.age>=1. else "察看")
			var detail := "%s · %s · 水分 %d%%"%[SOILS[p.soil],SHADES[p.shade],roundi(p.moist*100)]
			if p.herb>=0 and not p.dry:
				detail+=" · %d%%   预计 %d 枚"%[roundi(p.age*100),yield_count]
			elif p.herb<0:
				var pick: int=state.held.get("herb",state.selected)
				detail+=" · 等待"+label(pick)
			return [site.title+"　"+label(p.herb),word,"调帘","浇水",detail]
		"brew":return [site.title,"煎茶","","","取一枚成熟叶 · 暖胃茶随身带走"]
		"store":return [site.title,"寄存","取回","取一叶","寄存种苗和叶　屉中 %d 件 · 叶 %d 枚"%[total(state.chest),state.chest.leaf.reduce(func(a,b):return a+b,0)]]
		"soil":return [site.title,"换土","配给空畦","",SOILS[state.soil]+"　已种下的畦不动"]
		"share":return [site.title,"摆茶","","",site.tip]
		"seedbank":return [site.title,"取种","","","当前选中　"+label(state.selected)]
		"mist":return [site.title,"分露","","",site.tip]
		"story":return [site.title,"细看","","","记在手札里"]
		"return":return [site.title,"存档歇脚","留茶","","继续走也好，归来时仍在这里"]
		"gate":return [site.title,"循灯返程","","","此段旅途的尽头 · 随时可转身"]
	return ["","","","",""]
