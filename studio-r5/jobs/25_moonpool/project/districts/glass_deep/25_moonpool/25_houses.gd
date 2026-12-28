extends RefCounted
const A=preload("25_atlas.gd")
const F=preload("25_fishery.gd")
const L=preload("25_loom.gd")
const UP:=Vector3.UP
const TILE:=Color("3d666a")
const TILE_EDGE:=Color("88aba1")
const COPPER:=Color("b0754b")
const FIR:=Color("54372e")
const OAK:=Color("835037")
const WOOD:=Color("aa663e")
const CORD:=Color("c28e52")
const LEAF:=Color("689960")
const RED:=Color("ae412d")
const MOSS:=Color("477576")
const PEARL:=Color("d2dec2")
const GOLD:=Color("f4bb61")
const WARM:=Color("ffba5b")
const STONE:=Color("64777b")
const REED:=Color("d6c491")
const JADE:=Color("53aea3")
const INK:=Color("234552")
const TABLE:=Vector3(-1.98,0,-2.36)
const SEAT:=F.SEAT
var land
var shop
var mat: ShaderMaterial
var villages: Node3D
var ornaments: Node3D
var lamplit: Node3D
var serving: Node3D
var cooking: Node3D
var creel: Node3D
var table_fish: Node3D
var seedling: Node3D
var houses:={}
var changes:={}
var ornaments25:=[]
var tales:=[]
var room_checks:=[]
var seat_node: MeshInstance3D
var stove_node: MeshInstance3D
var display: Node3D
var lamps: Array=[]
var _simple:=false

func _branch(parent: Node3D,tag: String,p:=Vector3.ZERO,angle:=0.0) -> Node3D:
	var n:=Node3D.new()
	n.name="25_"+tag
	n.position=p
	n.rotation.y=angle
	parent.add_child(n)
	return n

func make(parent: Node3D,roads,works) -> void:
	land=roads
	shop=works
	mat=land.mat
	villages=_branch(parent,"沿潭人家")
	ornaments=_branch(villages,"可拆细作")
	lamplit=_branch(villages,"归鱼夜灯")
	var i:=0
	for k in A.ROOMS:
		_house(k,i)
		i+=1
	_jetty()
	_welcome()
	_traces()

func _pillar(m,p: Vector3,h: float) -> void:
	m.turn(p,[Vector2(.05,0),Vector2(.29,0),Vector2(.31,.11),Vector2(.25,.18),Vector2(.217,.36),Vector2(.171,.405)],STONE,L.SLATE,10)
	m.beam(p+UP*.37,p+UP*h,.172,OAK,L.WOOD,12,.14)
	for y in [.42,.54,h-.35,h-.18]:
		m.beam(p+UP*y,p+UP*(y+.052),.18,COPPER,L.BRASS,10)
	for sign25 in [-1.,1.]:
		for axis in [Vector3.RIGHT,Vector3.BACK]:
			var side: Vector3=axis*sign25
			m.beam(p+UP*(h-.56),p+UP*h+side*.73,.082,FIR,L.WOOD,6,.101)
			m.beam(p+UP*(h-.17),p+UP*(h+.02)+side*.54,.093,WOOD,L.WOOD,5)

func _roof(x: float,f: float,s: float,w: float,rz: float,h: float,rise: float) -> Vector3:
	var edge:=pow(absf(x)/w,3.18)
	var high:=rise*pow(1.-f,1.58)
	return Vector3(x*(.885+.115*f),h+high+edge*(.126+.516*f*f)-.086*sin(f*PI),s*f*rz*(1.+.094*edge))

