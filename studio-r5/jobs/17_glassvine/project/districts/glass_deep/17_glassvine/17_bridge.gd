extends Node3D

const N:=30
const STRIDE:=.8
const STARTS:=[8.,36.]
const DECK_HALF:=3.18
var heights:PackedFloat32Array
var velocity:PackedFloat32Array
var boards:Array[Node3D]=[]
var racks:Array[Node3D]=[]
var fruit:Array[Node3D]=[]
var knots:Array[Node3D]=[]
var rails:Array[Node3D]=[]
var posts:Array[Node3D]=[]
var frames:Array[Node3D]=[]
var deck_shape:ConcavePolygonShape3D
var rail_shape:ConcavePolygonShape3D
var time:=0.
var idle:=false
var load_strength:=0.
var last_boot:=-1
var grade_for:Array
var fruit_sites:Array[Vector3]=[]

func build(maker:Callable,grades:Array) -> void:
	grade_for=grades
	heights.resize(2*(N+1))
	velocity.resize(2*(N+1))
	for s in 2:
		for i in N+1:
			var j:=s*(N+1)+i
			heights[j]=_rest(i)
			if i<N:
				boards.append(maker.call(self,"plank_"+str((i*5+s*7)%4),Vector3.ZERO))
				for side in [-1,1]:
					rails.append(maker.call(self,"rope",Vector3.ZERO))
			if i%3==0:
				for side in [-1,1]:posts.append(maker.call(self,"post",Vector3.ZERO))
			if i in [5,15,25]:
				for side in [-1,1]:
					var socket:=Node3D.new()
					socket.name="17_架_%02d"%(racks.size()+1)
					add_child(socket)
					socket.rotation.y=-side*PI*.5
					var grade:int=grades[racks.size()]
					frames.append(maker.call(socket,"trellis",Vector3.ZERO))
					fruit.append(maker.call(socket,"bunch_"+str(grade),Vector3.ZERO))
					knots.append(maker.call(socket,"knot_"+str(grade),Vector3.ZERO))
					racks.append(socket)
					fruit_sites.append(Vector3(side*2.52,heights[j],-STARTS[s]-i*STRIDE))
	var body:=StaticBody3D.new()
	body.name="17_板沿与护索"
	add_child(body)
	deck_shape=ConcavePolygonShape3D.new()
	rail_shape=ConcavePolygonShape3D.new()
	for shape in [deck_shape,rail_shape]:
		shape.backface_collision=true
		var part:=CollisionShape3D.new()
		part.shape=shape
		body.add_child(part)
	_rebuild()

func _rest(i:int) -> float:
	return 0. if i==0 or i==N else -.69*sin(PI*i/N)

func sample(p:Vector3) -> float:
	if absf(p.x)>DECK_HALF or p.y< -3.2 or p.y>2.45:return -INF
	for s in 2:
		var d:float=-p.z-STARTS[s]
		if d<0. or d>N*STRIDE:continue
		var t:=d/STRIDE
		var i:=mini(N-1,floori(t))
		var k:=s*(N+1)+i
		return lerpf(heights[k],heights[k+1],t-i)
	return -INF

func animate(dt:float,focus:Vector3) -> void:
	if focus.distance_squared_to(Vector3(0,0,-34))>105.*105.:
		if not idle:
			for j in heights.size():
				heights[j]=_rest(j%(N+1))
				velocity[j]=0.
			idle=true
			_rebuild()
		return
	idle=false
	time=fmod(time+dt,TAU*100.)
	var over:=is_finite(sample(focus))
	var foot:=floori(-focus.z/STRIDE) if over else -1
	if last_boot!=foot and over:
		var span:=0 if foot<40 else 1
		var phase:=roundi((-focus.z-float(STARTS[span]))/STRIDE)
		if phase>0 and phase<N:velocity[span*(N+1)+phase]-=.105
	last_boot=foot
	load_strength=move_toward(load_strength,1. if over else 0.,dt*5.)
	for s in 2:
		for i in range(1,N):
			var phase:=sin(i*PI/N)
			var z:float=-STARTS[s]-i*STRIDE
			var k:=s*(N+1)+i
			var d:=absf(z-focus.z)
			var load_y:float=.195*load_strength*exp(-d*d/18.) if focus.y>-3.2 else 0.
			var target:float=_rest(i)+phase*(.022*sin(time*1.39+.31*i+s)-load_y)
			velocity[k]+=((target-heights[k])*68.-velocity[k]*10.7)*dt
			heights[k]+=velocity[k]*dt
	_rebuild()

func _rebuild() -> void:
	var verts:=PackedVector3Array()
	var edges:=PackedVector3Array()
	var post_ix:=0
	var rack_ix:=0
	for s in 2:
		for i in N+1:
			var j:=s*(N+1)+i
			var z:float=-STARTS[s]-i*STRIDE
			var h:=heights[j]
			if i<N:
				var dh:=heights[j+1]-h
				var q:=s*N+i
				var slope:=atan2(dh,STRIDE)
				var b:=Basis(Vector3.RIGHT,slope)*Basis.from_scale(Vector3(1,1,sqrt(STRIDE*STRIDE+dh*dh)/STRIDE))
				boards[q].transform=Transform3D(b,Vector3(0,h+.5*dh,z-.4))
				var left:=Vector3(-DECK_HALF,h,z)
				var right:=Vector3(DECK_HALF,h,z)
				var next:=Vector3(0,dh,-STRIDE)
				verts.append_array(PackedVector3Array([left,left+next,right,right,left+next,right+next]))
				for side in 2:
					var sign17:=side*2-1
					var end:=Vector3(2.948*sign17,h,z)
					rails[2*q+side].transform=Transform3D(b,end)
					var origin:=Vector3(2.79*sign17,h,z)
					var upper:=origin+Vector3.UP*1.05
					edges.append_array(PackedVector3Array([origin,upper,origin+next,upper,upper+next,origin+next]))
			if i%3==0:
				for sign17 in [-1,1]:
					posts[post_ix].position=Vector3(2.949*sign17,h,z)
					post_ix+=1
			if i in [5,15,25]:
				for sign17 in [-1,1]:
					racks[rack_ix].position=Vector3(2.924*sign17,h,z)
					racks[rack_ix].rotation.x=0.
					fruit_sites[rack_ix].y=h
					rack_ix+=1
	deck_shape.set_faces(verts)
	rail_shape.set_faces(edges)

func show_cuts(timers:Array) -> void:
	for i in fruit.size():
		fruit[i].visible=timers[i]<=0.
