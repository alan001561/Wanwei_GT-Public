extends RefCounted

# 图中的控制点以入口为相对基准，建成后全部是岛内米。地址只用于分组。
const BASE := Vector3(4096, -228, -12288)
const OWNER := "39_bronzespring"
const LIMITS := Rect2(2048, -14336, 4096, 4096)
const HALF := 28.0
const GATES := {
	"D38_39": [Vector3(2048,-288,-12896), Vector3.LEFT, Vector3.BACK, "西 · 梅烟栈"],
	"D39_40": [Vector3(6144,-312,-11808), Vector3.RIGHT, Vector3.BACK, "东 · 盐乳渡"],
	"D39_44": [Vector3(4320,-300,-10240), Vector3.BACK, Vector3.RIGHT, "南 · 归潮渠"]
}
const PROFILE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const OFFSETS := [-6.,-3.,0.,3.,6.]
const YARDS := {
	"W1":[Vector3(-155,-5,-23),"梅烟院","浸足",1],
	"W2":[Vector3(-506,-16,-151),"听雨院","温巾",2],
	"E1":[Vector3(155,-4,-23),"松风院","熏香",3],
	"E2":[Vector3(484,-17,97),"桂露院","试泉",4],
	"S1":[Vector3(0,-6,183),"归帆院","解乏",5],
	"S2":[Vector3(174,-15,552),"踏露院","烘衣",6],
	"N":[Vector3(0,14,-238),"孤星望台","望鼎",7],
	"SW":[Vector3(-155,1,183),"赤霞栈","歇脚",8],
	"SE":[Vector3(155,-3,183),"暖盐埠","看渠",0]
}
const COOKS := [
	Vector3(-10,0,-10.7),Vector3(-11.7,0,-18.1),Vector3(-11.4,0,-26.7),
	Vector3(-8.1,0,-34.4),Vector3(0,0,-35.9),Vector3(8.1,0,-34.4),
	Vector3(11.4,0,-26.7),Vector3(11.7,0,-18.1),Vector3(10,0,-10.7)]
const STAND := Vector3(0,0,-9.6)
const SHELF := Vector3(4.65,0,-7.8)
const SEAT := Vector3(-6.95,0,-3.78)
const RETURN_POS := Vector3(0,0,8)
const STORY := [
	["葱油纸签","梅烟院的木牌上还粘着青梅核。摆摊人把最酸的一颗留给最后一个下工的人。"],
	["旧箩里的莲蓬","赶雨的船家把莲蓬倒扣在毛巾上。等最小的那颗莲子冒了白芽，雨就该停了。"],
	["熏松的袖口","木匠把裂开的勺柄用松脂接好。走到门边才想起来，掌心的香还没洗掉。"],
	["记温木尺","一格桂花浮在刻线旁。量泉的孩子说，花飘到第二格，奶奶才肯下水。"],
	["短桨归来","咸雾在船桨上结了一层白边。归舟的那家人只往汤里放藕，让海味慢慢退。"],
	["晾了一冬的绳","紫苏叶和小袜子晒在同一根绳上。看火人写下，鞋干前不许催孩子上路。"],
	["补过三遍的鼎耳","旧铆钉的颜色比铜壁浅。每年落第一场雨，九位灶工就在这里添一枚。"],
	["空出的席","行囊下面压着一页短笺。『泉水还热，替我留一张凳子。我从西栈回来。』"],
	["随身的碗","借碗不用押钱。每只圈足里有一道窑印，好让远路归来的人一眼认出它。"],
	["望潮的灯","石上刻着九道短痕。从这里回望，汤宫顶的热雾像泊进地海的一叶云帆。"],
	["夜渡封瓮","渡口停摆后，摆渡人把剩下的陈皮浸进陶瓮，等第一位走路来的客人。"],
	["分水账簿","三条水渠没有主人。谁取走一瓢热水，就顺手给沿路的灯添一点油。"]]

var pads: Dictionary={}
var links: Array=[]
var by_name: Dictionary={}
var passages: Dictionary={}
var triangles: Array=[]
var cells: Dictionary={}
var obstacles: Array=[]
var obstacle_cells: Dictionary={}
var gates_open: Dictionary={}
var mouths: Dictionary={}
var nearest_points: Array=[]
var map_pins: Array=[]
var _serial:=0

