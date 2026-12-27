extends Node2D

const UNITS := [
	Vector2(-730, -250), Vector2(-560, -140), Vector2(-380, 90), Vector2(540, -210),
	Vector2(720, -50), Vector2(810, 210), Vector2(-850, 260), Vector2(250, 240)
]
const LAGOONS := [Vector2(-470, 530), Vector2(22, 338), Vector2(654, 576), Vector2(-660, -85)]
const EDGE := Color("#81c3ce33")

var scars: Array[Dictionary] = []
var water := Node2D.new()
var phase := 0.0
var marks := Node2D.new()

func remember(at: Vector2, skid: bool, angle: float) -> void:
	scars.append({"at":at,"skid":skid,"angle":angle})
	if scars.size()>48:
		scars.pop_front()
	marks.queue_redraw()

func _ready() -> void:
	z_index = -3
	add_child(water)
	water.draw.connect(_ripples)
	add_child(marks)
	marks.draw.connect(_scars)
	queue_redraw()

func _process(delta: float) -> void:
	var previous := floori(phase * 24.0)
	phase += delta
	if previous != floori(phase * 24.0):
		water.queue_redraw()

func _ripples() -> void:
	for pool in LAGOONS:
		water.draw_set_transform(pool, 0.0, Vector2(1.0, 0.19))
		for i in range(3):
			var t := fmod(phase * 0.53 + i * 0.33 + absf(pool.x * 0.013), 1.0)
			var center := Vector2((i - 1) * 110.0, i * 25.0 - 20.0)
			water.draw_arc(center, 8.0 + t * 56.0, 0.1, 5.7, 32, Color(0.44, 0.78, 0.87, 0.25 * (1.0 - t)), 2.0, true)
	water.draw_set_transform(Vector2.ZERO)
	for prop in UNITS:
		var strength := 0.72 + 0.28 * sin(phase * 3.0 + prop.x)
		for i in range(8):
			var center: Vector2 = prop + Vector2(32.0 + 3.0 * sin(phase * 1.8 + i * 1.9), 33 + i * 5)
			var span := Vector2(3.0 + 5.0 * absf(cos(phase + i * 2.3)), 0)
			water.draw_line(center - span, center + span, Color(1.0, 0.55, 0.19, strength * (8 - i) * 0.04), 1.6, true)

func _scars() -> void:
	for scar in scars:
		marks.draw_set_transform(scar.at,scar.angle)
		if scar.skid:
			for y in [-8,8]:
				marks.draw_line(Vector2(-10,y),Vector2(88,y),Color(.17,.59,.66,.24),3.0,true)
				marks.draw_line(Vector2(10,y+1),Vector2(57,y+1),Color(.7,.95,1,.21),1.0,true)
		else:
			marks.draw_circle(Vector2.ZERO,23,Color(.02,.04,.07,.42),true,-1,true)
			for n in range(7):
				var ray := Vector2.from_angle(n*.86)
				marks.draw_line(ray*6,ray*(18+n*2),Color(.14,.08,.06,.5),3.0,true)
	marks.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	_draw_deck()
	# 这些线、铆钉、湿痕和标线补足背景的近中远层次，避免默认几何体感。
	for i in range(-6, 7):
		var x := float(i) * 190.0
		draw_line(Vector2(x, 360), Vector2(x * 1.18, 820), Color(0.28, 0.49, 0.52, 0.12), 2.0)
	for j in range(5):
		var y := 420.0 + float(j) * 90.0
		draw_line(Vector2(-1180, y), Vector2(1180, y), Color(0.34, 0.52, 0.54, 0.12), 2.0)
	for prop in UNITS:
		_draw_equipment(prop)
	for i in range(24):
		var x := -980.0 + float((i * 173) % 1940)
		var y := 350.0 + float((i * 97) % 340)
		var size := 5.0 + float(i % 4) * 2.0
		draw_circle(Vector2(x, y), size, Color(0.46, 0.77, 0.79, 0.08))
	for i in range(8):
		var x := -1000.0 + i * 260.0
		for stripe in range(7):
			var at := Vector2(x + 15 * stripe, 330.0 + (i % 2) * 28.0)
			draw_line(at, at + Vector2(-7, 10), Color(0.95, 0.61, 0.22, 0.38), 6.0, true)

