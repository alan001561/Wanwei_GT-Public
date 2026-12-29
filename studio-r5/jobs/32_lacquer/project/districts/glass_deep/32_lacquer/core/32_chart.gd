extends RefCounted

# 全部造型坐标是相对出生坪的米数。只有模块入口做岛内换算。
const ORIGIN := Vector3(-4096, -228, 8192)
const PREFIX := "32_lacquer."
const WATER := -0.92
const PIER_Y := 2.42
const SOFFIT := 1.78
const BRIDGE := -69.0
const NORTH := -144.0
const SOUTH := -18.0
const HOME := Vector2(0, -22.5)
const WHARF := Vector2(0, -139.5)
const WIDTHS := [
	Vector2(-144, 15), Vector2(-133, 20), Vector2(-120, 23),
	Vector2(-103, 21), Vector2(-87, 16), Vector2(-74, 15),
	Vector2(-63, 15), Vector2(-52, 18), Vector2(-38, 21),
	Vector2(-26, 19), Vector2(-18, 17)
]
const GATES := {
	"D31_32": [Vector3(-2048,-72,-544), Vector3.LEFT, Vector3.BACK, "西口 · 松脂暗河"],
	"D32_33": [Vector3(2048,-24,672), Vector3.RIGHT, Vector3.BACK, "东口 · 绞缆坡"],
	"D27_32": [Vector3(416,-24,-2048), Vector3.FORWARD, Vector3.RIGHT, "北口 · 送木涧"]
}
const RIM := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const PROFILE := [-6.0, -3.0, 0.0, 3.0, 6.0]
const PATHS := {
	"D31_32": [
		Vector3(-56,0,14),Vector3(-88,0,14),Vector3(-148,-3,11),
		Vector3(-251,-9,-26),Vector3(-311,-11,-120),Vector3(-427,-14,-192),
		Vector3(-620,-23,-177),Vector3(-782,-32,-238),Vector3(-864,-35,-354),
		Vector3(-1042,-38,-449),Vector3(-1260,-39,-437),Vector3(-1405,-50,-482),
		Vector3(-1510,-62,-603),Vector3(-1717,-70,-650),Vector3(-1860,-71,-582),
		Vector3(-1954,-72,-544),Vector3(-2010,-72,-544),Vector3(-2032,-72,-544)
	],
	"D32_33": [
		Vector3(56,0,-23),Vector3(90,0,-23),Vector3(164,1,-25),
		Vector3(292,8,6),Vector3(374,14,83),Vector3(447,17,184),
		Vector3(568,19,251),Vector3(720,13,266),Vector3(874,6,337),
		Vector3(986,3,474),Vector3(1178,0,528),Vector3(1363,-7,491),
		Vector3(1515,-14,553),Vector3(1661,-22,694),Vector3(1813,-29,731),
		Vector3(1948,-24,672),Vector3(2006,-24,672),Vector3(2032,-24,672)
	],
	"D27_32": [
		Vector3(0,0,-178),Vector3(0,0,-212),Vector3(-28,3,-317),
		Vector3(4,8,-478),Vector3(97,6,-598),Vector3(148,0,-756),
		Vector3(128,-6,-926),Vector3(181,-8,-1078),Vector3(324,-12,-1183),
		Vector3(401,-19,-1310),Vector3(377,-23,-1504),Vector3(338,-25,-1670),
		Vector3(362,-27,-1815),Vector3(416,-24,-1948),Vector3(416,-24,-2006),
		Vector3(416,-24,-2032)
	],
	"32_lacquer.backwater": [
		Vector3(-33,0,34),Vector3(-33,0,63),Vector3(-65,2,110),
		Vector3(-116,6,143),Vector3(-144,10,218),Vector3(-117,12,274),
		Vector3(-34,10,322),Vector3(67,8,292),Vector3(106,5,208),
		Vector3(71,1,128),Vector3(33,0,70),Vector3(33,0,34)
	]
}

