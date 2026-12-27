extends RefCounted

const L := preload("reef_layout.gd")
const MeshBuilder := preload("reef_mesh.gd")
const UP := Vector3.UP
const F := L.F
const R := L.R
const ICE := Color("9ce9ed")
const JADE := Color("329da9")
const PEARL := Color("e1ffed")
const GOLD := Color("ffb34c")
const WOOD := Color("723e32")
var g: MeshBuilder
var lamps: Array[Vector3] = []


func _init(builder: MeshBuilder) -> void:
	g = builder


func gardens(fine: bool) -> void:
	var sites := [
		[L.AIR2 + R * 4.35 + F * 0.75, 5.6],
		[L.AIR2 - F * 27.5 + R * 9.6 - UP * 3.2, 10.6],
		[L.AIR2 - F * 30.0 - R * 12.2 - UP * 3.2, 7.6],
		[L.AIR2 - F * 18.5 + R * 17.0 + UP * 16.8, 13.0],
		[L.AIR2 - F * 13.5 - R * 20.0 + UP * 10.0, 8.8],
		[L.AIR2 + F * 26.0 - R * 10.8 - UP * 3.2, 7.6],
		[L.COURT + R * 6.5, 6.4], [L.COURT - R * 6.0, 3.3],
		[L.AIR1 + R * 4.15, 3.9], [L.AIR3 + R * 4.15, 4.2],
		[L.LOOKOUT + F * 3.9, 4.5], [L.MOUTH + R * 4.3, 4.3],
		[L.PORT + F * 6.6, 4.8], [L.BEND - R * 4.1, 3.6],
		[L.OUTLET + F * 4.1, 3.8], [L.EAST + R * 4.2, 4.1]
	]
	for i in sites.size():
		var base: Vector3 = sites[i][0]
		var size: float = sites[i][1]
		for j in range(6 if fine else 0, 14 if fine else 6):
			var theta := i * 2.7 + j * 2.4
			var radial := R * cos(theta) + F * sin(theta)
			var root := base - UP * 0.18 + radial * size * (0.0 if j == 0 else 0.146)
			var h := size * (1.0 if j == 0 else (0.69 - j * 0.064 if j < 6 else 0.13 + 0.09 * cos(theta)))
			var axis := (UP + radial * (0.09 if j == 0 else 0.31 + 0.19 * sin(theta))).normalized()
			_prism(root, axis, h, h * (0.117 + 0.038 * sin(i + j)), theta, fine)


func _prism(root: Vector3, axis: Vector3, h: float, radius: float, spin: float, fine: bool) -> void:
	g.begin_prism(not fine, root, axis, radius, h, spin)
	var u := axis.cross(F).normalized()
	var v := axis.cross(u)
	var last := []
	var tones := [Color("226a86"), JADE, ICE, PEARL]
	for k in 4:
		var ring := []
		var scale: float = [0.78, 1.0, 0.86, 0.42][k] * radius
		var t: float = [0.0, 0.18, 0.81, 1.0][k]
		var center := root + axis * t * h
		if k == 3:
			center += u * radius * 0.24
		for i in 6:
			var angle := spin + i * TAU / 6.0
			var facet := (u * cos(angle) + v * sin(angle)) * scale
			var cut := sin(angle + 0.5) * radius * (0.34 if k == 3 else 0.18)
			ring.append(center + facet + axis * cut)
		for i in 6:
			var j := (i + 1) % 6
			if k > 0:
				var color: Color = tones[k - 1].lerp(tones[k], 0.28 + 0.27 * ((i + k) % 3))
				g.quad(last[i], last[j], ring[j], ring[i], color, ring[i] - center)
			if k == 0 or k == 3:
				g.tri(ring[i], ring[j], center, PEARL if k else JADE, axis if k else -axis)
		last = ring


func _lathe(base: Vector3, profile: Array, colors: Array, sides := 8, solid := false) -> void:
	g.begin_solid(solid)
	var last := []
	for k in profile.size():
		var p := base + UP * float(profile[k].y)
		var ring := []
		for i in sides:
			var angle := i * TAU / sides
			ring.append(p + (F * cos(angle) + R * sin(angle)) * float(profile[k].x))
		for i in sides:
			var j := (i + 1) % sides
			if k:
				g.quad(last[i], last[j], ring[j], ring[i], colors[k - 1], ring[i] - p)
			if k == 0 or k == profile.size() - 1:
				g.tri(ring[i], ring[j], p, colors[-1] if k else colors[0], UP if k else -UP)
		last = ring


