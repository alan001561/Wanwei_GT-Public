extends RefCounted

const T=preload("39_topology.gd")
const K=preload("39_kitchen.gd")
const Mason=preload("39_masonry.gd")
const Water=preload("39_water.gd")
const Library=preload("39_library.gd")
const HUB:=T.BASE
const DING_TITLES:=["天井聚沫","梅烟抱春","莲房听雨","松脂含风","桂露留香","九曲归帆","紫苏踏露","望潮孤星","赤霞夜渡"]
const HOME_DING:=Vector3(0,0,-22.56)
const HALL_AT:=Vector3(-11.3,0,-13.1)
var data:T
var lib:Library
var room:Node3D
var kitchen:K
var water=Water.new()
var options:Dictionary={}
var cookers:Array=[]
var vessels:Array=[]
var dings:Array=[]
var halls:Array=[]
var rest_pools:Array=[]
var story_lights:Array=[]
var wheels:Dictionary={}
var dining:Node3D
var steam_at_hand:Node3D
var bowl_surface:MeshInstance3D
var vessel:MeshInstance3D
var lift:Node3D
var holder:Node3D
var strip:Node3D
var wet:MeshInstance3D
var shelf_cursor:Node3D
var station_cloud:Node3D
var jet:MeshInstance3D
var short_jet:MeshInstance3D
var tray:Node3D
var tray_seat:Vector3
var jet_drop:float
var hall_shafts:Array=[]
var drops:Array=[]
var signals:Array=[]
var seat_position:Vector3
var fill_position:Vector3
var _last_tick:= -1
var _last_bowl:= -2
var _last_simple:=false
var _last_hand_simple:=false
var _last_hand_location:=Vector3.ZERO
var _elapsed:=.0
var _bowl_key:=""
var _hand_anchor:Node3D
var _delivered:=false
var _valve_target:=Vector2.ZERO
var _jet_mode:= -1
var _camera_facing:=.0

func _node(parent:Node3D,title:String,p:=Vector3.ZERO) -> Node3D:
	var result:=Node3D.new()
	result.name="39_"+title
	result.position=p
	parent.add_child(result)
	return result

func build(parent:Node3D,topology,library,cook) -> void:
	data=topology
	lib=library
	kitchen=cook
	room=_node(parent,"热泉宫")
	strip=_node(room,"可拆近景")
	_hub()
	for id in T.YARDS:_yard(id)
	_hand()
	for gate in T.GATES:
		var meta:Array=T.GATES[gate]
		_option("gate"+gate,meta[0]-meta[1]*10.2,3.44,meta[3],"gate")
	_sync(true)

func _option(id:String,p:Vector3,r:float,title:String,kind:="work") -> void:
	options[id]={"position":p,"radius":r,"name":title,"kind":kind,"id":K.PREFIX+id}
	if kind in ["work","seat","return","bath","story"]:
		data.map_pins.append({"p":p,"name":title,"kind":kind,"id":id})