# 中心、门的朝向转角、工序和题签。室内桌案在门对面，留有回转余地。
const HOUSES := [
	[Vector3(-9,0,-8.5),0.0,"wood","桐木栈"],
	[Vector3(-21,0,-8.5),0.0,"joint","合榫房"],
	[Vector3(9,0,-8.5),0.0,"coat","养漆间"],
	[Vector3(21,0,-8.5),0.0,"gear","六具铺"],
	[Vector3(33,0,-8.5),0.0,"sail","染帆楼"],
	[Vector3(-33,0,-8.5),0.0,"store","收舟库"],
	[Vector3(12,0,17),PI,"meal","同灶席"],
	[Vector3(0,0,-156),0.0,"load","沉香栈"],
	[Vector3(-12,0,17),PI,"repair","补缝坊"]
]
const STORY := [
	[Vector3(-6,0,7.8),"折尺","尺尾多了一道小刻痕。前任船工替第一次上船的米团量过跨步。"],
	[Vector3(6,0,7.8),"归灯","这盏灯从不吹熄。守炉的豆腐说，闻见木烟就知道同伴正往家划。"],
	[Vector3(-25,0,-16.1),"压舷石","同一块卵石有三道绳槽，最深的一道留下了救过一船菌子的麻丝。"],
	[Vector3(25,0,-16.1),"泥样盘","盘底有比墨更黑的细泥。满载时要避开北湾东侧的浅舌。"],
	[Vector3(-25,0,-38),"旧滑轮","轮缘被缆绳磨得发亮。退水的那年，整条街用它把第一艘船吊上岩肩。"],
	[Vector3(25,0,-43),"补帆针","针孔里还牵着一段靛线。针脚朝下，雨水就不会积在帆兜里。"],
	[Vector3(-18,PIER_Y,-70.7),"铜响铃","船过低梁先收帆，两响才可展开。桥上的人会让开绞索。"],
	[Vector3(18,PIER_Y,-67.3),"水位签","最上面的签写着旧春汛。如今要俯身才能看见同一面石上的湿线。"],
	[Vector3(-27,0,-111),"盐花篮","盐粒凝成一圈白霜，篮底压着从前那条步道的钥匙。"],
	[Vector3(26,0,-112),"横搁桨","搁下的桨尖指向深水。那边偶尔浮出船底蹭过的细砂。"],
	[Vector3(-12,0,-150),"香篾捆","束绳上每一个结都代表一顿约定的饭，最外一结还很新。"],
	[Vector3(12,0,-150),"温茶盏","装完最后一捆木料，枣糕总要给返航的人续一盏热茶。"]
]

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 16384.0) / 256.0), floori((p.z + 16384.0) / 256.0))

static func contains(p: Vector3) -> bool:
	return p.x >= -6144 and p.x < -2048 and p.y >= -680 and p.y < -96 and p.z >= 6144 and p.z < 10240

static func half_width(z: float) -> float:
	if z < NORTH or z > SOUTH:
		return -1.0
	for i in range(1, WIDTHS.size()):
		var a: Vector2 = WIDTHS[i-1]
		var b: Vector2 = WIDTHS[i]
		if z <= b.x:
			return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,z))
	return 17.0

static func water_at(p: Vector2) -> bool:
	return absf(p.x) < half_width(p.y)

static func pillar(p: Vector2, r := 0.0) -> bool:
	# 与桥墩的八棱包角相同，中段半宽 0.95 米。
	var q := Vector2(absf(absf(p.x)-10.9),absf(p.y-BRIDGE))
	return q.x < 0.95+r and q.y < 3.5+r and q.x+q.y < 4.05+r*1.415

static func depth(p: Vector2) -> float:
	# 东部冲淤扇向水心渐薄，浅脊处留 0.43 米水。
	var fan := clampf((p.x-3.0)/11.0,0.0,1.0) * clampf((26.0-absf(p.y+109.0))/18.0,0.0,1.0)
	return 3.8 - 3.37*fan

static func bridge_y(x: float) -> float:
	return PIER_Y*clampf((46.0-absf(x))/22.0,0.0,1.0)

static func section_points(id: String) -> PackedVector3Array:
	var pts: Array = PATHS[id]
	var out := PackedVector3Array()
	for i in range(pts.size()-1):
		var a: Vector3 = pts[maxi(i-1,0)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i+1]
		var d: Vector3 = pts[mini(i+2,pts.size()-1)]
		var steps := ceili(b.distance_to(c)/8.0)
		for j in steps:
			var t := float(j)/steps
			if i==0 or i==pts.size()-2 or (GATES.has(id) and i>=pts.size()-3):
				out.append(b.lerp(c,t))
			else:
				out.append(b.cubic_interpolate(c,a,d,t))
	out.append(pts.back())
	if GATES.has(id):
		var gate: Array = GATES[id]
		out.append(gate[0]-gate[1]*10.0)
		out.append(gate[0])
	return out

static func connections() -> Array:
	# 公共步道只计一次。独立终点前留出碰撞余量。
	return [
		[Vector3.ZERO, Vector3(0,0,4), Vector3(-34,0,4),Vector3(-45,0,5),Vector3(-56,0,14)],
		[Vector3.ZERO, Vector3(0,0,-2),Vector3(43,0,-2),Vector3(50,0,-9),Vector3(56,0,-23)],
		[Vector3(56,0,-23),Vector3(49,0,-26),Vector3(49,0,-87),Vector3(36,0,-150),Vector3(15,0,-166),Vector3(0,0,-170),Vector3(0,0,-178)]
	]
