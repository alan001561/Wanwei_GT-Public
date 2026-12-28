extends CharacterBody3D
## 演示用无外形控制器。所有测试复用同一胶囊和移动函数。
const R = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
const DIST = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const RADIUS := .32
const HEIGHT := 1.78
const CRUISE := 4.65
const SPRINT := 8.55
var world: DIST
var travel := 0.0
var foot_sound := 0.0
var recoveries := 0
var no_support := 0
var on_car := false
var last_safe := R.ZERO
var direction := Vector3.RIGHT
var old_lift_y := -12.0
var outer_model: Node3D
var last_delta := Vector3.ZERO
var grounded := false
var just_loaded := false

func setup(stage: DIST) -> void:
	world = stage
	name = "22_行脚控制"
	collision_layer = 4
	collision_mask = 3
	floor_snap_length = .41
	floor_max_angle = deg_to_rad(43.0)
	floor_constant_speed = true
	floor_block_on_wall = true
	safe_margin = .0014
	max_slides = 6
	# 整个运动只补偿一次平台实际位移，离台不会额外继承旧竖直速度。
	platform_floor_layers = 0
	platform_wall_layers = 0
	platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING
	var hit := CollisionShape3D.new()
	hit.name = "22_米制步行胶囊"
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	hit.shape = shape
	hit.position.y = HEIGHT*.5
	add_child(hit)
	place(world.focus)

func accept_model(actor: Node3D, socket: Node3D = null) -> void:
	if not is_instance_valid(actor) or actor.get_parent()!=null:
		return
	outer_model = actor
	add_child(actor)
	world.bind_carry_socket(socket)

func place(p: Vector3) -> void:
	position = p
	velocity = Vector3.ZERO
	var h := world.floor_height(p)
	if is_finite(h):
		position.y = h+.002
	world.set_focus(position)
	on_car = world.lift.holds(position-R.ZERO)
	old_lift_y = world.lift.center_y
	just_loaded = true

func _allowed(p: Vector3) -> bool:
	var h := world.floor_height(p)
	return is_finite(h) and h-p.y<.3 and p.y-h<.56 and not world.blocked(p)

func step(wish: Vector3, dt: float, run := false, precise := false) -> void:
	var prev := position
	var change := world.lift.center_y-old_lift_y
	old_lift_y = world.lift.center_y
	if on_car and absf(change)<.75:
		position.y += change
	var stick := Vector3(wish.x,0,wish.z).limit_length(1.0)
	var rate := SPRINT if run else CRUISE
	if world.holder=="手提":
		rate *= .84
	var plane := Vector3(velocity.x,0,velocity.z)
	if precise:
		plane = stick*rate
	else:
		plane = plane.move_toward(stick*rate,dt*(32.0 if stick.length_squared()<.003 else 21.0))
	if stick.length_squared()>.003:
		var goal := stick.normalized()
		var facing := lerp_angle(atan2(direction.z,direction.x),atan2(goal.z,goal.x),minf(dt*14,1))
		direction = Vector3(cos(facing),0,sin(facing))
		world.aim = direction
		if is_instance_valid(outer_model):
			outer_model.rotation.y = atan2(-direction.x,-direction.z)
	var candidate := position+plane*dt
	if not _allowed(candidate):
		var ex := Vector3(plane.x,0,0)
		var ez := Vector3(0,0,plane.z)
		if _allowed(position+ex*dt) and (absf(ex.x)>absf(ez.z) or not _allowed(position+ez*dt)):
			plane = ex
		elif _allowed(position+ez*dt):
			plane = ez
		else:
			plane = Vector3.ZERO
	velocity.x = plane.x
	velocity.z = plane.z
	velocity.y = -1.7 if is_on_floor() or on_car or just_loaded else maxf(-14.0,velocity.y-19.62*dt)
	just_loaded = false
	move_and_slide()
	var height := world.floor_height(position)
	var lost := not is_finite(height) or position.y<height-.23 or position.y-height>.78
	if lost:
		no_support += 1
		if no_support>=3:
			place(last_safe)
			recoveries += 1
			no_support = 0
			world.feedback.emit("脚下无路，已回上一个安全落点")
	else:
		no_support = 0
	grounded = is_on_floor()
	on_car = world.lift.holds(position-R.ZERO,.014)
	if grounded and not on_car and not lost and not world.blocked(position):
		last_safe = position
	last_delta = position-prev
	var planar := Vector2(last_delta.x,last_delta.z).length()
	if grounded and planar<.4:
		travel += last_delta.length() if planar>.0004 else 0.0
		foot_sound += planar
	if foot_sound>=1.61:
		foot_sound = 0
		# 声源挂在悬栈的局部原点下，和船铃、机括采用同一坐标。
		world.audio.cue("落脚",position-R.ZERO,-7.0)
	world.set_focus(position)
