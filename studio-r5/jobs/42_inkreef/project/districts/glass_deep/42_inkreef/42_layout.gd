extends RefCounted

## 所有查询、网格及碰撞最终均为岛内米。制图草线用入口东、北进深及相对高程标注。
const ID := "42_inkreef"
const S := Vector3(-4096, -228, -8192)
const R := Vector3(-4096, -228, -8185)
const GATES := {
	"D41_42": [Vector3(-6144,-300,-7456),Vector3.LEFT,Vector3.BACK,"砚岩西关"],
	"D42_43": [Vector3(-2048,-264,-7968),Vector3.RIGHT,Vector3.BACK,"螺湾东关"],
	"D37_42": [Vector3(-4448,-312,-10240),Vector3.FORWARD,Vector3.RIGHT,"冰灯北关"]
}
const CUT := [Vector2(-6,0), Vector2(-6,7), Vector2(-4,9), Vector2(0,10), Vector2(4,9), Vector2(6,7), Vector2(6,0)]
const KEYS := ["D41_42","D42_43","D37_42"]
const PONDS := [
	# 东、南、两半径、平均水位、池底、潮幅
	[-10.,-11.,8.25,9.05,-.34,-2.18,.225,"贝光浅汀"],
	[12.,-22.,9.55,9.25,-.69,-2.74,.217,"裙叶汀"],
	[-27.,-40.,11.3,12.65,-1.04,-3.31,.207,"海铃潭"],
	[26.,-43.,11.2,11.95,-1.39,-3.69,.201,"青瓷眼"],
	[-18.,-126.,16.25,32.6,-1.82,-10.86,.196,"卧月沉池"],
	[18.,-126.,16.25,32.6,-2.22,-10.62,.189,"织蓝沉池"]
]
const TIDE_SECONDS := 178.0
const PERIOD := 21600.0
const SURFACE := 1
const SOLID := 2
const SHUT := 4
const LOW_ROOF := 8
const FUNCTIONS := {"kitchen":"cook","listening":"chime","workshop":"inlay","dryer":"hang","ferry":"share","pottery":"join"}
const RETURN_ROADS := {"D41_42":["quarry","ochre"],"D42_43":["conch","wind"],"D37_42":["ice","ebb","wglass"]}

var roads: Array = []
var junctions: Dictionary = {}
var crossings: Dictionary = {}
var anchors: Array = []
var places: Dictionary = {}
var signs: Array = []
var spaces: Array = []
var routes: Dictionary = {}
var node_pos: Dictionary = {}
var props: Array = []
var obstacles: Array = []

static func p(x: float,z: float,h:=0.0) -> Vector3:
	return S + Vector3(x,h,z)

static func in_bounds(a: Vector3) -> bool:
	return a.is_finite() and a.x >= -6144.0 and a.x < -2048.0 and a.z >= -10240.0 and a.z < -6144.0 and a.y >= -680.0 and a.y < -96.0

static func cell(a: Vector3) -> Vector2i:
	return Vector2i(floori((a.x+16384.)/256.),floori((a.z+16384.)/256.))

static func phase(seconds: float) -> float:
	return sin(TAU*seconds/TIDE_SECONDS)

static func tide(i: int, seconds: float) -> float:
	return S.y + PONDS[i][4] + PONDS[i][6]*phase(seconds)

static func center(i: int) -> Vector3:
	return p(PONDS[i][0],PONDS[i][1],PONDS[i][5])

static func rim(i:int, a:float) -> float:
	return 1.0 + .055*sin(3.*a+i*.71) + .049*cos(5.*a-i*1.65)+.028*sin(9.*a+1.4*i)

static func point(i:int, angle:float, r:float=1.) -> Vector3:
	var t: Array=PONDS[i]
	r *= rim(i,angle)
	return p(t[0]+t[2]*r*cos(angle), t[1]+t[3]*r*sin(angle))

static func radial(a:Vector3, i:int) -> float:
	var d := a-center(i)
	var v := Vector2(d.x/PONDS[i][2],d.z/PONDS[i][3])
	return v.length()/rim(i,v.angle())

static func beach(x:float,z:float) -> float:
	# 券脚由浅岸向内凿平，连同台座外一圈铺地。台阶下仍接原池床。
	if z>=-7. and z<=-5. and x>=-5. and x<=-2.: return S.y
	var a:=p(x,z)
	for k in range(4):
		var t: Array=PONDS[k]
		if absf(x-t[0])>t[2]*1.15 or absf(z-t[1])>t[3]*1.15:
			continue
		var r:=radial(a,k)
		if r<1.0:
			return S.y+t[5]*pow(clampf((1.-r)*1.52,0.,1.),1.31)
	return S.y

