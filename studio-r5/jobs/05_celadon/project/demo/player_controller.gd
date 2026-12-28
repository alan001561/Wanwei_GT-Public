extends CharacterBody3D

@onready var module: Node3D = $"../CeladonModule"
@onready var camera: Camera3D = $Camera3D
var sailing := false
var accepts_input := true

func place(p: Vector3,target: Vector3) -> void:
	p.y = module.floor_height(p)
	position = p
	camera.look_at(target)

func _unhandled_input(event: InputEvent) -> void:
	if sailing or not accepts_input: return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera.rotation.y -= event.relative.x*0.004
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.004,-1.4,1.4)

func step_to(q: Vector3) -> bool:
	var y: float = module.floor_height(q)
	if not is_finite(y) or y < 0.02 or absf(y-position.y)>0.42 or module.blocked(q):
		return false
	position = Vector3(q.x,y,q.z)
	return true

func _physics_process(delta: float) -> void:
	if sailing or not accepts_input: return
	var x := int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	var z := int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
	if x==0 and z==0: return
	var dir := Vector3(x,0,z).normalized().rotated(Vector3.UP,camera.rotation.y)
	step_to(position+dir*minf(0.26,delta*5.0))