func _house(key: String,style: int) -> void:
	var site: Vector3=land.atlas.knots[key]
	var info: Array=A.ROOMS[key]
	var angle: float=info[1]
	var center:=_branch(villages,info[0],site,angle)
	var carved:=_branch(center,"檐下细作")
	ornaments25.append(carved)
	houses[key]=center
	var base=L.new()
	var ornaments25m=L.new()
	var h:=3.36+.21*(style%3)
	var w:=4.54+.19*(style%2)
	var rz:=3.85+.11*(style%3)
	var rise:=1.65+.15*((style+1)%4)
	var tints: Array=[TILE,Color("536975"),Color("3a686d"),Color("46576a"),Color("35636c"),Color("526d66"),Color("385c6a"),Color("336758")]
	var columns: Array=[]
	for side in [-1.,1.]:
		for z in [-1.,1.]:
			var p:=Vector3(3.31*side,0,2.74*z)
			var pw:=site+p.rotated(UP,angle)
			# 变更支点朝向而保留木柱实径，避免房屋封住入巷。
			for move in [Vector3(0,0,-.87*z),Vector3(-.69*side,0,.48*z),Vector3(.50*side,0,-.92*z),Vector3(-1.08*side,0,-.72*z)]:
				if _clear_aisle(pw,.89): break
				p=Vector3(3.31*side,0,2.74*z)+move
				pw=site+p.rotated(UP,angle)
			_pillar(base,p,h)
			columns.append(p)
			land.obstacle(pw,.305,.37,"柱础")
			land.obstacle(pw+UP*.37,.18,h-.37,"木柱")
			room_checks.append([pw,.305,"柱础"+key])
		var e:=Vector3(0,h,2.74*side)
		base.beam(e-Vector3.RIGHT*3.89,e+Vector3.RIGHT*3.89,.165,FIR,L.WOOD,8)
		base.beam(e-Vector3.RIGHT*3.68-UP*.14,e+Vector3.RIGHT*3.68-UP*.14,.044,COPPER,L.BRASS,6)
		for idx in 24:
			var x0:=w*(float(idx)/12.-1.)
			var x1:=w*(float(idx+1)/12.-1.)
			var ribs:=PackedVector3Array()
			for j in 7:
				var f:=float(j)/7.
				var f2:=float(j+1)/7.
				var a:=_roof(x0,f,side,w,rz,h,rise)
				var b:=_roof(x1,f,side,w,rz,h,rise)
				var c:=_roof(x1,f2,side,w,rz,h,rise)
				var d:=_roof(x0,f2,side,w,rz,h,rise)
				var color: Color=tints[style].lightened(.022*sin(idx*17.8+j*.05)+.011*j)
				base.quad(a,b,c,d,color,L.GLAZE,UP)
				base.quad(a-UP*.129,d-UP*.129,c-UP*.129,b-UP*.129,FIR,L.WOOD,-UP)
				ribs.append(a+UP*.025)
				if j==6:
					ribs.append(d+UP*.025)
					base.beam(d-UP*.06,c-UP*.06,.113,TILE_EDGE,L.GLAZE,9)
					ornaments25m.pod(d+Vector3(0,-.085,.066*side),Vector3(.091,.101,.084),COPPER,L.BRASS,9,4)
			ornaments25m.cable(ribs,.047,TILE_EDGE,L.GLAZE,7)
			if idx%4==0:
				for n in ribs.size(): ribs[n]-=UP*.24
				base.cable(ribs,.094,OAK,L.WOOD,6)
		for corner in [-1.,1.]:
			var path:=PackedVector3Array()
			for j in 11: path.append(_roof(corner*w,j/10.,side,w,rz,h,rise))
			base.cable(path,.124,TILE_EDGE,L.GLAZE,9)
			base.scroll(path[-1],path[-1]+Vector3(corner*.24,.42,.22*side),path[-1]+Vector3(corner*.3,.054,.22*side),.084,COPPER,L.BRASS,6)
			var drop:=path[-2]+Vector3(-corner*.61,-.06,-side*.48)
			base.beam(drop,drop-UP*.37,.018,CORD,L.SILK,5)
			var lamp=shop.make(carved,"lamp",drop-UP*1.019,0,.85,92.)
			lamps.append([lamp,drop,corner+side*.6])
			for j in 4:
				var q:=drop-UP+Vector3((j-2)*.026,0,0)
				ornaments25m.beam(q,q-UP*(.26+.08*sin(j)),.014,RED,L.SILK,4)
		# 竹簧檐帘挂在门楣上方，门口净高超过 2.65 m。
		for j in range(-4,5):
			var x:=j*.448
			var high:=h-.17
			var low:=high-.27-.14*cos(j*.88+style)
			var start:=Vector3(x-.216,high,side*2.88)
			var end:=Vector3(x+.216,low,side*2.92)
			var dye: Color=RED if (style+j)%3 else Color("d88b41")
			ornaments25m.quad(start,start+Vector3.RIGHT*.432,end,end-Vector3.RIGHT*.432,dye,L.SILK)
			ornaments25m.beam(end,end-Vector3.RIGHT*.432,.014,REED,L.SILK,4)
			ornaments25m.pod(end-Vector3.RIGHT*.215+UP*.137,Vector3(.057,.057,.012),GOLD,L.BRASS,8,4)
	var ridge:=Vector3(0,h+rise+.056,0)
	base.beam(ridge-Vector3.RIGHT*w*.91,ridge+Vector3.RIGHT*w*.91,.186,TILE_EDGE,L.GLAZE,10)
	for s in [-1.,1.]:
		var p: Vector3=ridge+Vector3.RIGHT*w*.849*s
		base.scroll(p,p+Vector3(s*.53,.54,0),p+Vector3(s*.57,.04,0),.115,FROST25(),L.SALT,8)
		for j in 3:
			base.beam(p+Vector3(j*s*.15,0,0),p+Vector3((.26+j*.11)*s,.35+.103*j,0),.108,COPPER,L.BRASS,6,.021)
	base.hang(center,mat,"25_双坡曲瓦",302.)
	ornaments25m.hang(carved,mat,"25_瓦当檐铃",93.)
	var fly:=CollisionShape3D.new()
	var roof:=BoxShape3D.new()
	roof.size=Vector3(w*1.79,.32,rz*1.82)
	fly.shape=roof
	fly.position=site+UP*(h+.03)
	fly.rotation.y=angle
	land.solid.add_child(fly)
	_station(key,center,site,angle)

