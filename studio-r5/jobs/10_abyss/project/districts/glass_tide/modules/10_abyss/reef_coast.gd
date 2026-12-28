extends RefCounted

const L := preload("reef_layout.gd")
const MeshBuilder := preload("reef_mesh.gd")
const UP := Vector3.UP
const F := L.F
const R := L.R
const DARK := Color("11374d")
const SHALE := Color("285573")
const CAP := Color("527d87")
const RIND := Color("8eb3ae")
var g: MeshBuilder


func _init(builder: MeshBuilder) -> void:
	g = builder


func seabed() -> void:
	g.begin_solid()
	for z in range(9984, 10496, 8):
		for x in range(9216, 9728, 8):
			var a := Vector3(x, L.bed(x, z), z)
			var b := Vector3(x + 8, L.bed(x + 8, z), z)
			var c := Vector3(x + 8, L.bed(x + 8, z + 8), z + 8)
			var d := Vector3(x, L.bed(x, z + 8), z + 8)
			g.quad(a, b, c, d, DARK.lerp(Color("4cafa6"), smoothstep(-14, -4, a.y)), UP)


func roads() -> void:
	for route in L.ROUTES:
		var bridge: bool = route == L.BRIDGE
		var width := 4.0 if bridge else (2.5 if route == L.DRY else 3.1)
		for i in range(route.size() - 1):
			if route == L.EXIT_A and route[i] == L.SIDE_A:
				continue # 与外礁廊共用渔舍至岔路段
			_ribbon(route[i], route[i + 1], width, bridge)
	for p in [L.AIR1, L.AIR2, L.AIR3, L.COURT, L.PORT, L.HUT, L.LOOKOUT,
			L.BEND, L.MOUTH, L.WEST, L.EAST, L.OUTLET]:
		var radius := 9.8 if p in [L.HUT, L.PORT, L.COURT] else 5.9
		_stack(p - UP * 0.018, radius, radius * 0.93, 6.5, int(p.x), true)
	for sign_side in [-1.0, 1.0]:
		for i in 3:
			var distance := 31.0 + i * 17.0
			var p: Vector3 = L.CROWN + R * distance * sign_side
			p.y -= (distance - 22.0) * 11.8 / 53.0 + 1.0
			_stack(p, 3.8, 4.4, p.y + 6.0, 117 + i, true)


func _ribbon(a: Vector3, b: Vector3, width: float, bridge: bool) -> void:
	var dir := (b - a).normalized()
	var side := UP.cross(dir).normalized()
	var count := ceili(a.distance_to(b) / 4.0)
	var last := []
	g.begin_solid()
	for i in range(count + 1):
		var p := a.lerp(b, float(i) / count)
		var w := width + 0.24 * sin(p.x * 0.41 + p.z * 0.55)
		var depth := 1.65 if bridge else 4.8 + 0.35 * cos(p.x)
		var ring := [p - side * w, p + side * w,
			p + side * (w + 0.24) - UP * 0.33, p + side * (w - 0.32) - UP * depth,
			p - side * (w - 0.32) - UP * depth, p - side * (w + 0.24) - UP * 0.33]
		if i == 0 or i == count:
			_cap(ring, p - UP * 0.65, DARK, -dir if i == 0 else dir)
		if i > 0:
			var color := CAP.lerp(RIND, 0.16 + 0.12 * sin(p.z * 1.5))
			var colors := [color, RIND, SHALE, DARK, SHALE, RIND]
			var normals := [UP, side, side, -UP, -side, -side]
			for k in range(6):
				var j := (k + 1) % 6
				g.quad(last[k], ring[k], ring[j], last[j], colors[k], normals[k])
		last = ring


func _cap(ring: Array, center: Vector3, tint: Color, normal: Vector3) -> void:
	for i in ring.size():
		g.tri(center, ring[i], ring[(i + 1) % ring.size()], tint, normal)


# 向海一侧切成不等高薄层，夹一线亮色盐壳，轮廓保留层间退台。
func _stack(top: Vector3, rx: float, rz: float, height: float, seed_id: int, flat := false) -> void:
	g.begin_solid()
	var count := 14 if flat else 10
	var levels := [0.0, 0.44, 0.52, 0.74, 0.77, 0.95, 1.0]
	var scales := [1.1, 1.04, 0.93, 1.0, 1.015, 0.94, 0.87]
	var tones := [DARK, SHALE, Color("1f4864"), CAP, SHALE, RIND]
	var last := []
	for k in levels.size():
		var ring := []
		var base: Vector3 = top - UP * height * (1.0 - levels[k])
		for i in count:
			var theta := i * TAU / count + seed_id * 0.34
			var radius: float = scales[k] * (1.0 + 0.105 * sin(3 * theta + seed_id) + 0.06 * cos(5 * theta + k))
			var offset := (R * rx * cos(theta) + F * rz * sin(theta)) * radius
			var cut := 0.0 if flat else minf(height * 0.065, 1.8) * cos(theta * 2.0 + seed_id)
			ring.append(base + offset + UP * cut)
		if k == 0:
			_cap(ring, base, DARK, -UP)
		else:
			for i in count:
				var j := (i + 1) % count
				var outside: Vector3 = ring[i] + ring[j] - base * 2.0
				outside.y = 0
				g.quad(last[i], last[j], ring[j], ring[i], tones[k - 1].lightened(0.036 * (i % 3)), outside)
		last = ring
	_cap(last, top, CAP if flat else SHALE, UP)


