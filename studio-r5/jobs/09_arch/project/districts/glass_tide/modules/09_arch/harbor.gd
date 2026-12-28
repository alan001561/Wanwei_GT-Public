extends RefCounted

const Carving := preload("carving.gd")
const COPPER := Color("#bd7544")
const ROPE := Color("#d8b885")
const PINE := Color("#754634")
const SALT := Color("#d5c7a3")
const LANDING := 1.5
const GALLERY := 43.5
const FINGERS := [-57.0, -42.0, -27.0]
const PIERS := [-49.5, -34.5]
var timber := Carving.new()
var stone := Carving.new()
var fine := Carving.new()
var metal := Carving.new()
var lamps := Carving.new()
var roofs := Carving.new()
var lamp_material: ShaderMaterial
var details: MeshInstance3D
var lights: Array[OmniLight3D] = []
var surfaces: Array[Dictionary] = []
var hull: StaticBody3D
var parent: Node3D
var _coarse := false
var _swaps: Array = []


func _material(grain: float, brass := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("wharf.gdshader")
	mat.set_shader_parameter("grain", grain)
	mat.set_shader_parameter("brass", brass)
	return mat


func build(site: Node3D) -> void:
	parent = site
	hull = StaticBody3D.new()
	hull.name = "WharfCollision"
	parent.add_child(hull)
	_dock()
	_stairs()
	_buildings()
	var wood := timber.bake(site, "WharfTimber", _material(1.0))
	var stairs := stone.bake(site, "RidgeWalk", _material(0.24))
	roofs.bake(site, "SweptEaves", _material(0.35))
	var bronze := metal.bake(site, "BronzeFittings", _material(0.18, 0.56))
	details = fine.bake(site, "MooringDetails", _material(0.54))
	lamp_material = _material(0.05)
	lamps.bake(site, "HarbourLights", lamp_material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 只复用构造参数，第二遍不添加节点、挂点或碰撞。释放首遍的 CPU 暂存数组。
	_coarse = true
	timber = Carving.new()
	stone = Carving.new()
	metal = Carving.new()
	fine = Carving.new()
	roofs = Carving.new()
	lamps = Carving.new()
	for part in [timber, stone, metal]:
		part.distant = true
	_dock()
	_stairs()
	_buildings()
	_swaps = [[wood, wood.mesh, timber.as_mesh()], [stairs, stairs.mesh, stone.as_mesh()],
		[bronze, bronze.mesh, metal.as_mesh()]]
	timber = null
	stone = null
	metal = null
	fine = null
	roofs = null
	lamps = null
	_coarse = false


func detail(level: int) -> void:
	details.visible = level == 0
	for pair in _swaps:
		var mesh: Mesh = pair[2 if level == 2 else 1]
		if pair[0].mesh != mesh:
			pair[0].mesh = mesh


func _solid(center: Vector3, size: Vector3, pitch := 0.0) -> void:
	if _coarse:
		return
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position = center
	node.rotation.z = pitch
	hull.add_child(node)


func _floor(p: Vector3, width: float, depth: float, rise := 0.0) -> void:
	if _coarse:
		return
	surfaces.append({"p": p, "width": width, "depth": depth, "rise": rise})
	var angle := atan2(rise, width)
	_solid(p - Vector3.UP * (0.14 / cos(angle)), Vector3(width / cos(angle), 0.28, depth), angle)


func floor_at(p: Vector3) -> float:
	var best := -INF
	for surf in surfaces:
		var delta: Vector3 = p - surf.p
		if absf(delta.x) <= surf.width * 0.5 and absf(delta.z) <= surf.depth * 0.5:
			var y: float = surf.p.y + surf.rise * delta.x / surf.width
			if y <= p.y + 0.45:
				best = maxf(best, y)
	return best


func _pile(x: float, z: float, lantern := false) -> void:
	var base := Vector3(x, 0, z)
	timber.lathe(base + Vector3.DOWN * 12.5, base + Vector3.UP * 2.43,
		[Vector2(0, 0.29), Vector2(0.94, 0.23), Vector2(1, 0.21)], PINE)
	_solid(base + Vector3.DOWN * 5, Vector3(0.44, 14.88, 0.44))
	for y in [1.72, 2.24]:
		metal.rod(base + Vector3.UP * y, base + Vector3.UP * (y + 0.10), 0.26, COPPER, 10)
	for i in (0 if _coarse else 4):
		var a := base + Vector3.UP * (1.86 + i * 0.078)
		fine.rod(a, a + Vector3.UP * 0.07, 0.25, ROPE, 8)
	if lantern:
		_lamp(base + Vector3.UP * 2.43, true)


func _lamp(p: Vector3, beacon := false, illuminate := false) -> void:
	timber.rod(p, p + Vector3.UP * 1.36, 0.089, PINE)
	var foot := p + Vector3.UP * 1.14
	metal.rod(foot, foot + Vector3.UP * 0.1, 0.29, COPPER, 8)
	lamps.lathe(foot, foot + Vector3.UP * 0.72, [Vector2(0, 0.18), Vector2(0.46, 0.29),
		Vector2(1, 0.19)], Color("#73e8e0") if beacon else Color("#ffb349"), 8)
	metal.lathe(foot + Vector3.UP * 0.71, foot + Vector3.UP, [Vector2(0, 0.38),
		Vector2(0.56, 0.13), Vector2(1, 0.04)], COPPER, 8)
	if illuminate and not _coarse:
		var light := OmniLight3D.new()
		light.position = foot + Vector3.UP * 0.36
		light.light_color = Color("#ffaf63")
		light.omni_range = 8.5
		parent.add_child(light)
		lights.append(light)


func _dock() -> void:
	_floor(Vector3(-42, LANDING, -53), 40, 14)
	var boards := 10 if _coarse else 80
	var stride := 40.0 / boards
	for i in boards:
		var x := -62.0 + (i + 0.5) * stride
		var split := -53.0 + sin(i * 1.73) * 2
		for span in [Vector2(-60, split), Vector2(split, -46)]:
			var mid := Vector3(x, 1.36, (span.x + span.y) * 0.5)
			timber.board(mid, Vector3(span.y - span.x - 0.018, 0.28, stride - 0.015),
				Color("#ac754e").darkened(0.13 + 0.11 * sin(i * 1.54 + span.x)), true)
	for z in [-59.7, -53.0, -46.3]:
		timber.board(Vector3(-42, 1.0, z), Vector3(40.3, 0.5, 0.35), PINE)
		for i in 9:
			var pos := Vector3(-61.6 + i * 4.9, 0, z)
			timber.rod(pos + Vector3.DOWN * 12.5, pos + Vector3.UP * 1.19, 0.26, PINE)
			for side in [-1, 1]:
				timber.rod(pos + Vector3.UP * 0.24, pos + Vector3(side * 1.4, 1.04, 0), 0.13, PINE)
	for x in FINGERS:
		_floor(Vector3(x, LANDING, -71), 3.4, 22)
		var count := 5 if _coarse else 50
		var pitch := 22.0 / count
		for i in count:
			var p := Vector3(x, 1.36, -60.0 - (i + 0.5) * pitch)
			timber.board(p, Vector3(3.45 + 0.065 * sin(i * 5.0), 0.28, pitch - 0.015),
				Color("#b48152").darkened(0.10 + 0.09 * cos(i * 2.42 + x)))
			if _coarse:
				continue
			for side in [-1, 1]:
				var nail := p + Vector3(side * 1.23, 0.14, 0.0)
				fine.lathe(nail - Vector3.UP * 0.004, nail + Vector3.UP * 0.016,
					[Vector2(0,0.042), Vector2(1,0.027)], COPPER, 5)
		for side in [-1, 1]:
			var edge: float = x + side * 1.58
			timber.board(Vector3(edge, 1.01, -71), Vector3(22, 0.45, 0.31), PINE, true)
			for i in 6:
				var z := -60.45 - i * 4.22
				_pile(edge, z, i == 5 and side == 1)
				if i in [0, 2, 4] and not _coarse:
					fine.cable(Vector3(edge, 2.18, z), Vector3(edge, 2.18, z - 4.22), 0.48, 0.048, ROPE)
				if i in [1, 3]:
					var bit := Vector3(edge + side * 0.32, 1.52, z)
					metal.lathe(bit, bit + Vector3.UP * 0.45, [Vector2(0, 0.18), Vector2(0.7, 0.10),
						Vector2(0.83, 0.22), Vector2(1, 0.21)], COPPER)
	for x in [-60, -43, -24]:
		_lamp(Vector3(x, 1.5, -59.6), false, true)


func _platform(p: Vector3, width: float, depth: float) -> void:
	_floor(p, width, depth)
	var n := ceili(maxf(width, depth) / (7.5 if _coarse else 1.7))
	var turn := width > depth
	var pitch := maxf(width, depth) / n
	for i in n:
		var axis := Vector3.RIGHT if turn else Vector3.BACK
		var center := p + axis * ((i - 0.5 * n + 0.5) * pitch) - Vector3.UP * 0.17
		stone.board(center, Vector3(minf(width, depth), 0.34, pitch - 0.012),
			Color("#a5ae9d").darkened(0.09 + 0.07 * sin(i * 1.7)), turn)


func _portal(p: Vector3) -> void:
	for sign_x in [-1, 1]:
		var foot: Vector3 = p + Vector3.RIGHT * (1.85 * sign_x)
		stone.lathe(foot, foot + Vector3.UP * 3.55, [Vector2(0, 0.44), Vector2(0.18, 0.27),
			Vector2(0.89, 0.27), Vector2(1, 0.46)], Color("#698788"), 8)
		metal.rod(foot + Vector3.UP * 2.95, foot + Vector3.UP * 3.14, 0.33, COPPER, 8)
	stone.board(p + Vector3.UP * 3.72, Vector3(5.45, 0.4, 1.05), Color("#638380"))
	_roof(p + Vector3.UP * 3.86, 3.2, 1.0, 0.85, Color("#357373"))


func _stairs() -> void:
	for i in 4:
		var dir := 1 if i % 2 == 0 else -1
		var z := -43.0 + i * 6
		var y := LANDING + i * 10.5
		_floor(Vector3(-38, y + 5.25, z), 24, 4, dir * 10.5)
		for j in 50:
			var x := -38.0 + dir * (-12.0 + (j + 0.5) * 0.48)
			var top := Vector3(x, y + (j + 1) * 0.21, z)
			if _coarse:
				if j % 5 != 0:
					continue
				var a := top - Vector3(dir * 0.24, 0.21, 2)
				var b := a + Vector3(dir * 2.4, 1.05, 0)
				var back := Vector3.BACK * 4
				var drop := Vector3.DOWN * 0.43
				var color := Color("#91a49c").darkened(0.09 * (j % 2))
				if dir < 0:
					var tmp := a
					a = b
					b = tmp
				stone.quad(a, b, b+back, a+back, color)
				stone.quad(a, a+drop, b+drop, b, color.darkened(0.2))
				stone.quad(b+back, b+back+drop, a+back+drop, a+back, color.darkened(0.27))
				stone.quad(a+drop, a+back+drop, b+back+drop, b+drop, color.darkened(0.38))
			else:
				stone.board(top - Vector3.UP * 0.21, Vector3(4, 0.42, 0.485),
					Color("#91a49c").darkened(0.09 * (1.0 + cos(j * 3.0))), true)
			if j % 5 == 0:
				var post := top + Vector3.FORWARD * 1.88
				timber.rod(post, post + Vector3.UP * 1.14, 0.092, PINE)
				timber.rod(post + Vector3.UP * 1.1, post + Vector3(dir * 2.4, 2.15, 0), 0.078, PINE)
		var landing := Vector3(-38 + 14 * dir, y + 10.5, z + 3)
		_platform(landing, 4, 10)
		_lamp(landing + Vector3(dir * 1.6, 0, -3.9))
		if i < 3:
			_portal(landing)
			_tide_house(Vector3(-38 - 6 * dir, y + 7.1, z + 4.7), i)
		for x in [-52, -44, -32, -24]:
			var h := y + 5.25 + dir * clampf(x + 38, -12, 12) * 10.5 / 24.0
			var base := Vector3(x, -11.9, z)
			var grade := dir * 10.5 / 24.0 if x in [-44,-32] else 0.0
			stone.lathe(base, Vector3(x, h - 0.20, z), [Vector2(0, 1.8), Vector2(0.9, 0.84),
				Vector2(1, 1.38)], Color("#597778"), 7, true, grade)
	_platform(Vector3(-52, LANDING, -43.5), 4, 5)
	_platform(Vector3(-52, GALLERY, -8.5), 4, 17)
	_platform(Vector3(-26, GALLERY, 0), 48, 4)
	_platform(Vector3(21, GALLERY, 0), 46, 4)
	for side in [-1, 1]:
		for i in 23:
			var p := Vector3(-48 + i * 4, GALLERY, side * 1.89)
			if side < 0 and i in [6, 7]:
				continue
			stone.rod(p, p + Vector3.UP * 1.08, 0.14, SALT)
			timber.rod(p + Vector3.UP, p + Vector3(4, 1, 0), 0.083, PINE)
			if i % 6 == 0:
				_lamp(p, side == 1)
	# 东侧悬挑短径，跳过两处缺口后循攀索返回回廊。
	for pad in [Vector3(-24, 12.15, -32.4), Vector3(-21.4, 12.38, -29), Vector3(-20.6, 12.5, -25.8)]:
		_platform(pad, 2.6, 2.6)
		timber.rod(pad - Vector3.UP * 0.35, Vector3(-25, 7.4, -16), 0.23, PINE)
	_platform(Vector3(-20.6, GALLERY, -13.1), 2.8, 22.2)
	for x in [-21.35, -19.85]:
		timber.rod(Vector3(x, 12.5, -24.7), Vector3(x, 44.6, -24.7), 0.094, ROPE)
		timber.rod(Vector3(x, 43.2, -24.7), Vector3(-26, 31, -14), 0.29, PINE)
	for i in 78:
		var p := Vector3(-21.41, 12.8 + i * 0.4, -24.7)
		timber.rod(p, p + Vector3.RIGHT * 1.62, 0.081, PINE)


## 折阶的背后借上层石墩挂三间鱼肆。檐下是烟熏木、透光鱼鳞窗与竹篾百叶。
func _tide_house(c: Vector3, floor_id: int) -> void:
	var half: float = [4.23, 3.14, 3.82][floor_id]
	var h: float = [3.15, 3.66, 2.94][floor_id]
	var tiles := [Color("#3d817a"),Color("#405d66"),Color("#528378")]
	var front := c + Vector3.FORWARD * 1.44
	var bay := half * 2.0 / 3.0
	timber.board(c, Vector3(2*half + 0.64,0.37,3.68), PINE)
	for side in [-1,1]:
		# 斜梁的跟脚嵌入后一排原石柱，长梁挑出到窗框下方。
		var knee := c + Vector3(half * side,-0.25,-1.42)
		var pier := c + Vector3(0,-3.3,1.30)
		timber.rod(pier, knee, 0.24, PINE)
		timber.rod(c+Vector3(0,-0.26,1.3), knee, 0.18, PINE)
		var foot := front + Vector3(half * side,0,0)
		timber.rod(foot,foot+Vector3.UP*h,0.175,PINE)
		var cap := foot + Vector3.UP * (h-0.26)
		timber.rod(cap,cap+Vector3.BACK*2.84,0.17,PINE)
		timber.rod(cap+Vector3.DOWN*0.87,cap+Vector3.FORWARD*0.64,0.119,SALT)
		if not _coarse:
			for j in 5:
				var a := foot + Vector3(0,0.21+j*(h-0.38)/5,0)
				timber.board(a+Vector3(0,(h-0.38)/10,1.44), Vector3(2.91,(h-0.38)/5,0.125), PINE.lightened(j*0.02), true)
		else:
			timber.board(foot+Vector3(0,h*0.5,1.44), Vector3(2.9,h,0.13),PINE,true)
	timber.board(c+Vector3(0,h*0.5,1.44),Vector3(half*2,h,0.15),PINE.darkened(0.22))
	_roof(c + Vector3.UP * h, half + 0.83, 2.26, 1.43 - 0.13 * floor_id, tiles[floor_id])
	for k in 3:
		var center := front + Vector3.RIGHT * ((k - 1) * bay)
		var sill := center + Vector3.UP * 0.89
		var cap := center + Vector3.UP * (h - 0.36)
		timber.board(center + Vector3.UP * 0.46,Vector3(bay,0.85,0.17), PINE)
		timber.board(cap + Vector3.UP * 0.19,Vector3(bay,0.41,0.16), PINE)
		var edge := Vector3.RIGHT * bay * 0.50
		var paper := Color("#cf8647") if k == floor_id else Color("#794636")
		lamps.quad(sill-edge, sill+edge, cap+edge, cap-edge, paper)
		timber.rod(sill-edge,cap-edge,0.103,PINE)
		timber.rod(sill-edge,sill+edge,0.095,COPPER)
		if not _coarse:
			var w := edge / 3.0
			for j in 6:
				var left := sill - edge + w * j + Vector3.FORWARD * 0.083
				var joint := left+Vector3.UP*(h-1.25)*0.52
				fine.rod(left,left+Vector3.UP*(h-1.25),0.043,PINE,5,false)
				fine.rod(joint,joint+w*0.5+Vector3.UP*0.27,0.036,SALT,5,false)
				fine.rod(joint+w*0.5+Vector3.UP*0.27,joint+w,0.036,SALT,5,false)


func _roof(c: Vector3, rx: float, rz: float, rise: float, tint: Color) -> void:
	var rings := []
	for j in 5:
		var t := j * 0.25
		var ring := PackedVector3Array()
		for i in 32:
			var a := TAU * i / 32
			var d := Vector2(cos(a), sin(a))
			d /= maxf(absf(d.x), absf(d.y))
			var eave := 0.23 * pow(absf(d.x * d.y), 3.0) * (1 - t)
			ring.append(c + Vector3(rx * d.x * (1.0 - t * 0.84), rise * (t * t + eave), rz * d.y * (1.0 - t)))
		rings.append(ring)
		for i in 32:
			var n := (i + 1) % 32
			if j == 0:
				# 连续斜削封檐，弧角共用断面，避免短圆杆交接处端盖重叠。
				var a := ring[i]
				var b := ring[n]
				var u := Vector3(a.x-c.x,0,a.z-c.z).normalized()*0.14
				var v := Vector3(b.x-c.x,0,b.z-c.z).normalized()*0.14
				var lip := Vector3.UP*0.06
				timber.quad(a+lip,b+lip,b+v,a+u,PINE.lightened(0.13))
				timber.quad(a+u,b+v,b-2*lip,a-2*lip,PINE)
				timber.quad(a-2*lip,b-2*lip,b-v,a-u,PINE.darkened(0.26))
				timber.quad(a-u,b-v,b+lip,a+lip,PINE.darkened(0.10))
			else:
				roofs.quad(ring[i], rings[j - 1][i], rings[j - 1][n], ring[n], tint.darkened((i % 2) * 0.07))
				if not _coarse:
					fine.rod(ring[i], rings[j - 1][i], 0.04, SALT, 5, false)
	metal.rod(c + Vector3(-rx * 0.17, rise, 0), c + Vector3(rx * 0.17, rise, 0), 0.18, COPPER)


## “两尾赴一席”：一盏鱼汤，一席双碗。位置在汤灶东侧的梁间，避开烹饪挂点。
func _together(inn: Vector3) -> void:
	var table := inn + Vector3(3.37, 0.86, 0.96)
	var lacquer := Color("#883623")
	for side in [-1,1]:
		var jaw := inn + Vector3(3.1+side*0.94,4.61,-4.69)
		var hook := jaw + Vector3.DOWN * 1.06
		timber.rod(jaw, hook, 0.041, ROPE)
		var spot := hook + Vector3(-side*0.34,0,-0.02)
		var fin: Vector3 = spot+Vector3.RIGHT*(side*0.51)
		var gold := Color("#edaa53")
		var outline := [Vector2(-0.57,0),Vector2(-0.22,0.29),Vector2(0.16,0.24),
			Vector2(0.44,0.043),Vector2(0.84,0.32),Vector2(0.71,0),Vector2(0.84,-0.32),
			Vector2(0.44,-0.042),Vector2(0.10,-0.22),Vector2(-0.31,-0.16)]
		for i in outline.size():
			var j := (i+1) % outline.size()
			var a: Vector3 = spot + Vector3(side*outline[i].x,outline[i].y,0)
			var b: Vector3 = spot + Vector3(side*outline[j].x,outline[j].y,0)
			var core: Vector3 = fin if i >= 3 and i <= 6 else spot
			metal.triangle(core + Vector3.FORWARD*0.084,a,b,gold if i<5 else COPPER)
			metal.triangle(core + Vector3.BACK*0.084,b,a,COPPER)
			if i == 3 or i == 7:
				for d in [Vector3.FORWARD, Vector3.BACK]:
					metal.triangle(spot+d*0.084,a,fin+d*0.084,COPPER)
		metal.rod(spot+Vector3(-side*0.29,0.04,-0.09),spot+Vector3(-side*0.29,0.04,0.08),0.051,PINE)
	if _coarse:
		return
	for i in 4:
		var p := table + Vector3(0,-0.07,(i-1.5)*0.54)
		timber.board(p,Vector3(1.48,0.14,0.529),PINE.lightened(i*0.03))
	for side in [-1,1]:
		for end in [-1,1]:
			var foot := table + Vector3(0.58*side,-0.86,0.84*end)
			timber.lathe(foot,foot+Vector3.UP*0.75,[Vector2(0,0.11),Vector2(0.76,0.072),
				Vector2(1,0.135)],PINE)
		var base := table + Vector3(0,-0.86,1.51*side)
		timber.lathe(base,base+Vector3.UP*0.46,[Vector2(0,0.29), Vector2(0.33,0.16),
			Vector2(0.8,0.21),Vector2(0.84,0.32),Vector2(1,0.31)],lacquer,9)
		var bowl := table + Vector3(0,0,0.64*side)
		roofs.lathe(bowl,bowl+Vector3.UP*0.18,[Vector2(0,0.093),Vector2(0.16,0.094),
			Vector2(0.58,0.188),Vector2(1,0.214),Vector2(1,0.191),
			Vector2(0.77,0.17)],Color("#bedbc0"),14,false)
		roofs.rod(bowl+Vector3.UP*0.135,bowl+Vector3.UP*0.141,0.172,Color("#e49a4b"),14)
		for i in 2:
			var chop := bowl + Vector3(0.36+i*0.054,0.017,-side*0.27)
			fine.rod(chop,chop+Vector3(0,0,side*0.54),0.016,ROPE,5)
			var leaf := bowl + Vector3(0.025,0.14,0.045-i*0.09)
			fine.rod(leaf,leaf+Vector3(0.064,0.014,0.035),0.016,Color("#579647"))


func _buildings() -> void:
	# 汤铺留出临水的开间，门帘用双尾燕形裁口。
	var inn := Vector3(-51, LANDING, -54)
	for x in [-5, 5]:
		for z in [-3, 3]:
			var foot := inn + Vector3(x, 0, z)
			timber.rod(foot, foot + Vector3.UP * 4.85, 0.19, PINE)
			timber.rod(foot + Vector3.UP * 3.2, foot + Vector3(-x * 0.31, 4.6, 0), 0.15, PINE)
			_solid(foot + Vector3.UP * 2.35, Vector3(0.34, 4.7, 0.34))
		_lamp(inn + Vector3(x, 0.83, -3.22))
	_roof(inn + Vector3.UP * 4.56, 7, 4.7, 2.78, Color("#28736e"))
	_together(inn)
	for i in 9:
		var p := inn + Vector3(-4.95 + 1.1 * i, 4.43, -3.45)
		var a := p + Vector3(0.04, -1.25, 0.12)
		var b := p + Vector3(1.03, -1.25, 0.12)
		var mid := p + Vector3(0.55, -0.85, 0.07)
		var edge := p + Vector3.RIGHT * 1.06
		var dye := Color("#bb492d") if i % 3 != 1 else Color("#e29545")
		roofs.triangle(p, edge, mid, dye)
		roofs.triangle(p, mid, a, dye)
		roofs.triangle(mid, edge, b, dye)
		fine.rod(a, mid, 0.029, SALT)
		fine.rod(mid, b, 0.029, SALT)
	var hearth := inn + Vector3.LEFT * 2
	stone.rod(hearth, hearth + Vector3.UP * 0.63, 0.97, Color("#405e61"))
	lamps.rod(hearth + Vector3.UP * 0.61, hearth + Vector3.UP * 0.76, 0.71, Color("#ff7633"))
	metal.lathe(hearth + Vector3.UP * 0.74, hearth + Vector3.UP * 1.5,
		[Vector2(0, 0.45), Vector2(0.6, 0.86), Vector2(0.87, 0.78), Vector2(1, 0.87)], COPPER, 16)
	_lamp(hearth + Vector3(1.6, 0, 0), false, true)
	var axle := Vector3(-30, 3.3, -51)
	for side in [-1, 1]:
		var p: Vector3 = axle + Vector3.RIGHT * (side * 1.4)
		timber.rod(p, p + Vector3.DOWN * 1.8, 0.22, PINE)
		metal.rod(p, p + Vector3.RIGHT * (side * 0.2), 0.93, COPPER, 14)
		for i in 6:
			var a := TAU * i / 6
			timber.rod(p, p + Vector3(0, cos(a), sin(a)) * 1.47, 0.07, PINE)
	timber.rod(axle + Vector3.LEFT * 1.85, axle + Vector3.RIGHT * 1.85, 0.46, PINE)
	for i in (0 if _coarse else 20):
		var spool := axle + Vector3.RIGHT * (-1.22 + 0.122 * i)
		fine.rod(spool, spool + Vector3.RIGHT * 0.115, 0.58, ROPE, 12)
	var tower := Vector3(50, GALLERY, 0)
	_platform(tower, 12, 12)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8
		var foot := tower + Vector3(5.15 * cos(angle), 0, 5.15 * sin(angle))
		stone.lathe(foot - Vector3.UP * 32, foot, [Vector2(0, 1.49), Vector2(0.85, 0.57), Vector2(1, 1.14)], Color("#709288"))
		timber.rod(foot, foot + Vector3.UP * 10.1, 0.33, PINE)
		_solid(foot + Vector3.UP * 5, Vector3(0.55, 10, 0.55))
		_lamp(foot + Vector3.UP * 2.2, false, i == 5)
	_roof(tower + Vector3.UP * 9.7, 8.5, 8.5, 4.8, Color("#ecdcb7"))
	_roof(tower + Vector3.UP * 13.9, 4.9, 4.9, 3.7, Color("#f8e9c6"))
	metal.lathe(tower + Vector3.UP * 17.6, tower + Vector3.UP * 21,
		[Vector2(0, 0.2), Vector2(0.25, 0.55), Vector2(1, 0.04)], COPPER)
	metal.lathe(tower + Vector3.UP * 4.2, tower + Vector3.UP * 10.3,
		[Vector2(0, 2.34), Vector2(0.05, 2.4), Vector2(0.18, 1.86), Vector2(0.67, 1.47),
		Vector2(0.76, 1.53), Vector2(0.83, 1.2), Vector2(0.93, 0.3), Vector2(1, 0.26)], COPPER, 24)
	metal.rod(tower + Vector3.UP * 3.46, tower + Vector3.UP * 4.19, 0.24, COPPER)