static func FROST25() -> Color:
	return Color("9dc6bd")

func _clear_aisle(p: Vector3,gap: float) -> bool:
	for path in land.paths:
		var v: PackedVector3Array=path.spine
		for i in v.size()-1:
			if v[i].distance_squared_to(p)>490.: continue
			if absf(v[i].y-p.y)>4.5: continue
			if Geometry2D.get_closest_point_to_segment(A.xz(p),A.xz(v[i]),A.xz(v[i+1])).distance_to(A.xz(p))<gap: return false
	return true

func _station(k: String,center: Node3D,p: Vector3,angle: float) -> void:
	var local:=Vector3(0,0,-1.72)
	if k=="fire":
		_kitchen(center,p,local)
		return
	var at:=p+local.rotated(UP,angle)
	# 器架与交互点一同挪到路肩。
	for h in 33:
		if _clear_aisle(at,1.26) and not land.stopped(at,.83): break
		var azimuth:=PI*float(1+h/2)/16.*(-1. if h%2==0 else 1.)
		local=Vector3(0,0,-1.97).rotated(UP,azimuth)
		at=p+local.rotated(UP,angle)
	for action in land.atlas.actions:
		if action.id==k: action.p=at
	var booth:=_branch(center,"制具",local)
	var change:=_branch(booth,"使用后")
	changes[k]=change
	var trim=L.new()
	var result=L.new()
	var h:=1.36
	match k:
		"west":
			_stand(trim,Vector3.ZERO,.72,.64)
			trim.turn(UP*.72,[Vector2(.01,.003),Vector2(.508,0),Vector2(.66,.16),Vector2(.649,.18),Vector2(.43,.061),Vector2(.003,.067)],CORD,L.SILK,24)
			for i in 12:
				var q:=Vector3(.35*sin(i*1.73),.8,.34*cos(i*1.84))
				trim.crag(q,Vector3(.127,.11,.123),i*.75,PEARL,L.SALT,5)
				result.crag(q+UP*.12,Vector3(.136,.18,.127),i*.75+.7,PEARL,L.SALT,6)
		"north":
			h=2.45
			for s in [-1.,1.]:
				trim.beam(Vector3(s*.59,0,0),Vector3(s*.49,2.19,0),.076,OAK,L.WOOD,8)
			trim.beam(Vector3(-.79,2.17,0),Vector3(.79,2.17,0),.079,FIR,L.WOOD,8)
			for i in range(-1,2):
				_bell(trim,Vector3(i*.339,2.13,0),1.-absf(i)*.16)
			result.hoop(UP*.075,.68,.68,.025,JADE,L.PEARL)
		"east":
			trim.turn(Vector3.ZERO,[Vector2(.03,0),Vector2(.465,0),Vector2(.428,.43),Vector2(.28,.687)],STONE,L.SLATE,10)
			trim.beam(UP*.4,UP*1.21,.113,OAK,L.WOOD,8)
			for i in 8:
				var arm:=Vector3(cos(i*PI/4),sin(i*PI/4),0)
				trim.beam(UP*1.08,UP*1.08+arm*.536,.041,OAK,L.WOOD)
			var wheel:=PackedVector3Array()
			for i in 33: wheel.append(Vector3(.538*cos(TAU*i/32),1.08+.538*sin(TAU*i/32),0))
			trim.cable(wheel,.052,COPPER,L.BRASS,8)
			result.beam(Vector3(0,.98,.09),Vector3(.45,1.47,.1),.04,GOLD,L.FLAME)
			h=1.65
		"loom","moss":
			h=2.08
			for s in [-1.,1.]:
				trim.beam(Vector3(s*.7,0,0),Vector3(s*.7,h,0),.069,OAK,L.WOOD)
			trim.beam(Vector3(-.82,1.95,0),Vector3(.82,1.95,0),.065,WOOD,L.WOOD)
			for i in 14:
				var x:=(i-6.5)*.097
				trim.beam(Vector3(x,1.95,0),Vector3(x,1.67+.05*cos(i),.02),.028,REED,L.SILK,4)
				var low:=.37+.12*sin(.7*i)
				if k=="loom":
					result.scroll(Vector3(x,1.67,0),Vector3(x,low,.042),Vector3(x+.14,1.,.2),.009,REED,L.SILK,7)
					result.scroll(Vector3(-.661,low+i*.084,0),Vector3(.661,low+i*.084,0),Vector3(.02,low-.23+i*.084,.22),.008,REED,L.SILK,6)
				else:
					result.quad(Vector3(x,1.77,0),Vector3(x+.082,1.76,0),Vector3(x+.082,low,.1),Vector3(x,low,.1),LEAF,L.SILK)
		"salt":
			_stand(trim,Vector3.ZERO,.91,.43)
			shop.on_floor(booth,"lamp",UP*.91,0,1.45)
			for i in 9:
				var a:=float(i)*TAU/9.
				result.beam(Vector3(.46*cos(a),1.26,.46*sin(a)),Vector3(.49*cos(a),1.39,.49*sin(a)),.021,GOLD,L.FLAME,5,.004)
			h=2.04
		"well":
			trim.turn(Vector3.ZERO,[Vector2(.004,.005),Vector2(.41,0),Vector2(.575,.64),Vector2(.472,.675),Vector2(.39,.22),Vector2(.01,.22)],STONE,L.SLATE,16)
			trim.turn(Vector3.ZERO,[Vector2(.445,.558),Vector2(.002,.554)],JADE,L.GLAZE,16)
			trim.beam(Vector3(.42,0,-.41),Vector3(.43,1.42,-.41),.05,LEAF,L.WOOD)
			trim.beam(Vector3(.5,1.41,-.51),Vector3(.05,1.22,-.02),.077,CORD,L.WOOD)
			result.beam(Vector3(.05,1.17,-.02),UP*.56,.018,JADE,L.PEARL,6)
			result.hoop(UP*.566,.14,.14,.012,PEARL,L.FOAM)
	trim.hang(booth,mat,"25_工具",124.)
	result.hang(change,mat,"25_使用痕迹",91.)
	var radius: float=.78 if k in ["loom","moss"] else .71
	land.obstacle(at,radius,h,"制具")
	room_checks.append([at,radius,k])

