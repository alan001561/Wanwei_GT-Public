extends Node2D

var active := false
var complete := false
var phase := 0.0
var radius := 92.0

func _process(delta: float) -> void:
	phase += delta
	queue_redraw()

func _draw() -> void:
	var base_color := Color(0.3, 0.95, 0.95, 0.65) if active else Color(0.3, 0.55, 0.6, 0.2)
	if complete:
		base_color = Color(0.5, 1.0, 0.55, 0.86)
	draw_circle(Vector2.ZERO, radius, Color("#08141f92"), true, -1, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, base_color, 2.0, true)
	for i in range(12):
		var start := i * TAU / 12.0
		draw_arc(Vector2.ZERO, radius - 6.0, start, start + 0.39, 8, Color(base_color, 0.85 if active else 0.18), 5.0, true)
	if active:
		var cycle := fmod(phase, 1.2) / 1.2
		draw_arc(Vector2.ZERO, radius * (0.5 + 0.5 * cycle), 0.0, TAU, 64, Color(base_color, 0.7 * (1.0 - cycle)), 4.0, true)
	var pulse := 1.0 + sin(phase * 3.0) * 0.08
	draw_circle(Vector2.ZERO, 76.0 * pulse, Color(base_color, 0.07))
	draw_arc(Vector2.ZERO, 62.0 * pulse, 0.0, TAU, 64, base_color, 3.0)
	draw_arc(Vector2.ZERO, 38.0, 0.0, TAU, 48, Color(1.0, 0.63, 0.3, base_color.a * 0.85), 2.0)
	for i in range(8):
		var angle := phase * 0.3 + TAU * float(i) / 8.0
		var direction := Vector2.from_angle(angle)
		draw_line(direction * 44.0, direction * 58.0, Color(base_color, 0.75), 2.0)
	for i in range(6):
		var angle := phase * 0.5 + TAU * float(i) / 6.0
		var direction := Vector2.from_angle(angle)
		draw_circle(direction * (26.0 + sin(phase * 2.0 + i) * 4.0), 2.6, Color(1.0, 0.74, 0.36, 0.8))
