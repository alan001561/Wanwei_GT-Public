extends CharacterBody3D
## 演示专用物理控制器。无 Mesh、无替身。演示和实走验收共用此类。

const Travel := preload("res://districts/glass_deep/31_jadefalls/31_travel.gd")
const FOOT_OFFSET := .017
const HEIGHT := 1.74
const RADIUS := .304
var district
var travel
var visual: Node3D
var safe:=Vector3.ZERO
var last_checkpoint:=Vector3.ZERO
var heading:=Vector3.FORWARD
var fall_distance:=0.0
var on_air:=0.0
var footsteps:=0.0
var last_ground:=0.
var recoveries:=0
var steps:=0
var on_land:=false
var can_play_steps:=true
var last_action:=""

func setup(zone) -> void:
	name="31_随行控制"
	district=zone
	collision_layer=8
	collision_mask=7
	floor_max_angle=deg_to_rad(41.)
	floor_snap_length=.359
	floor_constant_speed=true
	floor_stop_on_slope=true
	safe_margin=.003
	max_slides=6
	var c:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.height=HEIGHT
	capsule.radius=RADIUS
	c.shape=capsule
	c.position=Vector3.UP*HEIGHT*.5
	add_child(c)
	travel=Travel.new(district)
	travel.mode_changed.connect(_track_mode)
	travel.notice.connect(_show)
	district.travel_pose.connect(_external_pose)
	stand(district.place("桥头"))

signal said(text:String)

func _show(text: String) -> void:
	said.emit(text)

func bind_external_visual(model: Node3D) -> void:
	if is_instance_valid(visual) and visual.get_parent()==self:
		remove_child(visual)
	visual=model
	if not is_instance_valid(model):
		return
	if model.get_parent()==null:
		add_child(model)
	elif model.get_parent()!=self:
		model.reparent(self,false)
	model.position=Vector3.ZERO

func _external_pose(pose: String,progress: float,foot: Vector3,hand: Vector3) -> void:
	if is_instance_valid(visual) and visual.has_method("jadefalls_pose"):
		visual.jadefalls_pose(pose,progress,foot,hand)

func _track_mode(mode: String) -> void:
	last_action=mode
	velocity=Vector3.ZERO
	if mode=="walk":
		fall_distance=0.
		on_air=0.
		last_ground=position.y
		_external_pose("walk",0.,position,position+Vector3.UP)

func stand(p: Vector3) -> void:
	position=p+Vector3.UP*FOOT_OFFSET
	if travel and not travel.busy():
		travel.foot=position
		travel.hand=position+Vector3.UP*1.26
		travel.origin=position
	safe=p
	last_checkpoint=p
	velocity=Vector3.ZERO
	fall_distance=0.
	on_air=0.
	last_ground=p.y
	footsteps=0.
	on_land=false

