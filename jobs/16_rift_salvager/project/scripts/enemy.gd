extends CharacterBody2D

signal defeated(position: Vector2, elite: bool)

var target: Node2D
var elite := false
var health := 56
var speed := 126.0
var attack_cooldown := 0.0
var orbit_sign := 1.0
var sprite: Sprite2D

func setup(target_node: Node2D, variant: String, wave: int) -> void:
	target = target_node
	elite = variant == "elite"
	health = (112 if elite else 48) + wave * (12 if elite else 5)
	speed = (86.0 if elite else 142.0) + wave * 7.0
	orbit_sign = -1.0 if randf() > 0.5 else 1.0

func _ready() -> void:
	add_to_group("combat")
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
	sprite.scale = Vector2(0.68, 0.68) if elite else Vector2(0.62, 0.62)
	add_child(sprite)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	attack_cooldown = max(0.0, attack_cooldown - delta)
	var to_player := target.global_position - global_position
	var distance := to_player.length()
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
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("hit_stop"):
		root.hit_stop(4 if health<=0 else 2)
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(global_position, "hit", Color(1.0, 0.64, 0.28) if elite else Color(0.52, 0.95, 1.0))
	if is_instance_valid(root) and root.has_method("screen_shake"):
		root.screen_shake(2.4 if elite else 1.4)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color(1.0, 0.5, 0.28), 0.045)
	tween.tween_property(self, "modulate", Color.WHITE, 0.12)
	if health <= 0:
		defeated.emit(global_position, elite)
		queue_free()

