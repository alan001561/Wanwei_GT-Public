extends RefCounted
## 只给方向。主线随时可收起，返程也沿实际路心引导。
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const P:=Map.NS
var paths:=[]
var pins:=[]
var roads:=[]
var distance:={}
var trail:={}
var latest:=Vector3.INF
var next_point:=Vector3.ZERO
var label:=""
var returning:=false

func build(country: Dictionary) -> void:
	for line in country.routes:
		var flat:=PackedVector2Array()
		var walk:=PackedVector3Array()
		var cost:=0.
		for p in line.p:
			var v:=Vector3(p[0],p[1],p[2])
			if not walk.is_empty(): cost+=v.distance_to(walk[-1])
			flat.append(Vector2(v.x,v.z))
			walk.append(v)
		paths.append(flat)
		roads.append([line.a,line.b,walk,cost,line.label])
		for key in [line.a,line.b]:
			if not country.joints.has(key) and not Map.GATES.has(key): distance[key]=0.
	for i in roads.size():
		for road in roads:
			for j in 2:
				var a:String=road[j]
				var b:String=road[1-j]
				var cost:float=distance.get(a,INF)+road[3]
				if cost<distance.get(b,INF):
					distance[b]=cost
					trail[b]=[road,j==1]
	for key in Map.GATES:
		var p:Vector3=Map.GATES[key][0]-Map.BASE
		pins.append([Vector2(p.x,p.z),{"D29_30":"西 · 玄青涧","D25_30":"北 · 灯芯廊","D30_35":"南 · 落金滩"}[key]])

func _road_hint(local: Vector3) -> Array:
	if latest.distance_squared_to(local)>3.1:
		var best:=INF
		var index:=0
		var near:=[]
		for road in roads:
			var walk:PackedVector3Array=road[2]
			for j in walk.size():
				var d:=walk[j].distance_squared_to(local)
				if d>=best: continue
				best=d
				index=j
				near=road
		var points:PackedVector3Array=near[2]
		var to_first:bool=distance.get(near[0],INF)<distance.get(near[1],INF)
		if distance.get(near[0])==distance.get(near[1]): to_first=index*2<points.size()
		var end:String=near[0] if to_first else near[1]
		var offset:=index+(-3 if to_first else 3)
		next_point=points[clampi(offset,0,points.size()-1)]
		label=near[4]
		if local.distance_to(next_point)<18.:
			if trail.has(end):
				var onward:Array=trail[end][0]
				next_point=onward[2][mini(3,onward[2].size()-1) if trail[end][1] else maxi(0,onward[2].size()-4)]
				label=onward[4]
			else:
				next_point=Map.RET
				label="共食桌"
		latest=local
	return ["返程  ·  "+label,next_point]

func choose(sim: RefCounted, local: Vector3) -> Array:
	if local.length()>82. and (returning or absf(local.x)>61 or local.z< -90 or local.z>49):
		return _road_hint(local)
	if returning:
		if local.distance_to(Map.RET)<2.6: returning=false
		else: return ["回到共食桌",Map.RET]
	var s:Dictionary=sim.s
	var sites:Dictionary=sim.places
	if s.carrying!="":
		var best:=INF
		var id:=""
		for k in sim.boxes:
			if not sim.resident(k).is_empty() or k==sim.in_hand().site: continue
			var d:=local.distance_to(sites[k].p)
			if d<best:
				id=k
				best=d
		if id=="": id=sim.in_hand().site
		return ["安放到"+sites[id].label,sites[id].p]
	if s.shared<s.batch: return ["带软糖回共食桌",Map.RET]
	if s.honey>=2: return ["去灶房熬两份软糖",sites[P+"fire"].p]
	if s.shared>0: return ["归座留档  ·  也可继续探路",Map.RET]
	var first:Dictionary=s.bed[P+"first"]
	if first.plant<0: return ["循花粉种下第一畦",sites[P+"first"].p]
	if not s.soothed: return ["给小獾留块桂花糕",sites[P+"marten"].p]
	var starter:Dictionary=s.colonies[0]
	if starter.stock>Eco.KEEP: return ["取乳金色的封盖蜜",sites[starter.site].p]
	if starter.stage==2: return ["等蜡盖封好再收",sites[starter.site].p]
	if starter.stage==1: return ["看工蜂携花粉回巢",sites[starter.site].p]
	var target:String=sim.choose_bed(starter)
	if target=="":
		var closest:=""
		var dist:=INF
		for k in sim.gardens:
			var d:float=sites[starter.site].p.distance_to(sites[k].p)
			if d<dist:
				closest=k
				dist=d
		if dist>Eco.REACH[starter.style]: return ["提箱到花畦附近",sites[starter.site].p]
		return ["补种"+Eco.FLOWERS[Eco.YIELDS[s.season].find(3)],sites[closest].p]
	return ["近看花间的授粉蜂",sites[target].p]

