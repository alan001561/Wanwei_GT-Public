extends RefCounted

const START := Vector3(0,-228,4096)
const BACK := Vector3(0,-228,4104)
const IDS := ["D27_28","D28_29","D23_28","D28_33"]
const PORTS := {
	"D27_28":[Vector3(-2048,-324,4768),Vector3.LEFT,"西 · 盐岩道"],
	"D28_29":[Vector3(2048,-276,4512),Vector3.RIGHT,"东 · 旧陶道"],
	"D23_28":[Vector3(160,-276,2048),Vector3.FORWARD,"北 · 麦芒隘"],
	"D28_33":[Vector3(160,-288,6144),Vector3.BACK,"南 · 风槽道"]
}
const SAMPLES := [-6.0,-3.0,0.0,3.0,6.0]
const PROFILE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const PLOTS := [Rect2(-34,-38,29,30),Rect2(24,-34,24,27),Rect2(-77,17,30,24)]
const LINKS := {
	"D27_28":["W0","W1","W2"],
	"D28_29":["E0","E1","E2"],
	"D23_28":["N0","N1","N2"],
	"D28_33":["S0","S1","S2"]
}
const CHAINS := [
	["N0","NE","-E0"],
	["E0","ES","-S0"],
	["S0","SW","-W0"],
	["W0","WN","-N0"],
	["NE","ES","SW","WN"],
	["N1","ridge","-E1","-NE"]
]
const ORIGIN := Vector3(0,0,4096)
var points:Dictionary={}
var routes:Dictionary={}
var forks:Dictionary={}
var rings:Dictionary={}
var border:Dictionary={}
var camps:Array=[]

static func local(x:float,z:float,y:=-228.0) -> Vector3:
	return Vector3(x,y,z+4096)

static func edge_axis(id:String) -> Vector3:
	return Vector3.BACK if absf(PORTS[id][1].x)>.5 else Vector3.RIGHT

static func guide(id:String,distance:=10.0) -> Vector3:
	return PORTS[id][0]-PORTS[id][1]*distance

static func site(p:Vector3,margin:=0.) -> int:
	for idx in PLOTS.size():
		if PLOTS[idx].grow(-margin).has_point(Vector2(p.x,p.z-4096.0)):return idx
	return -1

static func hub_y(x:float,z:float) -> float:
	# 三块场地的坡度不同。接近村道和边缘时逐渐复平。
	if x>=11. and x<=24. and z< -34.:
		var d:=absf(x-(17.+1.864*sin((z+37.)*.162)))
		var hp:=smoothstep(34.,44.,-z)*(1.-smoothstep(72.,87.,-z))
		return -228.-.71*(1.-smoothstep(.93,4.1,d))*hp
	if x<0.0 and z<0.0:
		return -228.0+smoothstep(4.,9.,-x)*smoothstep(5.,10.,-z)*(1.-smoothstep(33.,48.,-x))*(1.-smoothstep(38.,49.,-z))*(-x-9.0)*.023
	if x>0.0 and z<0.0:
		return -228.0+smoothstep(18.,26.,x)*(1.-smoothstep(48.,56.,x))*smoothstep(5.,11.,-z)*(1.-smoothstep(34.,46.,-z))*(-z-10.0)*.052
	if x< -40.0 and z>0.0:
		return -228.0+smoothstep(40.,49.,-x)*(1.-smoothstep(77.,92.,-x))*smoothstep(10.,19.,z)*(1.-smoothstep(41.,57.,z))*(-x+z-65.0)*.037
	return -228.0

func _init() -> void:
	points={
		"W":local(-96,0),"E":local(96,0),"N":local(0,-96),"S":local(0,96),
		"WN0":local(-424,139,-245),"WN1":local(-1118,384,-291),
		"EN0":local(402,64,-216),"EN1":local(1090,268,-249),
		"NN0":local(-42,-363,-212),"NN1":local(135,-932,-245),
		"SN0":local(-55,426,-249),"SN1":local(126,1115,-271)
	}
	for id in IDS:points[id]=PORTS[id][0]
	for p in points:
		if p.length()==3:forks[p]=[]
	_add("W0","W","WN0",[[-169,0,-229],[-260,47,-235],[-336,118,-244]])
	_add("W1","WN0","WN1",[[-519,148,-248],[-635,119,-257],[-753,167,-267],[-883,310,-281],[-1005,374,-288]])
	_add("W2","WN1","D27_28",[[-1246,386,-292],[-1381,339,-296],[-1494,388,-304],[-1580,513,-311],[-1648,631,-312],[-1785,712,-319],[-1922,672,-324]])
	_add("E0","E","EN0",[[164,0,-228],[251,-22,-222],[316,17,-218]])
	_add("E1","EN0","EN1",[[522,91,-219],[625,75,-227],[736,110,-235],[861,235,-241],[966,271,-247]])
	_add("E2","EN1","D28_29",[[1241,260,-251],[1372,338,-257],[1456,485,-261],[1591,506,-264],[1706,413,-273],[1834,381,-275],[1927,416,-276]])
	_add("N0","N","NN0",[[0,-159,-228],[35,-232,-221],[-12,-304,-214]])
	_add("N1","NN0","NN1",[[-79,-469,-212],[-48,-591,-222],[37,-709,-235],[146,-801,-241]])
	_add("N2","NN1","D23_28",[[117,-1066,-248],[204,-1194,-251],[244,-1338,-259],[183,-1456,-263],[72,-1594,-266],[60,-1737,-270],[160,-1917,-276]])
	_add("S0","S","SN0",[[0,184,-230],[-68,254,-239],[-80,335,-245]])
	_add("S1","SN0","SN1",[[-22,538,-250],[-41,691,-253],[52,811,-262],[148,931,-266]])
	_add("S2","SN1","D28_33",[[107,1232,-273],[186,1378,-275],[302,1503,-281],[288,1684,-283],[182,1804,-286],[160,1927,-288]])
	_add("NE","NN0","EN0",[[81,-386,-214],[187,-357,-217],[282,-274,-221],[379,-210,-219],[413,-101,-216]])
	_add("ES","EN0","SN0",[[391,178,-220],[361,296,-231],[260,372,-240],[97,399,-248]])
	_add("SW","SN0","WN0",[[-147,448,-247],[-266,412,-244],[-379,368,-239],[-421,269,-242]])
	_add("WN","WN0","NN0",[[-454,12,-243],[-421,-148,-237],[-342,-242,-220],[-206,-293,-213]])
	_add("ridge","NN1","EN1",[[298,-954,-239],[473,-912,-228],[614,-726,-222],[797,-623,-216],[943,-478,-221],[1054,-251,-224],[1027,-75,-229],[1075,106,-245]])

