extends CharacterBody3D

const Ferry := preload("../districts/glass_tide/modules/05_celadon/ferry.gd")
const Inlet := preload("../districts/glass_tide/modules/05_celadon/inlet.gd")
const Shore := preload("../districts/glass_tide/modules/05_celadon/shore.gd")
const SEA := Rect2(-16424,-4096,12368,8192)
const LOW_EYE := Vector3(0,1.48,1.58)
const MAX_SPEED := 13.0
const CLEAR := Ferry.DRAFT + 0.24

var coast: Node3D
var eye := Camera3D.new()
var wake: MeshInstance3D
var speed_mps := 0.0
var rudder := 0.0
var active := false
var moored := false
var tide := 0.0
var warning := ""
var contact_count := 0
var _residual := Vector3.ZERO
var _elapsed := 0.0
var _view_yaw := 0.0
var _view_pitch := -0.095
var _paint := ShaderMaterial.new()
var _waterline: Array[Vector3] = []

func setup(module: Node3D) -> void:
	coast = module
	name = "PilotBoat"
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var craft := Ferry.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = craft.hull()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	craft.outfit()
	# 船体本身已随潮移动，材质使用船体相对水位，避免叠加两次潮差。
	_paint.shader = module.ENAMEL
	craft.finish(self,"CitrusTender",_paint)
	var ribbon := Ferry.new()
	ribbon.wake()
	wake = ribbon.finish(self,"BowWash",_paint)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.visible = false
	eye.name = "HelmEye"
	eye.near = 0.055
	eye.far = 2800.0
	eye.fov = 66.0
	eye.position = LOW_EYE
	add_child(eye)
	for k in range(0,Ferry.ROWS+1,2):
		var t := 2.0*k/Ferry.ROWS-1.0
		for side: int in [-1,0,1]:
			var station := Ferry.station(t,side)
			_waterline.append(Vector3(station[3].x,0,station[3].z))
	hide()

func launch(p: Vector2,heading: float,level: float) -> void:
	stop()
	active = true
	moored = false
	contact_count = 0
	position = Vector3(p.x,level,p.y)
	rotation.y = heading
	_view_pitch = -0.095
	_view_yaw = 0.0
	_elapsed = 0
	look_offset(Vector2.ZERO)
	show()
	eye.make_current()
	update_level(level)

func update_level(level: float) -> void:
	tide = clampf(level,-0.45,0.45)
	position.y = tide

func look_offset(d: Vector2) -> void:
	_view_pitch = clampf(_view_pitch-d.y*0.003,-0.68,0.44)
	_view_yaw = wrapf(_view_yaw-d.x*0.003,-PI,PI)
	eye.rotation = Vector3(_view_pitch,_view_yaw,0)

func stop() -> void:
	_residual = Vector3.ZERO
	speed_mps = 0
	rudder = 0
	warning = ""
	if wake: wake.visible = false

# 试航与手动操舵走同一条路径，不由测试脚本逐点搬船。转舵时也要测试扫过的实体。
func pilot_step(throttle: float, helm: float, brake: bool, dt: float) -> void:
	if not active or dt <= 0.0: return
	var ticks := ceili(dt*40.0)
	for tick in ticks:
		var delta := dt/ticks
		var requested := throttle*(MAX_SPEED if throttle>=0.0 else 4.0)
		var accel := 7.6 if brake else (1.65 if is_zero_approx(throttle) else 3.2)
		speed_mps = move_toward(speed_mps,0.0 if brake else requested,delta*accel)
		rudder = move_toward(rudder,clampf(helm,-1,1),delta*4.6)
		_elapsed += delta
		var yaw := rotation.y-rudder*delta*(0.48+minf(absf(speed_mps)*0.09,0.43))
		var orientation := Basis(Vector3.UP,yaw)
		var advance := -orientation.z*(speed_mps*delta)+_residual
		var next := position+advance
		if absf(rudder)>0.0001 or not is_zero_approx(speed_mps):
			var hit := _clearance(next,orientation)
			if not hit.is_empty():
				stop()
				contact_count += 1
				warning = hit
				return
			warning = ""
		_residual = advance-(next-position)
		transform = Transform3D(orientation,next)
	var strength := clampf(speed_mps/8.0,0,1)
	wake.visible = strength>0.12
	wake.scale.z = lerpf(0.50,1.0,strength)
	eye.position.y = LOW_EYE.y+0.023*strength*sin(_elapsed*2.67)

func _clearance(next: Vector3,orientation: Basis) -> String:
	if not SEA.has_point(Vector2(next.x,next.z)):
		return "已到试航界，倒车返回。"
	# 船舷外预留半个舷段的防擦带。大圆礁相切时不能只依靠物理引擎的接触恢复。
	for reef: Vector3 in coast._reefs:
		if absf(next.x-reef.x)>reef.y+4 or absf(next.z-reef.z)>reef.y+4: continue
		var relative := orientation.transposed()*Vector3(reef.x-next.x,0,reef.z-next.z)
		var guard := reef.y+0.45
		for offset in _waterline:
			if relative.distance_squared_to(offset)<guard*guard:
				return "接近灯礁，倒车退至灯列之间。"
	if test_move(Transform3D(orientation,position),next-position,null,0.028,true):
		return "前方有礁或桩，倒车让开后再转舵。"
	# 码头盒只覆盖桥板，故另查船身水线；无数据海面不能当作测得的无限深。
	var near_land := absf(next.x-Shore.CENTER.x)<260.0 and absf(next.z)<260.0
	if near_land or next.distance_squared_to(Vector3(-15616,0,-1122))<400.0:
		for offset in _waterline:
			var p := next+orientation*offset
			# 固定小艇的翘起舷板在可走甲板外，仍需让出真实船宽。
			var along := absf(p.x+10246.0)/5.35
			if along<1 and absf(p.z+124.5) < 1.52*(1.0-pow(along,3.2))+0.08:
				return "前方有系泊船，请退至潮尺外侧。"
			var y: float = coast.floor_height(p)
			if is_finite(y) and tide-y < CLEAR:
				return "浅滩或栈板，倒车回到深水。"
			var q := p-Shore.CENTER
			if near_land and absf(q.x)<256 and absf(q.z)<256:
				if tide-Inlet.bed(Vector2(q.x,q.z))<CLEAR:
					return "船底余量不足，先倒车。"
	return ""