func _dry_floor(p: Vector3) -> Vector3:
	if not district.surface.contains(p):
		return Vector3.INF
	var h: float=district.floor_height(p)
	if not is_finite(h) or absf(h-p.y)>2.15:
		return Vector3.INF
	var at:=Vector3(p.x,h,p.z)
	if district.blocked(at) or district.in_water(at):
		return Vector3.INF
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
		var sample: Vector3=at+axis*.242
		if absf(district.floor_height(sample)-h)>.248 or district.in_water(sample):
			return Vector3.INF
	# 用真实胶囊确认岩壳、门边和头顶净空，避免安全点卡在支座旁。
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=get_child(0).shape
	query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(HEIGHT*.5+FOOT_OFFSET))
	query.collision_mask=6
	query.exclude=[get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return Vector3.INF
	return at

func recover(reason: String, to_camp:=false) -> void:
	var candidates: Array[Vector3]=[]
	if to_camp and district.book.values.camp>=0:
		candidates.append(district.safe_camp())
	if travel.busy():
		candidates.append(travel.origin)
	candidates.append(safe)
	candidates.append(last_checkpoint)
	var target: Vector3=district.place("桥头")
	for candidate in candidates:
		var dry:=_dry_floor(candidate)
		if dry.is_finite():
			target=dry
			break
	travel.interrupt()
	district.cue.emit("splash",position)
	stand(target)
	_external_pose("walk",0.,position,travel.hand)
	recoveries+=1
	said.emit(reason)

func use_nearby() -> bool:
	if not travel.busy() and (not on_land or not is_on_floor() or district.blocked(position) or district.in_water(position)):
		return false
	return travel.begin(position,_clear_approach)

func _clear_approach(anchor: Vector3) -> bool:
	# 先用正在行走的胶囊扫过握位前的整段路，再逐段检查是否有足下支撑。
	var start:=position
	var h: float=district.floor_height(start)
	if not is_finite(h) or absf(start.y-h)>.08:
		return false
	start.y=h+Travel.TOE_CLEARANCE
	var end:=anchor+Vector3.UP*Travel.TOE_CLEARANCE
	var length:=start.distance_to(end)
	if length<=Travel.ALIGNED:
		return true
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=get_child(0).shape
	query.collision_mask=collision_mask
	query.exclude=[get_rid()]
	query.transform=global_transform*get_child(0).transform
	query.transform.origin+=start-position
	query.motion=end-start
	var sweep:=get_world_3d().direct_space_state.cast_motion(query)
	if sweep.size()!=2 or sweep[0]<1.:
		return false
	var n:=ceili(length/(RADIUS*.75))
	for i in range(1,n+1):
		var p:=start.lerp(end,float(i)/n)
		if district.in_water(p) or district.blocked(p) or absf(district.floor_height(p)-p.y)>.085:
			return false
	return true

func step(dt: float,intent: Vector3,run: bool,jump: bool) -> void:
	steps+=1
	if travel.busy():
		# 外部碰撞或宿主拉回可能先于动作插值改变脚点。先处理落水，不能由旧插值将人拉回索中。
		if district.in_water(position) or not district.surface.contains(position):
			recover("安全索已收好。回到干地，再从这里出发。",true)
			return
		velocity=Vector3.ZERO
		position=travel.update(dt)
		if travel.heading.length_squared()>.1:
			heading=travel.heading
		if not travel.busy():
			var h: float=district.floor_height(position)
			if is_finite(h) and absf(position.y-h)<.64 and not district.blocked(position) and not district.in_water(position):
				position.y=h+FOOT_OFFSET
				safe=position-Vector3.UP*FOOT_OFFSET
				last_ground=h
				last_checkpoint=safe
				on_land=true
			else:
				recover("落脚处被挡住了，沿安全索退回。")
		return
	var input:=Vector2(intent.x,intent.z).limit_length()
	var speed:=8.4 if run else 4.71
	var desired:=input*speed
	var v:=Vector2(velocity.x,velocity.z)
	v=v.move_toward(desired,dt*(24.3 if input.length_squared()>.0 else 33.))
	velocity.x=v.x
	velocity.z=v.y
	if v.length_squared()>.16:
		heading=Vector3(v.x,0,v.y).normalized()
	if is_on_floor():
		velocity.y=5.3 if jump else -.53
	else:
		velocity.y=maxf(-27.,velocity.y-18.96*dt)
	var previous:=position
	move_and_slide()
	on_land=is_on_floor()
	if district.in_water(position):
		recover("衣襟沾湿了。回到有灯的落脚处。",district.book.values.camp>=0)
		return
	if not district.surface.contains(position):
		recover("已退回区内的安全地坪。")
		return
	if on_land:
		var floor_y: float=district.floor_height(position)
		if is_finite(floor_y) and absf(floor_y-position.y)<.248 and not district.blocked(position):
			if position.distance_squared_to(last_checkpoint)>1.15:
				safe=last_checkpoint
				last_checkpoint=Vector3(position.x,floor_y,position.z)
			last_ground=position.y
			on_air=0.
		footsteps+=position.distance_to(previous)
		if footsteps>(1.69 if run else 1.51):
			if can_play_steps:
				district.cue.emit("step",position)
			footsteps=0.
	else:
		on_air+=dt
		fall_distance=last_ground-position.y
	if last_ground-position.y>6.45 or on_air>1.7:
		recover("已抓住安全索，回到上一个落脚点。")
		return
	if is_instance_valid(visual):
		var target:=atan2(-heading.x,-heading.z)
		visual.rotation.y=lerp_angle(visual.rotation.y,target,1.-exp(-14.*dt))
		if visual.has_method("jadefalls_move"):
			visual.jadefalls_move(velocity,on_land)

func clear_input() -> void:
	velocity.x=0
	velocity.z=0
	travel.blur()
