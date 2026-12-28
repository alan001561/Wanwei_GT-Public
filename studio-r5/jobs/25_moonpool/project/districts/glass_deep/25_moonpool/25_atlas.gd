extends RefCounted

## 母线的手绘横坐标以镜潭子午线为零。构造时一次性换成岛内米。
const ORIGIN := Vector3(8192, 0, 0)
const SPAWN := Vector3(8192, -228, 0)
const HOME := Vector3(8198, -228, 4)
const POOL := Vector3(8184, -237.14, -103)
const AXES := Vector2(92, 68)
const OWNER := "25_moonpool"
const GATES := {
	"D24_25": [Vector3(6144,-300,160), Vector3.LEFT, Vector3.BACK],
	"D20_25": [Vector3(7648,-252,-2048), Vector3.FORWARD, Vector3.RIGHT],
	"D25_30": [Vector3(7648,-264,2048), Vector3.BACK, Vector3.RIGHT]
}
const ARCH := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const SOLE := [-6.0, -3.0, 0.0, 3.0, 6.0]
const BASES := {
	"home":[0,-228,0],"back":[6,-228,4],"sight":[-7,-228,-4],"fire":[-38,-236,-29],
	"quay":[-8,-236,-37.35],"reed":[19,-236,-32],"west":[-131,-228,-98],
	"north":[-20,-220,-211],"east":[135,-222,-91],"high":[135,-222,38],
	"low":[135,-235,38],"salt":[-565,-249,81],"bell":[-372,-238,-651],
	"moss":[-481,-246,724],"mill":[-1080,-278,205],"nest":[-590,-254,-1295],
	"leak":[-649,-262,1281],"well":[592,-246,-37],"loom":[-83,-234,201],
	"tea":[-12,-236,-32],"D24_25":[-2048,-300,160],"D20_25":[-544,-252,-2048],"D25_30":[-544,-264,2048]
}
# 可通行房间中心、檐口方向与陈列。屋脚落在同一块平砌肩台上。
const ROOMS := {
	"fire":["白釉羹舍",0.0,"煨羹","盐米、青葱与一尾成鱼，留半盏给惦记灶火的羹灵。"],
	"west":["叠盐廊",0.43,"翻晒盐花","翻开晒盘，水汽攀着盐棱凝成一圈薄霜。"],
	"north":["回音庐",-0.52,"拨响潮铃","潮铃一响，银鳞便从盐月脚下转向浅湾。"],
	"east":["提水楼",0.26,"开合水闸","木闸换向，背风窝的水痕随之升降。"],
	"loom":["雨梭坊",0.79,"展收晒网","散着草香的网衣一张，压在底下的芦叶又见了光。"],
	"salt":["微火驿",-0.65,"添灯油","驿灯添满，来路的磷烛与它遥相应答。"],
	"well":["沥泉亭",-0.18,"听泉","把竹槽移到石钵上方，泉水敲出了另一种拍子。"],
	"moss":["苔纸轩",0.38,"卷起苔帘","湿帘后的浮光落在纸上，和幼鱼游过的纹路一模一样。"]
}
# 物证靠路肩布置，坐标是实物的基脚。
const TALES := [
	["sight",-1.7,1.65,"对鳞尺","银白双涟沿岸排开时，鱼正往下游的石座来。尺侧刻着两道水位。","尺"],
	["tea",-1.25,2.0,"半只竹笼","笼口少编三道，刚好够一指长的幼鱼游出去。","笼"],
	["reed",1.95,0.45,"芦结小舟","一只叶舟换一尾小鱼，这是灶边孩子们立下的规矩。","舟"],
	["back",1.75,1.65,"归途灯","熄过一次的归灯里，有人把最后一撮鱼油留给夜路。","灯"],
	["low",-0.8,-2.36,"桥腹墨线","梁下三条墨线记了三次春汛，最上面一条已生了苔。","尺"],
	["mill",2.5,2.0,"停磨的盐碾","碾槽只磨外圈，内圈曾给缺粮的日子留过一层粗米。","碾"],
	["nest",-2.8,1.7,"浮卵暖筐","旧筐还绕着芦绒，小卵不再被冷泉冲进裂隙。","筐"],
	["leak",2.1,-2.3,"三孔滴漏","更漏的第三孔结了盐，南路的饭时从此晚了一刻。","漏"],
	["bell",2.2,-1.8,"双音铃","侧耳听，低声唤船，高声催饭，磨亮的是那只高音铃。","铃"],
	["west",-2.05,1.28,"盐花签","青签记下哪一盘盐最甜，签背却只刻着一朵浪。","盐"],
	["north",2.06,1.44,"月影盏","月弧在盏里补成了圆，这只裂盏从没被拿去重烧。","碗"],
	["east",-2.13,1.45,"闸边草鞋","鞋底压着重石，提闸的人把干爽的一双留在这里。","履"]
]
var knots := {}
var roads: Array = []
var stories: Array = []
var actions: Array = []
var links := {}

