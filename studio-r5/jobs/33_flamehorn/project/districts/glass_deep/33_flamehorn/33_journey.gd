extends RefCounted
const Duel := preload("33_duel.gd")
const House := preload("33_place.gd")
const OWNER := "33_flamehorn"
const REQUIRED := ["owner","schema","position","facing","weapon","hp","upright","result","lit","meals","seen","fed","stops","guide","night","incense","polished"]
const GUIDES := ["free","west","east","north","shade","bell","west_link","east_link","south_link","dyke","home"]
const GUIDE_TEXT := ["随行","西口 · 炭烟坡","东口 · 走泉峡","北口 · 九盏廊","桥下 · 走泉谷","西绕 · 风铃坡","西北回廊","东北回廊","南缘古道","干堤横径","回到合席灶"]
const PETS := ["麦穗貘","椒尾狸","露团雀"]
const PET_HOME := [Vector3(-4.51,-229,8175.3),Vector3(6.73,-230,8160.8),Vector3(-6.732,-230,8141.4)]
const PET_TABLE := [Vector3(-6.89,-228,8186.84),Vector3(-6.93,-228,8191.1),Vector3(-2.47,-228,8186.73)]
var world
var duel
var upright:=false
var result:=""
var lit:=false
var meals:=1
var seen:=[]
var fed:=[]
var stops:=[]
var incense:=false
var polished:=false
var guide:="free"
var home_route:=""
var messages:=[]
var stamp:=0
var want_end:=false
var revision:=0
var faults:=PackedStringArray()
var near:={}
var inventory_open:=false
var track:=PackedVector3Array()
var cache_name:=""
var timer:=0.
var story_title:=""
var story_line:=""
var pet_pos: Array[Vector3]=[]
var pet_targets: Array[Vector3]=[]
var last_result:=""
var trail_dist:=0.
var closest_road:=""

func _init(module: Node3D):
	world=module
	duel=Duel.new(world)
	for i in 3:
		var p: Vector3=PET_HOME[i]
		p.y=world.terrain.sample(p.x,p.z)
		pet_targets.append(p);pet_pos.append(p)

func mark(id: String, line: String, save:=false, details:={}) -> void:
	var m:={"id":id,"text":line}
	m.merge(details);messages.append(m)
	if save:revision+=1
	stamp+=1

func has_coal() -> bool:return not result.is_empty() and not lit
func reward_count() -> int:return 0 if result.is_empty() else 1

func sync(instant:=false) -> void:
	duel.ready_to_fight=upright and result.is_empty()
	world.place.state(upright,has_coal(),lit,instant)
	for i in 3:
		var p: Vector3=PET_TABLE[i] if lit else PET_HOME[i]
		p.y=world.terrain.sample(p.x,p.z)
		pet_targets[i]=p
		if instant:pet_pos[i]=p

func _nearby() -> Dictionary:
	var best:={};var distance:=INF
	for item in world.place.anchors:
		if item.kind in ["bridge","underpass","landmark"]:continue
		var p: Vector3=item.position
		var r:=3.1 if item.kind in ["endpoint","rest"] else 2.65
		if item.kind=="endpoint" and world.place.gate_open[item.gate]:continue
		if item.kind=="endpoint":
			var delta: Vector3=duel.pos-p
			var gate_dir:Vector3=world.terrain.SEAMS[item.gate][1]
			if absf(delta.dot(gate_dir))<r and absf(delta.y)<1.6 and absf(delta.dot(world.terrain.SEAMS[item.gate][2]))<=5.77:return item
		var length3:float=duel.pos.distance_to(p)
		if length3<distance and length3<=r:
			if item.kind=="room":
				var entry: Vector3=item.entrance
				if (entry-p).dot(duel.pos-p)<0.:continue
			best=item;distance=length3
	if duel.pos.distance_to(world.get_node("Return").position)<=2.08:
		return {"kind":"return","id":OWNER+"/return","title":"收席存档"}
	if duel.gap()<=5.92 and result.is_empty():
		return {"kind":"guardian","id":OWNER+"/keeper","title":"绯角守炉兽"}
	for i in 3:
		var d: float=duel.pos.distance_to(pet_pos[i])
		if d<minf(distance,2.16):
			distance=d;best={"kind":"pet","id":OWNER+"/pet/%d"%i,"index":i,"title":PETS[i]}
	return best

