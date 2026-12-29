extends RefCounted

const Routes=preload("28_routes.gd")
const Mason=preload("28_mason.gd")
const Recipe=preload("../craft/28_recipe.gd")
const Frame=preload("../craft/28_joinery.gd")
const HOUSES:=[
	["邻灶圆桌","give",9,-15,0.,2,"feast"],
	["回风磨坊","mill",-12,-58,.0,1,"k21"],
	["量木工寮","cellar",-31,12,PI,0,"k19"],
	["汤暖小铺","supper",18,18,-PI*.5,2,"feast"],
	["青瓮种库","granary",43,30,PI,1,"k22"],
	["引纬棚","loom",-55,-24,PI*.5,1,"loom"],
	["石泉水房","water",31,-55,0.,0,"yoke"],
	["晚风醒面室","proof",-26,55,PI,0,"k20"]
]
const STORIES:=[
	["轮下的缺齿","broken",5,-42,.23,"轮缘缺了一齿，断面已经磨圆。修轮人没让它挨火，留下它给小麦认回家的路。"],
	["三短一长","script",-15,9,.15,"盘桓在计量牌上的刀迹每四道就短一截。风口不好走，送到那里的一袋，总给脚夫少装一把。"],
	["两根旧绳","yoke",21,-4,.723,"左绳短，右绳长。挑泉人宁愿走斜坡，也要把更重的水留给下游的醒面架。"],
	["偷暖的青釉罐","pour",3,15,.843,"罐腹只烘黄了半边。昨夜收火时，有人把自己的汤挪远了些，让面种也挨着暖。"],
	["封口的一缕红","sheaf",-18,-43,.214,"别家的麦束都用草编。唯有这捧系着红绳，写着给第一位在新台上开窑的人。"],
	["夜班的席子","kneel",-36,-8,-.65,"席子卷得齐整，还压着一粒青麦。守窑人把后半夜让给了来等热饼的孩子。"],
	["一只轻秤盘","balance",33,8,.10,"秤绳磨亮了，盘里的砝码却不齐。这里称麦先往客人那边添一小勺，免得风吹轻了。"],
	["汤缸上的细线","barrel",-7,31,-.286,"裂口刷了一道炭线。邻灶每天沿着它记汤位，傍晚添到线边，刚好够最后一桌。"],
	["补进蓝里的金线","loom",54,-41,-1.179,"旧织机里还压着麦芒。那年铜线都用在修轮上，织娘便拿熟麦给门帘缝了金边。"],
	["另一头的铲印","peel",74,8,-.284,"木铲背面磨得发亮。桥上的人敲两下，桥下的炉匠就知道该把余火拨给下一家。"],
	["留白的炭钵","brazier",-44,52,2.413,"钵边缺了一圈烟黑。每到换班，灶工就从这里取一块小炭给新屋引火。"],
	["空箩迎风","basket",4,-79,2.44,"箩底垫着一角干净麻布。麦叶包说，趁我还脆，把最香的那一半留给回程的人。"]
]
var bank
var contact
var home:Node3D
var trim:Node3D
var landmarks:Array=[]
var interiors:Array=[]
var notes:Array=[]
var mills:Dictionary={}
var flours:Dictionary={}
var lamps:Array=[]
var roofs:Array=[]
var heat:Node3D
var hearth_light:OmniLight3D
var served:Node3D
var dinner:Node3D
var returned:Node3D
var cloth:Node3D
var rotor:MeshInstance3D
var kneaded:MeshInstance3D
var cut:MeshInstance3D
var risen:MeshInstance3D
var flour:MeshInstance3D
var proof_mesh:MeshInstance3D
var hearth_flame:MeshInstance3D
var room_proof:MeshInstance3D
var sample_oven:Vector3
var first_fire:MeshInstance3D
var first_lamp:OmniLight3D
var shelter_patches:Array=[]
var plot_stakes:Array=[]
var dust:CPUParticles3D
var dust_material:StandardMaterial3D
var current_origin:=Vector3.ZERO
var night:=0.
var low:=false
var far:=false
var sun_beams:Array=[]

func build(root:Node3D,solver,gallery) -> void:
	contact=solver
	bank=gallery
	home=Node3D.new()
	home.name="28_麦轮窑乡"
	root.add_child(home)
	trim=Node3D.new()
	trim.name="28_可拆陈设"
	home.add_child(trim)
	_workshop()
	for index in HOUSES.size():_house(index,HOUSES[index])
	for index in STORIES.size():_story(index,STORIES[index])
	_fields()
	_wheel()
	_dust()

