extends RefCounted
class_name HarborTerrainProfile

const TILE_SIZE_M := 256.0
const TILE_ORIGIN_M := -16384.0
const TILE_FIRST := 60
const TILE_LAST := 67
const DATA_MIN := -1024.0
const DATA_MAX := 1024.0
const SEA_LEVEL := 0.0
const DEEP_SEABED := -12.0

# 03 门槛局部 +Z 朝外。footprint = 宽、进深、绕 Y 的弧度。
const HARBOR_POINTS := [
	{"id":"H01", "p":Vector2(-16, 40), "y":2.8, "footprint":Vector3(10, 10, 0)},
	{"id":"H02", "p":Vector2(44, 26), "y":2.5, "footprint":Vector3(12, 12, 0)},
	{"id":"H03", "p":Vector2(84, 6), "y":2.2, "footprint":Vector3(11, 10, 0)},
	{"id":"H04", "p":Vector2(136, -44), "y":3.4, "footprint":Vector3(13, 13, 0.08)},
	{"id":"H05", "p":Vector2(-32, 116), "y":3.1, "footprint":Vector3(14, 16, -0.06)},
	{"id":"H06", "p":Vector2(210, -158), "y":6.2, "footprint":Vector3(12, 13, 0.12)},
	{"id":"SPAWN", "p":Vector2(-66, 64), "y":2.4}
]
const DOCK_DECK := Vector3(-96, 1.25, 64)
const SPAWN := Vector2(-66, 64)

const SUMMIT := {"p": Vector2(736.0, -736.0), "y": 190.0, "radius": 150.0}

const ROUTE_POINTS := [
	Vector2(-96.0, 64.0),
	Vector2(-66.0, 64.0),
	Vector2(-16.0, 40.0),
	Vector2(44.0, 26.0),
	Vector2(84.0, 6.0),
	Vector2(136.0, -44.0),
	Vector2(210.0, -158.0),
	Vector2(322.0, -272.0),
	Vector2(462.0, -420.0),
	Vector2(606.0, -588.0),
	Vector2(736.0, -736.0)
]

const ROUTE_HEIGHTS := [1.25, 2.4, 2.8, 2.5, 2.2, 3.4, 6.2, 44.0, 88.0, 139.0, 190.0]

# 两翼堤道在卸货坪旁分流；南段接触水阶和海仓，北段接下港回环。
const QUAY := [
	Vector2(-112, 12), Vector2(-87, 23), Vector2(-69, 42), SPAWN,
	Vector2(-64, 85), Vector2(-61, 99), Vector2(-49, 111), Vector2(-32, 116)
]
const QUAY_Y := [2.89, 2.75, 2.52, 2.4, 2.4, 2.64, 2.94, 3.1]
const FRONT_WALK := [Vector2(-16,40),Vector2(-16,43),Vector2(-8,43),Vector2(12,36),Vector2(44,26)]
const FRONT_Y := [2.8,2.8,2.76,2.66,2.5]
const RETURN_PATH := [
	Vector2(736,-736), Vector2(690,-650), Vector2(582,-520), Vector2(470,-386),
	Vector2(356,-270), Vector2(236,-170), Vector2(148,-92), Vector2(54,-12),
	Vector2(-22,34), Vector2(-32,116), Vector2(-16,40)
]
const RETURN_Y := [190.0, 156.0, 113.0, 80.0, 45.0, 9.0, 5.0, 3.0, 2.8, 3.1, 2.8]

const RIVER_POINTS := [
	Vector2(690,-760), Vector2(570,-665), Vector2(474,-546), Vector2(356,-449),
	Vector2(262,-314), Vector2(178,-234), Vector2(104,-159), Vector2(28,-112),
	Vector2(-81,-64), Vector2(-136,-9), Vector2(-151,28)
]
const RIVER_Y := [159.0, 114.0, 89.0, 63.0, 34.0, 12.0, 5.4, 2.7, 1.1, 0.0, 0.0]

const HARBOR_CHANNEL := [
	Vector2(-1472.0, -384.0),
	Vector2(-832.0, -224.0),
	Vector2(-512.0, -96.0),
	Vector2(-320.0, 32.0),
	Vector2(-192.0, 64.0),
	Vector2(-128.0, 64.0),
	Vector2(-96.0, 64.0)
]