func _hub() -> void:
	var plinth=Mason.new(HUB)
	_ding(0,HUB+HOME_DING,plinth)
	# 沿入口的人行磨光带和栓台排水沟分铺。三米正路不置障碍。
	for side in [-1,1]:
		for j in 24:
			var p:=HUB+Vector3(side*2.58,0,12.1-.84*j)
			var main:="wet" if (j>16 or j%7==1) else ("porous" if j%4==1 else "bluestone")
			plinth.slab(main,p-Vector3.UP*.057,Vector3(.65,.079,.794),.012*sin(j*1.682),.047)
			var d:=Vector3(side*.381,.018,.0)
			plinth.rod("cast",p+d+Vector3.BACK*.411,p+d+Vector3.FORWARD*.411,.016,6)
		for j in 7:
			var p:=HUB+Vector3(side*(3.44+.647*j),0,-6.57)
			plinth.slab("porous" if j%3!=0 else "tufa",p-Vector3.UP*.033,Vector3(.628,.047,.355),0.,.03)
		_standard(HUB+Vector3(side*3.754,0,7.64),true)
		_standard(HUB+Vector3(side*4.822,0,-1.07),false)
		_standard(HUB+Vector3(side*18.31,0,-7.725),true)
		_standard(HUB+Vector3(side*17.72,0,-31.276),true)
		for j in 4:
			var x:float=side*(19.41+1.2*sin(j*2.5))
			var p:=HUB+Vector3(x,0,-11.-j*5.9)
			if absf(p.z-HUB.z+23.)>4.:
				_rock_group(p,j,1.382)
	# 地面铜环和压缝铜扣引出天井轴线。
	plinth.annulus("rubbed",HUB,Vector2(3.494,3.494),.982,.018,72)
	plinth.annulus("cast",HUB,Vector2(3.62,3.62),.99,.014,72)
	for i in 9:
		var p:=HUB+Vector3(sin(TAU*i/9),0,cos(TAU*i/9))*3.558
		plinth.rod("gilt",p+Vector3.DOWN*.024,p+Vector3.UP*.026,.053,10)
	var sign_at:=HUB+Vector3(0,0,10.82)
	var port:MeshInstance3D=lib.place(room,"portico",sign_at,PI,110.,"迎客楼")
	for s in [-1,1]:
		var x:=4.75*float(s)
		data.solid(sign_at+Vector3(x,0,0),Vector3(1.084,5.143,1.142),0.,"迎客柱")
		var hook:=lib.hook("portico","LampL" if s<0 else "LampR")
		lib.place(room,"lantern",port.transform*hook,0.,28.,"门灯")
	lib.sign_text(room,port.transform*lib.hook("portico","Lintel"),PI,"归　灯",.487,82.)
	lib.sign_text(room,sign_at+lib.hook("portico","Lintel"),0.,"九 鼎 热 泉 宫",.397,82.)
	_option("home",HUB+T.RETURN_POS,2.35,"归灯","return")
	_station(plinth)
	_shelf()
	_feast(plinth)
	for i in 9:
		_cooker(i,plinth)
	_story(6,HUB+Vector3(-5.43,0,-29.87),"jugs")
	_story(7,HUB+Vector3(-9.771,0,.403),"linens")
	_story(8,HUB+Vector3(7.02,0,-6.401),"jugs")
	# 立体蒸汽在井口斜光中分前后层，杆件不参与全局环境。
	for n in 3:
		var c:=HUB+Vector3(2.08+1.49*n,1.489+2.31*n,-22.1+3.74*n)
		var beam:Node3D=water.mist(room,c,5.84-1.19*n,31.-1.3*n,.12,"light",2)
		beam.rotation.z= -.255
		hall_shafts.append(beam)
	plinth.finish(room,lib,"泉宫压石与错金铺装",227.)

func _station(b) -> void:
	var at:=HUB+T.STAND
	lib.place(room,"stand",at,.0,53.,"泉台")
	data.solid(at,Vector3(5.12,1.749,1.62),0.,"调温台")
	var mask:=at+lib.hook("stand","Mask")
	lib.place(room,"beast",mask,.0,41.,"引泉兽口")
	data.solid(mask+Vector3(0,0,.392),Vector3(1.235,.885,.834),0.,"铜吻")
	for id in ["mix","flow"]:
		var pos:=at+lib.hook("stand","Mix" if id=="mix" else "Flow")
		wheels[id]=lib.place(room,"valve",pos,.0,34.,"调温" if id=="mix" else "水量")
		var target:=pos+Vector3(0,-1.071,.771)
		_option(id,target,2.144,"调温轮" if id=="mix" else "水量轮")
		lib.sign_text(room,at+Vector3(pos.x-at.x,1.882,.401),0.,"温" if id=="mix" else "量",.233,15.)
	var spout:=mask+lib.hook("beast","Jet")
	fill_position=at+lib.hook("stand","Fill")
	var drain:=at+lib.hook("stand","Drain")
	b.terrace("wet",Vector3(drain.x,at.y,drain.z),Vector2(.883,.561),-.031,.219,.816,32,.014)
	b.terrace("cast",Vector3(drain.x,at.y,drain.z),Vector2(.874,.555),.204,.246,.827,32,.013)
	water.pool(room,Vector3(drain.x,at.y+.169,drain.z),Vector2(.751,.472),false,.47)
	var swivel:=at+Vector3(.0,.613,1.171)
	b.rod("cast",at+Vector3(.0,.13,1.171),swivel,.045,9)
	b.rod("gilt",swivel-Vector3.UP*.062,swivel,.058,14)
	tray=_node(room,"转臂盏托",swivel)
	tray_seat=fill_position-swivel
	var arm=Mason.new()
	arm.rod("rubbed",Vector3.ZERO,tray_seat-Vector3.UP*.028,.033,9)
	arm.rod("cast",tray_seat-Vector3.UP*.048,tray_seat,.092,18)
	arm.rod("rubbed",tray_seat-Vector3.UP*.019,tray_seat-Vector3.UP*.012,.096,18)
	arm.finish(tray,lib,"承盏铜片",31.)
	jet=water.stream(room,spout,Vector3(0,at.y+.162-spout.y,drain.z-spout.z),.083)
	jet_drop=spout.y-fill_position.y
	short_jet=water.stream(room,spout,fill_position-spout,.058,true)
	station_cloud=water.mist(room,drain-Vector3.UP*.205,1.113,1.978,.0,"steam",3)
	var wet_edge=Mason.new(at)
	wet_edge.annulus("wet",at+Vector3(0,0,1.532),Vector2(1.693,1.044),.423,.016,42,.098)
	wet=wet_edge.finish(room,lib,"溅湿的石面",23.)
	_option("pour",at+Vector3(0,0,2.133),1.808,"兽口接泉")
	lib.lamp(room,at+Vector3(1.176,2.713,1.731),Color("ffcc88"),6.384,1.978,.62)