static func relative(p:Vector3,yaw:float,q:Vector3) -> Vector3:
	return p+q.rotated(Vector3.UP,yaw)

func at(x:float,z:float) -> Vector3:
	# 放置时从晒场上方取地面。行走时仍由脚下高度限定可上台阶。
	var p:=Routes.local(x,z,-207.)
	p.y=contact.pick_floor(p,true)
	assert(p.is_finite(),"28 未获得村内落脚面 %s，%s"%[x,z])
	return p

func _stop(key:String,action:String,title:String,p:Vector3,radius:=2.48,body:="",kind:="station") -> Dictionary:
	var item:={"id":"28_oldoven_"+key,"kind":kind,"title":title,"position":p,"action":action,"radius":radius,"body":body}
	landmarks.append(item)
	return item

func _wall(center:Vector3,offset:Vector3,dimensions:Vector3,yaw:float,label:String) -> void:
	contact.box(home,relative(center,yaw,offset),dimensions,yaw,"28_"+label)

func _light(p:Vector3,radius:float,energy:float) -> OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.name="28_菜油暖灯"
	lamp.position=p
	lamp.light_color=Color("ffaa5d")
	lamp.omni_range=radius
	lamp.omni_attenuation=1.376
	lamp.light_energy=energy
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=21.0
	lamp.distance_fade_length=7.0
	home.add_child(lamp)
	lamps.append([lamp,energy])
	return lamp

func _lamp(p:Vector3,yaw:float) -> void:
	bank.put(home,"k25",p,yaw,Vector3.ONE,126.)
	_wall(p,Vector3.UP*1.12,Vector3(.456,2.24,.456),yaw,"灯座")
	_wall(p,Vector3(.31,1.841,0),Vector3(.383,.812,.376),yaw,"灯罩")
	_light(relative(p,yaw,Vector3(.31,1.815,.13)),6.,1.25)

func _workshop() -> void:
	var return_gate:=Routes.BACK
	bank.put(home,"archway",return_gate,PI)
	for s in [-1,1]:
		_wall(return_gate,Vector3(s*2.733,1.907,0),Vector3(.804,3.815,.794),0.,"归窑柱")
	_wall(return_gate,Vector3(0,4.125,0),Vector3(6.87,1.015,.921),0.,"归窑门楣")
	returned=Node3D.new()
	returned.name="28_带回的第一张饼"
	home.add_child(returned)
	var basket:=at(-3.75,7.636)
	bank.put(home,"k23",basket,PI)
	_wall(basket,Vector3.UP*.24,Vector3(1.475,.48,.464),0.,"归门长凳")
	bank.put(returned,"tray",basket+Vector3.UP*.482,0.,Vector3.ONE*.782)
	bank.put(returned,"fold",basket+Vector3.UP*.508,.182,Vector3.ONE*.891)
	returned.visible=false
	var cart:=at(3.531,-6.136)
	bank.put(home,"cart",cart,.208)
	_wall(cart,Vector3(0,1.067,0),Vector3(2.207,2.134,1.563),.208,"谷车")
	_wall(cart,Vector3(1.511,.754,0),Vector3(1.091,.166,.89),.208,"车辕")
	_stop("cart","cart","双轮谷车",cart,2.898)
	# 灯臂向巷内挑，给入口看谷车帆布留出完整视线。
	_lamp(at(2.348,-4.492),-2.603)
	_first_fire()
	var mill:=at(-3.077,-12.541)
	bank.put(home,"k21",mill,PI*.5)
	mills["28_oldoven_mill"]=bank.put(home,"grind",mill,0.)
	_wall(mill,Vector3(0,.699,.126),Frame.SIZES[21],PI*.5,"石磨")
	_stop("mill","mill","溪口手碾",mill,2.33)
	flour=Mason.new(contact,mill).flour_bowl(home,bank.material,PI*.5)
	flours["28_oldoven_mill"]=flour
	var desk:=at(-3.124,-17.734)
	bank.put(home,"k19",desk,PI*.5)
	bank.put(home,"kneaded",desk+Vector3.UP*.89,PI*.5)
	_wall(desk,Vector3(0,.446,0),Vector3(1.47,.892,.84),PI*.5,"揉面案")
	_stop("knead","knead","和面长案",desk,2.41)
	kneaded=bank.put(home,"dough",desk+Vector3.UP*.917,PI*.5)
	cut=bank.put(home,"cut",desk+Vector3.UP*.917,PI*.5)
	var shelf:=at(-3.219,-22.611)
	bank.put(home,"k20",shelf,PI*.5)
	_wall(shelf,Vector3(0,.872,0),Vector3(1.39,1.74,.854),PI*.5,"醒面架")
	_stop("proof","proof","暖石醒面架",shelf,2.39)
	proof_mesh=bank.put(home,"dough",shelf+Vector3.UP*1.684,PI*.5)
	risen=bank.put(home,"dough",shelf+Vector3.UP*1.684,PI*.5,Vector3(1.16,1.58,1.25))
	for i in Routes.PLOTS.size():
		var bounds:Rect2=Routes.PLOTS[i]
		for x in [bounds.position.x,bounds.end.x]:
			for z in [bounds.position.y,bounds.end.y]:
				var pole:=at(x,z)
				var sign=bank.put(home,"post",pole,0.,Vector3.ONE*.77,81.)
				plot_stakes.append(sign)
				_wall(pole,Vector3.UP*.491,Vector3(.247,.986,.244),0.,"边桩")
		var point:Vector3=[at(-5.369,-14.31),at(24.118,-14.),at(-47.27,23.0)][i]
		bank.put(home,"way",point,PI*.5 if i==0 else -PI*.5,Vector3.ONE*.792)
		_wall(point,Vector3.UP*1.062,Vector3(.321,2.124,.321),0.,"建地牌")
		_stop("site_"+str(i),"plot",["西麦晒场","东坡晒场","石坎晒场"][i],point,3.18,"","plot")
	_lamp(at(-3.116,-26.715),1.03)
	_lamp(at(3.929,8.13),2.33)
	_lamp(at(-3.979,-3.92),1.672)
	_lamp(at(7.18,-8.),.301)

