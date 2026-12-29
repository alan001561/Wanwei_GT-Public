# 行走体只提供运动、摄像碰撞和宿主人形挂点，无人物外观资源。
extends CharacterBody3D
const Geo = preload("41_ground.gd")
const Clearance = preload("41_camera_clearance.gd")
const EYE := 1.465
const WALK := 4.05
const RUN := 8.85
const EPS := .021
var area: Node3D
var lens: Camera3D
var hanger: Marker3D
var character: Node3D
var yaw := 0.0
var pitch := -.128
var zoom := 3.157
var camera_distance := 3.157
var inertia := Vector2.ZERO
var stride := 0.0
var heading := 0.0
var step_total := 0.0
var stop_reason := ""
var last_floor := 0.0
var moving := false
var running := false
var auto_walk := false
var _query := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var sight := Clearance.new()
signal footstep(is_fast:bool)

func start(district: Node3D) -> void:
	area=district
	position=area.ORIGIN
	floor_max_angle=deg_to_rad(38.0)
	collision_mask=1
	collision_layer=2
	var col:=CollisionShape3D.new()
	var hull:=CapsuleShape3D.new()
	hull.height=Geo.HEIGHT
	hull.radius=Geo.RADIUS
	col.shape=hull
	col.position.y=Geo.HEIGHT*.5+EPS
	col.name="41_TravelCapsule"
	add_child(col)
	hanger=Marker3D.new()
	hanger.name="41_ActorSocket"
	add_child(hanger)
	lens=Camera3D.new()
	lens.name="41_Follow"
	lens.near=.09
	lens.far=1630
	lens.fov=62.0
	lens.current=true
	add_child(lens)
	_sphere.radius=.209
	_query.shape=_sphere
	_query.collision_mask=1
	_query.exclude=[get_rid()]
	_query.margin=.013
	view_update(0.0,true)

func attach_actor(actor: Node3D) -> void:
	if not is_instance_valid(actor) or actor==character:return
	if is_instance_valid(character) and character.get_parent()==hanger:hanger.remove_child(character)
	if actor.get_parent():actor.reparent(hanger,false)
	else:hanger.add_child(actor)
	character=actor
	character.position=Vector3.ZERO

func look(change: Vector2) -> void:
	yaw=wrapf(yaw-change.x,-PI,PI)
	pitch=clampf(pitch-change.y,-1.08,.569)

func view_update(delta: float, snap:=false) -> void:
	var basis3:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var anchor:=Vector3.UP*EYE
	# 独立开场稍靠左，桂柱之间能同时望见麦粉摊的红帷和案面。宿主接入人物后沿用右肩位。
	var offset:=basis3.z*zoom+basis3.x*(.43 if character!=null else -.35)
	var length:=offset.length()
	var goal:=length
	if is_inside_tree() and not snap:
		_query.transform=Transform3D(Basis.IDENTITY,global_position+anchor)
		_query.motion=offset
		var result:=get_world_3d().direct_space_state.cast_motion(_query)
		if result.size()>0 and result[0]<1.0: goal=clampf(result[0]*length-.084,.174,length)
		goal=sight.limit(area.view,position-area.ORIGIN+anchor,offset,basis3,lens,goal)
	camera_distance=goal if snap or goal<camera_distance else lerpf(camera_distance,goal,1.0-exp(-delta*6.7))
	lens.position=anchor+offset.normalized()*camera_distance
	lens.basis=basis3
	if character!=null:character.visible=camera_distance>.682

func stop() -> void:
	inertia=Vector2.ZERO
	velocity=Vector3.ZERO
	moving=false
	auto_walk=false
	running=false

func _test_piece(offset: Vector3) -> bool:
	var before:=position
	var dest:=before+offset
	var ground_y: float=area.floor_height(dest)
	if not is_finite(ground_y) or absf(ground_y-before.y)>Geo.STEP+.0009:
		stop_reason="无落脚面"
		return false
	dest.y=ground_y
	var local: Vector3=dest-area.ORIGIN
	stop_reason=area.ground.reason(local,local.y)
	if not stop_reason.is_empty():return false
	var lift:=maxf(0,ground_y-before.y)
	if lift>.084:
		var head:=move_and_collide(Vector3.UP*lift,true,.001,false)
		if head!=null:
			stop_reason="净高不足"
			return false
		position.y=ground_y
	var motion:=dest-position
	var hit:=move_and_collide(motion,false,.001,false)
	if hit!=null:
		var normal:=hit.get_normal()
		if normal.y<.672 or hit.get_remainder().length()>.052:
			position=before
			stop_reason="实体碰撞 %s"%normal
			return false
	position=dest
	last_floor=ground_y
	var walked:=before.distance_to(position)
	stride+=walked
	step_total+=walked
	if stride>(1.917 if running else 1.539):
		stride=0.0
		footstep.emit(running)
	return true

func step_by(shift: Vector3, slide:=true) -> bool:
	if not shift.is_finite():return false
	var count:=maxi(1,ceili(shift.length()/.235))
	var begin:=position
	for j in count:
		var piece:=(begin+shift*((j+1.0)/count))-position
		piece.y=0.0
		if piece.length_squared()>.24*.24:piece=piece.limit_length(.235)
		if not _test_piece(piece):
			if slide and absf(piece.x)>.00001 and absf(piece.z)>.00001:
				if _test_piece(Vector3(piece.x,0,0)) or _test_piece(Vector3(0,0,piece.z)):continue
			return false
	return true

func drive(stick: Vector2, fast: bool, seconds: float) -> void:
	if auto_walk:stick.y=-1
	var speed:=RUN if fast or auto_walk else WALK
	var desired:=stick.limit_length(1)*speed
	inertia=inertia.move_toward(desired,(31.0 if stick.length()>.05 else 41.0)*seconds)
	var unit_dir:=Basis(Vector3.UP,yaw)*Vector3(inertia.x,0,inertia.y)
	running=fast or auto_walk
	moving=unit_dir.length_squared()>.006
	if moving:
		heading=lerp_angle(heading,atan2(-unit_dir.x,-unit_dir.z),1.0-exp(-seconds*14.1))
		hanger.rotation.y=heading
		if not step_by(unit_dir*seconds):auto_walk=false
	if character!=null and character.has_method("set_locomotion"):character.call("set_locomotion",inertia.length(),running)
	area.set_focus(position)
	view_update(seconds)