static func immersed_in(a:Vector3) -> int:
	var d:=a-S
	if d.z>3. or d.z< -164. or absf(d.x)>43.: return -1
	for i in PONDS.size():
		if radial(a,i)<1.005:
			# 深池的廊内为空气。水面在廊顶上方，仅玻璃外进入水下雾。
			if i>=4 and absf(d.x-PONDS[i][0])<3.38 and d.y< -3.18:
				return -1
			return i
	return -1

static func deep(a:Vector3) -> bool:
	var d:=a-S
	if d.z>3. or d.z< -58. or absf(d.x)>43.: return false
	for i in 4:
		if d.y<PONDS[i][4]-.72 and radial(a,i)<.97: return true
	return false

static func smooth_line(knots: PackedVector3Array, radius:float) -> PackedVector3Array:
	var pts:=PackedVector3Array([knots[0]])
	for i in range(1,knots.size()-1):
		var a:=knots[i-1]
		var b:=knots[i]
		var c:=knots[i+1]
		var d:=minf(radius,.35*minf(a.distance_to(b),b.distance_to(c)))
		var start:=b.move_toward(a,d)
		var end:=b.move_toward(c,d)
		for j in range(7):
			var t:=j/6.
			pts.append(start.lerp(b,t).lerp(b.lerp(end,t),t))
	pts.append(knots[-1])
	var out:=PackedVector3Array([pts[0]])
	for i in range(1,pts.size()):
		var n:=ceili(pts[i-1].distance_to(pts[i])/9.)
		for j in range(n):
			out.append(pts[i-1].lerp(pts[i],(j+1.)/n))
	return out

func _init() -> void:
	_network()
	_life()

func _road(code:String, title:String, source:String, target:String, raw:Array, width:float, kind:String="cavern", bend:=39.) -> void:
	var knots:=PackedVector3Array()
	for q in raw: knots.append(p(q[0],q[1],q[2] if q.size()>2 else 0.0))
	var pts:=smooth_line(knots,bend) if bend>0. else knots
	var nr:=roads.size()
	var tangents:=PackedVector3Array()
	var breadth:=PackedFloat32Array()
	var arc:=PackedFloat32Array()
	var length:=0.
	for j in pts.size():
		var forward:=pts[mini(j+1,pts.size()-1)]-pts[maxi(0,j-1)]
		forward.y=0.
		tangents.append(forward.normalized())
		if j>0: length+=pts[j].distance_to(pts[j-1])
		arc.append(length)
		var w:=width
		if kind=="cavern":
			w+=.76*sin(length*.031+nr)+.39*sin(length*.062)
			if target in KEYS: w=lerpf(w,6.,smoothstep(60.,16.,pts[j].distance_to(GATES[target][0])))
		breadth.append(w)
	var info:={"id":code,"name":title,"from":source,"to":target,"pts":pts,"tangents":tangents,"width":breadth,"arc":arc,"length":length,"kind":kind,"num":nr}
	for a in [source,target]:
		var endpoint:=pts[0] if a==source else pts[-1]
		if node_pos.has(a): assert(node_pos[a].distance_to(endpoint)<.001,code)
		node_pos[a]=endpoint
		if not crossings.has(a): crossings[a]=[]
		crossings[a].append(code)
	roads.append(info)
	routes[code]=info

