extends RefCounted
## 道路设计点与独立步测路径。局部坐标只在本组根下使用。

const ZERO := Vector3(-4096,-228,0)
const PORTS := {
	"D21_22": [Vector3(-6144,-276,-544),Vector3.LEFT,"西 · 灰潮道"],
	"D22_23": [Vector3(-2048,-312,672),Vector3.RIGHT,"东 · 涌铜道"],
	"D17_22": [Vector3(-3680,-312,-2048),Vector3.FORWARD,"北 · 悬晶道"],
	"D22_27": [Vector3(-3680,-324,2048),Vector3.BACK,"南 · 回水道"]
}
const PROFILE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const PAD := [Vector3(-18,0,0),Vector3(90,0,0),Vector3(0,0,-14),Vector3(76,0,76)]
const WJ := Vector3(-535,-17,-138)
const NJ := Vector3(-42,-17,-532)
const EJ := Vector3(600,-26,154)
const SJ := Vector3(216,-23,578)
const WW := Vector3(-1114,-32,-244)
const SS := Vector3(-38,-54,1060)
const LINKS := [WJ,NJ,EJ,SJ,WW,SS]
const RING := [Vector3(0,0,0),Vector3(10,0,0),Vector3(64,0,0),Vector3(69,0,0),
	Vector3(68,0,12),Vector3(68,0,52),Vector3(69,0,62),Vector3(64,0,62),
	Vector3(10,0,62),Vector3(6,0,62),Vector3(6,0,3),Vector3(0,0,0)]
const STATIONS := [-12.0,0.0,12.0,24.0]
const TITLES := ["水脚 · 挂箱","桥街 · 归席","炊层 · 接饭","穹仓 · 观潮"]
const PIER := Vector3(76,0,26)
const TABLE := Vector3(-4.6,0,-8)
const RACK := Vector3(69,-12,21)
const HOUSES := [
	[Vector3(-7,0,22),1,"计筹栈","缺一枚的木筹","账尾留着一行小字，收饭不收脚钱。"],
	[Vector3(-7,0,53),1,"结索行","打反的双扣","师傅惯用左手，绳梢总向水面弯。"],
	[Vector3(76,-12,-4),0,"盐瓮仓","半圈盐霜","洪水退到瓮腰，最上层还藏着腌梅。"],
	[Vector3(76,0,-20),0,"铃作坊","青绿试音铃","旧铃的舌头磨偏了一角，启程只敲低音。"],
	[Vector3(76,12,-2),0,"热饭廊","第七副筷子","等夜班驳夫上岸，再揭最后一笼。"],
	[Vector3(76,24,55),2,"望汛楼","覆着麻布的量斗","今年的第一斗米，照旧分给打绳和修轮的人。"]
]
const TALES := [
	[Vector3(-4.6,0,-8),"留空的碗","长凳朝着索桥，怕赶夜路的人找不到席位。"],
	[Vector3(16,-.69,2.61),"换过的桥钉","红漆下压着两行旧水痕，补桥的人总会多钉一枚。"],
	[Vector3(57,-.78,59.4),"归驳签","朱签背后刻着潮次。船没回来，签就不翻面。"],
	[Vector3(51,-12,2),"晒湿粮","袋底多垫一张篾席，退水后能救回半船米。"],
	[Vector3(68,-12,20),"催饭的提梁","提梁轻声抱怨，‘我在码头闻了一天香，怎么还没轮到我？’"],
	[Vector3(88,24,17),"断齿留样","绞盘旁供着第一根磨断的销，换班先点齿。"]
]

