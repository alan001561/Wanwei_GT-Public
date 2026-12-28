extends RefCounted

## 施工图以街心为基准，仅在 landmark 对外接口换算一次岛坐标。
const ORIGIN := Vector3(-9282,25,-10147)
const UP := Vector3.UP
const WEST := Vector3.LEFT
const NORTH := Vector3.FORWARD
const EAST := Vector3.RIGHT
const ENTRY := Vector3(-51.7,-2.62,0)
const LANDING := Vector3(-47,-2.758,0)
const HOUSE := Vector3(11,0,-3)
const DOOR := -0.83
const STOVE := HOUSE+Vector3(1.68,0,-1.55)
const PIT := Vector3(4.2,0,2.25)
const MASTER := Vector3(-10,0,-5.5)
const HIGH := Vector3(8.8,7,-52.55)
const SEAL := Vector3(-30,9,-45.7)
# 台地左下界、右上界、顶高；悬桥下有通路，台地有实砌承台。
const COURTS := [
	[-22.0,-10.0,22.0,8.0,0.0],
	[-10.0,-58.0,22.0,-45.0,7.0],
	[-38.0,-58.0,-26.0,-44.0,9.0],
]
# 起止点、半宽、弦垂、板数。0/1 为接街踏板，2 为主桥引坡，3/4 为两跨，5 为东回廊。
const SPANS := [
	[ENTRY,LANDING,2.0,0.0,8],
	[LANDING,Vector3(-22,0,0),2.0,0.0,46],
	[Vector3(0,0,-10),Vector3(0,3,-20),2.15,0.0,22],
	[Vector3(0,3,-20),Vector3(0,7,-45),1.92,1.13,56],
	[Vector3(-10,7,-51),Vector3(-26,9,-51),1.79,0.82,36],
	[Vector3(18.5,7,-45),Vector3(18.5,0,-10),1.88,0.71,74],
]
const TOWERS := [
	# 塔基、砖腰半径、锅底高度、笼屉数、灶口方位。
	[MASTER,4.05,4.8,4,0.78],
	[Vector3(-13.4,0,-29),5.05,8.2,3,0.65],
	[Vector3(10,0,-27),4.55,8.8,4,-0.67],
	[HIGH,4.05,4.0,5,-0.91],
	[Vector3(-34.5,9,-53.7),3.02,3.2,3,0.82],
	[Vector3(-19,0,-67),5.6,14.5,5,0.0],
	[Vector3(31,0,-41),5.25,6.8,4,-1.2],
	[Vector3(-6,0,-78),4.55,9.45,4,0.1],
	[Vector3(37,0,-11),5.55,8.35,3,-1.64],
]
const HUTS := [
	[Vector3(-19,0,-16.8),4.3,3.5,1.32],
	[Vector3(29,0,1),4.45,4.6,-1.67],
	[Vector3(0,0,-66),5.15,9.4,-0.32],
	[Vector3(-30,0,-34),4.0,6.7,1.65],
	[Vector3(-13,0,15.5),4.25,3.45,-2.94],
]
const STALLS := [
	[Vector3(-17.2,0,5.75),0.0],[Vector3(-17.7,0,-6.7),PI],
	[Vector3(-5.7,0,6.62),0.0],[Vector3(16.5,0,5.9),0.0],
	[Vector3(19.75,0,-2.7),PI/2.0],[Vector3(-5.7,7,-56.3),PI],
	[Vector3(17.6,7,-55.5),PI],[Vector3(-36.5,9,-47.7),-PI/2.0],
]
const RACKS := [
	[Vector3(-9.47,0,-0.57),0.75],[Vector3(-5.2,0,-2.55),0.56],
	[Vector3(-13.9,0,-2.18),0.74],[Vector3(-10.8,0,5.95),0.68],
	[Vector3(10.4,0,1.9),0.65],[Vector3(11.55,0,2.1),0.49],
	[Vector3(6.1,0,-4.9),0.63],[Vector3(6.3,0,-6.16),0.53],
	[Vector3(-2.95,0,-8.3),0.61],[Vector3(-3.7,0,-7.31),0.5],
	[Vector3(-7.45,7,-46.55),0.59],[Vector3(-8.55,7,-46.5),0.48],
	[Vector3(-27.7,9,-45.6),0.61],[Vector3(3.4,7,-54.7),0.69],
]
# 墙段与栏绳共用投影，边缘开口只对准相邻桥头。
const BORDERS := [
	[Vector3(-22,0,8),Vector3(22,0,8)],
	[Vector3(22,0,8),Vector3(22,0,-10)],
	[Vector3(-22,0,8),Vector3(-22,0,2)],
	[Vector3(-22,0,-2),Vector3(-22,0,-10)],
	[Vector3(-22,0,-10),Vector3(-2.15,0,-10)],
	[Vector3(2.15,0,-10),Vector3(16.62,0,-10)],
	[Vector3(20.38,0,-10),Vector3(22,0,-10)],
	[Vector3(-10,7,-45),Vector3(-1.92,7,-45)],
	[Vector3(1.92,7,-45),Vector3(16.62,7,-45)],
	[Vector3(20.38,7,-45),Vector3(22,7,-45)],
	[Vector3(22,7,-45),Vector3(22,7,-58)],
	[Vector3(22,7,-58),Vector3(-10,7,-58)],
	[Vector3(-10,7,-58),Vector3(-10,7,-52.79)],
	[Vector3(-10,7,-49.21),Vector3(-10,7,-45)],
	[Vector3(-26,9,-44),Vector3(-38,9,-44)],
	[Vector3(-38,9,-44),Vector3(-38,9,-58)],
	[Vector3(-38,9,-58),Vector3(-26,9,-58)],
	[Vector3(-26,9,-58),Vector3(-26,9,-52.79)],
	[Vector3(-26,9,-49.21),Vector3(-26,9,-44)],
]

static func direction(angle: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))

static func spine(span: Array, t: float) -> Vector3:
	var a: Vector3 = span[0]
	return a.lerp(span[1],t)-UP*(4.0*span[3]*t*(1.0-t))

static func flank(span: Array) -> Vector3:
	return ((span[1] as Vector3)-span[0]).cross(UP).normalized()

static func route() -> PackedVector3Array:
	var result := PackedVector3Array([ENTRY,SPANS[1][0],SPANS[1][1],
		Vector3(-15,0,1.5),Vector3(-5,0,1.5),Vector3(0,0,-2),SPANS[2][0],SPANS[3][0]])
	for j in range(1,9):
		result.append(spine(SPANS[3],j/8.0))
	result.append(Vector3(0,7,-51))
	result.append(SPANS[4][0])
	for j in range(1,9):
		result.append(spine(SPANS[4],j/8.0))
	result.append(Vector3(-30,9,-51))
	result.append(SEAL)
	return result

static func return_walk() -> PackedVector3Array:
	var result := PackedVector3Array([Vector3(0,7,-51),Vector3(0,7,-46.55),
		Vector3(18.5,7,-46.55),SPANS[5][0]])
	for j in range(1,9):
		result.append(spine(SPANS[5],j/8.0))
	result.append_array(PackedVector3Array([Vector3(17.15,0,-6.4),Vector3(17,0,1.8),Vector3(14,0,3.05),
		Vector3(8,0,5.45),Vector3(0,0,5.45),Vector3(-5,0,1.5)]))
	return result

static func kitchen_walk() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0,0,-2),Vector3(4.3,0,-1.75),
		HOUSE+direction(DOOR)*5.35,HOUSE])