static func inside(p: Vector3) -> bool:
	return p.is_finite() and p.x >= 6144.0 and p.x < 10240.0 and p.y >= -680.0 and p.y < -96.0 and p.z >= -2048.0 and p.z < 2048.0

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func vec(a: Array) -> Vector3:
	return ORIGIN + Vector3(a[0],a[1],a[2])

static func xz(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

static func end_point(id: String) -> Vector3:
	return GATES[id][0] - GATES[id][1]*10.0

func _init() -> void:
	for k in BASES:
		knots[k]=vec(BASES[k])
		links[k]=[]
	_trail("回灯",9,"岸",["back","home"])
	_trail("听鳞",11,"岸",["home","sight"])
	_trail("抱薪下",7.6,"岸",["sight",[-15,-228.6,-5],[-28,-231.5,-7],[-39,-234,-14],[-41,-236,-22],"fire"])
	_trail("煨鲜埠",7.5,"岸",["fire",[-27,-236,-31],[-20,-236,-32],"tea"])
	_trail("石钓舌",6,"台",["tea",[-8,-236,-33],"quay"])
	_trail("芦芽渡",7,"岸",["tea",[3,-236,-32],[11,-236,-32],"reed"])
	_trail("回盏坂",8,"岸",["reed",[25,-236,-23],[29,-234.25,-14],[25,-231.95,-6],[16,-229,0],"back"])
	_trail("绣篷岸",8,"岸",["fire",[-59,-236,-34],[-77,-233,-46],[-107,-231,-57],[-120,-230,-78],"west"])
	_trail("镜霜崖",9,"岸",["west",[-128,-226,-126],[-99,-223,-166],[-75,-224,-186],[-42,-221,-193],"north"])
	_trail("龙涎汀",10,"岸",["north",[11,-219,-208],[50,-220,-185],[74,-222,-178],[105,-225,-147],[113,-223,-119],"east"])
	_trail("飞鳞梁",6,"桥",["east",[143,-222,-50],[135,-222,-16],"high",[136,-222,68],[126,-223,91],[94,-224,98],[71,-225,89],[47,-225,68],[31,-226,37],[12,-228,16],"back"])
	_trail("桥腹泉",8,"岸",["reed",[50,-236,-33],[65,-236,-12],[71,-236,11],[102,-235,35],"low",[166,-235,41],[214,-237,29],[262,-241,57],[337,-244,61],[391,-241,17],[472,-245,26],[525,-244,-7],"well"])
	_trail("外汊",11,"峡",["well",[576,-241,-119],[503,-244,-187],[413,-243,-212],[344,-241,-169],[258,-228,-168],[190,-224,-114],"east"])
	_trail("西沿",10,"盐",["west",[-193,-232,-72],[-237,-239,-82],[-322,-242,-38],[-389,-235,26],[-501,-244,48],"salt"])
	_trail("盐船古道",12,"盐",["salt",[-633,-252,103],[-731,-260,81],[-832,-264,91],[-897,-268,164],[-954,-276,191],"mill"])
	_trail("西雁脊",12,"穴",["mill",[-1193,-280,216],[-1264,-278,182],[-1367,-284,166],[-1448,-289,109],[-1587,-293,121],[-1692,-295,183],[-1801,-302,197],[-1892,-306,151],[-1978,-300,160],[-2032,-300,160],"D24_25"])
	_trail("北酿径",10,"盐",["north",[-62,-224,-272],[-129,-220,-292],[-191,-227,-397],[-184,-233,-471],[-259,-235,-537],[-323,-232,-547],"bell"])
	_trail("钟乳道",12,"峡",["bell",[-396,-244,-734],[-485,-249,-807],[-526,-248,-934],[-503,-251,-1002],[-581,-259,-1120],[-644,-257,-1194],"nest"])
	_trail("护卵坡",12,"穴",["nest",[-507,-255,-1387],[-486,-249,-1518],[-558,-246,-1667],[-531,-248,-1785],[-587,-255,-1901],[-544,-252,-1984],[-544,-252,-2032],"D20_25"])
	_trail("南水织",9,"岸",["home",[-19,-228,19],[-49,-230,60],[-58,-231,116],[-85,-235,160],"loom"])
	_trail("苔衣坡",11,"峡",["loom",[-153,-228,269],[-181,-232,370],[-283,-236,427],[-344,-237,537],[-430,-244,611],"moss"])
	_trail("滴漏栈",8,"桥",["moss",[-510,-242,801],[-593,-246,896],[-665,-253,931],[-699,-258,1078],[-642,-262,1169],"leak"])
	_trail("南汐古道",12,"穴",["leak",[-694,-266,1369],[-671,-267,1509],[-598,-265,1561],[-533,-260,1692],[-562,-265,1817],[-525,-262,1881],[-544,-264,1978],[-544,-264,2032],"D25_30"])
	_trail("北窑环",8,"峡",["salt",[-611,-253,2],[-589,-254,-114],[-617,-252,-224],[-543,-244,-309],[-509,-247,-437],[-464,-242,-575],"bell"])
	_trail("南苔环",9,"盐",["salt",[-626,-253,182],[-644,-257,302],[-595,-253,417],[-606,-248,549],[-546,-249,667],"moss"])
	for k in ROOMS:
		var r: Array = ROOMS[k]
		_action(k,knots[k]+Vector3(0,0,-1.72).rotated(Vector3.UP,r[1]),r[0],r[2],r[3],2.3)
	_action("quay",Vector3(8184,-236,-38.62),"背风石座","坐下试竿","双涟重叠才提竿，收一寸，松半寸。",2.4)
	_action("reed",knots.reed,"芦芽渡","送幼鱼回潭","回游的银点，会记得来时的路。",2.2)
	_action("back",HOME,"回灯石","存档 · 结束本地旅程","一盏暖灯照原路。",1.8)
	for g in GATES:
		_action(g,end_point(g),{"D24_25":"西口","D20_25":"北口","D25_30":"南口"}[g],"循灯返程","此行到此，依原路回高岸。",3.0)
	for i in TALES.size():
		var s: Array = TALES[i]
		var p: Vector3 = knots[s[0]]+Vector3(s[1],0,s[2]).rotated(Vector3.UP,ROOMS.get(s[0],["",0.0])[1])
		stories.append({"id":"trace%02d"%i,"p":p,"type":s[5],"title":s[3]})
		_action("trace%02d"%i,p,s[3],"细看",s[4],1.65)

func _action(k: String,p: Vector3,title: String,verb: String,note: String,radius: float) -> void:
	actions.append({"id":k,"p":p,"title":title,"verb":verb,"note":note,"r":radius})

func _trail(title: String,width: float,zone: String,pts: Array) -> void:
	var points := PackedVector3Array()
	var length := 0.0
	for p in pts:
		var v: Vector3 = knots[p] if p is String else vec(p)
		if not points.is_empty():
			length += points[-1].distance_to(v)
		points.append(v)
	var a: String = pts.front()
	var b: String = pts.back()
	var n := roads.size()
	roads.append({"name":title,"width":width,"zone":zone,"a":a,"b":b,"v":points,"length":length})
	links[a].append([b,n,false])
	links[b].append([a,n,true])

func route(a: String,b: String) -> PackedVector3Array:
	var best := {a:0.0}
	var prev := {}
	var todo: Array = [a]
	while not todo.is_empty():
		var here: String = todo[0]
		for k in todo:
			if best[k]<best[here]:
				here=k
		todo.erase(here)
		if here==b:
			break
		for edge in links[here]:
			var score: float=best[here]+roads[edge[1]].length
			if score<best.get(edge[0],INF):
				best[edge[0]]=score
				prev[edge[0]]=[here,edge[1],edge[2]]
				todo.append(edge[0])
	var result := PackedVector3Array([knots[b]])
	while b!=a:
		var step: Array=prev[b]
		var row: PackedVector3Array=roads[step[1]].v.duplicate()
		if not step[2]:
			row.reverse()
		row.remove_at(0)
		result.append_array(row)
		b=step[0]
	result.reverse()
	return result