func _stand(m,p: Vector3,h: float,r: float) -> void:
	for j in 4:
		var a:=TAU*j/4+.785
		var dir:=Vector3(cos(a),0,sin(a))
		m.beam(p+dir*r*.84,p+dir*r*.69+UP*(h-.068),.068,OAK,L.WOOD,7,.055)
	m.turn(p,[Vector2(.001,h-.13),Vector2(r*.94,h-.13),Vector2(r,h-.084),Vector2(r,h-.018),Vector2(r*.947,h),Vector2(.001,h)],WOOD,L.WOOD,18)
	m.hoop(p+UP*(h-.04),r,r,.016,COPPER,L.BRASS)

func _kitchen(center: Node3D,p: Vector3,stove: Vector3) -> void:
	stove_node=shop.on_floor(center,"stove",stove,0,1.,144.)
	land.obstacle(p+stove,.722,1.19,"鱼灶")
	room_checks.append([p+stove,.722,"鱼灶"])
	var m=L.new()
	_stand(m,TABLE,.749,.784)
	land.obstacle(p+TABLE,.784,.772,"饭桌")
	room_checks.append([p+TABLE,.784,"饭桌"])
	for side in [-1.,1.]:
		for j in 2:
			var q:=TABLE+Vector3(side*.316,.763,-.18+j*.046)
			m.beam(q,q+Vector3(-.24*side,0,.48),.01,FIR,L.WOOD,6,.007)
			m.beam(q,q+Vector3(-.024*side,0,.048),.012,RED,L.SILK,6)
		m.hoop(TABLE+Vector3(.308*side,.757,.074),.267,.267,.014,REED,L.SILK)
	m.turn(TABLE+Vector3(0,.749,-.39),[Vector2(.01,0),Vector2(.112,0),Vector2(.13,.177),Vector2(.062,.217),Vector2(.072,.301),Vector2(.056,.321),Vector2(.05,.28)],JADE,L.GLAZE,16)
	for side in [-1.,1.]:
		for i in 5:
			var tip:=TABLE+Vector3(.15*side+.056*cos(i),1.24+sin(i)*.126,-.39+.057*sin(i))
			m.beam(TABLE+Vector3(0,.98,-.39),tip,.014,LEAF,L.LEAF,5,.002)
			m.pod(tip,Vector3(.026,.037,.02),PEARL,L.PEARL,6,4)
	m.hang(center,mat,"25_留两副筷",106.)
	serving=_branch(center,"羹灵的饭桌",TABLE+UP*.749)
	for s in [-1.,1.]:
		shop.on_floor(serving,"soup",Vector3(s*.308,0,.074),PI*.16*s,.89,68.)
	cooking=_branch(center,"起锅",stove+UP*1.12)
	var lid=L.new()
	lid.turn(Vector3.ZERO,[Vector2(.405,0),Vector2(.446,.038),Vector2(.388,.078),Vector2(.226,.147),Vector2(.063,.168),Vector2(.002,.181)],MOSS,L.GLAZE,24)
	lid.hoop(UP*.05,.439,.439,.012,GOLD,L.BRASS)
	lid.pod(UP*.202,Vector3(.086,.066,.086),COPPER,L.BRASS)
	lid.hang(cooking,mat,"25_滚羹盖",62.)
	table_fish=shop.make(center,"fish0",stove+UP*1.137,0,.58,73.)

