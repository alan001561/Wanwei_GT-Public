extends CharacterBody2D

const DASH_COOLDOWN := 1.15

signal shot_fired(origin: Vector2, direction: Vector2, damage: int)
signal dash_triggered(position: Vector2)
signal took_damage(amount: int)
signal energy_changed(value: int)
signal player_died

var max_health := 100
var health := 100
var energy := 0
var speed := 300.0
var acceleration := 1850.0
var friction := 1500.0
var weapon_damage := 24
var fire_cooldown := 0.0
var dash_cooldown := 0.0
var dash_queued := false
var fire_queued := false
var aim_pixel := Vector2.ZERO
var pointer_seen := false
var invulnerable := 0.0
var dead := false
var aim_direction := Vector2.RIGHT
var sprite: Sprite2D

func _ready() -> void:
	add_to_group("combat")
	z_index = 10
	collision_layer = 1
	collision_mask = 8
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 20.0
	collider.shape = shape
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/generated/player_drone.svg")
	sprite.scale = Vector2(0.72, 0.72)
	sprite.rotation = PI * 0.5
	add_child(sprite)
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([Vector2(-25, 10), Vector2(0, 19), Vector2(25, 10), Vector2(0, 4)])
	shadow.color = Color(0.0, 0.0, 0.0, 0.28)
	shadow.z_index = -1
	add_child(shadow)

func _draw() -> void:
	draw_circle(Vector2.ZERO, 34.0, Color("#49dfea1a"), true, -1, true)
	for side in [-1, 1]:
		draw_arc(Vector2.ZERO, 32.0, side * 1.76 - 0.58, side * 1.76 + 0.58, 22, Color("#89f6edb8"), 1.5, true)
	draw_line(Vector2(35, 0), Vector2(48, 0), Color("#fff3bd"), 2.0, true)

func _input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventMouse:
		aim_pixel = event.position
		pointer_seen = true
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			fire_queued = true
	elif event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
		dash_queued = dash_cooldown <= 0.10

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dash_queued = false
		fire_queued = false

func _physics_process(delta: float) -> void:
	if dead:
		return
	fire_cooldown = max(0.0, fire_cooldown - delta)
	dash_cooldown = max(0.0, dash_cooldown - delta)
	invulnerable = max(0.0, invulnerable - delta)
	var move_input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		move_input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		move_input.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		move_input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		move_input.y += 1.0
	move_input = move_input.normalized()
	var target_velocity := move_input * speed
	if move_input.length() > 0.0:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	move_and_slide()
	global_position.x = clamp(global_position.x, -1020.0, 1020.0)
	global_position.y = clamp(global_position.y, -500.0, 560.0)

	# Reproject the last viewport event as the camera follows the drone.
	var mouse_position := get_canvas_transform().affine_inverse() * aim_pixel if pointer_seen else get_global_mouse_position()
	if global_position.distance_squared_to(mouse_position) > 1.0:
		aim_direction = global_position.direction_to(mouse_position)
	rotation = aim_direction.angle()

	if (fire_queued or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and fire_cooldown <= 0.0:
		fire_queued = false
		_fire()
	if dash_queued and dash_cooldown <= 0.0:
		dash_queued = false
		_dash()

	sprite.modulate = Color(1.0, 1.0, 1.0) if invulnerable <= 0.0 else Color(0.55, 0.95, 1.0)

func _fire() -> void:
	if fire_cooldown > 0.0:
		return
	fire_cooldown = 0.12
	var muzzle := global_position + aim_direction * 28.0
	shot_fired.emit(muzzle, aim_direction, weapon_damage)
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(muzzle, "hit", Color(1.0, 0.72, 0.35))
	if is_instance_valid(root) and root.has_method("play_sfx"):
		root.play_sfx(540.0, 0.045, 0.055)
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite,"position",Vector2(-4,0),.034)
	tween.tween_property(sprite,"position",Vector2.ZERO,.08)

func _dash() -> void:
	velocity = aim_direction * 820.0
	invulnerable = 0.24
	dash_cooldown = DASH_COOLDOWN
	dash_triggered.emit(global_position)
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("play_sfx"):
		root.play_sfx(180.0, 0.12, 0.11)

func take_damage(amount: int) -> void:
	if dead or invulnerable > 0.0:
		return
	health = maxi(health-amount,0)
	invulnerable = 0.35
	took_damage.emit(amount)
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("screen_shake"):
		root.screen_shake(8.0)
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(global_position, "hit", Color(1.0, 0.38, 0.26))
	if is_instance_valid(root) and root.has_method("play_sfx"):
		root.play_sfx(92.0, 0.16, 0.16)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color(1.0, 0.28, 0.22), 0.05)
	tween.tween_property(self, "modulate", Color.WHITE, 0.18)
	if health <= 0:
		dead = true
		player_died.emit()

func add_energy(amount: int) -> void:
	energy += amount
	energy_changed.emit(energy)
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(global_position, "hit", Color(0.35, 0.95, 0.8))
	if is_instance_valid(root) and root.has_method("play_sfx"):
		root.play_sfx(760.0, 0.08, 0.08)

func repair(amount: int) -> void:
	health = min(max_health, health + amount)
	var root := get_tree().current_scene
	if is_instance_valid(root) and root.has_method("spawn_fx"):
		root.spawn_fx(global_position, "dash", Color(0.35, 1.0, 0.65), 0.32)
		root.play_sfx(880.0, 0.16, 0.09)