func _init() -> void:
	for gate in GATES:
		gates_open[gate]=false
	_pad("H",BASE+Vector3(0,0,-15),Vector2(26,31))
	for key in YARDS:
		_pad(key,BASE+YARDS[key][0],Vector2(HALF,HALF))
	_make_routes()
	# 公共牌楼净宽大于主路，立柱碰撞来自同一个装配点。
	for key in YARDS:
		var c:Vector3=pads[key].p
		var index:int=YARDS[key][3]
		map_pins.append({"p":c,"name":YARDS[key][1],"kind":"hall" if index in range(1,7) else "view","id":key})
	for key in GATES:
		map_pins.append({"p":GATES[key][0],"name":GATES[key][3],"kind":"gate","id":key})

static func address(p:Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func in_bounds(p:Vector3) -> bool:
	return p.y>=-680.0 and p.y< -96.0 and LIMITS.has_point(Vector2(p.x,p.z))

static func xz(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func bin_of(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/32.),floori(p.z/32.))

func _index(storage:Dictionary,lo:Vector3,hi:Vector3,item:int) -> void:
	var a:=bin_of(lo)
	var b:=bin_of(hi)
	for ix in range(a.x,b.x+1):
		for iz in range(a.y,b.y+1):
			var k:=Vector2i(ix,iz)
			if not storage.has(k):
				storage[k]=[]
			storage[k].append(item)

func _tri(a:Vector3,b:Vector3,c:Vector3,key:String) -> void:
	var n:Vector3=(b-a).cross(c-a)
	if n.y<0.0:
		var q:=c
		c=b
		b=q
		n= -n
	assert(n.y>.00001)
	n=n.normalized()
	var low:=a.min(b).min(c)
	var high:=a.max(b).max(c)
	_index(cells,low-Vector3(.003,0,.003),high+Vector3(.003,0,.003),triangles.size())
	triangles.append([a,b,c,n,key,low,high])

func _pad(key:String,p:Vector3,half:Vector2) -> void:
	pads[key]={"p":p,"half":half,"ports":[]}
	var a:=p+Vector3(-half.x,0,-half.y)
	var b:=p+Vector3(half.x,0,-half.y)
	var c:=p+Vector3(half.x,0,half.y)
	var d:=p+Vector3(-half.x,0,half.y)
	_tri(a,b,c,key)
	_tri(a,c,d,key)

func port(key:String,side:String,offset:=0.) -> Vector3:
	var h:Vector2=pads[key].half
	var db:={"N":Vector3(offset,0,-h.y),"S":Vector3(offset,0,h.y),"W":Vector3(-h.x,0,offset),"E":Vector3(h.x,0,offset)}
	return pads[key].p+db[side]

func _make_routes() -> void:
	_link("西短街","H","W1",port("H","W",-8),port("W1","E"),[[-48,-.45,-23],[-77,-2.4,-31],[-102,-4.3,-23]],"court")
	_link("东短街","H","E1",port("H","E",-8),port("E1","W"),[[48,-.48,-23],[79,-2.8,-16],[104,-3.72,-23]],"court")
	_link("南短街","H","S1",port("H","S"),port("S1","N"),[[0,-.48,39],[-14,-2.2,72],[-10,-3.65,104],[0,-5.63,133]],"court")
	_link("望鼎飞梁","H","N",port("H","N"),port("N","S"),[[0,.55,-63],[0,3.73,-91],[0,8.11,-130],[0,12.5,-176],[0,13.94,-198]],"bridge")
	_link("梁下听水","W1","E1",port("W1","N"),port("E1","N"),[[-155,-5.3,-72],[-139,-6.6,-96],[-94,-7.5,-117],[-42,-7.75,-130],[0,-7.75,-130],[42,-7.75,-130],[92,-6.85,-112],[137,-5.7,-95],[155,-4.4,-72]],"under")
	_link("西灯径","W1","SW",port("W1","S"),port("SW","N"),[[-155,-4.5,31],[-170,-2.2,68],[-166,-1,107],[-155,.65,135]],"court")
	_link("盐香径","SW","S1",port("SW","E"),port("S1","W"),[[-103,.46,183],[-75,-2.42,172],[-49,-5.5,183]],"court")
	_link("东灯径","E1","SE",port("E1","S"),port("SE","N"),[[155,-4,23],[138,-3.76,66],[141,-3.55,112],[155,-3.12,135]],"court")
	_link("回潮径","SE","S1",port("SE","W"),port("S1","E"),[[102,-3.2,183],[76,-4.56,192],[53,-5.6,183]],"court")
	_link("梅莲巷","W1","W2",port("W1","W"),port("W2","E"),[[-217,-6,-23],[-276,-7,-40],[-313,-8.6,-84],[-352,-11.2,-108],[-398,-13.3,-115],[-443,-15,-151]],"stream")
	_link("松桂道","E1","E2",port("E1","E"),port("E2","W"),[[216,-5,-23],[277,-7,-4],[328,-9.7,40],[356,-11.2,78],[405,-15,97]],"stream")
	_link("归帆湾","S1","S2",port("S1","S"),port("S2","N"),[[0,-6.67,244],[19,-7,306],[62,-8.5,348],[132,-11.71,394],[169,-13.23,451],[174,-14.4,491]],"stream")
	_gate_link("西栈","W2","W","D38_39",[
		[-574,-17,-151],[-685,-22,-171],[-805,-24,-229],[-901,-26,-305],[-1013,-28,-351],
		[-1134,-32,-371],[-1252,-37,-350],[-1386,-40,-357],[-1506,-43,-406],[-1617,-47,-498],
		[-1753,-53,-552],[-1853,-56,-561],[-1947,-59,-608],[-2008,-60,-608]])
	_gate_link("东渡","E2","E","D39_40",[
		[552,-18,97],[692,-23,114],[826,-31,162],[925,-35,244],[1067,-40,276],[1190,-47,268],
		[1311,-54,285],[1405,-59,319],[1484,-62,388],[1609,-67,432],[1782,-74,447],
		[1895,-79,481],[1962,-83,480],[2008,-84,480]])
	_gate_link("南渠","S2","S","D39_44",[
		[174,-16,631],[211,-22,729],[293,-25,845],[335,-32,933],[352,-38,1065],[327,-40,1171],
		[264,-46,1256],[219,-49,1350],[204,-54,1470],[223,-58,1588],[265,-63,1694],
		[271,-67,1814],[224,-71,1941],[224,-72,2008]])

func _gate_link(title:String,start:String,side:String,id:String,points:Array) -> void:
	var end:Vector3=GATES[id][0]
	var dir:Vector3=GATES[id][1]
	for d in [16.,10.]:
		var p:Vector3=end-dir*d-BASE
		points.append([p.x,p.y,p.z])
	_link(title,start,id,port(start,side),end,points,"rock",id)

func _link(title:String,from:String,to:String,a:Vector3,b:Vector3,controls:Array,style:String,mouth:="") -> void:
	var raw:Array[Vector3]=[a]
	for c in controls:
		raw.append(BASE+Vector3(c[0],c[1],c[2]))
	raw.append(b)
	var pts:Array[Vector3]=[a]
	# 折点保留实测高度，在长直段添加剖面，任何相邻铺装都共享同一对边。
	for i in range(1,raw.size()):
		var prev:=raw[i-1]
		var v:=raw[i]
		var split:=ceili(prev.distance_to(v)/18.)
		for q in range(1,split+1):
			pts.append(prev.lerp(v,float(q)/split))
	var sections: Array=[]
	var distance:=0.
	var extremes:=[1.e8,-1.e8]
	for i in range(pts.size()):
		var p:=pts[i]
		if i>0:distance+=pts[i-1].distance_to(p)
		var pre:=pts[maxi(0,i-1)]
		var post:=pts[mini(pts.size()-1,i+1)]
		var dir:=(post-pre)*Vector3(1,0,1)
		var side:=dir.normalized().cross(Vector3.UP)
		var span:float=5.45 if style=="bridge" else 6.65+1.06*sin(distance*.027+_serial*.68)
		var locked:bool=mouth!="" and b.distance_to(p)<=16.001
		if locked:
			span=6.0
		if i==0 or (i==pts.size()-1 and mouth==""):span=6.
		var sc:=p-side*span
		var ec:=p+side*span
		var across:Array[Vector3]=[sc,p-side*span*.5,p,p+side*span*.5,ec]
		sections.append({"p":p,"r":side,"a":sc,"b":ec,"w":span,"s":distance,"locked":locked,"across":across})
		extremes[0]=minf(p.y,extremes[0])
		extremes[1]=maxf(p.y,extremes[1])
		if i>0:
			var last:Dictionary=sections[i-1]
			for k in range(4):
				_tri(last.across[k],last.across[k+1],across[k+1],title)
				_tri(last.across[k],across[k+1],across[k],title)
			if i%5==0 and not locked:nearest_points.append([p,title])
	var track:={"name":title,"from":from,"to":to,"pts":pts,"sections":sections,"style":style,"mouth":mouth,"length":distance,"number":_serial}
	links.append(track)
	by_name[title]=track
	for pair in [[from,to],[to,from]]:
		if not passages.has(pair[0]):passages[pair[0]]={}
		passages[pair[0]][pair[1]]=track
	pads[from].ports.append(a)
	if mouth=="":
		pads[to].ports.append(b)
	else:
		mouths[mouth]=track
	_serial+=1

func floor_y(p:Vector3) -> float:
	if not in_bounds(p):return -INF
	var h:float= -INF
	for idx in cells.get(bin_of(p),[]):
		var t:Array=triangles[idx]
		var lo:Vector3=t[5]
		var hi:Vector3=t[6]
		if p.x<lo.x-.002 or p.x>hi.x+.002 or p.z<lo.z-.002 or p.z>hi.z+.002 or p.y<lo.y-1.05 or p.y>hi.y+4.35:continue
		var a:Vector3=t[0]
		var b:Vector3=t[1]
		var c:Vector3=t[2]
		if (b.x-a.x)*(p.z-a.z)-(b.z-a.z)*(p.x-a.x)>.004:continue
		if (c.x-b.x)*(p.z-b.z)-(c.z-b.z)*(p.x-b.x)>.004:continue
		if (a.x-c.x)*(p.z-c.z)-(a.z-c.z)*(p.x-c.x)>.004:continue
		var n:Vector3=t[3]
		var y:float=a.y-(n.x*(p.x-a.x)+n.z*(p.z-a.z))/n.y
		if y<=p.y+1.05 and y>=p.y-4.35 and y>h:h=y
	return h

func solid(p:Vector3,size:Vector3,angle:=0.,key:="",gate:="",round_base:=false) -> void:
	var extent:=Vector3(size.x+size.z+1.,size.y,size.x+size.z+1.)*.5
	_index(obstacle_cells,p-extent,p+extent,obstacles.size())
	obstacles.append({"at":p,"size":size,"turn":angle,"key":key,"gate":gate,"round":round_base})

func is_blocked(p:Vector3,radius:=.345) -> bool:
	var h:=floor_y(p)
	if not is_finite(h):return true
	if p.x<2059. or p.x>6133. or p.z> -10251.:
		for key in GATES:
			if not gates_open[key] and (GATES[key][0]-p).dot(GATES[key][1])<10.+radius:return true
	for i in obstacle_cells.get(bin_of(p),[]):
		var item:Dictionary=obstacles[i]
		if item.gate!="" and gates_open[item.gate]:continue
		var dy:float=item.at.y-h
		if dy>1.77 or dy+item.size.y<.055:continue
		var d:=xz(p-item.at).rotated(item.turn)
		var a:Vector2=xz(item.size)*.5
		if item.round:
			if (d/(a+Vector2.ONE*radius)).length_squared()<1.:return true
		else:
			var q:=(d.abs()-a).max(Vector2.ZERO)
			if q.length_squared()<radius*radius or (radius==0. and q==Vector2.ZERO):return true
	return false

func can_step(p:Vector3,radius:=.345) -> bool:
	if is_blocked(p,radius):return false
	for off in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		if not is_finite(floor_y(p+off*radius)):return false
	return true

func gate_path(id:String) -> Array[Vector3]:
	var list:Array[Vector3]=[BASE]
	var branch:Array
	match id:
		"D38_39":
			list.append_array([BASE+Vector3(0,0,1.78),BASE+Vector3(-16.12,0,1.78),BASE+Vector3(-16.12,0,-23)])
			branch=["西短街","梅莲巷","西栈"]
		"D39_40":
			list.append_array([BASE+Vector3(15.5,0,0),BASE+Vector3(15.5,0,-23)])
			branch=["东短街","松桂道","东渡"]
		"D39_44":
			branch=["南短街","归帆湾","南渠"]
		_:return []
	for key in branch:
		var trail:Dictionary=by_name[key]
		for p in trail.pts:
			if id==trail.mouth and p.distance_to(GATES[id][0])<11.25:break
			list.append(p)
		if trail.mouth=="":
			list.append(pads[trail.to].p)
	list.append(GATES[id][0]-GATES[id][1]*11.25)
	return list