func _first_fire() -> void:
	# 入口试火窑只示范折饼，第一炉仍由玩家亲手搭灶烘烤。
	sample_oven=at(7.392,-5.263)
	var a:=-.662
	bank.put(home,"k18",sample_oven,a)
	_wall(sample_oven,Vector3(0,1.165,.042),Frame.SIZES[18],a,"试火窑")
	bank.put(home,"embers",sample_oven,a)
	first_fire=bank.put(home,"flame",relative(sample_oven,a,Vector3(.01,1.019,.601)),a)
	first_lamp=_light(relative(sample_oven,a,Vector3(.04,1.226,1.04)),4.863,1.771)
	var table:=at(6.647,-3.191)
	bank.put(home,"k19",table,-.331)
	_wall(table,Vector3.UP*.446,Frame.SIZES[19],-.331,"试火案")
	bank.put(home,"tray",relative(table,-.331,Vector3(-.182,.893,0)),-.331,Vector3.ONE*.847)
	bank.put(home,"fold",relative(table,-.331,Vector3(-.186,.914,-.038)),-.018,Vector3.ONE*.961)
	bank.put(home,"pour",relative(table,-.331,Vector3(.464,.894,.007)),.718,Vector3.ONE*.403)
	for i in range(3):
		bank.put(home,"sheaf",at(8.518+i*.258,-6.184+i*.426),i*1.673,Vector3.ONE*(.962+.113*i),68.)
	_stop("sample","sample","第一道焦边",table,2.411,"一张折饼留在窑外。脆边先卷，内里的面皮还有些韧，趁热朝麦叶纹一折，正好包住两口香气。想给邻灶带一张，谷车上还有新麦。")