func _network() -> void:
	# 两处天然汇水谷以弯道接北庭，不在折返点计算里程。
	_road("ochre","砚脊干栈","west","w_hub",[[-48,2],[-81,2],[-157,34,-2],[-254,12,-5],[-407,73,-12],[-521,161,-17],[-646,163,-19],[-716,242,-24],[-822,281,-27],[-916,272,-27]],5.12)
	_road("quarry","西井退潮线","w_hub","D41_42",[[-916,272,-27],[-1008,272,-27],[-1123,303,-29],[-1285,414,-41],[-1408,426,-45],[-1546,393,-48],[-1627,469,-54],[-1693,584,-58],[-1877,708,-66],[-1962,736,-71],[-2016,736,-72],[-2032,736,-72]],5.79)
	_road("wind","引风坞","east","e_hub",[[48,4],[86,4],[165,34,-2],[283,-6,-5],[401,-7,-4],[472,74,-1],[569,119,1],[708,80,-4],[786,12,-8],[886,11,-8]],5.42)
	_road("conch","螺湾回水栈","e_hub","D42_43",[[886,11,-8],[976,11,-8],[1080,73,-12],[1224,29,-14],[1353,51,-16],[1483,184,-21],[1567,302,-27],[1673,321,-31],[1850,238,-34],[1945,224,-36],[2012,224,-36],[2032,224,-36]],5.28)
	_road("ebb","沉珠北埠","north","n_hub",[[0,-218],[0,-269,-2],[-42,-362,-6],[-23,-469,-10],[-142,-549,-15],[-201,-604,-19],[-201,-696,-19]],5.62)
	_road("ice","照雪行廊","n_hub","D37_42",[[-201,-696,-19],[-201,-783,-19],[-118,-950,-27],[-127,-1092,-32],[-226,-1221,-43],[-255,-1363,-49],[-414,-1488,-56],[-458,-1614,-62],[-392,-1782,-69],[-420,-1855,-75],[-352,-1955,-82],[-352,-2008,-84],[-352,-2032,-84]],5.73)
	_road("salt","扇盐古渡","w_hub","n_hub",[[-916,272,-27],[-916,207,-27],[-987,62,-29],[-949,-101,-27],[-827,-229,-19],[-794,-408,-15],[-639,-565,-22],[-552,-703,-25],[-433,-762,-21],[-294,-696,-19],[-201,-696,-19]],4.46)
	_road("ink","墨泉埂","n_hub","e_hub",[[-201,-696,-19],[-123,-696,-19],[41,-605,-23],[155,-619,-19],[295,-698,-15],[431,-672,-12],[525,-537,-9],[711,-444,-5],[734,-349,-6],[819,-262,-10],[886,-99,-8],[886,11,-8]],4.89)
	for s in ["w_hub","e_hub","n_hub"]: junctions[s]=node_pos[s]
	for s in [-1,1]:
		var u:="w" if s==-1 else "e"
		var name:="卧月" if s==-1 else "织蓝"
		_road(u+"glass",name+"沉窗长廊",u+"down",u+"up",[[18*s,-61],[18*s,-64],[18*s,-93,-8.96],[18*s,-100,-9.12],[18*s,-126,-9.12],[18*s,-152,-9.12],[18*s,-159,-8.96],[18*s,-188],[18*s,-193]],3.15,"glass",0)
		_road(u+"shelf",name+"外汀南段",u+"shelf_s",u+"pier",[[43*s,-61],[46*s,-72],[53*s,-95],[53*s,-126]],4.1,"ledge",5.)
		_road(u+"bluff",name+"外汀北段",u+"pier",u+"shelf_n",[[53*s,-126],[53*s,-158],[47*s,-178],[43*s,-193]],4.1,"ledge",5.)
	_road("bridge","悬珠脊桥","wpier","epier",[[-53,-126],[-44,-126],[-28,-126,.36],[-12,-126,.61],[0,-126,.83],[12,-126,.61],[28,-126,.36],[44,-126],[53,-126]],3.28,"bridge",0.)
	for s in ["wpier","epier"]: junctions[s]=node_pos[s]

func _site(id:String,kind:String,title:String,a:Vector3,text:String="",radius:=2.6) -> void:
	var info:={"id":ID+"."+id,"key":id,"kind":kind,"name":title,"position":a,"text":text,"radius":radius}
	anchors.append(info)
	places[id]=info
	if kind=="story": signs.append(info)
	if kind=="room": spaces.append(info)

func _prop(model:String,a:Vector3,yaw:=0.,scale:=1.,flag:="",impact:=0.,height:=1.) -> void:
	props.append([model,a,yaw,scale,flag])
	if impact>0.: obstacles.append([a,Vector2(impact,impact)*scale,height*scale,0.])

func _pavilion(key:String,title:String,x:float,z:float,txt:String,angle:=0.) -> void:
	var a:=p(x,z)
	_site(key,"room",title,a,txt,3.)
	places[key].yaw=angle
	places[key].use=FUNCTIONS[key]
	_prop("canopy",a,angle)
	for sx in [-1,1]:
		for sz in [-1,1]:
			var foot:=a+Vector3(sx*3.131,0,sz*2.375).rotated(Vector3.UP,angle)
			obstacles.append([foot,Vector2(.348,.348),3.49,angle])
	# 侧窗格栅从腰部起，低处空段仍须挡住演示相机和行人。
	obstacles.append([a+Vector3(3.135,0,-.995).rotated(Vector3.UP,angle),Vector2(.084,1.19),2.94,angle])
	_prop("lamp",a+Vector3(-2.37,0,2.43).rotated(Vector3.UP,angle),angle,.78,"",.31,1.53)