func _bell(m,p: Vector3,s: float) -> void:
	m.beam(p,p-UP*.19*s,.014,RED,L.SILK)
	var q:=p-UP*.56*s
	m.turn(q,[Vector2(.133*s,0),Vector2(.157*s,.035*s),Vector2(.107*s,.103*s),Vector2(.102*s,.266*s),Vector2(.057*s,.34*s),Vector2(.003,.37*s)],COPPER,L.BRASS,16)
	m.hoop(q+UP*.054*s,.144*s,.144*s,.009,GOLD,L.BRASS)
	m.beam(q,q-UP*.154*s,.019,FIR,L.WOOD)
	m.pod(q-UP*.156*s,Vector3(.04,.054,.04)*s,GOLD,L.BRASS)
	for i in 3:
		m.beam(q-UP*.159*s,q+Vector3(.027*i-.028,-.37,.016)*s,.012,RED,L.SILK)

func _jetty() -> void:
	var pier:=_branch(villages,"背风石台",SEAT)
	seat_node=shop.on_floor(pier,"seat",Vector3.ZERO,0,1.,89.)
	land.obstacle(SEAT,.568,.68,"月牙钓座")
	var basket:=Vector3(.98,0,.27)
	shop.on_floor(pier,"basket",basket,.36,.87,77.)
	land.obstacle(SEAT+basket,.259,.64,"漏编鱼篓")
	var m=L.new()
	# 石芯里嵌入一对青铜竿座，鱼线从石沿上方伸向深水。
	for side in [-1.,1.]:
		var q:=Vector3(.79*side,0,-.44)
		m.turn(q,[Vector2(.02,0),Vector2(.101,0),Vector2(.072,.125),Vector2(.046,.378),Vector2(.018,.411)],COPPER,L.BRASS,10)
		for s in [-1.,1.]:
			m.beam(q+UP*.38,q+Vector3(s*.088,.529,0),.023,CORD,L.BRASS,6)
	var post:=Vector3(-1.25,0,.538)
	_tall_lamp(m,post,1.34)
	shop.on_floor(pier,"lamp",post+UP*1.34,0,.82)
	land.obstacle(SEAT+post,.213,1.97,"背风灯")
	# 抄网闲置时挂在台脚，起网时由动态道具接替。
	m.hoop(Vector3(-.791,.057,.76),.312,.292,.015,CORD,L.WOOD,24)
	m.beam(Vector3(-.811,.064,1.03),Vector3(-1.14,.13,2.09),.031,WOOD,L.WOOD,9,.046)
	for i in range(-3,4):
		var t:=i*.077
		var z:=sqrt(.29*.29-t*t)
		m.beam(Vector3(-.791+t,.053,.76-z),Vector3(-.791+t,.053,.76+z),.004,REED,L.SILK,4)
		m.beam(Vector3(-.791-z,.048,.76+t),Vector3(-.791+z,.048,.76+t),.004,REED,L.SILK,4)
	m.hang(pier,mat,"25_双叉铜座与抄网",76.)
	creel=_branch(pier,"银尾入篓",basket)
	shop.make(creel,"fish0",UP*.352,.19,.47,53.)
	seedling=_branch(villages,"幼鱼回水",F.RELEASE)
	shop.make(seedling,"fish4",Vector3(0,.31,-.3),PI*.5,.47,92.)

