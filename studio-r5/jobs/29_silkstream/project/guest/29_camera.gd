extends Camera3D
## 岛内肩后机位。镜头球扫过近裁面前的空隙，柱角补一圈平行射线。
var yaw := 0.141
var pitch := 0.174
var reach := 4.255
var shoulder := 0.414
var actual := 3.93
var close_up := false
var pivot := Vector3.ZERO
var desired := Vector3.ZERO
var probe := SphereShape3D.new()
var shape := PhysicsShapeQueryParameters3D.new()
var query := PhysicsRayQueryParameters3D.new()
var avoid_mask := 1
var reserved := false
var avoid := false

func _ready() -> void:
	fov=58.5
	near=0.056
	far=535.0
	probe.radius=0.222
	shape.shape=probe
	shape.margin=0.025
	shape.collision_mask=avoid_mask
	shape.collide_with_bodies=true
	shape.collide_with_areas=false
	query.collision_mask=avoid_mask
	query.collide_with_areas=false
	query.hit_from_inside=true
	query.hit_back_faces=true

func orbit(delta: Vector2) -> void:
	yaw=wrapf(yaw-delta.x,-PI,PI)
	pitch=clampf(pitch+delta.y,-0.341,1.105)

func zoom(x: float) -> void:
	reach=clampf(reach+x,1.236,6.382)

func face_point(at: Vector3,subject: Vector3) -> void:
	var v:=subject-at
	if v.length_squared()<0.01:
		return
	yaw=atan2(-v.x,-v.z)

func _limit(origin: Vector3,motion: Vector3) -> float:
	if motion.length_squared()<0.001:
		return 1.0
	var space:=get_world_3d().direct_space_state
	shape.transform=Transform3D(Basis.IDENTITY,origin)
	shape.motion=motion
	var result:=space.cast_motion(shape)
	var fraction:=float(result[0]) if result.size()>0 else 1.0
	var right:=motion.normalized().cross(Vector3.UP).normalized()*0.193
	for offset in [Vector3.ZERO,Vector3.UP*0.142,Vector3.DOWN*0.142,right,-right]:
		query.from=origin+offset
		query.to=origin+offset+motion
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():
			fraction=minf(fraction,maxf(0.0,(query.from.distance_to(hit.position)-0.144)/motion.length()))
	return fraction

func follow(p: Vector3,dt: float,snap: bool=false) -> void:
	if reserved:
		return
	var high:=1.375 if not close_up else 1.308
	var anchor:=p+Vector3.UP*high
	if snap or pivot.distance_squared_to(anchor)>64.0:
		pivot=anchor
	else:
		pivot=pivot.lerp(anchor,1.0-exp(-dt*24.0))
		if pivot.distance_to(anchor)>0.315:
			pivot=anchor+(pivot-anchor).limit_length(0.315)
	var rot:=Basis(Vector3.UP,yaw)
	var reverse:=rot.z*cos(pitch)+Vector3.UP*sin(pitch)
	var len:=1.362 if close_up else reach
	var shoulder_take:=rot.x*(0.182 if close_up else shoulder)
	var full:=reverse*len+shoulder_take
	desired=pivot+full
	var ratio:=_limit(pivot,full)
	var safe:=maxf(0.048,full.length()*ratio-0.046)
	avoid=ratio<0.994
	if snap or safe<actual:
		actual=safe
	else:
		actual=lerpf(actual,safe,1.0-exp(-dt*7.9))
	global_position=pivot+full.normalized()*actual
	var look:=pivot-reverse*1.115+rot.x*shoulder*0.48
	look_at(look,Vector3.UP)
	fov=lerpf(fov,47.3 if close_up else 58.5,1.0-exp(-dt*7.4))

func inspect(at: Vector3,subject: Vector3,angle: float=55.2) -> void:
	reserved=true
	global_position=at
	look_at(subject,Vector3.UP)
	fov=angle
