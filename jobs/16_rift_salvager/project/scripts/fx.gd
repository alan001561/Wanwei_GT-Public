extends Node2D

var fx_type := "hit"
var life := 0.28
var max_life := 0.28
var color := Color(0.45, 0.92, 0.95)
var seed_angle := 0.0

func setup(kind: String, tint: Color, duration := 0.28) -> void:
	fx_type = kind
	color = tint
	life = duration
	max_life = duration
	seed_angle = randf() * TAU
	scale = Vector2.ONE * 0.7
	queue_redraw()

func _process(delta: float) -> void:
	life -= delta
	var progress: float = clampf(1.0 - life / max_life, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - progress, 3.0)
	scale = Vector2.ONE * lerp(0.72, 1.24, eased)
	modulate.a = 1.0 - progress
	rotation += delta * 1.2
	queue_redraw()
	if life <= 0.0:
		queue_free()

func _draw() -> void:
	var progress: float = clampf(1.0 - life / max_life, 0.0, 1.0)
	var alpha: float = 1.0 - progress
	if fx_type == "hit":
		draw_circle(Vector2.ZERO, 8.0 * (1.0 + progress), Color(color, 0.18 * alpha))
		for i in range(8):
			var angle := seed_angle + TAU * float(i) / 8.0
			var direction := Vector2.from_angle(angle)
			draw_line(direction * 3.0, direction * (16.0 + progress * 14.0), Color(color, 0.9 * alpha), 2.0)
	elif fx_type == "dash":
		draw_arc(Vector2.ZERO, 18.0 + progress * 38.0, 0.0, TAU, 48, Color(color, 0.85 * alpha), 3.0)
		draw_arc(Vector2.ZERO, 8.0 + progress * 18.0, 0.0, TAU, 36, Color(1, 0.72, 0.33, 0.65 * alpha), 2.0)
	elif fx_type == "death":
		draw_circle(Vector2.ZERO, 15.0 + progress * 28.0, Color(color, 0.16 * alpha))
		for i in range(12):
			var angle := seed_angle + TAU * float(i) / 12.0
			var direction := Vector2.from_angle(angle)
			draw_line(direction * (4.0 + progress * 6.0), direction * (18.0 + progress * 30.0), Color(color, 0.75 * alpha), 2.0)
	elif fx_type == "dust":
		for i in range(9):
			var angle := seed_angle + TAU * float(i) / 9.0
			var direction := Vector2.from_angle(angle)
			draw_circle(direction * (8.0 + progress * 18.0), 2.5 + 2.0 * alpha, Color(0.75, 0.86, 0.82, 0.22 * alpha))