func _life() -> void:
	var paths:={"D41_42":"沿西井退潮线折回，岔口直行上砚脊。","D42_43":"沿螺湾回水栈折回，岔口直行穿引风坞。","D37_42":"沿照雪行廊回到十字埠，朝南经候潮所下卧月窗。"}
	for id in KEYS:
		var g: Array=GATES[id]
		anchors.append({"id":id,"position":g[0],"kind":"gate","normal":g[1],"name":g[3]})
		_site("end_"+id,"terminal",g[3],g[0]-g[1]*10.0,paths[id]+"潮图已标出归庭路。",3.65)
	_site("spawn","spawn","南券口",S)
	_site("return","return","回潮共食案",R,"歇脚、盛粥，或在此结束旅程。",2.85)
	_site("shell","harvest","绯纹栉扇",p(-2.84,-8.29,-.26),"壳里有一线暖光。『潮声太响了，带我去听米开花吧。』",2.35)
	_site("leaf","harvest","裙叶海莴苣",p(4.16,-19.35,-.32),"嫩尖还挂着盐珠。『我在水下站酸了脚，借你的碗坐一会儿。』",2.5)
	_site("cook","stove","双耳潮釜",p(13.,-3.),"炉上有一锅温着的白米，贝肉和鲜藻正合适。",2.78)
	_site("west_view","window","卧月窗",p(-19.82,-118.,-9.12),"蓝扇在玻璃那边俯身，水流带来一瓣金色的米花。",3.18)
	_site("east_view","window","织蓝窗",p(19.82,-134.,-9.12),"一尾光从扇脉游过。『再过一会儿，整片庭院都要开饭了。』",3.18)
	_site("chime","bell","报汐铜铃",p(-14.,-29.),"扣一下铃，潮水把回应从沉窗送回来。")
	_site("look","lookout","衔珠大拱",p(0,-126,.83),"贝工把最后一枚珠子嵌在断拱上。晚归的人从很远就认得它。")
	for i in 6:
		_site("pool_"+str(i+1),"pool",PONDS[i][7],center(i))
	_pavilion("kitchen","回潮粥铺",13.,-3.,"灶台侧边留着一把木勺，锅沿有新添的盐花。")
	_pavilion("workshop","拣贝所",-32.,-8.,"按色挑出的贝壳可以镶在器皿的裂口上。")
	_pavilion("dryer","晾藻房",32.,-13.,"屋架挂着新割的藻片，滴水正落回石槽。",-.34)
	_pavilion("listening","听汐亭",-14.,-29.,"老铃一响，磨工就知道该收篓了。",.25)
	_pavilion("ferry","候潮所",-29.,-205.,"挂在椽上的提篮盛着远行人留下的贝片。",.25)
	_pavilion("pottery","补瓷间",27.,-204.,"架上成对的粥碗刻着不同方向的鱼尾。",-.46)
	_prop("stove",p(13.,-3.),0.,1.,"",.71,1.42)
	_prop("table",p(0,8.37))
	obstacles.append([p(0,8.37),Vector2(1.18,.51),.745,0.])
	_prop("bowl",p(-.51,8.37,.744),.12,1.,"served")
	_prop("bowl",p(.51,8.37,.744),2.,1.,"served")
	_prop("lamp",p(1.78,8.15),0.,.79,"",.34,1.52)
	_prop("lamp",p(-1.78,8.15),0.,.79,"",.34,1.52)
	for s in [-1,1]:
		_prop("lamp",p(2.48*s,-5.71),.31,.82,"",.31,1.53)
		_prop("lamp",p(2.6*s,-29.9),.31,.89,"",.31,1.53)
		_prop("lamp",p(s*21.8,-61.),0.,1.,"",.32,1.5)
	_prop("bell",p(-14.,-29.,2.335))
	_prop("arch",p(0.,-6.14),0.,1.06)
	_prop("arch",p(0.,-31.),0.,1.38)
	_prop("arch",p(0.,12.1),PI,1.48)
	for az in [[-6.14,1.06],[-31.,1.38],[12.1,1.48]]:
		for s in [-1,1]:
			obstacles.append([p(3.34*s*az[1],az[0]),Vector2(.447,.569)*az[1],4.*az[1],0.])
	_stories()
	_customs()