func _shelf() -> void:
	var p:=HUB+T.SHELF
	lib.place(room,"shelf",p,0.,39.,"借盏架")
	data.solid(p,Vector3(2.517,1.796,.731),0.,"盏架")
	for i in 12:
		var pt:=p+lib.hook("shelf","Bowl%02d"%i)
		var n:MeshInstance3D=lib.place(room,"bowl%02d"%i,pt,0.,14.,"借盏%02d"%i)
		vessels.append(n)
	shelf_cursor=_node(room,"选器小引")
	var b=Mason.new()
	b.slab("rubbed",Vector3(0,-.045,.307),Vector3(.387,.034,.034),0.,.008)
	b.rod("jade",Vector3(0,-.048,.317),Vector3(0,-.113,.327),.036,6,.007)
	b.finish(shelf_cursor,lib,"借盏签",15.)
	lib.sign_text(room,p+Vector3(0,1.521,-.219),0.,"借　盏　处",.171,27.)
	lib.lamp(room,p+Vector3(.8,2.101,1.142),Color("ffdfa1"),4.543,1.589,.58)
	_option("shelf",p+Vector3.BACK*.862,2.058,"借盏处")

func _feast(b) -> void:
	var table:=HUB+T.SEAT
	lib.place(room,"table",table,0.,36.,"旅人食案")
	seat_position=table+lib.hook("table","Serve")
	data.solid(table,Vector3(1.893,.817,.897),0.,"食案")
	var pond:=HUB+Vector3(-11.816,0,-3.912)
	b.terrace("wet",pond,Vector2(3.461,2.778),-.081,.367,.839,48,.032)
	b.terrace("tufa",pond,Vector2(3.451,2.764),.318,.473,.835,48,.029)
	b.terrace("rubbed",pond,Vector2(3.454,2.778),.36,.404,.971,48,.03)
	water.pool(room,pond+Vector3.UP*.344,Vector2(3.139,2.538),false,.41,Vector2(.386,.248))
	water.mist(room,pond+Vector3.UP*.339,3.386,2.561,.356)
	data.solid(pond,Vector3(6.964,.486,5.63),0.,"小汤池")
	for j in 4:
		var a:=j*.366+3.01
		var p:=pond+Vector3(sin(a)*3.236,0,cos(a)*2.64)
		_rock_group(p,j,1.164)
	var backdrop:=table+Vector3(0,0,-1.412)
	for j in [-1,1]:
		var a:=backdrop+Vector3(j*1.486,0,0)
		b.rod("lacquer",a,a+Vector3.UP*2.533,.076,9)
		b.rod("oxidized",a,a+Vector3.UP*.24,.131,10)
		data.solid(a,Vector3(.272,2.588,.273),0.,"帘杆")
	b.rod("timber",backdrop+Vector3(-1.734,2.469,0),backdrop+Vector3(1.734,2.469,0),.067,9)
	for j in range(16):
		var left:=backdrop+Vector3(-1.42+j*.177,0,.034*sin(j*2.3))
		var right:=backdrop+Vector3(-1.42+(j+1)*.177,0,.034*sin((j+1)*2.3))
		var base:=.483+.16*sin(j*.63)
		b.quad("indigo",left+Vector3.UP*base,right+Vector3.UP*base,right+Vector3.UP*2.445,left+Vector3.UP*2.445,Vector3.BACK,.921)
		b.rod("plait",left+Vector3.UP*base,right+Vector3.UP*base,.012,5)
	data.solid(backdrop,Vector3(2.971,2.475,.103),0.,"旅人帘")
	lib.sign_text(room,backdrop+Vector3(0,1.862,.072),.0,"留　一　席",.227,24.)
	# 手巾有自己的案凳，给双耳釜和原案上的箸枕都留出位置。
	var stool:=table+Vector3(.273,0,-.871)
	lib.place(room,"stool",stool,.419,25.,"待客凳")
	lib.place(room,"linens",stool+lib.hook("stool","Tray"),.419,15.,"叠巾")
	data.solid(stool,Vector3(.689,.956,.689),.0,"待客凳","",true)
	dining=_node(room,"入席以后")
	lib.place(dining,"lantern",table+lib.hook("table","Lamp"),0.,23.,"暖席灯")
	lib.lamp(dining,table+Vector3(-.622,1.548,.148),Color("ffb572"),4.382,1.918,.761)
	var ring=Mason.new(pond)
	ring.annulus("gilt",pond+Vector3.UP*.358,Vector2(1.71,1.247),.968,0.,38,.01)
	ring.finish(dining,lib,"一席余波",32.)
	_option("seat",table+Vector3.BACK*.814,2.256,"旅人留席","seat")