func _house(id:int,row:Array) -> void:
	var p:=at(row[2],row[3])
	var yaw:float=row[4]
	var room:=Node3D.new()
	room.name="28_"+row[0]
	home.add_child(room)
	bank.put(room,"house"+str(row[5]),p,yaw)
	var cap=bank.put(room,"cap"+str(row[5]),p,yaw)
	roofs.append([cap,p,yaw])
	for s in [-1,1]:
		_wall(p,Vector3(3.83*s,1.94,0),Vector3(.378,3.88,7),yaw,"侧墙")
		_wall(p,Vector3(2.651*s,1.948,3.333),Vector3(2.613,3.896,.459),yaw,"门柱")
		if row[5]==2:_wall(p,Vector3(s*3.22,2.835,-2.62),Vector3(.97,5.67,.97),yaw,"烟道")
	_wall(p,Vector3(0,1.942,-3.321),Vector3(7.708,3.884,.354),yaw,"背墙")
	_wall(p,Vector3(0,3.657,3.348),Vector3(2.697,.467,.41),yaw,"门额")
	_wall(p,Vector3(0,3.819,0),Vector3(8.246,.477,7.601),yaw,"屋架")
	var door:=relative(p,yaw,Vector3(0,0,3.34))
	contact.plane(door+Vector3.UP*.126,2.68,.586,yaw,"28_thresholds","28_sill")
	var sill=contact.box(home,door+Vector3.UP*.063,Vector3(2.681,.126,.587),yaw,"28_门槛")
	sill.walk_top=true
	var bench:=relative(p,yaw,Vector3(0,0,-.363))
	bank.put(room,row[6],bench,yaw)
	var span:Vector3=[Vector3(2.35,.86,.89),Vector3(1.19,1.40,1.42),Vector3(1.47,.892,.847),Vector3(2.35,.852,.91),Vector3(1.17,1.48,1.17),Vector3(1.86,2.2,1.114),Vector3(2.64,1.13,.698),Vector3(1.39,1.74,.854)][id]
	_wall(bench,Vector3.UP*span.y*.5,span,yaw,"案台")
	var wall_sign:=relative(p,yaw,Vector3(-2.682,0,3.914))
	bank.put(trim,"sheaf",wall_sign,yaw,Vector3.ONE,47.,true)
	var stop:=_stop("room_"+str(id),row[1],row[0],bench,2.71,"","interior")
	stop["path"]=[relative(p,yaw,Vector3(0,0,5.861)),relative(p,yaw,Vector3(0,0,4.048)),door+Vector3.UP*.126,relative(p,yaw,Vector3(0,0,2.674)),relative(p,yaw,Vector3(0,0,1.02))]
	interiors.append(stop)
	var chair:=relative(p,yaw,Vector3(-2.87,0,.516))
	bank.put(room,"k23",chair,yaw+PI*.5,Vector3.ONE,75.)
	_wall(chair,Vector3.UP*.247,Vector3(.492,.494,1.476),yaw,"墙边长凳")
	var goods:=relative(p,yaw,Vector3(2.683,0,.718))
	bank.put(room,["pour","k22","broken","barrel","basket","kneel","pour","k19"][id],goods,yaw,Vector3.ONE,91.)
	var size:Vector3=[Vector3(1.013,.861,1.014),Frame.SIZES[22],Vector3(1.18,1.157,.298),Vector3(1.31,1.179,1.31),Vector3(.919,.324,.919),Vector3(1.,.302,.303),Vector3(1.011,.862,1.012),Frame.SIZES[19]][id]
	_wall(goods,Vector3.UP*size.y*.5,size,yaw,"储物")
	_light(relative(p,yaw,Vector3(-1.577,2.444,1.829)),6.97,1.764)
	bank.put(room,"k25",relative(p,yaw,Vector3(-2.918,0,2.637)),yaw,Vector3.ONE,76.)
	_wall(p,Vector3(-2.918,1.119,2.637),Vector3(.47,2.24,.47),yaw,"室灯")
	var center_back:=relative(p,yaw,Vector3(-1.844,0,-2.094))
	match id:
		0:
			bank.put(room,"k18",center_back,yaw)
			_wall(center_back,Vector3(0,1.162,.049),Frame.SIZES[18],yaw,"邻灶")
			heat=Node3D.new()
			heat.name="28_邻灶起火"
			room.add_child(heat)
			bank.put(heat,"embers",center_back,yaw)
			hearth_flame=bank.put(heat,"flame",relative(center_back,yaw,Vector3(0,1.02,.567)),yaw)
			hearth_light=_light(relative(center_back,yaw,Vector3(0,1.352,1.166)),5.017,1.932)
			served=Node3D.new()
			served.name="28_第一炉"
			room.add_child(served)
			bank.put(served,"tray",bench+Vector3.UP*.845,yaw)
			bank.put(served,"loaf",bench+Vector3.UP*.875,yaw-.32)
			bank.put(served,"fold",relative(bench,yaw,Vector3(.094,.935,.22)),yaw+.741,Vector3.ONE*.494)
		1:
			mills[stop.id]=bank.put(room,"grind",bench,yaw)
			flours[stop.id]=Mason.new(contact,bench).flour_bowl(room,bank.material,yaw)
			bank.put(trim,"sheaf",center_back,yaw,Vector3.ONE,64.,true)
		2:bank.put(trim,"script",bench+Vector3.UP*.892,yaw,Vector3.ONE,67.,true)
		3:
			dinner=bank.put(room,"pour",bench+Vector3.UP*.85,yaw,Vector3.ONE*.714)
		4:bank.put(trim,"sheaf",center_back,yaw,Vector3.ONE,56.,true)
		5:cloth=bank.put(room,"kneel",relative(p,yaw,Vector3(-2.87,.481,.516)),yaw+PI*.5)
		6:bank.put(trim,"barrel",center_back,yaw,Vector3.ONE,72.,true)
		7:
			bank.put(trim,"cut",goods+Vector3.UP*.89,yaw,Vector3.ONE,53.,true)
			room_proof=bank.put(room,"dough",bench+Vector3.UP*1.671,yaw)

