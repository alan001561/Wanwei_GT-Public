extends CharacterBody3D

const Ground=preload("../35_ground.gd")
const WALK=4.67
const RUN=9.36
var district
var heading:=0.
var stride:=0.
var travelling:=false
var holding:=false
var basket: Node3D
var last_ok:=Ground.HOME
var played:=0.
var reset_count:=0
signal footstep(running: bool)

func place(module,p: Vector3) -> void:
	district=module
	name="35_Traveller"
	collision_layer=4
	collision_mask=3
	floor_snap_length=.423
	floor_max_angle=deg_to_rad(47.)
	floor_stop_on_slope=true
	floor_constant_speed=true
	safe_margin=.004
	var collider:=CollisionShape3D.new()
	collider.name="35_FootContact"
	var capsule:=CapsuleShape3D.new()
	capsule.radius=Ground.RADIUS
	capsule.height=Ground.HEIGHT
	collider.shape=capsule
	collider.position.y=Ground.HEIGHT*.5
	add_child(collider)
	basket=Node3D.new()
	basket.name="35_Carry"
	var item:=MeshInstance3D.new()
	item.name="35_CarvedSteamBox"
	item.mesh=module.floor_data.model("35_carry_basket")
	item.material_override=module.scene.material("base")
	item.scale=Vector3.ONE*.78
	item.position=Vector3(.413,.787,-.089)
	basket.visible=false
	basket.add_child(item)
	add_child(basket)
	set_feet(p)

func set_feet(p: Vector3) -> void:
	if district.blocked(p):p=Ground.HOME
	p.y=district.floor_height(p)
	position=p
	last_ok=position
	velocity=Vector3.ZERO
	district.set_focus(position)

func step(direction: Vector3,running: bool,delta: float) -> float:
	played+=delta
	var old:=position
	var wanted:=direction.limit_length()*(RUN if running else WALK)
	var flat:=Vector3(velocity.x,0,velocity.z)
	var accel:=36.1 if direction.length_squared()<.01 else 21.54
	flat=flat.move_toward(wanted,delta*accel)
	if flat.length_squared()>.01:
		heading=lerp_angle(heading,atan2(-flat.x,-flat.z),1.-exp(-delta*12.72))
	var next:=position+flat*delta
	if not is_finite(district.floor_height(next)):
		next.z=position.z
		if is_finite(district.floor_height(next)):flat.z=0.
		else:
			next=position+Vector3(0,0,flat.z*delta)
			if is_finite(district.floor_height(next)):flat.x=0.
			else:flat=Vector3.ZERO
	velocity.x=flat.x
	velocity.z=flat.z
	velocity.y=-.48 if is_on_floor() else maxf(-11.,velocity.y-delta*21.6)
	move_and_slide()
	var h: float=district.floor_height(position)
	if not is_finite(h) or position.y<h-.38:
		reset_count+=1
		position=last_ok
		velocity=Vector3.ZERO
	elif not district.blocked(position) and absf(position.y-h)<.34:
		last_ok=position
		last_ok.y=h
	var dist:=Vector2(position.x-old.x,position.z-old.z).length()
	travelling=dist>.002
	stride+=dist
	if stride>(1.326 if running else .891):
		stride=0.
		footstep.emit(running)
	basket.visible=holding
	if holding:
		basket.rotation.y=heading
		basket.position.y=sin(played*8.36)*(.025 if travelling else .006)
	district.set_focus(position)
	return dist

func unstick() -> void:
	if not district.blocked(position):return
	# 席案在脚下铺开时沿最短可走半径让位，不能把脚埋在桌脚中。
	for i in range(1,17):
		for j in 16:
			var angle:=j*TAU/16.
			var p:=position+Vector3(sin(angle),0,cos(angle))*float(i)*.24
			if not district.blocked(p):
				set_feet(p)
				return
	set_feet(last_ok)