func cliffs() -> void:
	# 门外晶座扎入海床。高处两冠由错层岩脊向上托起。
	for site in [[-27.5, 9.6, -1.48], [-30, -12.2, -1.48], [26, -10.8, -1.48],
			[-18.5, 17, 18.46], [-13.5, -20, 11.66]]:
		var ledge: Vector3 = L.AIR2 + F * site[0] + R * site[1]
		ledge.y = site[2]
		_stack(ledge, 3.7 if ledge.y > 0 else 2.4, 3.2, ledge.y + 19.0, int(site[0]), true)
	# 桥腹从水下升起。两排错开的天然拱券之间留出采光缝。
	_arc(L.AIR2, F, 8.0, 12.4, 14.6, 0.0)
	_arc(L.AIR2 - F * 18.0, F, 7.6, 14.2, 18.8, 1.7)
	_arc(L.AIR2 + F * 16.0, F, 5.5, 11.8, 16.6, 3.2)
	for i in range(3):
		var start: Vector3 = [L.MOUTH, L.AIR1, L.COURT][i]
		var end: Vector3 = [L.AIR1, L.BEND, L.AIR3][i]
		var dir := (end - start) * Vector3(1, 0, 1)
		for j in range(3):
			var center := start.lerp(end, 0.21 + 0.22 * j)
			_arc(center, dir.normalized(), 7.6 + j * 1.8, 10.1 + i, 14.4 + i, i * 2.3 + j)
	for sign_side in [-1.0, 1.0]:
		for i in range(9):
			var along := -35.0 + i * 8.5
			var h := 17.0 + sin(i * 0.9 + sign_side) * 6.4 + 2.0 * cos(i * 4.0)
			if absf(along) < 10.0:
				h = 11.2
			var p: Vector3 = L.AIR2 + F * along + R * sign_side * (22.0 + 2.4 * cos(i))
			p.y = h
			_stack(p, 8.7, 6.6, h + 5.0, i + int(20 * sign_side))
	for i in range(11):
		var p := L.AIR2 - R * (48.0 + sin(i) * 7.0) + F * (34 + i * 10)
		p.y = 16.0 + 12.0 * sin(i * 0.48) + 3.5 * cos(i * 2.22)
		_stack(p, 11, 12, p.y + 9, 56 + i)
	for i in range(23):
		var p := L.AIR2 + R * (30 + 14 * cos(2.1 * i)) + F * (54 + 8 * i)
		p.y = 0.8 + 2.1 * sin(i * 2.54)
		_stack(p, 4.2, 5.7, 8, 91 + i)


func _arc(origin: Vector3, dir: Vector3, half: float, rise: float, crown: float, phase: float) -> void:
	var side := UP.cross(dir)
	var center := Vector3(origin.x, 0, origin.z)
	var last := []
	var colors := [DARK, Color("255674"), SHALE, Color("37647d"), Color("4a808d")]
	# 内弧与外弧共用断面，每段为封闭楔体。中轴偏向水槽，洞口两侧不对称。
	for i in range(17):
		var angle := PI * clampf((i - 1.0) / 14.0, 0, 1)
		var low := i == 0 or i == 16
		var lip := cos(angle * 4.0 + phase) * 0.9
		var inner := center + side * ((11.2 + lip) * cos(angle) - 1.4)
		var outer := center + side * (18.7 * cos(angle) - 1.4)
		inner.y = -4.6 if low else 2.7 + (rise - 2.7) * sin(angle) + lip * 0.53
		outer.y = -4.6 if low else 4.0 + (crown - 4.0) * sin(angle) + lip * 0.36
		var depth := half + 0.85 * sin(5 * angle + phase)
		var ring := [inner - dir * depth, inner + dir * depth, outer + dir * (depth + 0.9),
			outer - dir * (depth + 0.9)]
		if i:
			g.begin_solid()
			var outward := (side * cos(angle - 0.1) + UP * sin(angle - 0.1)).normalized()
			var tangent := UP * cos(angle - 0.1) - side * sin(angle - 0.1)
			var tint: Color = colors[(i + int(phase)) % 5]
			var normals := [-outward, dir, outward, -dir]
			for j in 4:
				var k := (j + 1) % 4
				var face := tint
				if j == 0:
					face = SHALE.lerp(DARK, 0.1 + 0.38 * absf(cos(angle)))
				elif j == 2:
					face = CAP
				g.quad(last[j], last[k], ring[k], ring[j], face, normals[j])
			g.quad(last[0], last[1], last[2], last[3], DARK, -tangent)
			g.quad(ring[0], ring[1], ring[2], ring[3], DARK, tangent)
		last = ring
