extends RefCounted
## 供演示和宿主接入的局部移动器。外部传入角色碰撞体，不拥有角色外观和输入。
const A=preload("24_atlas.gd")
const Geo=preload("24_strata.gd")
const STEP:=1./60.
const WALK:=5.45
const DASH:=10.35
const BODY_WIDTH:=.32
const BODY_HEIGHT:=1.78
const SKIN:=.009
signal footfall(ground:Vector3)
signal takeoff(point:Vector3)
signal touchdown(point:Vector3)
var body:CharacterBody3D
var zone:Node3D
var feet:=A.START
var land_y:=A.START.y
var lift:=0.0
var climb_rate:=0.0
var velocity:=Vector3.ZERO
var facing:=Vector3.FORWARD
var sailing:=false
var lock:=false
var air_seconds:=0.0
var stride:=0.
var bump_count:=0
var edge_count:=0
var landings:=0
var snags:=0
var route_distance:=0.
var sample_count:=0
var recovery_count:=0
var gate_hit:=""
var peak:=0.
var last_wind:Dictionary={}
var _column:=PhysicsShapeQueryParameters3D.new()
var _clearance:=CapsuleShape3D.new()

func bind(module:Node3D,capsule:CharacterBody3D) -> void:
	zone=module
	body=capsule
	_clearance.radius=BODY_WIDTH
	_column.shape=_clearance
	_column.collision_mask=2|4
	_column.collide_with_areas=false
	_column.margin=SKIN+.013
	resume()

func resume() -> void:
	reseat(zone.bag.safe)

func reseat(where:Vector3) -> void:
	var y:float=zone.floor_height(where)
	if not is_finite(y) or zone.blocked(where):
		where=A.START
		y=A.START.y
		recovery_count+=1
	feet=Vector3(where.x,y,where.z)
	body.global_position=zone.to_global(feet)
	land_y=y
	zone.bag.safe=feet
	lift=0.
	climb_rate=0.
	air_seconds=0.
	velocity=Vector3.ZERO
	sailing=false
	lock=false
	last_wind={}
	zone.set_focus(feet)

func release() -> void:
	if sailing: lock=true
	sailing=false
	velocity=Vector3.ZERO
	climb_rate=minf(0.,climb_rate)

func _can_step(v:Vector3) -> float:
	# 只用上一次脚下那一层的高度查下一步，飞到桥洞上方也不吸附桥面。
	var y:float=zone.floor_height(Vector3(v.x,land_y,v.z))
	if not is_finite(y) or absf(y-land_y)>.54: return -INF
	var here:=Vector3(v.x,y,v.z)
	if not zone.stop_gate(here).is_empty(): return -INF
	for d in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var edge:Vector3=here+d*(BODY_WIDTH+.042)
		var h:float=zone.floor_height(edge)
		if not is_finite(h) or absf(h-y)>.62: return -INF
	return y

func _flight_clear(ground:Vector3,altitude:float) -> bool:
	# 从落点脚底一直量到空中头顶。跳过单个枝杈再硬把身位推回去会造成落地抖动。
	# 一次竖向胶囊查询覆盖整个退路，树干、横枝、旗杆、桥索均采用本区实际碰撞面。
	_clearance.height=BODY_HEIGHT+altitude
	_column.transform=zone.global_transform*Transform3D(Basis.IDENTITY,ground+Vector3.UP*(.907+altitude*.5))
	for hit in zone.get_world_3d().direct_space_state.intersect_shape(_column,12):
		if zone.is_ancestor_of(hit.collider): return false
	return true

func _move(goal:Vector3,h:float) -> bool:
	var target:=Vector3(goal.x,h+lift,goal.z)
	var delta:=zone.to_global(target)-body.global_position
	if delta.length_squared()<.000000008:
		feet=target
		land_y=h
		return true
	var contact:=body.move_and_collide(delta,false,SKIN,false,4)
	var margin_hit:=false
	if not contact:
		# 贴帘重新起步时，单步可能短于皮距，实体扫掠尚未报接触而净空已不足。
		# 只在关闭的帘前补一次不移动身位的探测，探测长度不计入位移。
		var near_gate:String=zone.stop_gate(target,1.)
		if not near_gate.is_empty():
			var outward:Vector3=zone.global_basis*A.GATES[near_gate][1]
			if delta.dot(outward)>0. and zone.blocked(target):
				var probe:=body.move_and_collide(outward*SKIN*2.,true,SKIN,false,4)
				if probe and (probe.get_collider() as CollisionObject3D).collision_layer==4:
					contact=probe
					margin_hit=true
	if contact:
		bump_count+=1
		var axis:Vector3=zone.global_basis.inverse()*contact.get_normal()
		var slip:=Vector3.ZERO if margin_hit else contact.get_remainder().slide(contact.get_normal())
		if axis.y<-.15:
			climb_rate=minf(0,climb_rate)
		if sailing:
			sailing=false
			lock=true
		velocity=Geo.flat(velocity.slide(axis))
		if slip.length()>.001:
			body.move_and_collide(slip,false,SKIN,false,4)
		var new:Vector3=zone.to_local(body.global_position)
		# 界帘麻索的扫掠终点可能已进入净空查询的余量。仅从本步朝帘的分量中
		# 留出至多一个皮距，保留沿帘滑动，不会把静止身位反向推走。
		var barrier:=contact.get_collider() as CollisionObject3D
		if barrier!=null and barrier.collision_layer==4 and zone.is_ancestor_of(barrier):
			var inward:=Geo.flat(axis).normalized()
			new+=inward*clampf((feet-new).dot(inward),0.,SKIN)
		var at:=_can_step(new)
		if is_finite(at) and not zone.blocked(Vector3(new.x,at,new.z)):
			land_y=at
			feet=Vector3(new.x,at+lift,new.z)
			if axis.y<-.16 and new.y<feet.y:
				feet.y=maxf(at,new.y)
				lift=feet.y-at
		else:
			snags+=1
			feet.y=land_y+lift
		body.global_position=zone.to_global(feet)
		return false
	land_y=h
	feet=zone.to_local(body.global_position)
	return true

