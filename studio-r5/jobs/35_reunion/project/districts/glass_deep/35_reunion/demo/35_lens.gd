extends Camera3D

var yaw:=0.
var pitch:=-.187
var reach:=4.85
var actual:=4.85
var shoulder:=.537
var ball:=SphereShape3D.new()
var pivot:=Vector3.ZERO
var initial:=true
var last_hit:=false

func _ready() -> void:
	ball.radius=.221
	fov=63.4
	near=.069
	far=532.
	current=true

func orbit(change: Vector2) -> void:
	yaw=wrapf(yaw-change.x,-PI,PI)
	pitch=clampf(pitch-change.y,-1.041,.403)

func planar(input: Vector2) -> Vector3:
	return Basis(Vector3.UP,yaw)*Vector3(input.x,0.,input.y)

func frame(feet: Vector3,delta: float) -> void:
	var target:=feet+Vector3.UP*1.462
	if initial or pivot.distance_to(target)>6.:
		pivot=target
		actual=reach
		initial=false
	else:
		pivot.x=target.x
		pivot.z=target.z
		pivot.y=lerpf(pivot.y,target.y,1.-exp(-delta*14.9))
	var rot:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var dir: Vector3=rot*Vector3(shoulder,0,reach)
	var q:=PhysicsShapeQueryParameters3D.new()
	q.collision_mask=3
	q.shape=ball
	q.transform=Transform3D(Basis.IDENTITY,pivot)
	q.margin=.027
	q.motion=dir
	var ratio: PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(q)
	var free:=1.0 if ratio.is_empty() else ratio[0]
	var allowed:=maxf(.118,free*dir.length()-.032)
	last_hit=free<.999
	actual=minf(allowed,lerpf(actual,allowed,1.-exp(-delta*9.44)))
	transform=Transform3D(rot,pivot+dir.normalized()*actual)
