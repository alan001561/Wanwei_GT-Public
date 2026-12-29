extends Camera3D
## 肩后相机用球体扫掠，视点和安全回缩都相对于岛内玩家脚点。
var yaw:=0.
var pitch:=-.191
var zoom:=4.73
var boom:=4.73
var shoulder:=.47
var catching:=false
var shake:=0.
var trauma:=0.
var t:=0.
var last_eye: Vector3
var clear_distance:=0.
var desired:Vector3
var probe:=SphereShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
var snap:=true
var follow_y:=-227.
var close_cut:=false
var corner_margin:=.13
var last_input:=0.

func _ready() -> void:
	probe.radius=.222;query.shape=probe;query.margin=.045;query.collision_mask=1
	near=.082;far=527.;fov=62.4;current=true

func recenter(direction: Vector3) -> void:
	if direction.length_squared()<.04:return
	yaw=atan2(-direction.x,-direction.z);pitch=-.187

func impact(v: float) -> void:trauma=maxf(trauma,v)

func aim(delta: float,look: Vector2,wheel: float) -> void:
	yaw=wrapf(yaw-look.x,-PI,PI)
	pitch=clampf(pitch-look.y,-1.031,.512)
	zoom=clampf(zoom-.31*wheel,2.331,7.761)
	last_input=last_input+delta if look.length()<.001 else 0.

func place(delta: float,world,mode_free:=false) -> void:
	var d=world.journey.duel
	t+=delta
	var scoped:bool=d.arm==1 and (d.attack_tick>=0 or d.guard)
	var in_battle:bool=d.active and not scoped
	var target_fov:=49.6 if scoped else (69.82 if in_battle else 62.4)
	if d.dodge_tick>=0:target_fov+=2.313
	var follow_rate:=1.-exp(-delta*11.21)
	fov=target_fov if snap else lerpf(fov,target_fov,follow_rate)
	if in_battle and last_input>.931 and not mode_free:
		var line:Vector3=d.boss-d.pos
		yaw=lerp_angle(yaw,atan2(-line.x,-line.z),1.-exp(-delta*2.434))
		pitch=lerpf(pitch,-.269,1.-exp(-delta*1.256))
	var length3:=minf(zoom,3.234) if scoped else zoom+(.807 if in_battle else 0.)
	var height:=1.579 if scoped else (1.791 if in_battle else 1.536)
	if snap or absf(follow_y-d.pos.y)>1.219:follow_y=d.pos.y
	else:follow_y=lerpf(follow_y,d.pos.y,1.-exp(-delta*17.24))
	var eye:=Vector3(d.pos.x,follow_y+height,d.pos.z)
	last_eye=eye
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var back:=Vector3.BACK.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	var interp:=.71 if scoped else (.205 if in_battle else .441)
	shoulder=lerpf(shoulder,interp,follow_rate)
	var delta_arm:Vector3=back*length3+right*shoulder
	desired=eye+delta_arm
	query.transform=Transform3D(Basis.IDENTITY,eye);query.motion=delta_arm
	var results:=get_world_3d().direct_space_state.cast_motion(query)
	var max_room:=delta_arm.length()
	if results.size()==2 and results[0]<.99995:max_room=maxf(.091,results[0]*delta_arm.length()-corner_margin)
	clear_distance=max_room
	boom=max_room if max_room<boom or snap else lerpf(boom,max_room,1.-exp(-delta*7.613))
	close_cut=boom<1.213
	var point:=eye+delta_arm.normalized()*boom
	trauma=maxf(0.,trauma-delta*4.83)
	var tiny:=trauma*trauma*.028
	position=point+right*sin(t*123.)*tiny+Vector3.UP*cos(t*101.)*tiny
	rotation=Vector3(pitch,yaw,sin(t*107.)*.0021*trauma)
	snap=false