func _story(i:int,row:Array) -> void:
	var p:=at(row[2],row[3])
	var yaw:float=row[4]
	var prop:=p
	if i in [1,5,11]:
		bank.put(home,"k19",p,yaw,Vector3.ONE,84.)
		_wall(p,Vector3.UP*.449,Vector3(1.47,.899,.844),yaw,"故事台")
		prop.y+=.892
	elif i==9:
		bank.put(home,"post",p,yaw,Vector3.ONE,84.)
		prop=relative(p,yaw,Vector3(0,-.176,.212))
		var hook:=Mason.new(contact,p)
		for side in [-1,1]:
			var a:=relative(p,yaw,Vector3(side*.061,1.166,.036))
			var b:=relative(p,yaw,Vector3(side*.061,1.166,.323))
			hook.beam(a,b,.048,.052,Color("ae7339"),4)
			hook.beam(b,b+Vector3.UP*.104,.049,.05,Color("955637"),4)
		hook.commit(home,bank.material,"托铲铜钩",84.)
		_wall(p,Vector3(0,1.012,.083),Vector3(.471,2.025,.55),yaw,"挂铲柱")
	var item:MeshInstance3D=bank.put(home,row[1],prop,yaw,Vector3.ONE,91.)
	var box:=item.get_aabb()
	if i not in [1,5,9,11]:
		_wall(prop,box.get_center(),box.size,yaw,"旧物")
	var data:=_stop("story_%02d"%(i+1),"story",row[0],p,2.571,row[5],"story")
	notes.append(data)

