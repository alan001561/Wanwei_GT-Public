extends CharacterBody3D
## 同一个脚步函数供玩家与长路自测使用。碰撞胶囊不会作为可见人物输出。
const RADIUS := .315
const HEIGHT := 1.72
const GAP := .012
const STRIDE := .245
var district: Node3D
var actor: Node3D
var animation: AnimationPlayer
var available := {}
var last_move := Vector3.ZERO
var walked := 0.
var measured_step := 0.

func setup(region: Node3D) -> void:
	district = region
	name = "26_行旅"
	collision_layer = 4
	collision_mask = 3
	floor_max_angle = deg_to_rad(37.)
	safe_margin = .001
	var foot := CollisionShape3D.new()
	foot.name = "26_行走胶囊"
	var form := CapsuleShape3D.new()
	form.radius = RADIUS
	form.height = HEIGHT
	foot.position.y = HEIGHT*.5
	foot.shape = form
	add_child(foot)
	feet_at(district.get_node("Spawn").position)

func attach_actor(guest: Node3D) -> void:
	if not is_instance_valid(guest) or is_instance_valid(actor):
		return
	actor = guest
	if guest.get_parent():
		guest.reparent(self,false)
	else:
		add_child(guest)
	guest.position = Vector3.DOWN*GAP
	animation = guest.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	if animation:
		for clip in animation.get_animation_list():
			for tag in ["idle","walk","run"]:
				if str(clip).to_lower().contains(tag) and not available.has(tag):
					available[tag] = clip

func locomotion(speed: float, direction: Vector3, delta: float) -> void:
	if not is_instance_valid(actor):
		return
	if direction.length_squared()>.0004:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-direction.x,-direction.z),1.-exp(-delta*12.))
	if actor.has_method("set_locomotion"):
		actor.call("set_locomotion",speed,direction)
		return
	var tag := "idle" if speed<.2 else ("run" if speed>4.2 else "walk")
	if animation and available.has(tag):
		if animation.current_animation != available[tag] or not animation.is_playing():
			animation.play(available[tag],.16)

func feet() -> Vector3:
	return position-Vector3.UP*GAP

func feet_at(p: Vector3) -> void:
	position = p+Vector3.UP*GAP
	reset_physics_interpolation()

func go(horizontal: Vector3) -> float:
	var start := position
	horizontal.y = 0.
	var hops := maxi(1,ceili(horizontal.length()/STRIDE))
	var step := horizontal/float(hops)
	for i in hops:
		if not _advance(step):
			if absf(step.x)>.0001 and absf(step.z)>.0001:
				if not _advance(Vector3(step.x,0,0)):
					_advance(Vector3(0,0,step.z))
			else:
				break
	last_move = position-start
	measured_step = last_move.length()
	walked += measured_step
	return measured_step

func _advance(step: Vector3) -> bool:
	var target := feet()+step
	var y: float = district.floor_height(target)
	if not is_finite(y) or absf(y-target.y)>.24:
		return false
	target.y = y
	if district.blocked(target):
		return false
	# 脚下前缘也应有支承，边界封口由真实静态碰撞负责。
	var nose := target+step.normalized()*(RADIUS*.75)
	var forward_height: float = district.floor_height(nose)
	if not is_finite(forward_height) or absf(y-forward_height)>.38:
		return false
	var old := position
	var motion := target+Vector3.UP*GAP-position
	var contact := move_and_collide(motion)
	if contact:
		var normal := contact.get_normal()
		var rest := contact.get_remainder().slide(normal)
		if rest.length_squared()>.0000003:
			move_and_collide(rest)
		var hit_y: float = district.floor_height(feet())
		if not is_finite(hit_y) or absf(hit_y-feet().y)>.24 or district.blocked(feet()):
			position = old
			return false
		var correction := hit_y-feet().y
		if absf(correction)>.002:
			move_and_collide(Vector3.UP*correction)
	return position.distance_squared_to(old)>.0000001
