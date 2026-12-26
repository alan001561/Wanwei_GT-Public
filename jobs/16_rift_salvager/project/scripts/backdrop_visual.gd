extends Node2D

var scars: Array[Dictionary] = []

func remember(at: Vector2, skid: bool) -> void:
	scars.append({"at":at,"skid":skid,"angle":randf()*TAU})
	if scars.size()>48:
		scars.pop_front()
	queue_redraw()

func _ready() -> void:
	z_index = -3
	queue_redraw()

func _draw() -> void:
	for scar in scars:
		draw_set_transform(scar.at,scar.angle)
		if scar.skid:
			for y in [-8,8]:
				draw_line(Vector2(-26,y),Vector2(32,y),Color(.17,.59,.66,.24),3.0,true)
		else:
			draw_circle(Vector2.ZERO,23,Color(.02,.04,.07,.42),true,-1,true)
			for n in range(7):
				var ray := Vector2.from_angle(n*.86)
				draw_line(ray*6,ray*(18+n*2),Color(.14,.08,.06,.5),3.0,true)
	draw_set_transform(Vector2.ZERO)
	# 这些线、铆钉、湿痕和标线补足背景的近中远层次，避免默认几何体感。
	for i in range(-6, 7):
		var x := float(i) * 190.0
		draw_line(Vector2(x, 360), Vector2(x * 1.18, 820), Color(0.28, 0.49, 0.52, 0.12), 2.0)
	for j in range(5):
		var y := 420.0 + float(j) * 90.0
		draw_line(Vector2(-1180, y), Vector2(1180, y), Color(0.34, 0.52, 0.54, 0.12), 2.0)
	for prop in [
		Vector2(-730, -250), Vector2(-560, -140), Vector2(-380, 90), Vector2(540, -210),
		Vector2(720, -50), Vector2(810, 210), Vector2(-850, 260), Vector2(250, 240)
	]:
		_draw_equipment(prop)
	for i in range(24):
		var x := -980.0 + float((i * 173) % 1940)
		var y := 350.0 + float((i * 97) % 340)
		var size := 5.0 + float(i % 4) * 2.0
		draw_circle(Vector2(x, y), size, Color(0.46, 0.77, 0.79, 0.08))
	for i in range(8):
		var x := -1000.0 + i * 260.0
		draw_rect(Rect2(x, 330.0 + (i % 2) * 28.0, 110.0, 6.0), Color(0.85, 0.47, 0.19, 0.42))

func _draw_equipment(position: Vector2) -> void:
	var body := Rect2(position - Vector2(44, 28), Vector2(88, 56))
	draw_rect(body, Color(0.06, 0.12, 0.16, 0.95))
	draw_rect(Rect2(body.position + Vector2(6, 6), body.size - Vector2(12, 12)), Color(0.18, 0.29, 0.32, 0.84))
	draw_line(body.position + Vector2(8, 16), body.position + Vector2(78, 16), Color(0.46, 0.63, 0.65, 0.32), 2.0)
	draw_line(body.position + Vector2(8, 38), body.position + Vector2(78, 38), Color(0.46, 0.63, 0.65, 0.18), 2.0)
	for i in range(4):
		var bolt := body.position + Vector2(10 + i * 22, 8)
		draw_circle(bolt, 2.0, Color(0.8, 0.88, 0.83, 0.55))
	draw_rect(Rect2(position + Vector2(-30, -3), Vector2(60, 6)), Color(0.1, 0.55, 0.6, 0.42))
	draw_circle(position + Vector2(32, -16), 4.0, Color(1.0, 0.6, 0.24, 0.9))
	draw_circle(position + Vector2(32, -16), 12.0, Color(1.0, 0.45, 0.14, 0.08))

