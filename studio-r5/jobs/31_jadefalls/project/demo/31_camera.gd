extends Camera3D
## 头肩前方为观察目标。近裁面外接球扫过相机臂，贴岩即收，脱离缓放。
var watcher
var yaw:=0.0
var pitch:=.044
var desired:=4.21
var reach:=4.21
var pivot:=Vector3.ZERO
var sweep:=PhysicsShapeQueryParameters3D.new()
var snap:=true
var sensitivity:=.00295
var locked:=false
var last_hit:=false
var accelerated:=false

func init_follow(body) -> void:
	watcher=body
	name="31_随行镜头"
	near=.072
	far=1140.
	fov=66.
	current=true
	var probe:=SphereShape3D.new()
	probe.radius=.208
	sweep.shape=probe
	sweep.collision_mask=7
	sweep.margin=.036
	sweep.exclude=[watcher.get_rid()]

func turn(motion: Vector2) -> void:
	yaw=wrapf(yaw-motion.x*sensitivity,-PI,PI)
	pitch=clampf(pitch-motion.y*sensitivity,deg_to_rad(-68.),deg_to_rad(76.))

func center_on(direction: Vector3) -> void:
	if direction.length_squared()<.01:
		return
	var relative:=direction.normalized()
	yaw=atan2(-relative.x,-relative.z)
	pitch=clampf(asin(relative.y),-1.18,1.31)

func plan_input(axis: Vector2) -> Vector3:
	return Basis(Vector3.UP,yaw)*Vector3(axis.x,0.,axis.y)

func sweep_distance(from: Vector3,to: Vector3) -> float:
	sweep.transform=Transform3D(Basis.IDENTITY,from)
	sweep.motion=to-from
	var space:=get_world_3d().direct_space_state
	var result:=space.cast_motion(sweep)
	var hit:=result[0] if result.size() else 1.
	var ray:=PhysicsRayQueryParameters3D.create(from,to,7)
	var wall:=space.intersect_ray(ray)
	var available:=from.distance_to(to)
	if wall.has("position"):
		available=minf(available,from.distance_to(wall.position)-.238)
	available=minf(available,(to-from).length()*hit-.019)
	last_hit=available<from.distance_to(to)-.024
	return maxf(.014,available)

func follow(dt: float) -> void:
	if not watcher or locked:
		return
	var target: Vector3=watcher.position+Vector3.UP*(1.548 if watcher.travel.mode!="rest" else 1.191)
	var basis_local:=Basis.from_euler(Vector3(pitch,yaw,0))
	if snap or target.distance_to(pivot)>5.9:
		pivot=target
	else:
		pivot.x=target.x
		pivot.z=target.z
		pivot.y=lerpf(pivot.y,target.y,1.-exp(-27.*dt))
	var offset:=basis_local*Vector3(0.,0.,desired)
	var distance:=sweep_distance(pivot,pivot+offset)
	if distance<reach or snap:
		reach=distance
	else:
		reach=lerpf(reach,distance,1.-exp(-6.4*dt))
	transform=Transform3D(basis_local,pivot+offset.normalized()*reach)
	fov=lerpf(fov,69. if accelerated else 66.,1.-exp(-4.2*dt))
	snap=false
