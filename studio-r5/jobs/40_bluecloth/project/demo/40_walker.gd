extends CharacterBody3D
## 身体节点位于本区入口精度锚点下。可见人物只由外接场景提供。
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const RADIUS:=.32
const HEIGHT:=1.76
const STEP:=.205
var district
var speed:=Vector2.ZERO
var eye:Node3D
var spring:SpringArm3D
var camera:Camera3D
var yaw:=0.
var pitch:=-.096
var facing:=0.
var distance:=0.
var feet:=0.
var user_view:=false
var avatar:Node3D
var distance_mode:=0
var sweeps:=0
var contacts:=0
var rejected:=0
var peak_step:=0.
var blink:=0.
var last_noise:=""
var reduced_motion:=false
var footing:=false

func prepare(block) -> void:
	district=block
	collision_layer=4
	collision_mask=3
	safe_margin=.001
	var capsule:=CapsuleShape3D.new()
	capsule.radius=RADIUS
	capsule.height=HEIGHT
	var volume:=CollisionShape3D.new()
	volume.shape=capsule
	# 足底留出斜坡切平面所需的毫米余量。着地点单独投影到可走三角形。
	volume.position=Vector3.UP*(HEIGHT*.5+.025)
	volume.name="40_通行体"
	add_child(volume)
	eye=Node3D.new()
	eye.name="40_视准"
	add_child(eye)
	spring=SpringArm3D.new()
	spring.name="40_避墙臂"
	spring.collision_mask=3
	var sphere:=SphereShape3D.new()
	sphere.radius=.192
	spring.shape=sphere
	spring.margin=.132
	spring.add_excluded_object(get_rid())
	eye.add_child(spring)
	camera=Camera3D.new()
	camera.name="40_演示镜头"
	camera.fov=68.
	camera.near=.067
	camera.far=460.
	camera.current=true
	spring.add_child(camera)
	set_view(0)
	reset_at(Vector3.ZERO,0.,-.096)

func attach_approved_actor(subject:Node3D,left:Node3D=null,right:Node3D=null) -> void:
	if not is_instance_valid(subject):return
	avatar=subject
	if avatar.get_parent()==null:add_child(avatar)
	else:avatar.reparent(self,false)
	avatar.position=Vector3.ZERO
	district.bind_hands(left,right)
	set_view(1)

func set_view(mode:int) -> void:
	distance_mode=posmod(mode,3)
	user_view=distance_mode>0
	spring.spring_length=[.001,3.38,5.47][distance_mode]
	if is_instance_valid(avatar):avatar.visible=user_view
	pose_camera()

func reset_at(p:Vector3,new_yaw:float,new_pitch:float) -> bool:
	if district.blocked(p+Paths.ORIGIN):return false
	position=p
	speed=Vector2.ZERO
	yaw=wrapf(new_yaw,-PI,PI)
	facing=yaw
	pitch=clampf(new_pitch,-1.16,.92)
	district.rainwork.last_step=p
	district.set_traveller(global_position,facing,false)
	pose_camera()
	return true

func pose_camera() -> void:
	var lift:=0. if reduced_motion else sin(blink)*minf(.013,speed.length()*.0024)
	eye.position=Vector3(0.,1.532+lift,0.)
	eye.rotation=Vector3(pitch,yaw,0.)
	camera.h_offset=.278 if user_view else 0.
	if is_instance_valid(avatar):avatar.rotation.y=facing

func look(delta:Vector2) -> void:
	yaw=wrapf(yaw-delta.x,-PI,PI)
	pitch=clampf(pitch-delta.y,-1.16,.92)
	pose_camera()

func _project(a:Vector3,delta:Vector3) -> Vector3:
	var v:=a+delta
	var y:float=district.floor_data.floor_at(v)
	if not is_finite(y) or absf(y-a.y)>.29:
		rejected+=1
		return a
	v.y=y
	if not Paths.contains(v+Paths.ORIGIN) or district.floor_data.stops(v):
		rejected+=1
		return a
	return v

func _sweep(to:Vector3) -> bool:
	var delta:=to-position
	if delta.length_squared()<.000000012:return false
	var old:=position
	sweeps+=1
	var hit:=move_and_collide(delta,false,.001,false)
	if hit!=null:
		contacts+=1
		if hit.get_normal().y<.72:
			position=old
			return false
	var y:float=district.floor_data.floor_at(position)
	if not is_finite(y) or absf(y-position.y)>.15 or district.floor_data.stops(Vector3(position.x,y,position.z)):
		position=old
		return false
	position.y=y
	var d:=old.distance_to(position)
	peak_step=maxf(peak_step,d)
	distance+=d
	feet+=d
	return d>.00005

func walk_delta(move:Vector2,slide:=true) -> float:
	# 长路测试、键盘、摇杆和触控共用的逐小步支承检查与物理扫掠。
	if not move.is_finite() or move.length_squared()<.00000001:return 0.
	var start:=distance
	var count:=maxi(1,ceili(move.length()/STEP))
	var inc:=Vector3(move.x,0.,move.y)/count
	for j in count:
		var v:=_project(position,inc)
		if _sweep(v):continue
		if not slide:break
		if absf(inc.x)>.0001:_sweep(_project(position,Vector3(inc.x,0.,0.)))
		if absf(inc.z)>.0001:_sweep(_project(position,Vector3(0.,0.,inc.z)))
	return distance-start

func drive(stick:Vector2,fast:bool,dt:float) -> void:
	last_noise=""
	var local:=stick.limit_length(1.)
	var desired:=local.rotated(-yaw)*(6.32 if fast else 3.78)
	speed=speed.move_toward(desired,dt*(18.2 if desired.length_squared()>.01 else 26.8))
	var moved:=walk_delta(speed*dt)
	footing=moved>.00055
	if footing:
		facing=lerp_angle(facing,atan2(-speed.x,-speed.y),1.-exp(-dt*12.)) if user_view else yaw
		blink+=moved*4.81
		if feet>(.88 if fast else .661):
			feet=0.
			last_noise=district.rainwork.step(position,facing,district.life.state.damp)
	elif not user_view:facing=yaw
	district.set_traveller(global_position,facing,footing)
	pose_camera()
