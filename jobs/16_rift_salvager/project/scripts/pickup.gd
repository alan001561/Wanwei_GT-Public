extends Area2D

signal collected(kind: String, amount: int)

var kind := "energy"
var amount := 10
var phase := 0.0
var sprite: Sprite2D
var magnet: Node2D

func recall(target: Node2D) -> void:
	magnet=target

func setup(pickup_kind: String, pickup_amount: int) -> void:
	kind = pickup_kind
	amount = pickup_amount

func _ready() -> void:
	add_to_group("combat")
	if kind=="energy":
		add_to_group("cores")
	z_index = 5
	collision_layer = 16
	collision_mask = 1
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 18.0
	collider.shape = shape
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/generated/core.svg")
	sprite.scale = Vector2(0.55, 0.55) if kind == "energy" else Vector2(0.72, 0.72)
	sprite.modulate = Color(0.3, 1.0, 0.82) if kind == "energy" else Color(1.0, 0.55, 0.3)
	add_child(sprite)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if is_instance_valid(magnet):
		global_position=global_position.lerp(magnet.global_position,1.0-exp(-delta*4.0))
	phase += delta
	sprite.rotation += delta * 1.5
	var pulse := 1.0 + sin(phase * 4.0) * 0.08
	sprite.scale = Vector2.ONE * pulse * (0.55 if kind == "energy" else 0.72)

func _on_body_entered(body: Node) -> void:
	if is_queued_for_deletion() or not is_instance_valid(body) or not body.has_method("add_energy") or body.dead:
		return
	if kind == "energy":
		body.add_energy(amount)
	else:
		body.repair(amount)
	collected.emit(kind, amount)
	queue_free()