func prompt() -> String:
	if duel.failed:return "按 R 立即再试　或按 E 退回营地"
	if duel.finishing>=0:return ""
	if duel.mode=="open" and duel.gap()<=4.91:return "R   落花卸壳    ·    F   分食安抚"
	if near.is_empty():return ""
	match near.kind:
		"return":return "E   存档并收席"
		"censer":return "E   再看双耳炉" if upright else "E   扶正双耳炉"
		"hearth":return "E   分一碗热汤" if lit else ("E   放入香炭，点燃合席灶" if has_coal() else "E   看看灶膛")
		"food":return "E   拿一份芝麻米团"
		"endpoint":return "E   旅途终点  ·  沿原路返程"
		"rest":return "E   "+near.title+"  ·  歇脚补给"
		"guardian":return "F   分米团安抚     左键   切磋" if upright else "E   听听它的呼吸"
		"pet":return "E   招呼"+near.title if near.index in fed else "E   喂一口给"+near.title
		"room","memory":return "E   "+near.title
	return ""

func read_story(i: int) -> void:
	var first:=not i in seen
	if first:seen.append(i)
	story_title=House.STORY[i][1];story_line=House.STORY[i][2];timer=6.42
	var feedback:="记下了  ·  "+story_title
	match i:
		0:meals=maxi(meals,3);feedback="添到三份芝麻米团"
		1:duel.arm=1-duel.arm;feedback="换上了"+Duel.ARMS[duel.arm]
		2:duel.hp=100;feedback="一盏姜汤，暖意回满"
		3:cycle();feedback="铃路已标  ·  "+GUIDE_TEXT[GUIDES.find(guide)]
		4:incense=not incense;feedback="窗边留香" if incense else "收好香签"
		5:polished=true;feedback="夹炭钳磨亮了刃口，器身更清晰"
	mark("story",feedback,true,{"index":i,"first":first})

func feed() -> void:
	if duel.failed or not result.is_empty() or duel.finishing>=0:return
	if not upright:mark("tip","它嗅了嗅那只翻倒的双耳炉。");return
	if duel.gap()>5.92:mark("tip","靠近石角兽，再把米团递过去。");return
	if meals<1:mark("tip","米团吃完了，炉边的竹篮还有。");return
	meals-=1;duel.settle("meal");check_reward()

func check_reward() -> void:
	if duel.resolved.is_empty() or not result.is_empty():return
	result=duel.resolved;sync()
	mark("coal","绯角兽送来一枚香炭  ·  带回合席灶",true)

func use() -> void:
	if duel.failed:
		duel.reset_round(false);duel.pos=Duel.START;mark("home","已回到营地，可以先去分一份米团。");return
	near=_nearby()
	if near.is_empty():return
	if duel.active and near.kind!="guardian":mark("tip","退出炉庭即可歇手。");return
	match near.kind:
		"censer":
			if upright:mark("tip","香灰不再洒落，双耳炉稳稳立着。");return
			upright=true;sync();mark("right","扶正了双耳炉   ·   可分食安抚，也可切磋卸壳",true)
		"hearth":
			if lit:
				duel.hp=100;meals=maxi(meals,2);mark("sip","大家分了一碗热汤，米香还在。",true)
			elif has_coal():
				lit=true;sync();mark("light","一炭生香   ·   合席灶复燃，食兽们循香回来了",true)
			else:mark("tip","灶膛还凉着。顺着蹄印，去看看倒下的香炉。")
		"food":
			if meals>=3:mark("tip","已经有三份米团，给下一位留些吧。")
			else:meals+=1;mark("sip","拿到芝麻米团   × 1",true)
		"guardian":feed()
		"room","memory":read_story(near.index)
		"pet":
			var idx:int=near.index
			if idx in fed:mark("pet",["它抬起鼻尖，等着下一阵米香。","尾巴轻轻掸过你的脚背。","它把一根小羽毛藏进了围巾。"][idx])
			elif meals==0:mark("tip","到入口左侧的竹篮取米团吧。")
			else:
				meals-=1;fed.append(idx);mark("pet",near.title+"记住了米团的味道。",true,{"index":idx})
		"rest":
			if not near.id in stops:stops.append(near.id)
			duel.hp=100;meals=maxi(meals,2);mark("rest",near.title+"    ·    添过米团，路铃指回程",true)
		"endpoint":
			home_route={"D32_33":"west","D33_34":"east","D28_33":"north"}[near.gate]
			guide="home";cache_name="";mark("end",near.title+"已到。循铃路折返，入口席垫可存档收席。",true)
		"return":
			want_end=true;mark("end","收好行囊，改日再聚。",true)