# x = 横向距离，y = 对应断面标高。包围盒筛选也用于离线逐米高程导出。
static func _section(p: Vector2, path: Array, heights: Array, reach: float, start := 0) -> Vector2:
	var best := reach * reach
	var level := 0.0
	for i in range(start, path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		if p.x < minf(a.x, b.x) - reach or p.x > maxf(a.x, b.x) + reach:
			continue
		if p.y < minf(a.y, b.y) - reach or p.y > maxf(a.y, b.y) + reach:
			continue
		var delta := b - a
		var t := clampf((p - a).dot(delta) / delta.length_squared(), 0.0, 1.0)
		var d := p.distance_squared_to(a + t * delta)
		if d < best:
			best = d
			if not heights.is_empty():
				level = lerpf(heights[i], heights[i + 1], t)
	return Vector2(sqrt(best), level)

# 陆侧岬脊。只改变干地。地形网格、步行查询、植被根部与物理网格同源。
# 原有道路、河床和港池仍由 surface 在下游切出。岬角对面留出海天缺口。
const HEADLANDS := [
	# x,z，半宽，纵深，主脊高度，顺湾偏转
	[-585.,-410.,205.,257.,119.,.32],[-467.,-340.,188.,183.,102.,-.48],
	[-337.,-498.,239.,288.,169.,-.27],[-248.,-359.,143.,178.,91.,.52],
	[-205.,-611.,193.,211.,144.,.46],[8.,-554.,215.,193.,116.,-.23],
	[-495.,-244.,118.,99.,67.,-.69],[-382.,-159.,133.,97.,49.,.26],
	[-292.,-104.,95.,87.,35.,-.21],[-206.,-117.,80.,70.,24.,.65],
	[-619.,20.,136.,93.,43.,.26],[-498.,106.,145.,87.,32.,-.28],
	[-402.,188.,197.,118.,54.,-.32],[-247.,275.,175.,147.,75.,.29],
	[-69.,371.,194.,131.,61.,.51],[162.,402.,251.,122.,74.,-.31],
	[350.,302.,232.,144.,88.,.38],[515.,181.,220.,199.,104.,-.52],
	[696.,89.,168.,198.,127.,-.25],[776.,-119.,156.,213.,115.,.32],
	[895.,-292.,128.,177.,71.,-.63],[231.,-726.,114.,163.,94.,.24]
]

static func _ridges(p: Vector2,h: float) -> float:
	if h<.75:return 0.
	# 街廓、登顶路、回环、河流与航线保留原坡形，所有遮罩在进入边界前归零。
	var outer:=maxf(maxf(-p.x-175.,p.x-295.),maxf(-p.y-224.,p.y-154.))
	if outer<0.:return 0.
	var safe:=smoothstep(0.,68.,outer)
	var road:=smoothstep(-233.,-142.,p.x)*(1.-smoothstep(61.,145.,p.y))
	safe*=lerpf(1.,smoothstep(207.,274.,absf(p.x+p.y)),road)
	var cove:=smoothstep(-351.,-271.,p.x)
	safe*=lerpf(1.,maxf(smoothstep(24.,79.,-p.y),smoothstep(136.,220.,p.y)),cove)
	var ocean_shoulder:=((p-Vector2(-277.,64.))/Vector2(198.,62.)).length()
	safe*=smoothstep(1.09,1.60,ocean_shoulder)
	var line:=absf(p.y-(.53*(p.x+320.)+32.))
	safe*=lerpf(smoothstep(57.,128.,line),1.,smoothstep(-341.,-235.,p.x))
	safe*=1.-smoothstep(950.,1019.,maxf(absf(p.x),absf(p.y)))
	if safe<=0.:return 0.
	var q:=p+Vector2(10.*sin(p.y*.041+p.x*.018)+3.7*sin(p.y*.093),12.*cos(p.x*.029-p.y*.017)+2.5*sin(p.x*.099))
	var best:=0.;var second:=0.
	for l:Array in HEADLANDS:
		var dz:=q.y-float(l[1]);var dx:=q.x-float(l[0])
		if absf(dz)>float(l[3]) or absf(dx)>float(l[2])*1.62:continue
		var v:=Vector2((dx+dz*float(l[5]))/float(l[2]),dz/float(l[3]))
		var r:=v.length()
		if r>=1.:continue
		var weight:=(1.-r)*(1.-r)*(.98+1.21*r)
		var high:=float(l[4])*weight
		second=maxf(second,minf(best,high));best=maxf(best,high)
	if best<=0.:return 0.
	var a:=p.x*.061+p.y*.033
	var fold:=sin(a)+.53*sin(-p.y*.077+a*.61)+.44*sin(p.y*.129-p.x*.105)+.16*sin(p.x*.24+p.y*.17)
	return (best+.37*second)*(1.+fold*.082)*safe*smoothstep(.75,2.21,h)

static func _relief(p: Vector2) -> float:
	var r := ((p - Vector2(215,-240)) / Vector2(1050,850)).length()
	var land := 1.0 - smoothstep(0.76, 1.08, r)
	var rise := smoothstep(145.0, 980.0, (p * Vector2(1,-1)).dot(Vector2(0.68,0.73)))
	var summit := exp(-p.distance_squared_to(SUMMIT.p) / 88500.0)
	var folds := sin(p.x * 0.023 + p.y * 0.011) + 0.48 * sin(p.x * 0.071 - p.y * 0.041)
	var h := 3.3 + 0.65 * folds + rise * (106.0 + 11.0 * folds + 81.0 * summit)
	h = lerpf(DEEP_SEABED, h, land)
	h += _ridges(p,h)
	if p.x < -44.0 and p.x > -470.0 and absf(p.y - 64.0) < 130.0:
		# 半月湾向西打开，岸线小尺度偏折只影响滩面，不减航宽。
		var bay := ((p - Vector2(-277,64)) / Vector2(198,62)).length()
		var tide := bay + 0.016 * sin(p.x * 0.26 + p.y * 0.15) + 0.023 * sin(p.y * 0.33)
		var beach := lerpf(-6.4, 0.55, smoothstep(0.61,1.02,tide))
		h = lerpf(beach, h, smoothstep(1.02,1.21,tide))
	return h

# 潮蚀台、斜断面和露出水面的层帽。各组共享岩层走向，留出两组间的潮池。
# x,z,长轴半径,露出水面的峰高
const REEFS := [
	Vector4(-87,37,6.6,1.15), Vector4(-92,34,4.0,0.48), Vector4(-94,38,2.0,0.22),
	Vector4(-106,27,9.1,2.25), Vector4(-113,30,5.2,1.06), Vector4(-117,33,3.1,0.34),
	Vector4(-133,20,6.4,1.08), Vector4(-139,24,3.7,0.38),
	Vector4(-94,95,7.2,1.54), Vector4(-102,93,4.3,0.66), Vector4(-88,92,3.0,0.4),
	Vector4(-123,101,8.8,2.1), Vector4(-129,97,5.1,0.92), Vector4(-133,94,2.9,0.28),
	Vector4(-159,108,10.2,2.64), Vector4(-168,104,6.3,0.95), Vector4(-170,100,3.1,0.38)
]

static func _reef(p: Vector2) -> float:
	var peak := DEEP_SEABED
	for rock: Vector4 in REEFS:
		var offset := p - Vector2(rock.x, rock.y)
		if offset.length_squared() > 1.5 * rock.z * rock.z:
			continue
		var local := offset.rotated(0.4 + 0.16 * sin(rock.x)) / rock.z
		var a := absf(local.x + 0.11 * local.y)
		var b := absf(local.y * 1.82 - 0.06 * sin(7.0 * local.x))
		var d := maxf(maxf(a,b), 0.71 * a + 0.74 * b)
		var shelf := 0.28 * smoothstep(0.28,0.39,d) + 0.45 * smoothstep(0.57,0.69,d)
		var cap := rock.w * (1.0 - shelf - 0.24 * d + 0.18 * local.x)
		peak = maxf(peak, cap - 3.8 * smoothstep(0.76,1.15,d))
	return peak

static func _forecourt(p: Vector2, h: float) -> float:
	for i in range(6):
		var pad: Dictionary = HARBOR_POINTS[i]
		var offset: Vector2 = p - pad.p
		if offset.length_squared() > 625.0:
			continue
		var size: Vector3 = pad.footprint
		var q := offset.rotated(size.z)
		var margin := maxf(absf(q.x) - size.x * 0.5, maxf(-size.y - q.y, q.y - 1.25))
		h = lerpf(pad.y, h, smoothstep(0.5,6.5,margin))
	return h

# 返回实际地坪、当地水位、距铺石边缘的有符号距离、岩礁权重。
static func surface(p: Vector2) -> Vector4:
	var h := _relief(p)
	var water := SEA_LEVEL
	var stone := 32.0
	var reef := 0.0
	if p.x >= -183 and p.x <= 722 and p.y <= 60 and absf(p.x + p.y) < 210:
		var river := _section(p, RIVER_POINTS, RIVER_Y, 32.0)
		water = river.y * (1.0 - smoothstep(6.0,31.0,river.x))
		var bed := river.y - 2.0 + 2.55 * smoothstep(0.8,5.0,river.x)
		h = lerpf(bed, h, smoothstep(5.0,32.0,river.x))
	if p.x >= -104 and p.y < 155 and p.x < 776 and p.y > -776 and absf(p.x + p.y) < 198:
		# Dock → Spawn 的桥面由 03 提供，绝不把甲板标高用于海床。
		var road := _section(p, ROUTE_POINTS, ROUTE_HEIGHTS, 36.0, 1)
		var back := _section(p, RETURN_PATH, RETURN_Y, 26.0)
		h = lerpf(back.y, h, smoothstep(5.0,26.0,back.x))
		stone = minf(stone, back.x - 2.25)
		var street := p.x < 212 and p.y > -163
		var width := 4.6 if street else 2.5
		var lining := 0.035 * smoothstep(5.0,10.0,p.distance_to(SPAWN)) if street else 0.0
		h = lerpf(road.y - lining, h, smoothstep(width + 2.0,36.0,road.x))
		stone = minf(stone, road.x - width)
	if p.x > -145 and p.x < 240 and p.y > -190 and p.y < 145:
		var quay := _section(p, QUAY, QUAY_Y, 12.0)
		h = lerpf(quay.y, h, smoothstep(3.7,12.0,quay.x))
		stone = minf(stone, quay.x - 2.55)
		# 主街的直线会穿过客栈东墙，从南侧门廊留出绕角卸货道。
		if p.x > -24 and p.x < 52 and p.y > 18 and p.y < 51:
			var front := _section(p, FRONT_WALK, FRONT_Y, 7.0)
			h = lerpf(front.y - 0.028, h, smoothstep(2.25,7.0,front.x))
			stone = minf(stone,front.x - 2.25)
		h = _forecourt(p,h)
		# 03 的石基上铺有 04 的 22 mm 面板。室外网格不可与板顶共面。
		# 沿客栈门槛的原始高程不变，向内首米收低 72 mm；后墙外两米收口。
		if p.x>=-24. and p.x<=-8. and p.y>=27. and p.y<40.:
			var rim:=maxf(absf(p.x+16.)-5.,30.-p.y)
			var inner:=smoothstep(0.,1.,40.-p.y)*(1.-smoothstep(.05,2.,rim))
			h=lerpf(h,minf(h,2.728),inner)
		# 浴房外缘为半米坐标，给 1 米三角面再留半格，避免插值削穿青石。
		if p.x>=-68. and p.x<=-52. and p.y>=9. and p.y<=25.:
			var rim:=maxf(absf(p.x+60.)-4.5,absf(p.y-17.)-5.)
			h=lerpf(minf(h,2.928),h,smoothstep(.55,2.35,rim))
		if p.x < -35 and absf(p.y - 64) < 25:
			var radial := p.distance_to(SPAWN)
			h = lerpf(2.4,h,smoothstep(5.5,10.0,radial))
			stone = minf(stone,radial - 6.5)
		if p.x > -91 and p.x <= -60 and absf(p.y - 85) <= 7:
			# 16 级一米宽踏步，末级入水；收口短斜面与碰撞同源。
			var s := clampf(-66.0 - p.x, 0, 16)
			var stair := 2.4 - 0.16 * (floorf(s) + smoothstep(0.75,1.0,s - floorf(s)))
			var edge := maxf(absf(p.y - 85) - 3, maxf(-82.0 - p.x, p.x + 64.0))
			h = lerpf(stair,h,smoothstep(0.0,4.0,edge))
			stone = minf(stone,edge)
	if p.x < -47 and p.y < 135:
		var d := _section(p,HARBOR_CHANNEL,[],48.0).x
		# 船道两侧渐收，东端只留靠泊水隙，不把 24m 侧宽当作圆形陆上禁区。
		var end := smoothstep(-96.0,-86.0,p.x)
		var channel := -6.4 + 2.05 * smoothstep(0.0,26.0,d)
		h = lerpf(minf(h,channel),h,maxf(end,smoothstep(28.0,48.0,d)))
		# 先疏浚，再于净航道外起礁。预留至少一格，防止三角面伸入净宽。
		if d > 25.5 and p.x > -184 and p.x < -76 and p.y > 9 and p.y < 118:
			var cap := _reef(p)
			var emergence := smoothstep(25.5,28.0,d)
			reef = smoothstep(-0.2,0.45,cap - h) * emergence
			h = lerpf(h,maxf(h,cap),emergence)
		if p.x > -96 and p.x < -68 and absf(p.y - 64.0) < 15:
			var apron := lerpf(-6.4,0.55,smoothstep(-92.0,-75.0,p.x))
			# 03 的坡板自 (-78,1.55) 抬至 (-66,2.4)，厚 0.34m。
			# 石坪西缘 x=-70，之前让足坡板底面，不让地形穿出桥面。
			var underside := 1.55 + (p.x + 78.0) * (0.85 / 12.0) - 0.20
			apron = lerpf(apron,underside,smoothstep(-75.0,-71.0,p.x))
			apron = lerpf(apron,2.4,smoothstep(-70.25,-70.0,p.x))
			h = lerpf(apron,h,maxf(smoothstep(-70.0,-68.0,p.x),smoothstep(9.25,15.0,absf(p.y - 64.0))))
			stone = maxf(stone, -70.0 - p.x)
	h = lerpf(SUMMIT.y,h,smoothstep(8.0,33.0,p.distance_to(SUMMIT.p)))
	return Vector4(h,water,stone,reef)

static func floor_height(p: Vector3) -> float:
	return surface(Vector2(p.x,p.z)).x

static func water_depth(p: Vector3) -> float:
	var sample := surface(Vector2(p.x, p.z))
	return maxf(0.0, sample.y - sample.x)

static func normal_at(p: Vector3, sample := 1.0) -> Vector3:
	var west := floor_height(Vector3(p.x - sample, 0.0, p.z))
	var east := floor_height(Vector3(p.x + sample, 0.0, p.z))
	var north := floor_height(Vector3(p.x, 0.0, p.z - sample))
	var south := floor_height(Vector3(p.x, 0.0, p.z + sample))
	return Vector3(west - east, 2.0 * sample, north - south).normalized()

static func in_bounds(p: Vector3) -> bool:
	return p.x >= DATA_MIN and p.x < DATA_MAX and p.z >= DATA_MIN and p.z < DATA_MAX

static func blocked(p: Vector3) -> bool:
	if not in_bounds(p):
		return false
	if p.x >= -116 and p.x <= -66 and absf(p.z - 64.0) <= 9.0:
		return false
	var sample := surface(Vector2(p.x,p.z))
	if sample.x < sample.y - 0.25 or p.y > sample.x + 2.0:
		return false
	return normal_at(p, 0.5).y < 0.68

static func material_state(p: Vector3) -> int:
	var sample := surface(Vector2(p.x,p.z))
	if sample.x < sample.y - 0.5:
		return 1
	if sample.w > 0.3 or normal_at(p).y < 0.66:
		return 3
	if sample.z <= 0:
		return 4
	if sample.x - sample.y < 1.1:
		return 5
	return 2

static func anchors() -> Array:
	var result: Array = []
	for point in HARBOR_POINTS:
		var p: Vector2 = point["p"]
		result.append({
			"id": "02_harbor_" + String(point["id"]).to_lower(),
			"kind": "door_threshold" if String(point["id"]).begins_with("H") else "spawn",
			"position": Vector3(p.x, float(point["y"]), p.y)
		})
	result.append({
		"id": "02_harbor_summit",
		"kind": "summit",
		"position": Vector3(SUMMIT["p"].x, float(SUMMIT["y"]), SUMMIT["p"].y)
	})
	result.append({
		"id": "02_harbor_dock",
		"kind": "dock_reference",
		"position": DOCK_DECK
	})
	return result
