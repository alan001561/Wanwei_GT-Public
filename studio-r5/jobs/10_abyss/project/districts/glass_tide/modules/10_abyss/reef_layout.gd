extends RefCounted

## 星盐渊制作约定（岛内米制）
## 动线沿外礁回港，支线下穿石桥。两处露天横廊接回主路，三座气台高于满潮。
## 视线从鱼尾双灯穿过偏心岩拱，借顶窗看盐晶冠，留出一侧水槽的深蓝负形。
## 冷色页岩用错层、盐霜和湿面分开，晶尖局部透亮，琥珀只落在归港一侧。
## 潮痕跟水位，刻线留在岩壁。低配保留大晶簇、灯和刻度，桥面与洞底分别判层。

const F := Vector3(0.70710678, 0, 0.70710678)
const R := Vector3(0.70710678, 0, -0.70710678)
const PORT := Vector3(9140, 2.2, 10016)
const REEF := Vector3(9288, 2, 10030)
const HUT := Vector3(9368, 2.8, 10022)
const COURT := Vector3(9524, 2.4, 10218)
const MOUTH := Vector3(9216, 2.4, 10048)
const AIR1 := Vector3(9304, 2.1, 10086)
const BEND := Vector3(9398, 1.8, 10120)
const AIR2 := Vector3(9482, 1.7, 10182)
const AIR3 := Vector3(9596, 2.4, 10342)
const OUTLET := Vector3(9672, 2.7, 10416)
const LOOKOUT := Vector3(9752, 3.1, 10412)
const SIDE_A := Vector3(9380, 2.8, 10042)
const CROWN := Vector3(9482, 16, 10182)
const EAST := AIR2 + R * 82.0 + Vector3.UP * 2.5
const WEST := AIR2 - R * 82.0 + Vector3.UP * 2.5
const DRY := [PORT, MOUTH, AIR1, BEND, AIR2 - F * 57.0, AIR2, AIR2 + F * 36.0 + Vector3.UP * 0.7,
	COURT, Vector3(9554, 2.0, 10258), AIR3, OUTLET, LOOKOUT]
const EXIT_A := [BEND, SIDE_A, HUT]
const EXIT_B := [OUTLET, Vector3(9548, 3.5, 10430), WEST, Vector3(9346, 3, 10161),
	Vector3(9248, 2.6, 10131), Vector3(9198, 2.4, 10077), MOUTH]
const BRIDGE := [WEST, WEST + R * 7.0, CROWN - R * 22.0, CROWN + R * 22.0, EAST - R * 7.0, EAST]
const OUTER := [PORT, REEF, HUT, SIDE_A, EAST - F * 20.0, EAST, EAST + F * 19.0, COURT]
const ROUTES := [DRY, EXIT_A, EXIT_B, BRIDGE, OUTER]
const AIR := [AIR1, AIR2, AIR3]
const VIEWS := [
	[Vector3(9410, 34, 10114), Vector3(9465, 8, 10165)],
	[Vector3(9451, 6.2, 10158), Vector3(9482, 6.7, 10182)],
	[Vector3(9477, 3.4, 10176), Vector3(9488, 4.8, 10181)]
]


static func anchor_list() -> Array:
	var result := []
	for item in [
		["supply_platform", "supply_platform", PORT],
		["exterior_reef", "reef_corridor", REEF],
		["fishing_hut", "fishing_hut", HUT],
		["salt_crystal_court", "salt_crystal_court", COURT],
		["breath_01", "breath_platform", AIR1],
		["breath_02", "breath_platform", AIR2],
		["breath_03", "breath_platform", AIR3],
		["return_side_a", "return_side_path", SIDE_A],
		["return_side_b", "return_side_path", OUTLET],
		["deep_lookout", "deep_abyss_lookout", LOOKOUT],
		["tide_gate_es", "water_gate", Vector3(10496, 0, 4096)],
		["tide_gate_se", "water_gate", Vector3(4096, 0, 9984)],
		["tide_mouth", "risk_boundary", MOUTH],
		["upper_bridge", "bridge_deck", CROWN],
		["air_pocket", "air_pocket", AIR2 + Vector3.UP * 2.5],
		["fold_wall", "turn", BEND],
		["return_flow", "swim_channel", AIR2 - R * 8.0 - Vector3.UP * AIR2.y],
		["star_salt", "rare_salt", COURT + R * 5.0],
		["rescue", "teammate_rescue", AIR3 - F * 2.0]
	]:
		var p: Vector3 = item[2]
		result.append({"id": "10_abyss_" + item[0], "kind": item[1], "position": p,
			"tile": Vector2i(floori((p.x + 16384) / 256), floori((p.z + 16384) / 256))})
	return result


static func bed(x: float, z: float) -> float:
	# 裂湾基底只承载水下礁盘。干道、石桥和岩壳均为独立层。
	var cut := (x - 9482.0 - (z - 10182.0)) * 0.70710678
	var shelf := sin((x - 9090.0) * 0.037) * 0.94 + cos((z - 10060.0) * 0.061) * 0.72
	var trench := exp(-pow((cut + 10.0) / 21.0, 2.0))
	var rim := minf(minf(x - 9216.0, 9728.0 - x), minf(z - 9984.0, 10496.0 - z))
	return lerpf(-12.0, -4.9 + shelf - 13.0 * trench, smoothstep(0.0, 42.0, rim))
