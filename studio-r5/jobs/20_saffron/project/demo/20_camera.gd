extends RefCounted
## 以观察支点做球形扫掠，命中立即缩近，恢复视距时缓出。转角再做实心检测。
const RADIUS := .219
var distance := 4.41
var arm := 4.41
var pitch := -.246
var yaw := 0.0
var turn := Vector2.ZERO
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var clipped := false
var pivot := Vector3.ZERO
var vista := false
var tilt := 0.0
var _tilt := 0.0
var _gaze := 0.0
var _stance := Vector3.ZERO

func _init() -> void:
	_shape.radius = RADIUS
	_query.shape = _shape
	_query.collision_mask = 1|8
	_query.margin = .014
	_query.collide_with_areas = false

func rotate_view(delta: Vector2) -> void:
	if delta.is_zero_approx():
		return
	vista = false
	yaw = wrapf(yaw-delta.x,-PI,PI)
	pitch = clampf(pitch-delta.y,-1.064,.41)

func watch(feet: Vector3,target: Vector3,instant: bool=false) -> void:
	# 保持肩后扫掠的高度，单独仰起光轴。上缘留出塔尖和转铃，近处仍能看见第一盘花。
	_stance = feet
	var delta := target-feet
	_gaze = atan2(-delta.x,-delta.z)
	_tilt = clampf(atan2(delta.y-2.49,Vector2(delta.x,delta.z).length()+4.19)-.209,.0,.547)
	vista = true
	if instant:
		yaw = _gaze
		pitch = -.246
		tilt = _tilt

func sample(space: PhysicsDirectSpaceState3D, feet: Vector3, dt: float, snap: bool=false) -> Transform3D:
	pivot = feet + Vector3.UP*1.432
	if vista and feet.distance_squared_to(_stance)>.0144:
		vista = false
	var ease := 1.0-exp(-5.7*dt)
	if vista:
		yaw = lerp_angle(yaw,_gaze,ease)
		pitch = lerpf(pitch,-.246,ease)
	tilt = lerpf(tilt,_tilt if vista else 0.0,ease)
	if absf(tilt)<.00001:
		tilt = 0.0
	var basis := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var wanted := basis.z*distance+basis.x*.31
	_query.transform = Transform3D(Basis.IDENTITY,pivot)
	_query.motion = wanted
	var result := space.cast_motion(_query)
	var safe := maxf(0.0,wanted.length()*result[0]-.096)
	clipped = result[0]<1.0
	if snap or safe<arm:
		arm = safe
	else:
		arm = lerpf(arm,safe,1.0-exp(-6.7*dt))
	var ray := wanted.normalized()
	var eye := pivot+ray*arm
	_query.motion = Vector3.ZERO
	for j in 22:
		_query.transform = Transform3D(Basis.IDENTITY,eye)
		if space.intersect_shape(_query,1).is_empty():
			break
		arm = maxf(0.0,arm-.245)
		clipped = true
		eye = pivot+ray*arm
	return Transform3D(basis*Basis(Vector3.RIGHT,tilt),eye)
