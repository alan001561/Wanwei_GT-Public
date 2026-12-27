extends Area2D

var direction := Vector2.RIGHT
var speed := 920.0
var damage := 22
var life := 0.8
var owner_node: Node

func setup(start_position: Vector2, shot_direction: Vector2, shot_damage: int, source: Node) -> void:
	global_position = start_position
	direction = shot_direction.normalized()
	damage = shot_damage
	owner_node = source
	rotation = direction.angle()

func _ready() -> void:
	add_to_group("combat")
	z_index = 8
	collision_layer = 4
	collision_mask = 8
	monitoring = true
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7.0
	collider.shape = shape
	add_child(collider)
	body_entered.connect(_on_body_entered)

func _draw() -> void:
	draw_line(Vector2(-31, 0), Vector2.ZERO, Color("#46dbfa50"), 5.0, true)
	draw_line(Vector2(-17, 0), Vector2(3, 0), Color("#a0f8fa"), 2.0, true)
	draw_circle(Vector2.ZERO, 7.0, Color("#63ffff44"), true, -1, true)
	draw_circle(Vector2.ZERO, 3.0, Color("#fcffff"), true, -1, true)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	life -= delta
	modulate.a = clampf(life / 0.2, 0.0, 1.0)
	if life <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body == owner_node or is_queued_for_deletion() or get_parent().run_ended:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
		var root := get_tree().current_scene
		if is_instance_valid(root) and root.has_method("spawn_fx"):
			root.spawn_fx(global_position, "hit", Color(0.55, 0.95, 1.0))
		if is_instance_valid(root) and root.has_method("screen_shake"):
			root.screen_shake(3.0)
		queue_free()