func cycle() -> void:
	guide=GUIDES[(GUIDES.find(guide)+1)%GUIDES.size()]
	if guide=="home":home_route=nearest_road()
	cache_name=""

func nearest_road() -> String:
	var d:=INF;var id:="north"
	for k in ["west","east","north","bell","shade"]:
		for p in world.terrain.layout.routes[k]:
			var distance:float=duel.pos.distance_squared_to(Vector3(p[0],p[1],p[2]))
			if distance<d:d=distance;id=k
	return id

func hint() -> Array:
	if guide=="free":
		if not upright:return [world.place.at(2,-9),"倒下的双耳炉"]
		if result.is_empty():return [duel.boss,"绯角兽  ·  可绕行"]
		if not lit:return [world.place.at(-5,-3),"合席灶"]
		return [Vector3(0,-228,8200),"入口席垫  ·  存档收席"]
	var which:=guide
	var back:=guide=="home"
	if back:
		if home_route.is_empty():home_route=nearest_road()
		which=home_route
		if duel.pos.distance_to(Duel.START)<12.:return [Vector3(0,-228,8200),"入口席垫  ·  存档收席"]
	if cache_name!=which:
		track.clear()
		for p in world.terrain.layout.routes[which]:track.append(Vector3(p[0],p[1],p[2]))
		cache_name=which
	var near_i:=0;var dist:=INF
	for i in track.size():
		var length3:float=duel.pos.distance_squared_to(track[i])
		if length3<dist:dist=length3;near_i=i
	var offset:=0 if dist>169. else (-3 if back else 3)
	var next:=track[clampi(near_i+offset,0,track.size()-1)]
	return [next,GUIDE_TEXT[GUIDES.find(guide)]]

func advance(delta: float, cmd: Dictionary) -> void:
	timer=maxf(0.,timer-delta)
	if cmd.get("guide",false):cycle();mark("guide",GUIDE_TEXT[GUIDES.find(guide)])
	if cmd.get("use",false):use()
	if cmd.get("feed",false):feed()
	duel.advance(delta,cmd);check_reward()
	if lit:
		for i in 3:
			var dest: Vector3=pet_targets[i]
			var t: Vector3=pet_pos[i].move_toward(dest,delta*(2.23+.42*i))
			t.y=world.terrain.sample(t.x,t.z)
			pet_pos[i]=t
	near=_nearby()

func snapshot(dusk: float) -> Dictionary:
	var p: Vector3=duel.pos
	if duel.failed or duel.active:p=Duel.RETRY
	var state:={"owner":OWNER,"schema":5,"position":[p.x,p.y,p.z],"facing":[duel.face.x,duel.face.z],
		"weapon":duel.arm,"hp":100 if duel.failed or duel.active else duel.hp,"upright":upright,"result":result,
		"lit":lit,"meals":meals,"seen":seen.duplicate(),"fed":fed.duplicate(),"stops":stops.duplicate(),
		"guide":guide,"night":dusk,"incense":incense,"polished":polished,"home_route":home_route}
	return state