func _cooker(i:int,b) -> void:
	var at:Vector3=HUB+T.COOKS[i]
	var dir:Vector3=(HOME_DING-T.COOKS[i]).normalized()
	var facing:=atan2(dir.x,dir.z)
	var tang:=Vector3(dir.z,0,-dir.x)
	var pan:=at+tang*1.117
	lib.place(room,"stove",at,facing,32.,"小灶%02d"%i)
	lib.place(room,"stool",pan,facing,21.,"味凳%02d"%i)
	var dish:MeshInstance3D=lib.place(room,"flavor%02d"%i,pan+lib.hook("stool","Tray"),facing,18.,"鲜味%02d"%i)
	var active:Node3D=water.mist(room,at+Vector3.UP*.759,.654,.347,.364,"fire",3)
	var marker:=_node(room,"灶签%02d"%i)
	var tag:=pan-dir*.385
	b.rod("timber",tag,tag+Vector3.UP*1.394,.033,7)
	b.slab("lacquer",tag+Vector3.UP*.972,Vector3(.617,.36,.074),facing,.014)
	lib.sign_text(room,tag+Vector3.UP*1.146+dir*.044,facing,K.HERBS[i],.143,15.)
	lib.place(marker,"lantern",tag+Vector3.UP*1.381,0.,23.,"入味灯")
	b.annulus("wet",at,Vector2(.927,.927),.639,.017,26,.036)
	b.annulus("rubbed",at,Vector2(.781,.781),.933,.021,30)
	data.solid(at,Vector3(1.282,.931,1.282),0.,"火膛","",true)
	data.solid(pan,Vector3(.689,.817,.689),.0,"味凳","",true)
	data.solid(tag,Vector3(.611,1.409,.098),facing,"灶签")
	var effect:=_node(room,"入味落点_%d"%i)
	var grain:=Mason.new()
	for j in 4:
		var u:=Vector3(.028*cos(j*2.3),.0,.037*sin(j*2.3))
		grain.rod(["salt","rose","moss","amber"][(i+j)%4],u,u+Vector3(.007,.018,.01),.012,6,.008)
	grain.finish(effect,lib,"落料_%d"%i,22.)
	effect.visible=false
	cookers.append({"pos":at,"pot":at+lib.hook("stove","Pot"),"fire":active,"taken":marker,"dish":dish,"effect":effect,"from":pan+Vector3.UP*.761})
	_option("cook%d"%i,at+dir*.98,2.837,K.HERBS[i]+"灶")

func _standard(p:Vector3,lit:bool) -> void:
	lib.place(room,"pier",p,0.,27.,"地灯座")
	lib.place(room,"lantern",p+lib.hook("pier","Lamp"),0.,47.,"引路灯")
	if lit:lib.lamp(room,p+Vector3.UP*1.327,Color("ffb16b"),5.949,1.978,.403)
	data.solid(p,Vector3(.791,1.592,.791),.0,"灯座","",true)

func _rock_group(p:Vector3,j:int,s:float) -> void:
	var r:MeshInstance3D=lib.place(strip,"outcrop%d"%(j%3),p,float(j)*.93,21.,"泉脊")
	r.scale=Vector3(s,s*.923,s)
	lib.place(strip,"reeds",p+Vector3(.263*s,.04,.376*s),float(j)*.719,15.,"拂石")
	data.solid(p,Vector3(1.416*s,.762*s,1.412*s),.0,"石隙","",true)