func _fields() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=2813
	# 按沟渠和晒场外轮廓收边。每一束都有独立高度、朝向和风相。
	var beds:=[
		[-11.782,-7.47,5.13,3.6],[9.05,-7.116,7.546,4.25],
		[-20.,-6.74,15.31,2.44],[-29.,-4.15,16.71,2.15],[6.62,-27.32,9.84,7.83],
		[3.56,-36.76,8.18,7.427],[-28.88,-51.115,14.307,8.282],[-15.,-37.995,9.607,2.466],
		[24.6,-43.02,12.192,7.438],[31.33,13.604,12.47,8.676],[-37.066,28.7,15.732,7.22],
		[-25.991,36.,22.791,7.834],[52.822,32.2,4.13,17.81],[7.1,41.51,23.1,8.495],
		[-72.,-40.83,12.82,33.86],[5.,-61.151,6.417,12.823],[-58.921,48.57,22.733,13.471]
	]
	for index in beds.size():
		var bed:Array=beds[index]
		var full:=[]
		var cut_straw:=[]
		var space:=.491 if index<8 else .847
		for r in floori(bed[3]/space):
			for c in floori(bed[2]/space):
				var x:float=bed[0]+(c+.5)*space+.242*sin(.479*r)+rng.randf_range(-.163,.163)
				var z:float=bed[1]+(r+.5)*space+.27*sin(c*.49)+rng.randf_range(-.166,.166)
				var p:=at(x,z)
				if Routes.site(p,.0)>=0 or not is_finite(p.y) or not contact.obstacle(p,.294,1.).is_empty():continue
				if absf(x)<3.417 or absf(z)<2.50:continue
				var sc:=rng.randf_range(.786,1.21)
				var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(-2.98,3.107)).scaled(Vector3(sc,sc*rng.randf_range(.79,1.17),sc)),p-Vector3.UP*.028)
				if (r+3)%6==0 or rng.randf()<.163 or index>7 and rng.randf()>.382:cut_straw.append(tr)
				else:full.append(tr)
		if full.size()>0:
			var crop=bank.cluster(home,"ears",full,68.)
			crop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if cut_straw.size()>0:
			var stubble=bank.cluster(trim,"straw",cut_straw,49.4)
			stubble.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 水面低于沟岸，顺岩槽由北向南流，近岸留下白沫和苔石。
	var canal:=Mason.new(contact,Routes.START)
	var left:Vector3
	var right:Vector3
	var ferns:=[]
	for i in 41:
		var z:float=-80.+i
		var center:float=17.+1.864*sin((z+37.)*.162)
		var w:=1.793*maxf(0.,sin(PI*i/40.))**.527+.016
		var level:float=-228.156-.003*i
		var a:=Routes.local(center-w,z,level)
		var b:=Routes.local(center+w,z,level)
		if i>0:
			canal.stream(right,left,b,a,Color("387779"),Color("78a39c"),.163,i-1.,float(i))
		for sign0 in [-1,1]:
			if rng.randf()<.46:
				var p:=at(center+2.17*sign0,z)
				var scale0:=Vector3.ONE*rng.randf_range(.204,.554)
				bank.put(trim,"rock2",p,rng.randf_range(-PI,PI),scale0,64.,true)
				for j in 3:
					var spot:=at(center+sign0*(2.548+.286*j),z+rng.randf_range(-.2,.2))
					ferns.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)),spot))
		left=a
		right=b
	canal.commit(home,bank.material,"回水渠",177.)
	bank.cluster(trim,"fern",ferns,62.)

func _wheel() -> void:
	var center:=at(8.703,-72.8)
	bank.put(home,"mill_tower",center)
	rotor=bank.put(home,"sails",center+Vector3(0,22.,5.296))
	for s in [-1,1]:
		for u in [-1,1]:
			_wall(center,Vector3(s*6.513,1.121,u*3.261),Vector3(1.85,2.242,1.92),0.,"大轮底座")
			_wall(center,Vector3(s*6.104,2.911,u*3.192),Vector3(1.179,3.193,1.192),0.,"轮架")
	# 长磨坊的水槽与悬缆，路下留足净空。
	var chute:=Mason.new(contact,center)
	for x in [-1,1]:
		var a:=center+Vector3(-5.474,12.622,x*.486)
		var b:=Routes.local(-11.661,-58.514,-222.645)+Vector3(0,0,x*.486)
		chute.beam(a,b,.216,.409,Color("734635"))
		chute.beam(a+Vector3.UP*1.409,b+Vector3.UP*.819,.069,.076,Color("bc8855"))
		for j in range(8):
			var p:=a.lerp(b,(j+.5)/8.)
			chute.beam(p,p+Vector3.UP*lerpf(1.42,.83,j/8.),.058,.069,Color("6e4030"))
	chute.commit(home,bank.material,"送谷槽")
	for c in [Vector2(7,-34),Vector2(-31,-54),Vector2(15,41),Vector2(-60,-62)]:
		var p:=at(c.x,c.y)
		for i in 3:
			bank.put(trim,"sheaf",p+Vector3(.486*i,0,.21*i),.615*i,Vector3.ONE,49.,true)

