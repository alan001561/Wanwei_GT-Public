extends CharacterBody3D

const MOVE_SPEED := 7.5
const TURN_SPEED := 8.0

var module: Node
var _look_direction := Vector3(0.0, 0.0, -1.0)

func _ready() -> void:
	module = get_parent().get_node("CeladonModule")
	var body := get_node_or_null("Body") as MeshInstance3D
	if body != null:
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.42
		capsule.height = 1.9
		capsule.radial_segments = 12
		capsule.rings = 6
		body.mesh = capsule
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#e9d9b1")
		material.roughness = 0.76
		body.material_override = material

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		input.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input.x += 1.0
	if Input.is_key_pressed(KEY_W):
		input.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input.y += 1.0
	if input.length_squared() > 1.0:
		input = input.normalized()
	var direction := Vector3(input.x, 0.0, input.y)
	if direction.length_squared() > 0.0:
		_look_direction = direction.normalized()
		var next_position := global_position + direction * MOVE_SPEED * delta
		if not module.blocked(next_position):
			global_position.x = next_position.x
			global_position.z = next_position.z
	var height := module.floor_height(global_position)
	if height > -1.0e19:
		global_position.y = lerpf(global_position.y, height + 1.0, minf(delta * 12.0, 1.0))
	else:
		global_position.y = lerpf(global_position.y, 1.0, minf(delta * 4.0, 1.0))
	var target_rotation := atan2(_look_direction.x, _look_direction.z)
	rotation.y = lerp_angle(rotation.y, target_rotation, minf(delta * TURN_SPEED, 1.0))
