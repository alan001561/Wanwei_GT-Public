extends CharacterBody3D
## 同一套移动用于手玩与输入回放。沿岛内坐标行走，模块不拥有用户输入。

const HEIGHT := 1.74
const BODY_RADIUS := 0.296
const VIEW_MASK := 1|2|4|8
var region
var eye: Camera3D
var external: Node3D
var palm: Node3D
var item: MeshInstance3D
var yaw := 0.0
var pitch := -0.137
var speed := Vector3.ZERO
var travel := 0.0
var surface := "slate"
var last_position := Vector3.ZERO
var contact_count := 0
var camera_distance := 2.68
var last_camera_hit := false
var eye_height := 1.56
var shoulder := .294
var _foot_interval := 0.0
var _ball := SphereShape3D.new()
var _step_smoothed := 0.0
var _stand_y := 0.0
var _look_hold := 0.0
var _last_item := -1
var _last_stage := 0
var _bob := 0.0
var _mask: Array[RID] = []
signal footfall(surface: String)

func setup(district) -> void:
	region=district
	name="37_GuestMotor"
	collision_layer=16
	collision_mask=2|4
	motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin=0.0008
	var capsule:=CapsuleShape3D.new()
	capsule.radius=BODY_RADIUS
	capsule.height=HEIGHT
	var collider:=CollisionShape3D.new()
	collider.shape=capsule
	collider.position.y=HEIGHT*.5
	add_child(collider)
	eye=Camera3D.new()
	eye.name="37_View"
	eye.fov=65.0
	eye.near=.038
	eye.far=731
	eye.current=true
	add_child(eye)
	_ball.radius=.157
	_mask.append(get_rid())
	position=region.START
	_stand_y=position.y
	last_position=position
	region.changed.connect(_item_refresh)
	_item_refresh(region.stage)

func accept_external(actor: Node3D, grip: Node3D=null) -> void:
	# 经宿主授权的现成人体和掌心挂点在此注入。本地不创建人体、替身或骨架。
	if external==actor and palm==grip: return
	if is_instance_valid(item):
		item.free()
		item=null
	if is_instance_valid(external) and external!=actor and external.get_parent()==self:
		remove_child(external)
	external=actor
	palm=grip
	if is_instance_valid(actor):
		if actor.get_parent()==null:
			add_child(actor)
		else:
			actor.reparent(self,false)
		actor.position=Vector3.ZERO
	_last_item=-1
	_item_refresh(region.stage)

func _item_refresh(s: int) -> void:
	if _last_item!=region.selected:
		if is_instance_valid(item): item.free()
		if is_instance_valid(palm):
			item=region.fabric.single(palm,"box"+str(region.selected),Vector3(0,-.49,0))
		else:
			item=region.fabric.single(eye,"box"+str(region.selected),Vector3(.517,-.53,-.801))
			item.scale=Vector3.ONE*.549
			item.rotation=Vector3(.14,-.418,-.028)
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_last_item=region.selected
	item.visible=(s==2 and not region.is_joining()) or s==3
	if s==2 and _last_stage!=2 and not is_instance_valid(palm):
		_look_hold=1.28
	_last_stage=s

func teleport_pose(p: Vector3, heading: float, tilt: float) -> void:
	position=p
	last_position=p
	_stand_y=p.y
	speed=Vector3.ZERO
	yaw=wrapf(heading,-PI,PI)
	pitch=clampf(tilt,-.879,.671)
	camera_distance=1.71
	region.set_focus(p)
	update_view(1.0)

func turn(raw: Vector2) -> void:
	yaw=wrapf(yaw-raw.x,-PI,PI)
	pitch=clampf(pitch-raw.y,-.879,.671)

func _attempt(delta: Vector3) -> bool:
	if delta.length_squared()<0.0000003: return false
	var a: Vector3=position-region.START
	var next: Vector3=region.walk.step_to(a+delta)
	if not next.is_finite() or not region.inside(next+region.START):
		return false
	var hit:=move_and_collide(next-a,false,.0008,false)
	if hit!=null:
		contact_count+=1
		# 物理碰撞后的剩余分量仅在同一可达面上滑动。
		var rest: Vector3=hit.get_remainder().slide(hit.get_normal())
		rest.y=0
		if rest.length_squared()>.000004:
			var now: Vector3=position-region.START
			var slip: Vector3=region.walk.step_to(now+rest)
			if slip.is_finite():
				move_and_collide(slip-now,false,.0008,false)
	return true

func step_move(axes: Vector2, sprint: bool, dt: float, recamera:=true) -> float:
	if region.stage==2:item.visible=not region.is_joining()
	var dir:=Vector3(axes.x,0,axes.y).rotated(Vector3.UP,yaw).limit_length()
	var pace:=7.86 if sprint else 4.02
	speed=speed.move_toward(dir*pace,dt*(28.5 if dir.is_zero_approx() else 24.3))
	var delta:=speed*dt
	var n:=maxi(1,ceili(delta.length()/.127))
	delta/=n
	last_position=position
	for i in n:
		if not _attempt(delta) and absf(delta.x)>.0006 and absf(delta.z)>.0006:
			if not _attempt(Vector3(delta.x,0,0)):
				_attempt(Vector3(0,0,delta.z))
	var distance:=position.distance_to(last_position)
	travel+=distance
	_foot_interval+=distance
	if _foot_interval>(1.419 if sprint else 1.221):
		_foot_interval=0
		surface=region.walk.material(position-region.START)
		footfall.emit(surface)
	if is_instance_valid(external) and dir.length_squared()>.04:
		external.rotation.y=lerp_angle(external.rotation.y,atan2(-dir.x,-dir.z),1-exp(-dt*14.0))
	if recamera: update_view(dt)
	return distance

func update_view(dt: float) -> void:
	_stand_y=lerpf(_stand_y,position.y,1-exp(-dt*18.7))
	_step_smoothed=lerpf(_step_smoothed,minf(speed.length()/4.0,1.0),1.0-exp(-dt*7.8))
	_bob=sin(travel*3.51)*.018*_step_smoothed
	var look:=Basis.from_euler(Vector3(pitch,yaw,0),EULER_ORDER_YXZ)
	var start:=Vector3(position.x,_stand_y+eye_height+_bob,position.z)
	var offset:=look*Vector3(shoulder,.08,2.86)
	var space:=get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=_ball
	query.transform=Transform3D(Basis.IDENTITY,start)
	query.motion=offset
	query.margin=.018
	query.exclude=_mask
	query.collision_mask=VIEW_MASK
	var result:=space.cast_motion(query)
	var fraction:=result[0] if result.size()>0 else 1.0
	last_camera_hit=fraction<.9999
	var available:=maxf(.04,offset.length()*fraction-.037)
	camera_distance=minf(available,lerpf(camera_distance,available,1.0-exp(-dt*9.7)))
	eye.global_transform=Transform3D(look,start+offset.normalized()*camera_distance)
	if is_instance_valid(external):
		external.visible=camera_distance>.71
	if is_instance_valid(item) and not is_instance_valid(palm):
		_look_hold=maxf(0,_look_hold-dt)
		var rise:=smoothstep(0,.41,_look_hold)
		item.position.y=-.537+.119*rise+_bob*.47
		item.position.x=.496-.119*rise+sin(travel*3.369)*_step_smoothed*.008
		item.rotation.z=-.038+_bob*1.486