func _dust() -> void:
	dust=CPUParticles3D.new()
	dust.name="28_石磨逸粉"
	dust.emitting=false
	dust.amount=37
	dust.lifetime=.348
	dust.direction=Vector3(.682,.824,.256)
	dust.spread=58.
	dust.gravity=Vector3(.143,-1.263,.02)
	dust.initial_velocity_min=.491
	dust.initial_velocity_max=1.156
	dust.scale_amount_min=.39
	dust.scale_amount_max=1.19
	dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius=.249
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.249,.71,1.])
	ramp.colors=PackedColorArray([Color(1.,.98,.83,0.),Color(1.,.944,.742,.776),Color(1.,.897,.726,.358),Color(1.,.873,.704,0.)])
	dust.color_ramp=ramp
	var size:=Curve.new()
	size.add_point(Vector2(0,.041))
	size.add_point(Vector2(.263,1.))
	size.add_point(Vector2(1.,.193))
	dust.scale_amount_curve=size
	dust_material=StandardMaterial3D.new()
	dust_material.vertex_color_use_as_albedo=true
	dust_material.albedo_color=Color("fff0cb")
	dust_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	dust_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh:=ArrayMesh.new()
	var verts:=PackedVector3Array()
	for i in 7:
		var t:=TAU*i/7.
		var u:=TAU*(i+1)/7.
		verts.append_array(PackedVector3Array([Vector3.ZERO,Vector3(.027*cos(u),.019*sin(u),0),Vector3(.027*cos(t),.019*sin(t),0)]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,dust_material)
	dust.mesh=mesh
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	home.add_child(dust)

func update_recipe(recipe) -> void:
	heat.visible=recipe.served>0
	served.visible=recipe.served>0
	hearth_light.visible=heat.visible and not low
	dinner.visible=recipe.visited.has("28_oldoven_room_3")
	cloth.visible=recipe.visited.has("28_oldoven_room_5")
	returned.visible=recipe.homecoming
	kneaded.visible=recipe.phase==3 and recipe.brew_at=="28_oldoven_knead"
	cut.visible=recipe.phase==6 and recipe.brew_at=="28_oldoven_knead"
	proof_mesh.visible=recipe.phase==4 and recipe.brew_at=="28_oldoven_proof"
	risen.visible=recipe.phase==5 and recipe.brew_at=="28_oldoven_proof"
	for id in flours:flours[id].visible=recipe.phase==2 and recipe.brew_at==id and recipe.grinding<.001
	room_proof.visible=recipe.phase in [4,5] and recipe.brew_at=="28_oldoven_room_7"
	dust.emitting=recipe.grinding>.0 and current_origin.is_finite() and not far and current_origin.distance_to(Routes.START)<120.
	_rise(recipe)

func resume_mill(recipe,sites:Dictionary) -> void:
	dust.emitting=false
	current_origin=Vector3.INF
	if recipe.phase==2 and sites.has(recipe.brew_at):
		current_origin=sites[recipe.brew_at].position
		if recipe.grinding>0.:start_dust(current_origin)

func start_dust(p:Vector3) -> void:
	current_origin=p
	dust.position=p+Vector3(.027,1.061,.294)
	dust.emitting=true
	dust.restart()

func lighting(amount:float,lite:bool) -> void:
	night=amount
	low=lite
	trim.visible=not low
	for pair in lamps:
		pair[0].light_energy=pair[1]*(.421+.942*night)
		pair[0].visible=not lite
	hearth_light.visible=heat.visible and not low
	var count:=18 if lite else 37
	if dust.amount!=count:dust.amount=count

func focus(p:Vector3) -> void:
	far=p.distance_squared_to(Routes.START)>660.*660.
	home.visible=not far

func _rise(recipe) -> void:
	if recipe.phase in [4,5]:
		var f:float=1.-recipe.time_left/Recipe.PROOF_SECONDS
		var size:=Vector3.ONE.lerp(Vector3(1.16,1.58,1.25),smoothstep(0.,1.,f))
		proof_mesh.scale=size
		room_proof.scale=size

func animate(dt:float,clock:float,recipe) -> void:
	if far:return
	rotor.rotation.z=fposmod(rotor.rotation.z+dt*(.067+.019*sin(clock*.387)),TAU)
	first_fire.scale=Vector3(1.+.057*sin(clock*8.73),.927+.194*sin(clock*13.68)+.061*sin(clock*23.73),1.)
	first_lamp.light_energy=(1.269+.193*sin(clock*12.43))*(.873+night*.365)
	if recipe.grinding>0.:
		for mill in mills.values():
			if mill.position.distance_to(current_origin)<1.18:mill.rotation.y+=dt*3.125
	elif dust.emitting:dust.emitting=false
	_rise(recipe)
	if heat.visible:
		hearth_light.light_energy=1.933+.19*sin(clock*12.68)
		hearth_flame.scale=Vector3(1.+.09*sin(clock*8.),.95+.164*sin(clock*11.8),1.)
