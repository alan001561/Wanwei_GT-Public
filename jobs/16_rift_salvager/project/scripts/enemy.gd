extends CharacterBody2D

signal defeated(position: Vector2, elite: bool)

var target: Node2D
var elite := false
var health := 56
var max_health := 56
var threat := false
var speed := 126.0
var attack_cooldown := 0.0
var orbit_sign := 1.0
var sprite: Sprite2D

func setup(target_node: Node2D, variant: String, wave: int) -> void:
	target = target_node
	elite = variant == "elite"
	health = (112 if elite else 48) + wave * (12 if elite else 5)
	max_health = health
	speed = (86.0 if elite else 142.0) + wave * 7.0
	orbit_sign = -1.0 if randf() > 0.5 else 1.0

func _ready() -> void:
	add_to_group("combat")
	add_to_group("hostiles")
	z_index = 7
	collision_layer = 8
	collision_mask = 1
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 24.0 if elite else 19.0
	collider.shape = shape
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/generated/harvester.svg" if elite else "res://assets/generated/sentinel.svg")
	sprite.rotation = PI * 0.5
	sprite.scale = Vector2(0.68, 0.68) if elite else Vector2(0.62, 0.62)
	add_child(sprite)

func _draw() -> void:
	var radius := 36.0 if elite else 27.0
	if elite or health < max_health:
		var portion := clampf(float(health) / max_health, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color("#07101bcc"), 4.0, true)
		draw_arc(Vector2.ZERO, radius, PI, PI + TAU * portion, 48, Color("#ffba63") if elite else Color("#ff875d"), 2.0, true)
	if threat:
		draw_arc(Vector2.ZERO, radius + 4, -0.66, 0.66, 16, Color("#ff7651"), 4.0, true)
		draw_polyline(PackedVector2Array([Vector2(radius + 8, -6), Vector2(radius + 14, 0), Vector2(radius + 8, 6)]), Color("#ffbd71"), 2.0, true)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	attack_cooldown = max(0.0, attack_cooldown - delta)
	var to_player := target.global_position - global_position
	var distance := to_player.length()
	var warning := distance < (143.0 if elite else 112.0) and attack_cooldown < 0.24
	if warning != threat:
		threat = warning
		queue_redraw()
	var direction := to_player.normalized()
	if distance > (79.0 if elite else 61.0):
		velocity = velocity.move_toward(direction * speed, 820.0 * delta)
	else:
		var tangent := Vector2(-direction.y, direction.x) * orbit_sign
		velocity = velocity.move_toward((tangent * speed * 0.75), 650.0 * delta)
	move_and_slide()
	rotation = lerp_angle(rotation, direction.angle(), delta * 4.0)
	if distance < (86.0 if elite else 68.0) and attack_cooldown <= 0.0:
		attack_cooldown = 0.95 if elite else 0.72
		if target.has_method("take_damage"):
			target.take_damage(12 if elite else 7)
		var root := get_tree().current_scene
		if is_instance_valid(root) and root.has_method("spawn_fx"):
			root.spawn_fx(global_position, "hit", Color(1.0, 0.42, 0.25))
		if is_instance_valid(root) and root.has_method("play_sfx"):
			root.play_sfx(125.0 if elite else 160.0, 0.09, 0.1)

func take_damage(amount: int) -> void:
	if health<=0 or is_queued_for_deletion():
		return
	health -= amount
	queue_redraw()
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("hit_stop"):
		root.hit_stop(4 if health<=0 else 2)
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(global_position, "hit", Color(1.0, 0.64, 0.28) if elite else Color(0.52, 0.95, 1.0))
	if is_instance_valid(root) and root.has_method("screen_shake"):
		root.screen_shake(2.4 if elite else 1.4)
	if health > 0:
		root.play_sfx(380.0 if elite else 680.0, 0.06, 0.08)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color(1.0, 0.5, 0.28), 0.045)
	tween.tween_property(self, "modulate", Color.WHITE, 0.12)
	if health <= 0:
		defeated.emit(global_position, elite)
		queue_free()