func _customs() -> void:
	# 每处使用本地的公用材料，走干路即能体验，不拿走主菜所需的贝藻。
	_site("inlay","craft","把贝片嵌进灯边",p(-32.,-7.55),"绯纹贝片扣上了灯缘。下一个晚归的人，也能在暗处摸到这圈纹路。",2.12)
	_site("hang","craft","夹起一束鲜藻",p(32.03,-12.46),"多晾上一束。明早来换班的人，可以把它剪进汤里。",2.15)
	_site("share","craft","往提篓里添米",p(-29.13,-204.61),"你从公瓮里舀了一勺米。篓底已经有人留了半勺，够煮两碗了。",2.16)
	_site("join","craft","合上瓷沿的铜扣",p(26.7,-203.72),"铜扣拢住了缺口。两道鱼尾又在碗沿碰到了一起。",2.12)
	_prop("urn",p(-30.7,-205.8),.85,.94,"",.39,.81)
	# 灯笠的贝钿、挂在晾绳上的海莴苣、渡篓内的米和修好的对碗。
	for j in range(8):
		var u:=TAU*j/8.
		_prop("shell"+str(j),p(-31.+.236*cos(u),-9.35+.236*sin(u),1.215),-u,.4,"inlay")
	for idx in [-1,0,1]:
		var pos:=p(32.,-14.3)+Vector3(.33+idx*.264,1.88,.103).rotated(Vector3.UP,-.34)
		props.append(["kelp",pos,-.34,.56,"hang",PI])
	_prop("bowl",p(27.45,-205.18,.744),-.61,.94,"join")
	_prop("basket",p(30.,-12.3),.4,.92,"",.375,.71)
	_prop("shell3",p(-28.,-206.23,.126),.2,.84,"share")

func _stories() -> void:
	var tales:=[
		["mend","半枚灯芯",-31.,-9.35,"灯罩缺口磨得光亮。拣贝人每晚捏住这儿，把余火让给隔岸的人。","lamp","shell2",.1],
		["ring","腕绳的结",-34.1,-7.6,"篓耳缠着两圈幼绳，提手内侧却磨出了三道印子。三个人轮流拎过它。","basket","shell4",-.4],
		["brine","错写的盐量",15.,-4.12,"瓮边的五道划痕被补成了四道。刚来掌灶的孩子终于学会尝一口再放盐。","urn","bowl",.5],
		["leaf_rack","最矮的一层",32.,-14.3,"晾架最底下的藻都剪得很短，留着给还够不到上层的小帮手。","drying","basket",-.34],
		["hole","离潮的风孔",-40.75,-27.,"石孔朝向北风。涨潮前半刻，守夜人能从这里听到第一声哨音。","stone6","shell6",.4],
		["porcelain","补缝的金线",28.,-205.,"瓷匠没有磨掉裂纹。他用一条铜线把碗上的两尾鱼牵回同一片水里。","table","bowl",-.32],
		["sleeper","空着的提篮",-28.,-206.23,"篮底没有贝，只有一撮洗净的米。赶路的人会给下一个晚到的留一口。","basket","shell1",.21],
		["bell_rust","沉铃的倒影",-16.28,-28.,"这口瓮专接铜铃滴下的锈水。修灯的人拿它给新瓦染旧色。","urn","stone5",.24],
		["salt","两道水痕",40.,-32.,"石芯上两道白痕相距一掌。篓子原来挂在下面那道，后来移到了上面。","stone3","basket",.6],
		["oar","磨亮的一侧",-42.,-56.,"旧渡口的系索早已收走。岸石上仍有绳子转向时磨出的圆弧。","stone2","shell3",-.27],
		["chip","贴在窗外的壳",-20.34,-139.,"玻璃上的一圈浅印恰好容下一枚小螺。潮退时它沿着窗框往上爬。","shell5","shell7",.1,-9.12],
		["light","沉下来的星",20.28,-109.,"窗沿刻着一点星光。第一次下到廊底的人，曾以为这里也有夜空。","lamp","shell0",-.22,-9.12]
	]
	for t in tales:
		var a:=p(t[2],t[3],t[8] if t.size()>8 else 0.)
		_site(t[0],"story",t[1],a,t[4],2.52)
		var yaw:float=t[7]
		var big:bool=t[5] in ["table","drying"]
		_prop(t[5],a,yaw,1.)
		var b:=a+Vector3(.706,0,.318).rotated(Vector3.UP,yaw)
		if t[5]=="table": b=a+Vector3(0,.744,0)
		if t[0] in ["light","chip"]: b=a+Vector3(0,0,.59)
		_prop(t[6],b,-yaw,.81)
		if big:
			var rack:bool=t[5]=="drying"
			obstacles.append([a,Vector2(1.55,.28) if rack else Vector2(1.18,.512),2.23 if rack else .75,yaw])
		elif t[5]!="shell5":
			var extent:=Vector2(.46,.42)
			var high:=1.6
			if t[5].begins_with("stone"):
				extent=Vector2(.89,.59)
				high=1.69
			obstacles.append([a,extent,high,yaw])
