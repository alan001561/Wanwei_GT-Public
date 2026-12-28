extends RefCounted

const Carving := preload("carving.gd")
const LEVELS := [-12.8, -5.0, -0.3, 0.65, 1.26, 1.53, 1.71, 2.6, 4.1, 4.47, 5.2,
	7.8, 8.2, 8.53, 10.5, 13.2, 13.66, 14.1, 16.7, 18.0, 18.38, 19.6, 22.0,
	24.6, 25.4, 26.1, 28.7, 29.1, 31.0, 33.3, 34.8, 35.2, 36.4, 37.5, 38.45,
	39.1, 39.55, 39.8, 41.6, 42.15, 43.1]
const CURVE := [0.0, 0.04, 0.13, 0.31, 0.53, 0.69, 0.86, 0.96, 1.0]
const BEDS := ["#607f82", "#74928f", "#8b9e91", "#5e8284", "#97a89a", "#708f89", "#638489"]
var sections := []
var grass_mesh: MeshInstance3D
var rock_material: ShaderMaterial


## 水平层切穿整个崖体。每层沿洞壁、背海面、外缘和迎海面闭合，到拱顶合龙。
func _ring(side: int, layer: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	var y: float = LEVELS[layer]
	var f := clampf((y - 25.4) / 14.4, 0.0, 1.0)
	var lip := 0.73 * sin(layer * 2.48) + 0.63 * sin(y * 0.93)
	var inner := maxf(1.6, sqrt(maxf(0, 1.0 - f * f)) * (20.8 + lip))
	var outer := 54.0 - 0.178 * y + lip + side * 2.8
	for i in CURVE.size():
		var along: float = CURVE[i]
		var z := lerpf(-16.6, 16.6, along) + 0.93 * lip
		var wear := 0.94 * sin(z * 0.41 + y * 0.23 + side) + 0.37 * cos(z * 1.6 + side)
		row.append(Vector3(side * inner * (1.0 + (wear / 22.0 if y < 39.8 else 0.0)), y, z))
	for i in range(1, CURVE.size()):
		var along: float = CURVE[i]
		var x := lerpf(inner, outer, along)
		var z := 16.6 + 0.93 * lip + along * (4.5 + 4.7 * sin(x * 0.35 + y * 0.17 + side))
		row.append(Vector3(side * x, y, z))
	for i in range(1, CURVE.size()):
		var along: float = CURVE[i]
		var x := outer + sin(PI * along) * (4.6 + 2.4 * cos(along * 9.6 + y * 0.26))
		var z := lerpf(row[16].z, -14.8 + lip, along)
		row.append(Vector3(side * x, y, z))
	for i in range(CURVE.size() - 2, 0, -1):
		var along: float = CURVE[i]
		var x := lerpf(inner, outer, along)
		var z := lerpf(row[0].z, row[24].z, along)
		z -= sin(PI * along) * (2.2 + 1.7 * sin(x * 0.49 + y * 0.18 + side) + lip)
		row.append(Vector3(side * x, y, z))
	return row


func build(parent: Node3D) -> void:
	var stone := Carving.new()
	for side in [-1, 1]:
		var layers := []
		for k in LEVELS.size():
			var line := _ring(side, k)
			layers.append(line)
			if k == 0:
				continue
			var prev: PackedVector3Array = layers[k - 1]
			for i in line.size():
				if i < 8 and LEVELS[k - 1] >= 39.8:
					continue
				var j := (i + 1) % line.size()
				var tint := Color(BEDS[(k * 3 + (1 if side > 0 else 0)) % BEDS.size()])
				if i < 8:
					tint = tint.darkened(0.20)
				if LEVELS[k] - LEVELS[k - 1] < 0.5:
					tint = tint.lightened(0.16)
				if side > 0:
					stone.quad(prev[i], line[i], line[j], prev[j], tint)
				else:
					stone.quad(prev[i], prev[j], line[j], line[i], tint)
		sections.append(layers)
		var roof: PackedVector3Array = layers[-1]
		for i in roof.size():
			var j := (i + 1) % roof.size()
			stone.triangle(Vector3(side * 28, 43.1, 0), roof[j if side > 0 else i],
				roof[i if side > 0 else j], Color("#9dad73"))
	# 整条合龙岩跨过中线，拱腹和顶部都没有沿航向的中缝。
	var spring := LEVELS.find(39.8)
	for k in range(spring, LEVELS.size()):
		var west: PackedVector3Array = sections[0][k]
		var east: PackedVector3Array = sections[1][k]
		for i in 8:
			if k == spring:
				stone.quad(west[i], west[i + 1], east[i + 1], east[i], Color("#607a80"))
			if k == LEVELS.size() - 1:
				stone.quad(west[i], east[i], east[i + 1], west[i + 1], Color("#9dad73"))
		if k > spring:
			var lower_w: PackedVector3Array = sections[0][k - 1]
			var lower_e: PackedVector3Array = sections[1][k - 1]
			stone.quad(lower_w[0], lower_e[0], east[0], west[0], Color(BEDS[k % 7]))
			stone.quad(lower_e[8], lower_w[8], west[8], east[8], Color(BEDS[k % 7]))
	rock_material = ShaderMaterial.new()
	rock_material.shader = preload("strata.gdshader")
	stone.bake(parent, "WhaleGate_ArchBand", rock_material, true)
	_skyline(parent, rock_material)


## 岩脊退至回廊后方，岩台分层错落，草簇随海风向西倾。
func _skyline(parent: Node3D, mat: Material) -> void:
	var crags := Carving.new()
	var grass := Carving.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9017
	for i in 18:
		var x := -42.5 + 5.0 * i
		var z := 10.8 + 2.2 * sin(i * 2.2)
		var height := 2.1 + (10.5 if x < -12 else 5.0) * pow(0.5 + 0.5 * cos(i * 0.77 - 1.8), 2)
		var prev := PackedVector3Array()
		for j in 7:
			var f := j / 6.0
			var ring := PackedVector3Array()
			for k in 9:
				var a := TAU * k / 9
				var r := (1.0 - 0.7 * f) * (1.0 + 0.12 * sin(j * 1.73 + k * 0.7))
				ring.append(Vector3(x + 6.0 * r * cos(a) - 1.6 * f, 42.1 + f * height + sin(a + i) * 0.55,
					z + 4.85 * r * sin(a)))
			if j > 0:
				for k in 9:
					var n := (k + 1) % 9
					crags.quad(prev[k], prev[n], ring[n], ring[k], Color(BEDS[(i + j) % 7]))
			prev = ring
		for k in 9:
			crags.triangle(Vector3(x - 1.6, 42.15 + height, z), prev[k], prev[(k + 1) % 9], Color("#9ab463"))
	for i in 470:
		var root := Vector3(rng.randf_range(-43, 43), 43.08, rng.randf_range(2.15, 6.5))
		for j in 4:
			var tip := root + Vector3(rng.randf_range(-0.54, 0.07), rng.randf_range(0.26, 0.89), rng.randf_range(-0.25, 0.25))
			var tint := Color("#91af53").lerp(Color("#f2c26e"), rng.randf())
			grass.triangle(root + Vector3.LEFT * 0.11, root + Vector3.RIGHT * 0.13, tip, tint)
	crags.bake(parent, "WindwardStacks", mat, true)
	var straw := ShaderMaterial.new()
	straw.shader = preload("wharf.gdshader")
	straw.set_shader_parameter("grain", 0.04)
	grass_mesh = grass.bake(parent, "HoneyGrass", straw)
	grass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 用烘焙三角面的同一条对角线求截面，避免斜岩被圆柱包围盒填平。
func contains(p: Vector3) -> bool:
	if sections.is_empty() or p.y < LEVELS[0] or p.y >= LEVELS[-1] or absf(p.z) > 30 or absf(p.x) > 68:
		return false
	var k := mini(LEVELS.bsearch(p.y, false), LEVELS.size() - 1)
	var side := 1 if p.x >= 0 else 0
	var lo: PackedVector3Array = sections[side][k - 1]
	var hi: PackedVector3Array = sections[side][k]
	var t := inverse_lerp(LEVELS[k - 1], LEVELS[k], p.y)
	if p.y >= 39.8 and absf(p.x) <= 1.6:
		return p.z >= lerpf(lo[0].z, hi[0].z, t) and p.z <= lerpf(lo[8].z, hi[8].z, t)
	var inside := false
	for i in lo.size():
		var j := (i + 1) % lo.size()
		var mid := lo[i].lerp(hi[j], t)
		if _crosses(p, lo[i].lerp(hi[i], t), mid) != _crosses(p, mid, lo[j].lerp(hi[j], t)):
			inside = not inside
	return inside


func _crosses(p: Vector3, a: Vector3, b: Vector3) -> bool:
	return (a.z > p.z) != (b.z > p.z) and p.x < lerpf(a.x, b.x, (p.z - a.z) / (b.z - a.z))


## 岩泉水槽沿水线逐段放样。泉眼收进岩脊，底部回插崖面，不改原通航碰撞。
func dress(parent: Node3D, water) -> void:
	var reefs := Carving.new()
	for stream in water.STREAMS:
		var previous := PackedVector3Array()
		for j in range(-1, 11):
			var t := 0.02 * maxi(j, 0)
			var rib := PackedVector3Array()
			for side in [-1, 1]:
				var p: Vector3 = water._point(stream, 0 if side < 0 else 1, t)
				if j == -1:
					p += Vector3(-side * 0.38, 1.47 + 0.37 * sin(stream.x + side), 1.48)
				var crown := 0.22 + 0.14 * sin(j * 1.32 + stream.x * side) + 0.15 * cos(j * 0.53)
				var step := PackedVector3Array([
					p + Vector3(0, -0.19, 0),
					p + Vector3(side * 0.11, 0.13, 0),
					p + Vector3(side * 0.46, crown+0.13, 0.02),
					p + Vector3(side * (0.93 + crown), -0.14, 0.15),
					p + Vector3(side * 0.57, -0.88, 0.43),
					p + Vector3(side * 0.23, -2.6, 5.6)
				])
				if side < 0:
					step.reverse()
				else:
					# 按横向水线放样；直接连两岸会削穿弯曲的泉眼。
					for col in range(1, 9):
						var u := col / 9.0
						var floor_p: Vector3 = water._point(stream, u, t)
						if j == -1:
							floor_p += Vector3(lerpf(0.38,-0.38,u), 1.47 + 0.37*sin(stream.x+2*u-1), 1.48)
						rib.append(floor_p - Vector3.UP * 0.19)
				rib.append_array(step)
			if j >= 0:
				for k in rib.size() - 1:
					var col := Color(BEDS[(k+2) % 7]).darkened(0.13 + 0.045*sin(j))
					reefs.quad(previous[k], rib[k], rib[k+1], previous[k+1], col)
				reefs.quad(previous[-1], rib[-1], rib[0], previous[0], Color("#425960"))
			if j == -1 or j == 10:
				for k in 5:
					if j == -1:
						reefs.quad(rib[k+1], rib[-2-k], rib[-1-k], rib[k], Color(BEDS[k]))
					else:
						reefs.quad(rib[k], rib[-1-k], rib[-2-k], rib[k+1], Color(BEDS[4-k]).darkened(0.28))
				for k in range(6,14):
					reefs.triangle(rib[5], rib[k if j==10 else k+1], rib[k+1 if j==10 else k],
						Color("#4f7677"))
			previous = rib
	_shelves(reefs)
	_whalebacks(reefs)
	reefs.bake(parent, "SpringShelf", rock_material)


## 西肩拔高、东肩让钟。外海看像鲸脊沉入潮水，俯视能看见同向剥蚀的陡坎。
func _whalebacks(mesh: Carving) -> void:
	for shard in [
			[Vector3(-41,41.1,13), Vector3(-35,58.2,17), 9.6, 6.2],
			[Vector3(-34,42,15), Vector3(-26,52.6,17), 8.2, 4.4],
			[Vector3(-44,-3.8,10), Vector3(-47.5,45.6,15), 11.7, 10.2],
			[Vector3(-48,-4,8), Vector3(-51,20.5,11), 8.8, 6.9],
			[Vector3(49,-3,10), Vector3(47,31.4,17), 11.2, 9.8],
			[Vector3(41,-3,12), Vector3(38,16.7,19), 9.6, 7.8]]:
		var foot: Vector3 = shard[0]
		var crest: Vector3 = shard[1]
		var last := PackedVector3Array()
		var stations := [0, 0.17, 0.23, 0.42, 0.46, 0.61, 0.67, 0.87, 0.97]
		for j in stations.size():
			var f: float = stations[j]
			var ring := PackedVector3Array()
			var p := foot.lerp(crest, f)
			for i in 11:
				var a := TAU*i/11
				var taper := (1.0-0.85*f) * (1.0 + 0.14*sin(foot.x+i*2.1) - 0.13*(j%2))
				ring.append(p + Vector3(cos(a)*shard[2]*taper,
					sin(a+foot.z)*0.75 + cos(a)*taper, sin(a)*shard[3]*taper))
			for i in 11:
				var n := (i+1)%11
				if j == 0:
					mesh.triangle(foot + Vector3.DOWN*2.1, ring[n], ring[i], Color("#425f60"))
				else:
					mesh.quad(last[i],last[n],ring[n],ring[i],Color(BEDS[(j+i/5)%7]))
				if j == stations.size()-1:
					mesh.triangle(crest, ring[i], ring[n], Color("#96a964"))
			last = ring


## 随岩层走向外挑的抗蚀硬层，背海侧更深，避开爬梯、瀑口和主拱腹。
func _shelves(mesh: Carving) -> void:
	for s in 2:
		var sign_x := 2 * s - 1
		var bank: Array = sections[s]
		for lip in [[3, 9, 23, 2.6], [6, 13, 27, 1.48], [12, 9, 19, 2.3],
				[16, 16, 28, 1.12], [20, 11, 23, 1.67], [24, 9, 16, 1.98],
				[27, 18, 30, 0.87], [31, 9, 19, 1.36], [36, 13, 26, 0.79],
				[4, 24, 31, 1.32], [9, 26, 31, 0.84], [14, 25, 31, 0.65],
				[21, 26, 31, 0.74], [29, 26, 31, 0.65], [32, 27, 31, 0.48]]:
			var k: int = lip[0]
			var last := PackedVector3Array()
			for i in range(lip[1], lip[2] + 1):
				var a: Vector3 = bank[k][i]
				var radial := Vector3(a.x - sign_x * 34.0, 0, a.z).normalized()
				radial.x = sign_x * maxf(0, radial.x * sign_x)
				radial = radial.normalized()
				var f := inverse_lerp(lip[1], lip[2], i)
				var peak := pow(sin(PI * f), 0.57) * (0.78 + 0.19 * sin(i*2.74 + k + s))
				var d: float = peak * lip[3]
				var cut := a + radial * d
				var profile := PackedVector3Array([a - radial * 0.51 + Vector3.UP * 0.22,
					cut + Vector3.UP * 0.11, cut - radial * 0.13 - Vector3.UP * (0.19 + d*0.11),
					a - radial * 0.82 - Vector3.UP * (0.24 + d*0.38)])
				if not last.is_empty():
					for j in 3:
						var c := Color(BEDS[(k+2*s) % 7]).darkened(0.16*j)
						if s == 1:
							mesh.quad(last[j], profile[j], profile[j+1], last[j+1], c)
						else:
							mesh.quad(last[j], last[j+1], profile[j+1], profile[j], c)
				last = profile