func prompt(region: Node3D, key: String, pad: bool, touch: bool) -> Array:
	var use:="动手" if touch else ("A" if pad else "E")
	if key=="": return ["",""]
	if key.begins_with(P+"stop_"): return [use+"  沿来路返回","独立旅程到此为止，边口已安全封闭。"]
	var item:Dictionary=region.places[key]
	var sim:RefCounted=region.sim
	var s:Dictionary=sim.s
	var label:String=item.label
	var hint:=""
	var verb:=""
	match item.kind:
		"bed":
			var bed:Dictionary=s.bed[key]
			verb="种下"+Eco.FLOWERS[s.variety]
			hint="当季每趟 %d 份"%Eco.YIELDS[s.season][s.variety]
			if bed.plant>=0:
				var status:="余 %d 趟"%bed.left
				if bed.left==0: status="花已谢，可补种"
				elif Eco.YIELDS[s.season][bed.plant]==0: status="本季休花，换种可恢复"
				hint=Eco.FLOWERS[bed.plant]+"  ·  "+status+"    访花 %d 趟"%bed.visits
			if Eco.YIELDS[s.season][s.variety]==0: hint+="    建议换"+Eco.FLOWERS[Eco.YIELDS[s.season].find(3)]
		"box":
			var family:Dictionary=sim.resident(key)
			if family.is_empty():
				verb="安放巢箱" if s.carrying!="" else "查看空台"
				hint="整群迁入时会保留巢蜜和未封蜜。"
			else:
				verb="收熟蜜" if s.carrying=="" else "此台已有住户"
				var phase:String=["休整","访花中","正在封盖"][family.stage]
				if family.stage==0 and family.stock==Eco.CAP: phase="已满"
				elif family.stage==0 and sim.choose_bed(family)=="": phase="附近缺花"
				hint="%s · %s    可收 %d    留粮 %d    待封 %d"%[Eco.STYLES[family.style],phase,family.stock-Eco.KEEP,Eco.KEEP,family.pending]
		"guard":
			verb="给桂花糕" if not s.soothed else "看看小獾"
			hint="放下点心就行，不必惊动蜂群。"
		"cook":
			verb="熬花蜜软糖"
			hint="两份熟蜜做两份软糖，一份带走，一份留在桌上。"
		"table":
			verb="分一份软糖"
			hint="行记中可保存并结束。糖盘和蜂箱会保留。"
		"season":
			verb="敲钟换季"
			hint="下一季  ·  "+Eco.SEASONS[(int(s.season)+1)%4]+"    存蜜会完整保留"
		"seed":
			verb="换一包种子"
			hint="有六类蜜源，休花时也能在原畦补种。"
		"story":
			verb="再读" if s.seen.has(key) else "细看"
			hint="花礁旧物    %d / 12"%s.seen.size()
	return [use+"  "+verb+"    ·    "+label,hint]