static func _number(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

static func _integer(v: Variant, lo: int, hi: int) -> bool:
	return _number(v,lo,hi) and int(v)==v

func check_state(data: Dictionary) -> PackedStringArray:
	var notes:=PackedStringArray()
	for k in REQUIRED:
		if not data.has(k):notes.append("缺字段 "+k)
	if not notes.is_empty():return notes
	if not data.owner is String or data.owner!=OWNER or not _integer(data.schema,5,5):notes.append("归属或 schema 不符")
	for k in ["lit","upright","incense","polished"]:
		if not data[k] is bool:notes.append(k+" 不是布尔值")
	if not data.result is String or not data.result in ["","meal","skill"]:
		notes.append("result 未知")
	elif data.lit is bool and data.upright is bool:
		if (data.lit and data.result=="") or (data.result!="" and not data.upright):notes.append("奖励因果不符")
	if not _integer(data.weapon,0,1) or not _integer(data.hp,1,100):notes.append("武器或体力越界")
	if not _integer(data.meals,0,3) or not _number(data.night,0,1):notes.append("食物或明暗越界")
	var route:Variant=data.get("home_route","")
	if not data.guide is String or not route is String or not data.guide in GUIDES or not route in ["","west","east","north","shade","bell"]:notes.append("导向无效")
	for k in ["seen","fed","stops"]:
		if not data[k] is Array:notes.append(k+" 类型无效");continue
		var found:={}
		for value in data[k]:
			if k=="stops":
				if not value is String or not value.right(2).is_valid_int() or int(value.right(2)) not in range(12) or value!=OWNER+"/stop/%02d"%int(value.right(2)):
					notes.append("stops 归属或编号无效");break
			elif not _integer(value,0,2 if k=="fed" else 11):notes.append(k+" 编号无效");break
			var unique:String=value if k=="stops" else str(int(value))
			if found.has(unique):notes.append(k+" 重复");break
			found[unique]=true
	if not data.position is Array or data.position.size()!=3:notes.append("position 维度不符")
	elif not (_number(data.position[0],-2048,2048) and _number(data.position[1],-680,-96) and _number(data.position[2],6144,10240)):notes.append("position 越界")
	else:
		var p:=Vector3(data.position[0],data.position[1],data.position[2])
		var y:float=world.floor_height(p)
		if not is_finite(y) or absf(y-p.y)>.29 or world.blocked(p):notes.append("position 无可站立面")
	if not data.facing is Array or data.facing.size()!=2 or not _number(data.facing[0],-1.01,1.01) or not _number(data.facing[1],-1.01,1.01):notes.append("facing 无效")
	return notes

func load_state(data: Dictionary) -> bool:
	faults=check_state(data)
	if not faults.is_empty():return false
	# 保护读档调用者，只有完整恢复后才允许把这一代标记为成功。
	faults.append("旅程尚未恢复完整")
	duel=Duel.new(world)
	duel.pos=Vector3(data.position[0],data.position[1],data.position[2]);duel.face=Vector3(data.facing[0],0,data.facing[1]).normalized()
	if duel.face==Vector3.ZERO:duel.face=Vector3.FORWARD
	duel.arm=int(data.weapon);duel.hp=int(data.hp);duel.resolved=data.result
	upright=data.upright;result=data.result;lit=data.lit;meals=int(data.meals)
	if not result.is_empty():duel.mode="rest"
	if result=="skill":duel.stage=3;duel.shells=0
	seen.clear();fed.clear()
	for i in data.seen:seen.append(int(i))
	for i in data.fed:fed.append(int(i))
	stops=data.stops.duplicate();guide=data.guide;incense=data.incense;polished=data.polished
	home_route=data.get("home_route","");cache_name="";timer=0.;messages.clear();want_end=false
	world.set_night(data.night);world.set_focus(duel.pos);sync(true);near=_nearby()
	faults.clear()
	return true