func _story(i:int,p:Vector3,model:String) -> void:
	var n:MeshInstance3D=lib.place(room,model,p,sin(i*1.865)*.584,22.,"故事%02d"%i)
	var size:Vector3=n.mesh.get_aabb().size
	data.solid(p,Vector3(size.x,size.y,size.z),n.rotation.y,"故事")
	var pin:=_node(room,"读后记号_%d"%i)
	var point:=p+Vector3(.397,0,-.336)
	var b=Mason.new(point)
	b.rod("timber",point,point+Vector3.UP*.961,.026,7)
	b.slab("linen",point+Vector3.UP*.681,Vector3(.21,.312,.019),0.,.009)
	b.rod("vermilion",point+Vector3.UP*.932,point+Vector3.UP*.762,.023,6)
	b.finish(room,lib,"手札_%d"%i,23.)
	lib.place(pin,"lantern",point+Vector3.UP*.983,.0,17.,"留痕")
	story_lights.append([i,pin])
	_option("story%d"%i,p+Vector3.BACK*.665,1.752,T.STORY[i][0],"story")

func _ding(i:int,p:Vector3,b) -> void:
	var key:="ding%02d"%i
	var mask:=lib.hook(key,"Mask")
	var radius:float=mask.z+(.924 if i==0 else .774)
	var pond_r:float=radius+(1.548 if i==0 else 1.36)
	var plate:=p+Vector3.UP*.816
	b.terrace("rock",p,Vector2(radius,radius),-.04,.49,.001,52,.067,i*.337)
	b.terrace("bluestone",p,Vector2(radius*.921,radius*.921),.422,.762,.001,52,.057,i*.478)
	b.terrace("porous",p,Vector2(radius*.896,radius*.896),.684,.816,.0001,48,.033,i)
	b.terrace("wet",p,Vector2(pond_r,pond_r),-.053,.361,.937,64,.021,i)
	b.terrace("ochre",p,Vector2(pond_r,pond_r),.344,.451,.932,64,.022,i)
	b.terrace("cast",p,Vector2(pond_r+.018,pond_r+.018),.222,.279,.972,64,.022,i)
	b.annulus("rubbed",p,Vector2(pond_r+.203,pond_r+.203),.992,.02,72,.006)
	var copper:MeshInstance3D=lib.place(room,key,plate,0.,129. if i==0 else 95.,DING_TITLES[i])
	var spout:=plate+mask
	var beast:MeshInstance3D=lib.place(room,"beast",spout,0.,64.,"鼎面兽首%d"%i)
	var scale_beast:=1.642 if i==0 else 1.239
	beast.scale=Vector3.ONE*scale_beast
	var jet_start:=spout+lib.hook("beast","Jet")*scale_beast
	var target:=p+Vector3(0,.307,pond_r*.91)
	water.stream(room,jet_start,target-jet_start,.109*scale_beast)
	var outlet:=water.pool(room,p+Vector3.UP*.318,Vector2(pond_r*.979,pond_r*.979),false,1.,Vector2(.5,.965))
	water.mist(room,target,1.624,3.62,.47,"steam",3)
	var steam:=plate+lib.hook(key,"Steam")
	var fill_radius:=lib.hook(key,"InnerRim").x
	water.pool(room,plate+lib.hook(key,"Water"),Vector2.ONE*fill_radius,false,.617)
	for j in 4:
		var loc:=steam+Vector3(cos(j*2.4)*radius*.37,.323*j,sin(j*2.4)*radius*.37)
		water.mist(room,loc,radius*.77,4.56+j*1.27,.306+.042*j,"steam",2)
	for n in 3:
		var angle:=PI*(.766+.238*n)
		var stone:=p+Vector3(sin(angle),0,cos(angle))*pond_r
		_rock_group(stone,i+n,1.37+.362*sin(angle))
	var front:=p+Vector3(0,.0,pond_r+.026)
	b.slab("oxidized",front,Vector3(2.481,.524,.177),0.,.056)
	lib.sign_text(room,front+Vector3(0,.269,.104),0.,DING_TITLES[i],.231,35.)
	data.solid(p,Vector3(pond_r*2.013,1.044,pond_r*2.013),0.,"鼎池_%d"%i,"",true)
	data.solid(plate,Vector3(radius*1.826,lib.hook(key,"Steam").y,radius*1.826),0.,"鼎腹_%d"%i,"",true)
	dings.append({"p":p,"key":key,"body":copper,"title":DING_TITLES[i],"pool":outlet,"to":target,"radius":pond_r})
	lib.lamp(room,spout+Vector3(1.518,.429,3.34),Color("ffd595"),9.478,3.717,.589)

