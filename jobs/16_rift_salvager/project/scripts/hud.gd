extends Control

const ICE := Color("#c9f9f7")
const TEAL := Color("#57e1d6")
const AMBER := Color("#ffc575")
const STEEL := Color("#91b6be")
const HULL := Color("#06141ee8")
const DANGER := Color("#ff8467")
const LEFT := Rect2(22, 18, 286, 104)
const RIGHT := Rect2(988, 18, 270, 82)

var game
var left_alpha := 1.0
var right_alpha := 1.0
var charge_pulse := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	var left := 1.0
	var right := 1.0
	if not game.run_ended:
		for enemy in get_tree().get_nodes_in_group("hostiles"):
			var point: Vector2 = enemy.get_global_transform_with_canvas().origin
			if LEFT.grow(26.0).has_point(point):
				left = 0.22
			if RIGHT.grow(26.0).has_point(point):
				right = 0.22
	left_alpha = move_toward(left_alpha, left, delta * 9.0)
	right_alpha = move_toward(right_alpha, right, delta * 9.0)
	charge_pulse = maxf(0.0, charge_pulse - delta * 3.5)
	queue_redraw()

func _text(at: Vector2, value: String, tint: Color, px := 16, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_default_font(), at, value, align, width, px, tint)

func _plate(rect: Rect2, accent: Color, alpha := 1.0) -> void:
	var a := rect.position
	var b := rect.end
	var points := PackedVector2Array([a, Vector2(b.x, a.y), b - Vector2(0, 10), b - Vector2(10, 0), Vector2(a.x, b.y)])
	draw_colored_polygon(points, Color(HULL, HULL.a * alpha))
	points.append(a)
	draw_polyline(points, Color(accent, 0.24 * alpha), 1.0, true)
	draw_line(a, a + Vector2(44, 0), Color(accent, alpha), 3.0)

func _meter(y: int, label: String, value: int, maximum: int, tint: Color) -> void:
	var bright := Color(tint, left_alpha)
	_text(Vector2(38, y), label, Color(ICE, left_alpha), 15)
	var fill := clampf(float(value) / maximum, 0.0, 1.0) * 10.0
	for index in range(10):
		var segment := Rect2(82 + index * 12, y - 10, 10, 8)
		draw_rect(segment, Color(STEEL, 0.23 * left_alpha))
		segment.size.x *= clampf(fill - index, 0.0, 1.0)
		draw_rect(segment, bright)
	_text(Vector2(204, y), "%d / %d" % [value, maximum], bright, 15, 86, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	if not is_instance_valid(game.player):
		return
	var unit = game.player
	var critical: bool = unit.health <= unit.max_health * 0.3
	var accent := DANGER if critical else TEAL
	_plate(LEFT, accent, left_alpha)
	_text(Vector2(38, 48), "荒潮禁区", Color(ICE, left_alpha), 20)
	_text(Vector2(143, 46), "RIFT  /  SALVAGER", Color(STEEL, left_alpha), 14)
	_meter(79, "装甲", unit.health, unit.max_health, accent)
	_meter(106, "能量", unit.energy, game.REQUIRED_ENERGY, AMBER.lerp(Color.WHITE, charge_pulse))
	_plate(RIGHT, AMBER, right_alpha)
	_text(Vector2(1004, 48), "波次  %02d / 03" % game.wave, Color(ICE, right_alpha), 18)
	_text(Vector2(1140, 48), "敌方  %02d" % game.enemies_alive, Color(STEEL, right_alpha), 16, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var task: String = game.objective
	if game.extraction_active and not game.run_ended and game._in_well() and unit.energy >= game.REQUIRED_ENERGY:
		task = "已抵达撤离井   ·   按 E 确认"
	_text(Vector2(1004, 80), task, Color(AMBER, right_alpha), 16)
	if game.run_ended:
		var result := TEAL if game.extraction_ring.complete else DANGER
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.38))
		_plate(Rect2(362, 90, 556, 172), result)
		_text(Vector2(362, 144), "撤离成功" if game.extraction_ring.complete else "回收失败", result, 32, 556, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(362, 233), "[ R ]   重新出击", ICE, 18, 556, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if game.hud_banner.modulate.a > 0.0:
		_plate(Rect2(443, 21, 394, 44), TEAL, game.hud_banner.modulate.a * 0.85)
	_plate(Rect2(22, 655, 525, 45), TEAL, 0.84)
	_text(Vector2(38, 683), "WASD   移动       左键   瞄准射击       SPACE   冲刺       E   撤离", ICE, 15)
	var ready_ratio := 1.0 - clampf(unit.dash_cooldown / unit.DASH_COOLDOWN, 0.0, 1.0)
	draw_rect(Rect2(304, 691, 114 * ready_ratio, 2), TEAL if ready_ratio >= 1.0 else AMBER)
	_plate(Rect2(953, 655, 305, 45), STEEL, 0.84)
	_text(Vector2(969, 683), "F1  环境       F2  音乐       F3  动作", STEEL, 15)
	if game.extraction_active and not game._in_well():
		var origin: Vector2 = unit.get_global_transform_with_canvas().origin
		var direction: Vector2 = unit.position.direction_to(game.extraction_position)
		draw_set_transform(origin, direction.angle())
		for i in range(2):
			var x := 45.0 + 12.0 * i + sin(game.elapsed * 5.0) * 3.0
			draw_polyline(PackedVector2Array([Vector2(x, -8), Vector2(x + 7, 0), Vector2(x, 8)]), AMBER, 3.0, true)
		draw_set_transform(Vector2.ZERO)
