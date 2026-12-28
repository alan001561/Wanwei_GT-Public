extends RefCounted

# 所有造型坐标以四块交点为基准，公共接口使用岛内坐标。
const ORIGIN := Vector3(10496, 0, -10496)
const GATES := {"NE": Vector3(4096, 0, -9600), "EN": Vector3(10496, 0, -4096)}
const EYE := Vector3(91, 20.5, -85)
const AIM := Vector3(86, 19.15, -103.7)
const INN := Vector2(-143, -143)
const FORK := Vector2(8, -82)
const REST := Vector2(91, -86)
const DECK := Vector2(103, -100)
const STEAM := Vector2(-50, -85)
const FIRE := Vector2(64, -85)
const CHAMBERS := [Vector2(86, -108), Vector2(111, -113)]
const RISE := Vector2(-2.6, -6.5)
const GRID := 4

# 破口朝南，环城道在外缘。东坡的两条窑床共用一片倾斜的基岩。
static func summit(x: float, z: float) -> float:
	var r := sqrt(x*x + z*z)
	var h := 11.6 + 1.2*sin(0.035*x) + 0.7*cos(0.063*z) + 0.012*r
	var wave := sin(0.058*x + z*0.027) + 0.55*cos(0.094*z - x*0.035)
	var rim := r + 5.0*wave
	var cliff := 8.0*smoothstep(119, 129, rim) + 13.0*smoothstep(136, 144, rim)
	cliff += (21.0 + 9.0*wave)*smoothstep(151, 163, rim)
	cliff *= 1.0 - smoothstep(167, 192, r)
	var breach := smoothstep(35, 98, z) * (1.0 - smoothstep(18, 83, absf(x + 0.21*z)))
	var valley := smoothstep(-136, -112, z) * (1.0 - smoothstep(-57, -25, z))
	var city := smoothstep(15, 56, x) * (1.0 - smoothstep(132, 164, x)) * (1.0 - smoothstep(-110, -68, z))
	h += cliff * (1.0 - breach) * (1.0 - maxf(valley, city))
	h += city * clampf((-z - 98.0)*0.32, 0, 24) * (1.0 - smoothstep(164, 195, r))
	h -= 6.5 * (1.0 - smoothstep(22, 54, r))
	h += (2.0 + 1.1*wave)*smoothstep(52, 65, r)*(1.0 - smoothstep(86, 110, r))
	# 客栈到采道的山口，以及东侧回撤缓坡。
	var pass_w := (1.0 - smoothstep(19, 39, absf(z - 0.76*x + 34))) * smoothstep(43, 85, -x)
	var pass_e := smoothstep(116, 141, x) * (1.0 - smoothstep(22, 50, absf(z + 65)))
	h = lerpf(h, 14.0 + 0.5*sin(x*0.04), maxf(pass_w,pass_e) * (1.0 - smoothstep(189,201,r)))
	var terrace := maxf(absf(x-DECK.x)-6,absf(z-DECK.y)-5)
	h = lerpf(14.0,h,smoothstep(2,13,terrace))
	return h

# 网格、物理面、道路贴地与毫米文件用完全相同的对角线插值。
static func height(p: Vector2) -> float:
	var x := floorf(p.x/GRID)*GRID
	var z := floorf(p.y/GRID)*GRID
	var u := (p.x-x)/GRID
	var v := (p.y-z)/GRID
	var h := summit(x,z)*(1.0-maxf(u,v)) + summit(x+GRID,z+GRID)*minf(u,v)
	return h + (summit(x+GRID,z)*(u-v) if u>v else summit(x,z+GRID)*(v-u))

static func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, height(p)+up, p.y)

static func state(p: Vector2) -> int:
	var r := p.length()
	if r < 52: return 5
	if r > 119 and r < 192: return 4
	if sin(p.x*0.07) + cos(p.y*0.049) > 0.65: return 3
	return 2

static func paths() -> Array:
	var ring := PackedVector2Array()
	for i in range(65):
		var a := (i+40)*TAU/64.0
		var p := (Vector2.from_angle(a)*(202 + 3*sin(4*a))).snapped(Vector2.ONE*0.01)
		ring.append(INN if i==0 or i==64 else p)
	var roads := [
		{"kind":"safe", "id":"08_kiln_safe_route", "width":6.0, "points":ring},
		{"kind":"quarry", "id":"08_kiln_quarry", "width":4.0,
		 "points":PackedVector2Array([INN, Vector2(-116,-124), Vector2(-82,-100), STEAM, FORK])},
		{"kind":"challenge", "id":"08_kiln_challenge_route", "width":4.0,
		 "points":PackedVector2Array([FORK, Vector2(48,-84), FIRE, REST])},
		{"kind":"bypass", "id":"08_kiln_bypass", "width":4.0,
		 "points":PackedVector2Array([FORK, Vector2(40,-66), Vector2(80,-66), REST])},
		{"kind":"lookout", "id":"08_kiln_ascent", "width":4.0,
		 "points":PackedVector2Array([REST, DECK])},
		{"kind":"return", "id":"08_kiln_return", "width":4.0,
		 "points":PackedVector2Array([DECK, Vector2(134,-82), Vector2(142,-68), Vector2(112,-38),
		 Vector2(46,-48), Vector2(-39,-48), Vector2(-93,-60), Vector2(-116,-124), INN])}
	]
	var ends := [["guesthouse_start","guesthouse_start"],["guesthouse_start","fork"],
		["fork","rest_kiln"],["fork","rest_kiln"],["rest_kiln","lookout"],["lookout","guesthouse_start"]]
	for i in roads.size():
		roads[i].start = "08_kiln_"+ends[i][0]
		roads[i].end = "08_kiln_"+ends[i][1]
		roads[i].fallback = "08_kiln_bypass" if i==2 else "08_kiln_guesthouse_start"
	return roads
