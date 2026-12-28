extends CharacterBody3D
## 隔离行走体仅承载碰撞。角色的外观、骨骼和动作由宿主提供。
const RADIUS := .32
const HEIGHT := 1.74
var area
var speed := Vector2.ZERO
var travelled := 0.0
var blocked_by := ""
var last_safe := Vector3.ZERO
var facing := 0.0
var actor: Node3D

func setup(module, spot: Vector3) -> void:
	area = module
	name = "20_saffron_Footing"
	collision_layer = 2
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	var hull := CollisionShape3D.new()
	hull.name = "20_saffron_触地"
	hull.shape = capsule
	hull.position.y = HEIGHT*.5+.034
	add_child(hull)
	position = spot
	last_safe = spot

func attach_actor(external: Node3D) -> void:
	if external==null or is_instance_valid(actor) or external.get_parent()!=null:
		return
	actor = external
	add_child(actor)

func walk_step(delta_xz: Vector2) -> bool:
	blocked_by = ""
	var to := position+Vector3(delta_xz.x,0,delta_xz.y)
	var h: float = area.floor_height(to)
	if not is_finite(h) or absf(h-position.y)>.41:
		blocked_by = "岩缘或层差"
		return false
	to.y = h
	if area.blocked(to):
		blocked_by = "实体轮廓"
		return false
	var was := position
	# 斜坡与平地共边时先抬脚再前进，下坡先过棱再落脚。两个方向都做完整胶囊扫掠。
	var dy := to.y-was.y
	var dv := Vector3.UP*dy
	var flat := Vector3(to.x-was.x,0,to.z-was.z)
	var collision: KinematicCollision3D
	if dy>.000004:
		collision = move_and_collide(dv,false,.001,false)
	if not collision:
		collision = move_and_collide(flat,false,.001,false)
	if not collision and dy<-.000004:
		collision = move_and_collide(dv,false,.001,false)
	if collision:
		blocked_by = str(collision.get_collider().name)+" @ "+str(collision.get_position()-area.ORIGIN)
		position = was
		return false
	if position.distance_to(to)>.005:
		blocked_by = "位移不足"
		position = was
		return false
	travelled += position.distance_to(was)
	last_safe = position
	return true

func steer(input: Vector2, yaw: float, run: bool, delta: float) -> void:
	var direction := input.limit_length().rotated(-yaw)
	var goal := direction*(8.2 if run else 4.58)
	speed = speed.move_toward(goal,(24.8 if direction.is_zero_approx() else 17.1)*delta)
	if speed.length_squared()<.0001:
		return
	var n := maxi(1,ceili(speed.length()*delta/.19))
	var dx := speed*delta/n
	for j in n:
		if not walk_step(dx):
			var ok := false
			if absf(dx.x)>.0004:
				ok = walk_step(Vector2(dx.x,0))
			if absf(dx.y)>.0004:
				ok = walk_step(Vector2(0,dx.y)) or ok
			if not ok:
				speed = Vector2.ZERO
				break
	if speed.length_squared()>.01:
		facing = lerp_angle(facing,atan2(-speed.x,-speed.y),1.0-exp(-14.0*delta))
	if is_instance_valid(actor):
		actor.rotation.y = facing
		if actor.has_method("set_locomotion"):
			actor.call("set_locomotion",speed.length(),run)
	area.set_focus(position)
