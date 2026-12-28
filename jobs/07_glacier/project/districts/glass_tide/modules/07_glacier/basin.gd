extends RefCounted

const WEST := -256
const NORTH := -9984
const SIZE := 512
const BRIDGE_Z := -9706.0
const VIEW := Vector3(-36, 21, -9649)
const LOOK := Vector3(18, 24, -9789)
const CROSSING := [
	Vector3(-18, 6, -9706), Vector3(-6, 8.25, -9706), Vector3(6, 9, -9706),
	Vector3(18, 8.25, -9706), Vector3(30, 6, -9706)]
const DOCK := [Vector3(-5, 1.3, -9680), Vector3(-18, 1.3, -9680),
	Vector3(-18, 6, -9703), Vector3(-18, 6, -9706)]
const GALLERY := [Vector3(30, 6, -9706), Vector3(44, 6, -9706),
	Vector3(44, 7.5, -9734), Vector3(44, 8.5, -9766), Vector3(44, 10, -9802)]
const ASCENT := [Vector3(44, 10, -9802), Vector3(44, 10, -9809),
	Vector3(64, 18, -9828), Vector3(66, 18, -9830), Vector3(68, 18, -9827),
	Vector3(80, 30, -9806), Vector3(88, 43, -9770), Vector3(88, 43, -9740),
	Vector3(75, 29, -9700), Vector3(66, 17, -9673), Vector3(65, 17, -9670),
	Vector3(63, 17, -9673), Vector3(44, 6, -9706)]
const ROOMS := [Vector3(54, 7.5, -9734), Vector3(54, 8.5, -9766), Vector3(54, 10, -9802)]
const SPRING := Vector3(-40, 3.65, -9706)

static func center(z: float) -> float:
	return 6.0 + 25.0 * smoothstep(55, 145, BRIDGE_Z-z) - 21.0 * smoothstep(45, 174, z-BRIDGE_Z)

static func width(z: float) -> float:
	return 9.0 + 22.0 * smoothstep(99, 152, BRIDGE_Z-z) + 8.0 * smoothstep(40, 160, z-BRIDGE_Z)

static func ground(x: float, z: float) -> float:
	var s := z - BRIDGE_Z
	var d := absf(x-center(z)) - width(z)
	var side := absf(x)
	var fold := sin(s*0.044 + x*0.024) + 0.43*cos(s*0.095-x*0.065)
	var shoulder := smoothstep(53, 153, side + fold*6.0)
	var ridge := 64.0 + 19.0*fold + 18.0*absf(sin(x*0.067+s*0.024))
	var crown := smoothstep(122, 209, side) * (32.0 + 16.0*cos(s*0.054))
	var bank := 3.6 + 0.8*fold + 0.4*sin(x*0.32 + s*0.17)
	var h := lerpf(-5.8 + 0.45*fold, bank + shoulder*ridge + crown, smoothstep(-1, 9, d))
	# 避开上岸坡、三间窖屋和回坡的桩基。
	if x < 0:
		var ramp := 0.26+maxf(0,26-s)*0.2
		var dock := Vector2(maxf(0,absf(x+13)-6),maxf(0,s-26)).length()
		h = lerpf(h,minf(h,ramp),1.0-smoothstep(3,8,dock))
		h = lerpf(h, 2.5, 1.0-smoothstep(7, 12, Vector2(x+40,s).length()))
	else:
		h = minf(h, 4.8 + maxf(0, x-60)*0.96 + maxf(0, x-90)*2.8 + maxf(0, absf(s)-130))
	# 上游雪盆的溢流口在 z=-9870，水帘前留出深潭。
	var lip := smoothstep(159, 165, -s)
	var catchment := 1.0-smoothstep(30, 75, absf(x-31))
	var basin := 80.0 + smoothstep(184, 226, -s)*(19 + 8*fold)
	h = lerpf(h, maxf(h, basin), lip*catchment)
	return snappedf(h, 0.001)

static func normal_at(x: float, z: float) -> Vector3:
	return Vector3(ground(x-1,z)-ground(x+1,z), 2, ground(x,z-1)-ground(x,z+1)).normalized()

static func state(h: float, n: Vector3) -> int:
	if h < 0.0:
		return 1
	if h < 2 or n.y < 0.53:
		return 2
	return 4 if h > 54 or n.y > 0.83 else 3

static func inside(p: Vector3) -> bool:
	return p.x >= WEST and p.x < WEST+SIZE and p.z >= NORTH and p.z < NORTH+SIZE
