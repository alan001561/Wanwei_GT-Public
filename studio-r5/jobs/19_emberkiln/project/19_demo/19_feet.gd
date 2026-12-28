extends CharacterBody3D

# 仅碰撞体。试玩和实走复测共用这个落脚逻辑，不生成替身网格。
var zone: Node3D
var foot: CollisionShape3D
var travelled := 0.0
var grounded := 0
var collisions := 0
var discrepancy := 0.0
var last_solid := ""
var verify_physics := true
var ungrounded := 0
const OFFSETS := [Vector3(0.222,0,0),Vector3(-0.222,0,0),Vector3(0,0,0.222),Vector3(0,0,-0.222)]

func setup(district: Node3D) -> void:
	zone = district
	collision_layer = 4
	# 足底走三角面与物理射线的双重核对，侧向用运动胶囊碰梁柱。
	collision_mask = 2
	foot = CollisionShape3D.new()
	foot.name = "19_步行净空"
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.72
	capsule.radius = 0.30
	foot.position = Vector3.UP*0.86
	foot.shape = capsule
	add_child(foot)
	position = zone.get_node("Spawn").position

func support(point: Vector3) -> float:
	var y: float = zone.floor_height(point)
	if not is_finite(y) or absf(y-position.y)>0.39:
		return -INF
	for offset in OFFSETS:
		if not is_finite(zone.floor_height(point+offset)):
			return -INF
	if verify_physics:
		var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*0.68,point-Vector3.UP*0.72,1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			ungrounded += 1
			return -INF
		grounded += 1
		var difference := absf(hit.position.y-y)
		discrepancy = maxf(discrepancy,difference)
		if difference > 0.085:
			ungrounded += 1
			return -INF
	return y

func stride(target: Vector3, slide := false) -> bool:
	target.y = position.y
	var y := support(target)
	if not is_finite(y) or zone.blocked(target):
		if slide:
			return _glide(target)
		return false
	target.y = y
	var delta := target-position
	if delta.length_squared()<0.000000005:
		return true
	var touch := move_and_collide(delta,true,0.0009)
	if touch!=null:
		collisions += 1
		last_solid = str(touch.get_collider().name)
		if slide:
			return _glide(target)
		return false
	# 成功才提交移动。保留岛内位置，避免玩家卡在侧墙时发生垂直跳动。
	var start := position
	var real := move_and_collide(delta,false,0.0009)
	if real:
		position = start
		collisions += 1
		return false
	travelled += position.distance_to(start)
	zone.set_focus(position)
	return true

func _glide(target: Vector3) -> bool:
	var p := Vector3(target.x,position.y,position.z)
	var q := Vector3(position.x,position.y,target.z)
	return (position.distance_squared_to(p)>0.0000001 and stride(p)) or (position.distance_squared_to(q)>0.0000001 and stride(q))

func walk(delta: float, direction: Vector3, run: bool) -> float:
	var desired := direction.limit_length(1.0)*(7.65 if run else 4.25)
	velocity = velocity.move_toward(desired,delta*(29.0 if direction.is_zero_approx() else 21.0))
	var motion := velocity*minf(delta,0.16)
	var n := maxi(1,ceili(motion.length()/0.139))
	var before := travelled
	for i in range(n):
		if not stride(position+motion/n,true):
			velocity = Vector3.ZERO
			break
	return travelled-before