func _tall_lamp(m,p: Vector3,h: float) -> void:
	m.turn(p,[Vector2(.05,0),Vector2(.21,0),Vector2(.235,.146),Vector2(.153,.208),Vector2(.103,.294)],STONE,L.SLATE,9)
	m.beam(p+UP*.224,p+UP*(h-.04),.093,FIR,L.WOOD,8,.071)
	m.beam(p+UP*(h-.105),p+UP*h,.123,COPPER,L.BRASS,8,.213)

func _welcome() -> void:
	var frame=L.new()
	var bough=L.new()
	var h=A.SPAWN
	# 南岸俯望，右手归灯，左手对鳞尺，中部留出完整视锥。
	var pads:=[Vector3(4.66,0,-2.93),Vector3(-3.56,0,4.29),Vector3(5.61,0,6.86)]
	for i in pads.size():
		var p: Vector3=h+pads[i]
		p.y=land.height(p)
		if not is_finite(p.y) or not _clear_aisle(p,1.12): continue
		var height:=1.5+i*.22
		frame.place(p)
		_tall_lamp(frame,Vector3.ZERO,height)
		shop.on_floor(villages,"lamp",p+UP*height,.36,.92,125.)
		land.obstacle(p,.23,height+.7,"引岸灯")
	for i in 3:
		var b: Vector3=h+Vector3(2.4+1.22*i,-2.,-6.7-i*.6)
		bough.place(b)
		bough.crag(Vector3(0,-3.,0),Vector3(1.76,4.9,1.33),i+4.,MOSS,L.LICHEN,8)
		for j in 9:
			var t:=j*2.399
			var d:=Vector3(.92*cos(t),0,.87*sin(t))
			var pt:=d*.63
			var tip:=d*1.48+UP*(1.13+.262*cos(t*2.17))
			bough.scroll(pt-UP*1.1,tip,pt+UP*1.07,.027,LEAF,L.LEAF,6)
			bough.tri(tip-Vector3.RIGHT*.062,tip+Vector3.RIGHT*.061,tip+d*.39+UP*.252,JADE,L.LEAF)
			if j%2==0:
				for petal in 5:
					var a:=TAU*petal/5.
					bough.pod(tip+Vector3(.088*cos(a),.03,.088*sin(a)),Vector3(.064,.044,.068),PEARL,L.PEARL,6,3)
	if not frame.ix.is_empty(): frame.hang(villages,mat,"25_高岸灯脚",125.)
	bough.hang(ornaments,mat,"25_星葵",66.)
	var lights=L.new()
	for j in 29:
		var a:=.213+j*.101
		var p:=A.POOL+Vector3(88*cos(a),.22,66*sin(a))
		if p.z> -41 and absf(p.x-SEAT.x)<4: continue
		lights.place(p)
		lights.turn(Vector3.ZERO,[Vector2(.015,-.037),Vector2(.26,-.29),Vector2(.39,-.066),Vector2(.34,.02),Vector2(.001,.02)],RED,L.SILK,10)
		for k in 8:
			var u:=TAU*k/8.
			lights.pod(Vector3(.216*cos(u),.055,.216*sin(u)),Vector3(.098,.091,.096),GOLD,L.PEARL,6,3)
		lights.beam(UP*.012,UP*.258,.084,WARM,L.FLAME,7,.003)
	lights.hang(lamplit,mat,"25_回游荷灯",188.)

