extends CharacterBody3D

## 运动体接受宿主演员。没有演员时保留相机与物件，不构造人物外形。
signal foot(q: Vector3, side: int, kind: String, damp: float, angle: float)
signal turn_blocked(what: String)
const RADIUS := 0.29
const HEIGHT := 1.74
const WALK := 3.26
const FAST := 5.82
var district
var socket: Marker3D
var rig: Node3D
var carry: Marker3D
var bottom := 0.0
var odometer := 0.0
var since_foot := 0.0
var left := -1
var facing := 0.0
var damp := 0.0
var eye_height := 0.0
var stride_phase := 0.0
var hit := ""
var surface := ""
var last_step := 0.0
var walked_steps := 0

func start(owner, p: Vector3) -> void:
	district=owner
	name="36_行走体"
	collision_layer=4
	collision_mask=2
	floor_snap_length=.19
	safe_margin=.003
	var s:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.height=HEIGHT
	shape.radius=RADIUS
	s.position=Vector3.UP*(HEIGHT*.5)
	s.shape=shape
	add_child(s)
	socket=Marker3D.new()
	socket.name="36_slatequay_Actor"
	add_child(socket)
	carry=Marker3D.new()
	carry.name="36_slatequay_Carry"
	carry.position=Vector3(.338,.973,-.362)
	socket.add_child(carry)
	place(p)

func accept_actor(external: Node3D) -> bool:
	if external==null or rig!=null:
		return false
	if external.get_parent()!=null:
		external.reparent(socket,false)
	else:
		socket.add_child(external)
	rig=external
	return true

func place(p: Vector3) -> void:
	if district.blocked(p):
		p=district.BASE
	global_position=Vector3(p.x,district.floor_height(p),p.z)
	bottom=global_position.y
	eye_height=bottom
	velocity=Vector3.ZERO
	# 落到新档位置时，清除上次脚步的余量，防止下一帧在另一层踏出旧水印。
	hit=""
	surface=""
	since_foot=0.
	left=-1
	last_step=0.
	damp=0.
	stride_phase=0.
	carry.position.y=.973
	carry.rotation.z=0.
	district.set_focus(global_position)

func _step(delta_pos: Vector3) -> bool:
	var from:=global_position
	var wish:=from+delta_pos
	var ground: float=district.floor_height(wish)
	if ground==-INF or absf(ground-from.y)>.219:
		hit="岸沿"
		return false
	wish.y=ground
	hit=district.ground.obstacle(wish-district.BASE,RADIUS,HEIGHT)
	if hit!="":
		return false
	# 校对实墙，地面使用完全相同的三角剖分求脚底。斜面和逐级落差分别提交。
	var move:=wish-from
	var block:=move_and_collide(move,true,.002)
	if block!=null:
		hit="实墙"
		return false
	move_and_collide(move,false,.002)
	bottom=global_position.y
	last_step=bottom-from.y
	var dx:=Vector2(global_position.x-from.x,global_position.z-from.z).length()
	odometer+=dx
	since_foot+=dx
	return true

func advance(move: Vector3, fast: bool, delta: float) -> void:
	var burden: float=0.82 if district.stage in [1,3,4] else 1.0
	var target:=move.limit_length(1.0)*(FAST if fast else WALK)*burden
	velocity=velocity.move_toward(target,delta*(19.5 if move.length_squared()>0.01 else 25.0))
	var motion:=velocity*delta
	motion.y=0.0
	var steps:=maxi(1,ceili(motion.length()/.118))
	var piece:=motion/steps
	var old:=odometer
	if motion.length_squared()>.0000001:
		for i in range(steps):
			if not _step(piece):
				var sliding:=false
				if absf(piece.x)>.00001 and absf(piece.z)>.00001:
					sliding=_step(Vector3(piece.x,0,0)) or _step(Vector3(0,0,piece.z))
				if not sliding:
					turn_blocked.emit(hit)
					break
		facing=lerp_angle(facing,atan2(-velocity.x,-velocity.z),1.0-exp(-14.0*delta))
	socket.rotation.y=facing
	eye_height=lerpf(eye_height,bottom,1.0-exp(-18.4*delta))
	var length_now:=odometer-old
	var len_step: float=.577 if surface=="石阶" else .658
	stride_phase+=PI*length_now/len_step
	damp=maxf(0.0,damp-delta*.037)
	if since_foot>=len_step:
		since_foot=fmod(since_foot,len_step)
		walked_steps+=1
		var info:={"ask":true}
		district.ground.sample(global_position-district.BASE,info)
		surface=info.get("kind","巷")
		var p:=global_position+Vector3(.103*left,0,0).rotated(Vector3.UP,facing)
		var h: float=district.floor_height(p)
		if h!=-INF:
			p.y=h
			if surface!="屋内" and surface!="木廊":
				damp=maxf(damp,maxf(district.rain*.75,district.wetness*.207))
				if district.film_at(p-district.BASE)!=-INF:damp=1.
			foot.emit(p,left,surface,damp,facing)
		left=-left
		damp*=.935
	var pace: float=minf(1,velocity.length()/WALK)
	carry.position.y=.973+sin(stride_phase*2)*.019*pace
	carry.rotation.z=cos(stride_phase)*.074*pace
	if rig and rig.has_method("set_quay_motion"):
		rig.call("set_quay_motion",velocity,district.stage,eye_height-bottom)
	district.set_focus(global_position)