func _add(id:String,start:String,finish:String,middle:Array) -> void:
	var list:=[points[start]]
	for q in middle:list.append(local(q[0],q[1],q[2]))
	var is_gate:=PORTS.has(finish)
	if is_gate:
		list.append(guide(finish,72.))
	else:list.append(points[finish])
	# 路心用带切向量的连续三次曲线。端点附近切线压平，路口独立铺设。
	var pts: Array[Vector3]=[]
	var slide:=0.
	var mark:=[0.]
	for i in range(list.size()-1):
		var p0:Vector3=list[i]
		var p1:Vector3=list[i+1]
		var m0:Vector3=(p1-list[maxi(0,i-1)])*.5
		var m1:Vector3=(list[mini(list.size()-1,i+2)]-p0)*.5
		if i==0:m0=(p1-p0)*.95
		if i==list.size()-2:m1=(p1-p0)*.95
		if i==0:m0.y=0
		if i==list.size()-2:m1.y=0
		var n:=maxi(5,ceili(p0.distance_to(p1)/11.0))
		for j in n:
			var t:=float(j)/n
			var a:=t*t
			var b:=t*a
			var p:=p0*(2*b-3*a+1)+m0*(b-2*a+t)+p1*(-2*b+3*a)+m1*(b-a)
			if not pts.is_empty():
				slide+=p.distance_to(pts[-1])
				mark.append(slide)
			pts.append(p)
	slide+=list[-1].distance_to(pts[-1])
	pts.append(list[-1])
	mark.append(slide)
	if is_gate:
		for d in [56.,40.,28.,20.,16.,12.,10.,5.,0.]:
			var p=guide(finish,d)
			slide+=pts[-1].distance_to(p)
			pts.append(p)
			mark.append(slide)
	for i in pts.size():
		var p:=pts[i]
		p.y=lerpf(list[0].y,p.y,smoothstep(16.,49.,mark[i]))
		p.y=lerpf(points[finish].y,p.y,smoothstep(28. if is_gate else 16.,80. if is_gate else 49.,slide-mark[i]))
		pts[i]=p
	if forks.has(start):forks[start].append([id,true])
	if forks.has(finish):forks[finish].append([id,false])
	routes[id]={"id":id,"from":start,"to":finish,"pts":pts,"arc":mark,"length":slide,"gate":is_gate}

func trace(path:Array,include_entry:=false,stop:=0.) -> Array[Vector3]:
	var out:Array[Vector3]=[]
	if include_entry:out.append(START)
	for code in path:
		var reverse:bool=code.begins_with("-")
		var sec=routes[code.trim_prefix("-")]
		var a:Array=sec.pts.duplicate()
		if reverse:a.reverse()
		for p in a:
			if sec.gate and stop>0.0 and p.distance_to(PORTS[sec.to][0])<stop:continue
			if not out.is_empty() and out[-1].distance_to(p)<.002:continue
			out.append(p)
	return out

func to_port(id:String,stop:=12.0) -> Array[Vector3]:
	return trace(LINKS[id],true,stop)

func audit_boundary(id:String,ring:Dictionary) -> Array:
	var errors:=[]
	var center:Vector3=PORTS[id][0]
	var axis:=edge_axis(id)
	for field in ["floor","profile","normal","material","inner"]:
		if not ring.has(field):errors.append("%s.%s 缺字段"%[id,field])
	if not errors.is_empty():return errors
	if ring.floor.size()!=5 or ring.profile.size()!=7 or ring.inner.size()!=5:
		return [id+" 截面数量错误"]
	for i in SAMPLES.size():
		var want:Vector3=center+axis*SAMPLES[i]
		for field in ["floor","inner"]:
			var delta:Vector3=ring[field][i]-(want if field=="floor" else want-PORTS[id][1]*16.0)
			if delta.length()>.00021:
				errors.append("%s.%s[%d] 偏移毫米 (%.3f,%.3f,%.3f)"%[id,field,i,1000.*delta.x,1000.*delta.y,1000.*delta.z])
	for i in PROFILE.size():
		var expected:Vector3=center+axis*PROFILE[i].x+Vector3.UP*PROFILE[i].y
		if ring.profile[i].distance_to(expected)>.00021:errors.append("%s.profile[%d] 错位"%[id,i])
	if ring.normal.distance_to(Vector3.UP)>.00001:errors.append(id+".normal")
	if ring.material!="deep_slate_01":errors.append(id+".material")
	return errors