func _traces() -> void:
	for i in land.atlas.stories.size():
		var story: Dictionary=land.atlas.stories[i]
		var base: Vector3=land.atlas.knots[A.TALES[i][0]]
		var p: Vector3=story.p
		var r:=.43 if story.type!="尺" else .23
		for h in 28:
			if _clear_aisle(p,r+.64) and not land.stopped(p,r+.36) and p.distance_to(A.SPAWN)>4.65: break
			p=base+Vector3(cos(h*2.399+i),0,sin(h*2.399+i))*(2.32+.29*(h%4))
		p.y=land.height(p)
		story.p=p
		for a in land.atlas.actions:
			if a.id==story.id: a.p=p
		var branch:=_branch(villages,story.title,p)
		var m=L.new()
		var high:=.95
		match story.type:
			"尺":
				m.beam(Vector3.ZERO,UP*1.46,.076,WOOD,L.WOOD,8,.069)
				for j in 14:
					m.beam(UP*(j*.1+.021),UP*(j*.1+.04),.082,GOLD if j%5 else RED,L.BRASS,8)
				m.scroll(UP*1.46,Vector3(.36,1.31,0),Vector3(.374,1.71,0),.023,COPPER,L.BRASS)
				_bell(m,Vector3(.36,1.34,0),.55)
				high=1.49
			"笼","筐":
				shop.on_floor(branch,"basket",Vector3.ZERO,.52,1.17)
				if story.type=="筐":
					for j in 15:
						m.pod(Vector3(.14*cos(j*2.4),.455+.035*sin(j),.13*sin(j*2.4)),Vector3(.033,.046,.03),PEARL,L.PEARL,8,4)
				else:
					for j in 3: m.beam(Vector3(.253,.04,j*.056),Vector3(.387,.06,.199+j*.06),.011,CORD,L.SILK,5)
			"舟":
				m.crag(Vector3(0,.085,0),Vector3(.431,.16,.332),1.18,MOSS,L.LICHEN)
				m.turn(UP*.246,[Vector2(.04,0),Vector2(.113,.018),Vector2(.211,.196),Vector2(.185,.196),Vector2(.003,.056)],LEAF,L.LEAF,18,Vector2(1.95,.77))
				m.beam(Vector3(0,.316,0),UP*.796,.013,WOOD,L.WOOD)
				m.tri(UP*.781,UP*.49,Vector3(.262,.474,.012),REED,L.SILK)
			"灯":
				_tall_lamp(m,Vector3.ZERO,1.03)
				shop.on_floor(branch,"lamp",UP*1.03,.28,1.26)
				high=2.01
			"碾":
				m.turn(Vector3.ZERO,[Vector2(.02,.001),Vector2(.462,.002),Vector2(.427,.18),Vector2(.465,.224),Vector2(.425,.255),Vector2(.36,.38),Vector2(.005,.38)],STONE,L.SLATE,18)
				m.hoop(UP*.38,.237,.237,.026,REED,L.SILK)
				m.beam(Vector3(.22,.38,0),Vector3(.22,.644,0),.039,WOOD,L.WOOD,8)
				m.beam(Vector3(.22,.635,0),Vector3(-.378,.638,.23),.036,FIR,L.WOOD,8)
			"漏":
				for j in 3:
					var loc:=Vector3(.164*cos(j*2.3),j*.272,.165*sin(j*2.3))
					m.turn(loc,[Vector2(.03,0),Vector2(.133,0),Vector2(.172,.25),Vector2(.16,.294),Vector2(.126,.267),Vector2(.018,.065)],COPPER,L.BRASS,14)
					m.beam(loc+UP*.202,loc+Vector3(0,.17,.251),.037,JADE,L.GLAZE,7,.028)
					m.beam(loc+Vector3(0,.17,.25),loc+Vector3(0,-.012,.25),.009,PEARL,L.FOAM,4)
				m.beam(Vector3(-.26,0,-.14),Vector3(-.26,.804,-.14),.034,WOOD,L.WOOD)
			"铃":
				m.beam(Vector3.ZERO,UP*1.38,.068,FIR,L.WOOD,7)
				m.beam(Vector3(-.43,1.348,0),Vector3(.43,1.348,0),.053,WOOD,L.WOOD,8)
				for s in [-1.,1.]: _bell(m,Vector3(s*.235,1.321,0),.84+.16*s)
				high=1.43
			"盐":
				m.crag(UP*.14,Vector3(.391,.184,.381),3.87,STONE,L.SLATE)
				for j in 11:
					var dir:=Vector3(cos(j*2.39),0,sin(j*2.39))
					m.beam(dir*.19+UP*.266,dir*.297+UP*(.52+.116*sin(j)),.091,PEARL,L.SALT,5,.016)
				m.beam(UP*.214,Vector3(.11,.792,.019),.027,JADE,L.WOOD,5)
			"碗":
				_stand(m,Vector3.ZERO,.66,.391)
				m.turn(UP*.66,[Vector2(.01,0),Vector2(.113,0),Vector2(.22,.134),Vector2(.247,.21),Vector2(.213,.222),Vector2(.14,.071),Vector2(.012,.06)],PEARL,L.GLAZE,20)
				m.hoop(UP*.872,.235,.235,.011,GOLD,L.BRASS)
				m.cable(PackedVector3Array([Vector3(.24,.871,0),Vector3(.217,.807,.062),Vector3(.17,.743,.051),Vector3(.157,.734,.091)]),.008,GOLD,L.BRASS,4)
			"履":
				for s in [-1.,1.]:
					var loc:=Vector3(s*.103,.006,.029*s)
					m.turn(loc,[Vector2(.02,0),Vector2(.083,0),Vector2(.087,.024),Vector2(.08,.047),Vector2(.002,.047)],REED,L.SILK,16,Vector2(1,2.18))
					m.scroll(loc+Vector3(-.078,.035,-.022),loc+Vector3(.078,.035,-.022),loc+Vector3(0,.186,-.085),.019,CORD,L.SILK)
				m.crag(Vector3(.01,.136,.104),Vector3(.118,.106,.089),.465,STONE,L.LICHEN)
				high=.24
		if not m.ix.is_empty(): m.hang(branch,mat,"25_旧物",68.)
		var bead=L.new()
		bead.pod(UP*(high+.105),Vector3(.033,.044,.033),GOLD,L.PEARL,8,4)
		var glow=bead.hang(branch,mat,"25_未见微光",21.)
		tales.append([story.id,glow])
		land.obstacle(p,r,high,"物证")