func _yard(key:String) -> void:
	var info:Array=T.YARDS[key]
	var c:Vector3=data.pads[key].p
	var idx:int=info[3]
	var b=Mason.new(c)
	var tag:=key.unicode_at(0)%6
	if idx>0:
		var monument:=c+Vector3(12.935,0,-13.403)
		if idx==7:monument=c+Vector3(12.87,0,-10.29)
		_ding(idx,monument,b)
	if idx in range(1,7):
		var p:=c+HALL_AT
		var yard:MeshInstance3D=lib.place(room,"hall",p,.0,69.,"汤院_"+key)
		var roof_pos:=p+lib.hook("hall","Roof")
		lib.place(room,"roof",roof_pos,0.,86.,"飞檐_"+key)
		var door:=p+lib.hook("hall","Door")
		var bath:=p+lib.hook("hall","Bath")
		var label:=p+lib.hook("hall","Sign")
		lib.sign_text(room,label,0.,info[1],.29,49.)
		lib.place(room,"bath",bath,0.,41.,"坐池_"+key)
		var bath_mask:=bath+lib.hook("bath","Mask")
		lib.place(room,"beast",bath_mask,0.,33.,"院引泉_"+key)
		var mouth:=bath_mask+lib.hook("beast","Jet")
		var end:=bath+Vector3(0,.305,-.353)
		water.stream(room,mouth,end-mouth,.063)
		var liquid:=water.pool(room,bath+lib.hook("bath","Water"),Vector2(2.716,1.446),false,.572,Vector2(.5,.38))
		liquid.material_override.set_shader_parameter("deep",Color.from_hsv(.418+idx*.026,.658,.473))
		var vapour:=water.mist(room,bath+Vector3.UP*.332,3.691,2.261,.29,"steam",3)
		rest_pools.append([vapour,liquid])
		_option("bath%d"%(idx-1),bath+Vector3(0,0,2.651),1.721,info[1]+" · "+info[2],"bath")
		var m:="linens" if idx in [1,2,6] else ("jugs" if idx in [3,4] else "flavor04")
		var note:=p+lib.hook("hall","Story")
		_story(idx-1,note,m)
		# 房间墙体按门柱与窗框各自留缝，门内外地坪连续。
		for s in [-1,1]:
			data.solid(p+Vector3(s*6.197,0,0),Vector3(.493,3.87,8.893),.0,"侧墙"+key)
			data.solid(p+Vector3(s*4.31,0,4.2),Vector3(4.228,3.862,.517),.0,"门侧"+key)
			var eav:=roof_pos+lib.hook("roof","EaveL" if s<0 else "EaveR")-Vector3.UP*.637
			lib.place(room,"lantern",eav,0.,43.,"檐灯"+key)
			lib.lamp(room,eav+Vector3.UP*.23,Color("ffba74"),5.49,1.861,.384)
			for j in 3:
				var edge:=p+Vector3(s*(3.311+j*1.176),0,4.585)
				b.slab("porous" if (idx+j)%3 else "wet",edge,Vector3(1.202,.112,.58),0.,.041)
				lib.place(strip,"reeds",edge+Vector3(.139,.079,.376),j*1.271,17.,"墙根兰")
			var at:=door+Vector3(s*3.214,0,2.385)
			_standard(at,true)
			for j in range(9):
				var side_step:=door+Vector3(s*2.02,0,.464+j*.429)
				b.slab("wet" if j%3 else "tufa",side_step-Vector3.UP*.049,Vector3(.336,.074,.398),.011*j,.025)
		data.solid(p+Vector3(0,0,-4.208),Vector3(12.66,3.805,.412),0.,"背窗"+key)
		data.solid(p+Vector3(0,2.418,4.2),Vector3(4.516,1.492,.41),0.,"门梁"+key)
		data.solid(p+Vector3(0,3.891,0),Vector3(13.937,.199,9.982),0.,"屋檐"+key)
		data.solid(bath+Vector3(0,0,.022),Vector3(5.896,.462,3.853),0.,"池壁"+key)
		data.solid(bath+Vector3(0,0,-1.762),Vector3(2.469,1.247,.788),0.,"室内泉台"+key)
		var seat:=p+Vector3(-4.347,0,1.16)
		lib.place(room,"stool",seat,.34,25.,"更鞋")
		lib.place(room,"flavor%02d"%(idx-1),seat+lib.hook("stool","Tray"),.34,17.,"院味")
		data.solid(seat,Vector3(.683,.827,.683),.0,"浴凳","",true)
		lib.lamp(room,p+Vector3(-1.322,2.674,.892),Color("f7ce99"),7.89,3.327,.699)
		halls.append({"key":key,"p":p,"node":yard,"door":door,"bath":bath,"story":note,"title":info[1]})
	else:
		var look:=c+Vector3(-9.715,0,-7.591)
		var story_id:int=9 if idx==7 else (10 if idx==8 else 11)
		_story(story_id,look,"linens" if idx==7 else "jugs")
		lib.place(room,"portico",c+Vector3(0,0,8.46),0.,112.,"望台门")
		lib.sign_text(room,c+Vector3(0,0,8.46)+lib.hook("portico","Lintel"),0.,info[1],.329,56.)
		for s in [-1,1]:
			data.solid(c+Vector3(4.75*s,0,8.46),Vector3(1.085,5.146,1.141),0.,"望台柱")
			_standard(c+Vector3(s*6.046,0,5.996),true)
		var rim:=c+Vector3(10.061,0,11.854)
		b.terrace("wet",rim,Vector2(6.314,4.648),-.111,.636,.91,36,.073,tag)
		b.terrace("porous",rim,Vector2(6.326,4.658),.553,.729,.91,36,.073,tag)
		water.pool(room,rim+Vector3.UP*.514,Vector2(5.96,4.341),false,.24)
		data.solid(rim,Vector3(12.681,.796,9.391),.0,"回水池")
	for j in 5:
		var p:=c+Vector3(-19.674+3.239*j,0,10.548+3.832*cos(tag+j*.968))
		var scale_rock:=1.334+.465*cos(idx*2.711+j)
		_rock_group(p,j+idx,scale_rock)
		if j%2==0:
			var table:=p+Vector3(-.434,0,2.331)
			lib.place(room,"table",table,.0,34.,"歇脚食案")
			lib.place(room,"bowl%02d"%((j+idx)%12),table+lib.hook("table","Serve"),.0,12.,"歇脚盏")
			data.solid(table,Vector3(1.927,.843,.892),0.,"长案")
			if j==0:lib.place(room,"lantern",table+lib.hook("table","Lamp"),.0,24.,"茶灯")
	for a in 4:
		var p:=c+Vector3(0,0,1).rotated(Vector3.UP,a*PI*.5+.756)*6.197
		b.annulus("rubbed",p,Vector2(.564,.564),.86,.018,18,.061)
		b.rod("wet",p-Vector3.UP*.03,p+Vector3.UP*.015,.433,8)
	b.finish(room,lib,info[1]+"砌台",211.)