func timber() -> void:
	for p in [L.AIR1, L.AIR2, L.AIR3, L.MOUTH, L.OUTLET, L.BEND, L.PORT, L.HUT, L.WEST, L.COURT]:
		lamps.append(p - R * 3.6 - F * 1.4)
	lamps.append(L.EAST + R * 3.5 - F * 2.5)
	for i in range(-2, 3):
		for sign_side in [-1.0, 1.0]:
			lamps.append(L.CROWN + R * i * 9.5 + F * sign_side * 3.38)
	for sign_side in [-1.0, 1.0]:
		lamps.append(L.AIR2 - F * 30.0 + R * sign_side * 2.15)
	for p in lamps:
		_lathe(p, [Vector2(0.3,-0.14), Vector2(0.27,0.24), Vector2(0.14,0.35),
			Vector2(0.11,1.55), Vector2(0.32,1.62), Vector2(0.3,1.69)],
			[Color("375a64"), Color("ceb577"), WOOD, Color("cb8b45"), WOOD], 8, true)
		_lathe(p, [Vector2(0.38,2.23), Vector2(0.16,2.42), Vector2(0.05,2.58)], [WOOD, Color("eab974")], 8, true)
	# 渔舍面向回港路，翘檐分三折，低檐留出就餐踏面。
	var hut := L.HUT + R * 5.9
	for u in [-1.0, 1.0]:
		for v in [-1.0, 1.0]:
			_lathe(hut + R * u * 1.7 + F * v * 2.5, [Vector2(0.27,-0.25),
				Vector2(0.23,0.5), Vector2(0.14,3.2)], [Color("517779"), WOOD], 8, true)
		var last := []
		for i in range(-5, 6):
			var ring := []
			for j in 4:
				var t := j / 3.0
				var eave := 4.7 - 2.9 * t + 1.25 * t * t + pow(i / 5.0, 4.0) * 0.5
				ring.append(hut + F * i * 0.69 + R * u * t * 2.8 + UP * eave)
			if last:
				for j in 3:
					g.begin_solid()
					var c := Color("286573").lightened(0.038 * ((i + 5) % 2))
					g.quad(last[j], last[j + 1], ring[j + 1], ring[j], c, UP)
					g.quad(last[j] - UP * 0.16, last[j + 1] - UP * 0.16, ring[j + 1] - UP * 0.16, ring[j] - UP * 0.16, WOOD, -UP)
					if j == 2:
						g.quad(last[3], ring[3], ring[3] - UP * 0.16, last[3] - UP * 0.16, Color("dc9044"), R * u)
			last = ring
	_lathe(hut, [Vector2(0.57,0), Vector2(0.42,0.72), Vector2(1.25,0.84),
		Vector2(1.23,0.96)], [WOOD, Color("b6744b"), WOOD], 12, true)
	for i in 4:
		var p := hut + (R * cos(i * PI / 2) + F * sin(i * PI / 2)) * 0.75 + UP * 0.96
		_lathe(p, [Vector2(0.1,0), Vector2(0.24,0.18), Vector2(0.22,0.21),
			Vector2(0.12,0.29)], [JADE, GOLD, PEARL], 10, true)


func lights() -> void:
	for p in lamps:
		_lathe(p, [Vector2(0.17,1.68), Vector2(0.32,1.88), Vector2(0.29,2.09),
			Vector2(0.18,2.24)], [GOLD, Color("ffe7a1"), GOLD])
	# 鱼头朝港，尾鳍朝洞。与潮尺不同，回港记号嵌在干路左侧。
	for i in range(L.DRY.size() - 1):
		var a: Vector3 = L.DRY[i]
		var b: Vector3 = L.DRY[i + 1]
		var to_port := (a - b).normalized()
		var bank := UP.cross(to_port).normalized()
		var count := maxi(1, roundi(a.distance_to(b) / 18.0))
		for j in count:
			var p := a.lerp(b, (j + 0.5) / count) + bank * 1.72 + UP * 0.027
			var tail := p - to_port * 0.34
			g.quad(p + to_port * 0.56, p + bank * 0.17, tail, p - bank * 0.17, GOLD, UP)
			for s in [-1.0, 1.0]:
				g.tri(tail, p - to_port * 0.58, p - to_port * 0.78 + bank * s * 0.22, GOLD, UP)


func gauges() -> void:
	for station in L.AIR:
		var post: Vector3 = station - R * 6.45
		post.y = 0
		_lathe(post, [Vector2(0.36,-5), Vector2(0.27,-0.55), Vector2(0.32,-0.45),
			Vector2(0.27,-0.4), Vector2(0.27,-0.09), Vector2(0.33,0.09),
			Vector2(0.26,0.12), Vector2(0.26,0.45), Vector2(0.31,0.55),
			Vector2(0.24,0.6), Vector2(0.23,1.16), Vector2(0.08,1.36)],
			[WOOD, PEARL, JADE, WOOD, PEARL, JADE, WOOD, PEARL, JADE, WOOD, ICE], 8, true)