func focus(p: Vector3) -> void:
	for k in houses:
		houses[k].visible=houses[k].position.distance_squared_to(p)<(151. if _simple else 341.)**2

func sync(fish,simple: bool) -> void:
	_simple=simple
	ornaments.visible=not simple
	for node in ornaments25: node.visible=not simple
	for k in changes:
		changes[k].visible=not fish.switches.get(k,false) if k=="moss" else fish.switches.get(k,false)
	for item in tales: item[1].visible=not fish.read.get(item[0],false)
	lamplit.visible=fish.level==3
	lamplit.position.y=fish.water-A.POOL.y
	serving.visible=fish.level>=2
	creel.visible=fish.level==1
	advance(fish)

func advance(fish) -> void:
	var time: float=fish.clock
	var on: bool=fish.phase==F.COOK
	cooking.visible=on
	table_fish.visible=on and fish.time<.65
	seedling.visible=fish.phase==F.FREE
	if on:
		cooking.position.y=1.21+.026*sin(time*22.)+.71*(1.-smoothstep(.0,.62,fish.time))
		cooking.rotation.z=.044*sin(time*17.)
		table_fish.position.y=1.28-.431*fish.time
	if seedling.visible:
		var f:=clampf(fish.time/F.DUR_FREE,0,1)
		seedling.position=F.RELEASE+Vector3(.9*sin(f*PI),lerpf(.72,fish.water-F.RELEASE.y-.12,f)+sin(PI*f)*1.33,-9.6*f)
	if not _simple:
		for l in lamps:
			if not l[0].is_visible_in_tree(): continue
			var a:=.041*sin(time*1.82+l[2])
			l[0].rotation.z=a
			l[0].position=l[1]-UP*1.019+Vector3.RIGHT*(sin(a)*.66)
	lamplit.position.x=.12*sin(time*.67)
	lamplit.position.y=fish.water-A.POOL.y+.043*sin(time*1.41)