func _hand() -> void:
	holder=_node(room,"捧持装配")
	lift=_node(holder,"器底")
	vessel=MeshInstance3D.new()
	vessel.name="39_随身铜盏"
	lift.add_child(vessel)
	bowl_surface=water.pool(lift,Vector3.ZERO,Vector2.ONE,true)
	steam_at_hand=water.mist(lift,Vector3.ZERO,.246,.298,.321,"steam",2)
	holder.visible=false
	holder.position=HUB+Vector3(0,1.116,-.418)

func attach_hand(anchor:Node3D) -> void:
	_hand_anchor=anchor

func _sync(force:=false) -> void:
	var s:Dictionary=kitchen.state
	if not force and _last_tick==kitchen.tick and _last_simple==lib.low:return
	_last_tick=kitchen.tick
	_last_simple=lib.low
	for i in 12:vessels[i].visible=i!=s.vessel
	shelf_cursor.position=vessels[int(s.selected)].position
	shelf_cursor.visible=not s.delivered and s.water_ml<=.0
	dining.visible=s.delivered
	wet.visible=s.wet
	_delivered=s.delivered
	_valve_target=Vector2(-float(s.mix)*.984,-float(s.flow)*1.675)
	if force:
		wheels.mix.rotation.z=_valve_target.x
		wheels.flow.rotation.z=_valve_target.y
	jet.visible=kitchen.rate()>0. and kitchen.active!="fill"
	short_jet.visible=kitchen.rate()>0. and kitchen.active=="fill"
	tray.rotation.y=0. if short_jet.visible else PI*.513
	for stream in [jet,short_jet]:
		stream.material_override.set_shader_parameter("rate",kitchen.rate()/212.)
		stream.material_override.set_shader_parameter("heat",(kitchen.temp()-29.)/52.)
	water.intensity(station_cloud,kitchen.steam()*.763)
	for i in 9:
		var c:Dictionary=cookers[i]
		var picked:bool=bool(int(s.flavors)&(1<<i))
		c.taken.visible=picked
		c.dish.scale=Vector3(1.,.732,1.) if picked else Vector3.ONE
	for i in rest_pools.size():
		var used:bool=bool(int(s.courts)&(1<<i))
		water.intensity(rest_pools[i][0],.574 if used else .272)
		rest_pools[i][1].material_override.set_shader_parameter("warm",1. if used else .0)
	for pair in story_lights:pair[1].visible=bool(int(s.stories)&(1<<pair[0]))
	holder.visible=s.vessel>=0
	if not holder.visible:
		_last_bowl= -1
		return
	var next_key:="bowl%02d"%int(s.vessel)
	if _last_bowl!=s.vessel or _last_hand_simple!=lib.low or force:
		_bowl_key=next_key
		_last_bowl=s.vessel
		_last_hand_simple=lib.low
		vessel.mesh=lib.mesh(next_key,lib.low)
		var q:Vector3=lib.hook(next_key,"Liquid")
		steam_at_hand.position=q
		bowl_surface.position=q