func _draw_deck() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8642
	for row in range(-3, 4):
		for column in range(-6, 6):
			var p := Vector2(column * 210 + (row % 2) * 40, row * 178 - 30)
			var panel := Rect2(p, Vector2(207, 175))
			draw_rect(panel, Color(0.03, 0.09, 0.13, rng.randf_range(0.07, 0.30)))
			draw_rect(panel, Color("#020d1459"), false, 2.0)
			draw_line(p, p + Vector2(207, 0), Color("#89bec623"), 1.0)
			for corner in [Vector2(8, 8), Vector2(198, 8), Vector2(8, 166), Vector2(198, 166)]:
				draw_circle(p + corner, 2.7, Color("#03121896"))
				draw_circle(p + corner - Vector2(0.4, 0.7), 1.4, EDGE)
			for i in range(6):
				var scratch := p + Vector2(rng.randf_range(8, 148), rng.randf_range(18, 150))
				draw_line(scratch, scratch + Vector2(rng.randf_range(6, 44), -3), Color("#9cc2c917"), 1.0, true)
	for side in [-1, 1]:
		draw_set_transform(Vector2(side * 424, 0), 0.0, Vector2(side, 1))
		for rail in [0, 16]:
			draw_rect(Rect2(rail - 3, -500, 6, 1060), Color("#030d16a6"))
			draw_rect(Rect2(rail - 2, -500, 1.5, 1060), EDGE)
		for i in range(-4, 5):
			var y := i * 118.0
			draw_rect(Rect2(3, y, 10, 55), Color("#1d5b658c"))
			draw_rect(Rect2(6, y + 2, 4, 38), Color("#6bd5cc91"))
			draw_line(Vector2(38, y + 35), Vector2(96, y + 35), EDGE, 2.0)
	draw_set_transform(Vector2.ZERO)
	for r in [128, 138, 227]:
		draw_arc(Vector2(0, -22), r, 0.0, TAU, 120, EDGE, 1.5, true)
	for n in range(64):
		var normal := Vector2.from_angle(TAU * n / 64.0)
		draw_line(Vector2(0, -22) + normal * 220, Vector2(0, -22) + normal * (202 if n % 4 == 0 else 214), EDGE, 2.0, true)
	draw_rect(Rect2(-1050, -530, 2100, 1120), Color("#04111c"), false, 22.0)
	draw_rect(Rect2(-1040, -520, 2080, 1100), Color("#cb85465c"), false, 3.0)
	for x in range(-1020, 1021, 85):
		for y in [-530, 590]:
			draw_rect(Rect2(x - 22, y - 2, 44, 4), Color("#e8a04d9b"))

func _draw_equipment(position: Vector2) -> void:
	var body := Rect2(position - Vector2(44, 28), Vector2(88, 56))
	draw_rect(Rect2(body.position + Vector2(6, 9), body.size), Color("#020b1080"))
	draw_rect(body, Color(0.06, 0.12, 0.16, 0.95))
	draw_rect(body, Color("#64949a7a"), false, 1.5)
	draw_rect(Rect2(body.position + Vector2(6, 6), body.size - Vector2(12, 12)), Color(0.18, 0.29, 0.32, 0.84))
	draw_line(body.position + Vector2(8, 16), body.position + Vector2(78, 16), Color(0.46, 0.63, 0.65, 0.32), 2.0)
	draw_line(body.position + Vector2(8, 38), body.position + Vector2(78, 38), Color(0.46, 0.63, 0.65, 0.18), 2.0)
	for i in range(4):
		var bolt := body.position + Vector2(10 + i * 22, 8)
		draw_circle(bolt, 2.0, Color(0.8, 0.88, 0.83, 0.55))
	draw_rect(Rect2(position + Vector2(-30, -3), Vector2(60, 6)), Color(0.1, 0.55, 0.6, 0.42))
	for i in range(9):
		draw_rect(Rect2(position + Vector2(-28 + 6 * i, 10), Vector2(3, 9)), Color("#061720a1"))
	draw_circle(position + Vector2(32, -16), 4.0, Color(1.0, 0.6, 0.24, 0.9))
	draw_circle(position + Vector2(32, -16), 12.0, Color(1.0, 0.45, 0.14, 0.08))

