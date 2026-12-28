extends RefCounted

## 每区每档合为一个表面。正面朝 +Z（回港视线），背脊压低，留出负形。
## UV.x 是窗火，UV.y 是釉面/冰面反光；灯火只存在于远景材质里。
const TEAL := Color("#30646a")
const JADE := Color("#66977c")
const CLIFF := Color("#456675")
const SAND := Color("#d6cd9d")
const ICE := Color("#acdadd")
const AMBER := Color("#ffb354")
const ROOF := Color("#285267")
const FIRED := Color("#a95036")

var _surface := SurfaceTool.new()
var _span: Vector3
var _fine: bool


func build(biome: String, span: Vector3, fine: bool) -> ArrayMesh:
	_span = span
	_fine = fine
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match biome:
		"harbor":
			_crag(-0.17, -0.10, 0.34, 0.30, 0.94, TEAL, JADE, -0.07)
			_crag(0.20, -0.04, 0.27, 0.34, 0.49, CLIFF, JADE)
			_tower(0.19, 0.49, -0.04, 0.66)
			_village(0.0, 0.27, 0.34)
		"celadon":
			_crag(0.0, -0.02, 0.52, 0.41, 0.18, TEAL, SAND)
			for i in 5:
				_crag(-0.35 + 0.161*i, -0.08, 0.145, 0.22, [0.27, 0.61, 0.88, 0.38, 0.55][i],
					TEAL, JADE.lightened(0.05*i), 0.023)
			_village(-0.12, 0.21, 0.26)
		"bamboo":
			for i in 6:
				_crag(-0.40 + i*0.15, -0.15 + sin(i)*0.09, 0.11, 0.16,
					[0.35, 0.78, 0.61, 1.05, 0.48, 0.69][i], TEAL, JADE, 0.038)
			_terraces(-0.1, 0.15, 0.4, false)
		"ice":
			_crag(-0.28, -0.02, 0.24, 0.42, 0.97, CLIFF, ICE, 0.06)
			_crag(0.25, -0.09, 0.26, 0.37, 0.76, CLIFF, ICE, -0.04)
			_crag(0.0, -0.30, 0.22, 0.14, 0.40, CLIFF, ICE)
			for i in (7 if fine else 3):
				var x := -0.22 + 0.12*i / (6.0 if fine else 2.0)
				_loft(x, 0.12, 0.03, 0.80 - 0.08*sin(i), 0.018, 0.062, 0.46,
					TEAL.lerp(ICE, 0.42), ICE, Vector2(0, 0.76), 0.018)
		"volcanic":
			# 两片偏斜釉壁围出缺口，内沿窑火低于峰线。
			_crag(0.0, 0.0, 0.50, 0.46, 0.44, CLIFF, Color("#784644"))
			_crag(-0.267, -0.05, 0.239, 0.31, 1.02, Color("#453944"), FIRED, 0.051)
			_crag(0.261, -0.04, 0.218, 0.32, 0.81, Color("#50353f"), FIRED, -0.057)
			_loft(0.0, -0.05, 0.23, 0.46, 0.16, 0.19, 0.85, FIRED, AMBER, Vector2(0.32, 0))
			_village(0.10, 0.31, 0.24)
		"sea_cliff":
			_arch()
			_tower(0.33, 0.75, 0.0, 0.62)
		"abyss":
			for side in [-1.0, 1.0]:
				_crag(0.26*side, -0.05, 0.21, 0.34, 0.65 + side*0.20, ROOF, CLIFF)
				for i in (5 if fine else 2):
					_loft((0.10 + 0.052*i)*side, 0.14, -0.04, 0.50 + 0.17*cos(i + side),
						0.048, 0.064, 0.05, TEAL, ICE, Vector2(0, 0.95), 0.045*side)
		"lagoon":
			for i in 4:
				var x := -0.36 + i*0.23
				_crag(x, -0.14, 0.158, 0.23, 0.19, TEAL, JADE)
				_loft(x, -0.14, 0.08, 0.62, 0.05, 0.09, 0.35, TEAL, CLIFF)
				_loft(x, -0.14, 0.48, 0.71 + 0.18*sin(2*i), 0.135, 0.16, 0.47, TEAL, JADE)
			_village(0.0, 0.17, 0.40)
		"salt_basin":
			_crag(0.17, -0.19, 0.34, 0.26, 0.72, CLIFF, JADE)
			_terraces(-0.08, 0.09, 0.43, true)
			_windmill()
			_village(-0.02, 0.36, 0.23)
	# 只合并完全相同的属性；崖壁转角、木构檐线仍保留硬法线。
	_surface.index()
	return _surface.commit()


func _crag(x: float, z: float, rx: float, rz: float, h: float, base: Color,
		crown: Color, lean := 0.0) -> void:
	_loft(x, z, -0.055, h*0.69, rx, rz, 0.61, base.darkened(0.3), base, Vector2.ZERO, lean)
	_loft(x + lean, z, h*0.61, h, rx*0.69, rz*0.69, 0.39, base, crown, Vector2.ZERO, lean*0.44)