static func road_keys() -> Dictionary:
	var p := {}
	p["D21_22"] = [PAD[0],Vector3(-56,-1,0),Vector3(-129,-3,24),Vector3(-242,-8,-38),
		Vector3(-396,-12,-154),WJ,Vector3(-734,-23,-79),Vector3(-926,-28,-157),WW,
		Vector3(-1355,-38,-202),Vector3(-1590,-39,-350),Vector3(-1762,-43,-532),
		Vector3(-1926,-48,-569),Vector3(-1990,-48,-544)]
	p["D22_23"] = [PAD[1],Vector3(145,-2,0),Vector3(226,-6,-46),Vector3(392,-16,17),
		EJ,Vector3(780,-34,128),Vector3(998,-45,244),Vector3(1154,-51,417),
		Vector3(1307,-59,438),Vector3(1537,-68,381),Vector3(1680,-71,535),
		Vector3(1865,-80,682),Vector3(1981,-84,672)]
	p["D17_22"] = [PAD[2],Vector3(0,-1,-63),Vector3(-46,-5,-157),Vector3(-14,-9,-283),
		Vector3(-102,-14,-401),NJ,Vector3(71,-23,-709),Vector3(235,-34,-855),
		Vector3(223,-44,-1045),Vector3(98,-52,-1203),Vector3(205,-63,-1469),
		Vector3(371,-74,-1642),Vector3(456,-81,-1874),Vector3(416,-84,-1983)]
	p["D22_27"] = [PAD[3],Vector3(76,-2,137),Vector3(157,-7,226),Vector3(267,-13,339),
		Vector3(268,-17,454),SJ,Vector3(28,-39,781),Vector3(-78,-47,901),SS,
		Vector3(-110,-60,1246),Vector3(21,-70,1418),Vector3(253,-82,1578),
		Vector3(446,-90,1749),Vector3(390,-95,1912),Vector3(416,-96,1980)]
	p["22_bellarch/盐脊"] = [WJ,Vector3(-487,-11,-224),Vector3(-390,-8,-282),
		Vector3(-352,-7,-388),Vector3(-215,-14,-483),NJ]
	p["22_bellarch/空瓮湾"] = [EJ,Vector3(547,-30,276),Vector3(424,-33,333),
		Vector3(380,-32,448),Vector3(314,-27,560),SJ]
	p["22_bellarch/旧水尺"] = [WW,Vector3(-1030,-43,-70),Vector3(-1086,-57,180),
		Vector3(-922,-68,389),Vector3(-738,-72,446),Vector3(-586,-69,609),
		Vector3(-542,-66,806),Vector3(-322,-60,939),Vector3(-199,-56,1066),SS]
	return p

static func build() -> Dictionary:
	var roads := {}
	var controls := road_keys()
	for id in controls:
		var data: Array = controls[id].duplicate()
		if PORTS.has(id):
			data.append(PORTS[id][0]-ZERO-PORTS[id][1]*32)
		var points := PackedVector3Array()
		for k in range(data.size()-1):
			var a: Vector3 = data[k]
			var b: Vector3 = data[k+1]
			var pre: Vector3 = data[k-1] if k>0 else 2*a-b
			var post: Vector3 = data[k+2] if k+2<data.size() else 2*b-a
			var ma := (b-pre).normalized()*a.distance_to(b)
			var mb := (post-a).normalized()*a.distance_to(b)
			if LINKS.has(a):
				ma.y = 0.0
			if LINKS.has(b):
				mb.y = 0.0
			var n := maxi(2,ceili(a.distance_to(b)/15.0))
			for l in n:
				var t := float(l)/n
				var point := a*(2*t*t*t-3*t*t+1)+ma*(t*t*t-2*t*t+t)+b*(-2*t*t*t+3*t*t)+mb*(t*t*t-t*t)
				if LINKS.has(a) and point.distance_to(a)<19.0:
					point.y = a.y
				if LINKS.has(b) and point.distance_to(b)<19.0:
					point.y = b.y
				points.push_back(point)
		points.push_back(data[-1])
		if PORTS.has(id):
			var end: Vector3 = PORTS[id][0]-ZERO
			points.push_back(end-PORTS[id][1]*16)
			points.push_back(end)
		roads[id] = points
	return roads

static func bridge_y(x: float) -> float:
	return -1.92*sin(PI*clampf((x-10.0)/54.0,0.0,1.0))

static func access(id: String) -> PackedVector3Array:
	var path := PackedVector3Array([Vector3.ZERO])
	if id=="D22_23" or id=="D22_27":
		for i in 55:
			path.push_back(Vector3(10+i,bridge_y(10+i),0))
		if id=="D22_27":
			path.append_array(PackedVector3Array([Vector3(68,0,0),Vector3(68,0,54),Vector3(76,0,62)]))
	path.push_back(PAD[PORTS.keys().find(id)])
	return path

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func inside(p: Vector3) -> bool:
	return p.x>=-6144 and p.x< -2048 and p.z>=-2048 and p.z<2048 and p.y>=-680 and p.y< -96