func _substep(dt:float,wish:Vector3,hold:bool,rush:bool) -> void:
	var start:=feet
	var ground:=Vector3(feet.x,land_y,feet.z)
	var field:Dictionary=zone.land.wind_at(feet)
	last_wind=field
	if not hold and lift<=0.002: lock=false
	if not hold or field.is_empty() or (not field.is_empty() and wish.dot(field.d)<-.56):
		if sailing:
			lock=true
			climb_rate=minf(.36,climb_rate)
		sailing=false
	elif not lock and not sailing and lift<=.002 and field.q<.80 and field.left>3.5:
		sailing=true
		climb_rate=2.75
		air_seconds=0
		takeoff.emit(feet)
	var wanted:=wish*(DASH if rush else WALK)
	var was_air:=lift>.002 or sailing
	if sailing:
		air_seconds+=dt
		var downwind:Vector3=field.d
		var steer:=wish.slide(downwind)
		var speed:float=field.speed*(.84+.21*maxf(0,wish.dot(downwind)))
		var cross:Vector3=Geo.flat(field.at-ground)
		wanted=downwind*speed+steer*4.4+cross.limit_length(2.85)*1.34
		var peak_at:float=field.h+.24*sin(PI*field.q)
		climb_rate=move_toward(climb_rate,clampf((peak_at-lift)*4.1,-4.35,5.6),17.0*dt)
		if field.q>.962 or air_seconds>24.:
			lock=true
			sailing=false
		var deferred:float=lift+climb_rate*dt
		lift=maxf(.021,deferred) if sailing else maxf(0,deferred)
	elif lift>0.0:
		air_seconds+=dt
		climb_rate=maxf(climb_rate-13.3*dt,-4.68)
		lift=maxf(0,lift+climb_rate*dt)
	else:
		climb_rate=0.
	peak=maxf(peak,lift)
	velocity=velocity.move_toward(wanted,dt*(29.0 if sailing else (15.2 if lift>.001 else (32.0 if wish.length_squared()>.01 else 41.))))
	if velocity.length_squared()>.032:
		facing=velocity.normalized()
	var goal:=ground+velocity*dt
	var h:=_can_step(goal)
	if not is_finite(h):
		edge_count+=1
		sailing=false
		if hold: lock=true
		climb_rate=minf(.0,climb_rate)
		# 崖口反向时保留沿岩壁方向的速度，越过尽头则收风贴回上一个落脚面。
		var x:=Vector3(goal.x,land_y,ground.z)
		var z:=Vector3(ground.x,land_y,goal.z)
		var hx:=_can_step(x)
		var hz:=_can_step(z)
		if is_finite(hx) and (not is_finite(hz) or absf(velocity.x)>=absf(velocity.z)):
			goal=x
			h=hx
			velocity.z=0
		elif is_finite(hz):
			goal=z
			h=hz
			velocity.x=0
		else:
			goal=ground
			h=land_y
			velocity=Vector3.ZERO
	if (was_air or lift>.002) and not _flight_clear(Vector3(goal.x,h,goal.z),lift):
		# 升起时同样要给落脚位置留净空，不允许从上方落进炉膛或树身。
		# 降到零的最后一个子步也要检查，桥索边的侧向余速不能挤进皮距。
		goal=ground
		h=land_y
		lift=minf(lift,maxf(0.,start.y-land_y))
		lock=true
		sailing=false
		climb_rate=minf(0,climb_rate)
		bump_count+=1
		velocity=Vector3.ZERO
	_move(goal,h)
	sample_count+=1
	if not feet.is_finite() or not A.owns(feet) or not is_finite(zone.floor_height(Vector3(feet.x,land_y,feet.z))):
		reseat(zone.bag.safe)
		recovery_count+=1
		return
	var travelled:=feet.distance_to(start)
	route_distance+=travelled
	if lift<=.002 and not sailing:
		if was_air:
			landings+=1
			touchdown.emit(feet)
		lift=0
		climb_rate=0
		air_seconds=0
		if not zone.blocked(feet):
			zone.bag.safe=Vector3(feet.x,land_y,feet.z)
		stride+=travelled
		if stride>(2.27 if rush else 1.74):
			stride=0.
			footfall.emit(feet)

func move(dt:float,input:Vector3,hold:bool,rush:bool) -> void:
	if not is_finite(dt) or dt<=0: return
	var wish:=Geo.flat(input).limit_length() if input.is_finite() else Vector3.ZERO
	var time:=minf(dt,.50)
	var count:=ceili(time/STEP)
	for i in count:
		_substep(time/count,wish,hold,rush)
	zone.set_focus(feet)