func _loft(x: float, z: float, bottom: float, top: float, rx: float, rz: float,
		taper: float, base: Color, crown: Color, finish := Vector2.ZERO, lean := 0.0,
		windows := false) -> void:
	var count := 10 if _fine else 6
	var center := Vector3(x + lean, top, z)
	var prev_low: Vector3
	var prev_high: Vector3
	for i in range(count + 1):
		var angle := TAU * (i % count) / count
		var edge := Vector3(cos(angle)*rx, 0, sin(angle)*rz)
		if finish == Vector2.ZERO:
			edge *= 1.0 + 0.105*sin(3.0*angle + x*31.0) + 0.055*cos(5.0*angle + z*18.0)
		var low := Vector3(x, bottom, z) + edge
		var high := center + edge*taper
		if i > 0:
			if windows:
				_window_panel(prev_low, prev_high, high, low, base, crown)
			else:
				_tri(prev_low, prev_high, high, base, crown, crown, finish)
				_tri(prev_low, high, low, base, crown, base, finish)
			_tri(prev_high, center, high, crown, crown.lightened(0.08), crown, finish)
		prev_low = low
		prev_high = high


func _window_panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, base: Color, top: Color) -> void:
	# UV.x 在 [-2,-1] 标识房壁高度，UV.y 为开间宽度。与墙面共用深度，不套发光壳。
	_surface.set_normal(((b - a)*_span).cross((c - a)*_span).normalized())
	for corner in [0, 2, 1, 0, 3, 2]:
		var upper: bool = corner == 1 or corner == 2
		_surface.set_color(top if upper else base)
		_surface.set_uv(Vector2(-2 if upper else -1, 1 if corner >= 2 else 0))
		_surface.add_vertex([a, b, c, d][corner]*_span)


func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, finish: Vector2) -> void:
	var normal := ((b - a)*_span).cross((c - a)*_span).normalized()
	_surface.set_normal(normal)
	_surface.set_uv(finish)
	_surface.set_color(ca)
	_surface.add_vertex(a*_span)
	_surface.set_color(cc)
	_surface.add_vertex(c*_span)
	_surface.set_color(cb)
	_surface.add_vertex(b*_span)


func _arch() -> void:
	# 贯穿的弧券，不在洞口背后再铺山体。两座崖脚各自入水。
	_crag(-0.366, 0.0, 0.156, 0.33, 0.80, CLIFF, JADE, 0.035)
	_crag(0.366, 0.0, 0.156, 0.31, 0.75, CLIFF, JADE, -0.035)
	var steps := 18 if _fine else 8
	var last: Array[Vector3] = []
	for i in range(steps + 1):
		var a := PI*i/steps
		var foot := Vector3(cos(a)*0.239, 0.03 + sin(a)*0.59, 0.0)
		var rim := Vector3(cos(a)*0.357, 0.05 + sin(a)*0.91 + 0.046*sin(a*5.0), 0.0)
		var depth := Vector3(0, 0, 0.147 + cos(a*4.0)*0.023)
		var ring: Array[Vector3] = [foot + depth, rim + depth, rim - depth, foot - depth]
		if i > 0:
			var hues := [ROOF, JADE, TEAL, CLIFF]
			for j in 4:
				var k := (j + 1) % 4
				_tri(last[j], last[k], ring[k], hues[j], hues[k], hues[k], Vector2.ZERO)
				_tri(last[j], ring[k], ring[j], hues[j], hues[k], hues[j], Vector2.ZERO)
		last = ring


func _tower(x: float, y: float, z: float, h: float) -> void:
	_loft(x, z, y - 0.12, y + 0.66*h, 0.047, 0.067, 0.57, CLIFF, SAND)
	_loft(x, z, y + 0.66*h, y + 0.79*h, 0.031, 0.045, 0.94, AMBER, SAND, Vector2(1, 0))
	for step in [0.51, 0.78]:
		_loft(x, z, y + step*h, y + (step + 0.13)*h, 0.058, 0.083, 0.37, ROOF, TEAL)
	_loft(x, z, y + 0.87*h, y + 1.19*h, 0.017, 0.022, 0.07, FIRED, AMBER)


func _village(x: float, z: float, spread: float) -> void:
	var count := 11 if _fine else 5
	for i in count:
		var u := float(i)/(count - 1)*2.0 - 1.0
		var px := x + u*spread
		var pz := z - 0.072*u*u
		var h := 0.098 + 0.058*(0.5 + 0.5*cos(i*7.1))
		_loft(px, pz, -0.025, h, 0.038, 0.045, 0.88, CLIFF, SAND, Vector2.ZERO, 0.0, true)
		_loft(px, pz, h, h*1.53, 0.052, 0.078, 0.16, ROOF, TEAL if i % 3 else FIRED)


func _terraces(x: float, z: float, size: float, salt: bool) -> void:
	var count := 6 if _fine else 4
	for i in count:
		var t := float(i)/count
		var r := size*(1.0 - 0.74*t)
		var y := t*0.51
		var top := y + 0.51/count
		var lip := Color("#e4ba9d") if salt else Color("#a1b868")
		_loft(x + t*0.1, z - t*0.14, y - 0.014, top, r, r*0.72, 0.98, TEAL, lip)
		if salt:
			_loft(x + t*0.1, z - t*0.14, top, top + 0.007, r*0.924, r*0.66, 0.99,
				lip, Color("#ffe3ce"), Vector2(0, 1))


func _windmill() -> void:
	var hub := Vector3(0.17, 0.90, -0.135)
	_loft(0.17, -0.19, 0.60, 0.92, 0.036, 0.05, 0.61, CLIFF, SAND)
	_loft(0.17, -0.19, 0.92, 1.01, 0.047, 0.06, 0.12, FIRED, ROOF)
	for i in 4:
		var a := i*PI*0.5 + 0.58
		var tip := hub + Vector3(cos(a)*0.062, sin(a)*0.33, 0)
		var edge := Vector3(-sin(a)*0.014, cos(a)*0.075, 0)
		_tri(hub, tip, tip + edge, FIRED, SAND, SAND, Vector2.ZERO)