func _liquid() -> void:
	var ratio:float=kitchen.amount()
	bowl_surface.visible=ratio>.002
	var radius:float=lib.hook(_bowl_key,"InnerRim").x
	var height:float=lib.hook(_bowl_key,"Liquid").y
	bowl_surface.position.y=height*lerpf(.438,1.,ratio)
	var r:float=radius*lerpf(.528,1.,ratio)
	bowl_surface.scale=Vector3(r,1.,r)
	if short_jet.visible:
		# 接泉前一帧先落至内底，水面出现后让末环略埋入波谷。
		var y:=bowl_surface.position.y if bowl_surface.visible else (height+.014)*.24
		short_jet.scale.y=(jet_drop-y+.0006)/jet_drop
	bowl_surface.material_override.set_shader_parameter("impact",.32 if short_jet.visible else .0)
	var brewed:float=kitchen.taste_count()/9.
	bowl_surface.material_override.set_shader_parameter("deep",Color("479187").lerp(Color("b15a21"),brewed))
	bowl_surface.material_override.set_shader_parameter("shoal",Color("9bd3bd").lerp(Color("fac865"),brewed))
	bowl_surface.material_override.set_shader_parameter("warm",kitchen.bowl_steam())
	water.intensity(steam_at_hand,kitchen.bowl_steam()*.849)

func frame(dt:float,focus:Vector3,yaw:float,instant:=false) -> void:
	_sync(instant)
	_elapsed+=dt
	var t:=1. if instant else 1.-exp(-dt*11.)
	wheels.mix.rotation.z=lerpf(wheels.mix.rotation.z,_valve_target.x,t)
	wheels.flow.rotation.z=lerpf(wheels.flow.rotation.z,_valve_target.y,t)
	for i in 9:
		var c:Dictionary=cookers[i]
		var current:float=kitchen.state.fires[i]
		var on:bool=kitchen.hot_index==i
		c.fire.scale.y=.482+current/85.*.59+(.276 if on else 0.)
		water.intensity(c.fire,.18+current*.004+(.404 if on else .0))
		var tt:float=clampf((kitchen.active_time-.172)*2.849,0.,1.)
		c.effect.visible=on and tt>0. and tt<1.
		if c.effect.visible:
			c.effect.position=c.from.lerp(c.pot+Vector3.UP*.092,tt)+Vector3.UP*(.492*sin(PI*tt))
	if not holder.visible:return
	var pos:Vector3
	var rot:Basis
	if _delivered:
		pos=seat_position
		rot=Basis.IDENTITY
	elif kitchen.active=="fill":
		pos=fill_position
		rot=Basis.IDENTITY
	elif kitchen.hot_index>=0:
		pos=cookers[kitchen.hot_index].pot
		rot=Basis.IDENTITY
	elif is_instance_valid(_hand_anchor) and _hand_anchor.is_inside_tree():
		var grip:Transform3D=room.global_transform.affine_inverse()*_hand_anchor.global_transform
		pos=grip.origin-lib.hook(_bowl_key,"Grip")
		rot=Basis(Vector3.UP,grip.basis.get_euler().y)
	else:
		pos=focus+Vector3(.294,1.128+.009*sin(_elapsed*2.184),-.474).rotated(Vector3.UP,yaw)
		rot=Basis(Vector3.UP,yaw)
	holder.transform=Transform3D(rot,pos)
	_liquid()

func set_detail(value:bool) -> void:
	strip.visible=not value
	water.set_low_detail(value)
	_sync(true)

func set_light(night:float) -> void:
	water.set_night(night)
	for shaft in hall_shafts:water.intensity(shaft,lerpf(.158,.036,night))

func nearest(p:Vector3) -> String:
	var best:=""
	var distance:=INF
	for key in options:
		var info:Dictionary=options[key]
		if key.begins_with("gate") and data.gates_open[key.trim_prefix("gate")]:continue
		var v:Vector3=p-info.position
		if absf(v.y)>1.615:continue
		var d:=Vector2(v.x,v.z).length()
		if d>info.radius:continue
		if key==kitchen.wanted():d-=.145
		if d<distance:
			distance=d
			best=key
	return best
