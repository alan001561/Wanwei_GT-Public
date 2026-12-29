extends SceneTree

## 回放与图形采样完全相同的导行算法。只查位置、射线、镜头空间和完成条件。
const DEMO:=preload("res://demo/36_guest.tscn")
const SHOTS:=preload("res://tests/36_samples.gd")
var demo
var fails:=0
var ray_count:=0
var minimum:=INF
var maximum:=0.
var orbits:=0
var probe:=PhysicsShapeQueryParameters3D.new()

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,why:String) -> void:
	if not ok:
		if fails<8:print("镜头失配 ",why," 落脚 ",demo.avatar.global_position-demo.area.BASE)
		fails+=1

func lens() -> void:
	var eye:Vector3=demo.avatar.global_position
	eye.y=demo.avatar.eye_height+1.507
	var box:Vector3=demo.camera.global_position
	var length:=eye.distance_to(box)
	var space:PhysicsDirectSpaceState3D=demo.get_world_3d().direct_space_state
	minimum=minf(minimum,length)
	maximum=maxf(maximum,length)
	var q:=PhysicsRayQueryParameters3D.create(eye,box,3)
	check(space.intersect_ray(q).is_empty(),"眼点被挡")
	probe.transform=Transform3D(Basis.IDENTITY,box)
	check(space.intersect_shape(probe,1).is_empty(),"相机球与墙地相交")
	check(length>.076 and length<=5.18,"臂长")
	ray_count+=1

func trail(step:float,low:bool) -> void:
	SHOTS.SOAK.prepare(demo,low,true)
	var idx:=0
	var begin:float=demo.avatar.odometer
	var count:=0
	var down:=0
	var up:=0
	for j in range(14000):
		var dt:=step if step>0 else [.011,.014,.023,.059,.017,.042,.031][j%7] as float
		var y:float=demo.avatar.global_position.y
		idx=SHOTS.follow(demo,idx,dt)
		var diff:float=demo.avatar.global_position.y-y
		if diff<-.12:down+=1
		if diff>.12:up+=1
		count+=1
		lens()
		if idx==SHOTS.COURSE.size():break
		if fails>12:break
	check(idx==SHOTS.COURSE.size(),"采样导行未到终点")
	check(up==80 and down==80 and demo.avatar.global_position.distance_to(demo.area.BASE)<.74,"采样逆向下梯回庭")
	print("预演时步 ",step if step>0. else "交替","　低档 ",low,"　目标 ",idx," / ",SHOTS.COURSE.size(),
		"　推进 ",count," 步　行进 %.3f 米"%(demo.avatar.odometer-begin),"，升 ",up,"，降 ",down)

func _run() -> void:
	demo=DEMO.instantiate()
	demo.set_meta("_36_isolated",true)
	root.add_child(demo)
	await physics_frame
	await physics_frame
	var ball:=SphereShape3D.new()
	ball.radius=.065
	probe.shape=ball
	probe.collision_mask=3
	trail(1./60.,false)
	trail(1./30.,true)
	trail(.05,false)
	trail(0.,true)
	# 急转测试允许按机位重置。它不参与实际里程。
	demo.desired_distance=5.16
	for q in [Vector3(103,3.2,-32.54),Vector3(104.156,3.2,-29.1),Vector3(31,-1.91,-39.5),
			Vector3(80,5,-24),Vector3(80,-3.2,-24),Vector3(41,-1.12,-24),Vector3(0,0,-8),
			Vector3(2037.58,-72,736),Vector3(480,-60,2037.58)]:
		var loc:Vector3=demo.area.BASE+q
		check(not demo.area.blocked(loc),"预设急转点")
		demo.avatar.place(loc)
		for j in range(16):
			demo.yaw=wrapf(float(j)*PI*.875,-PI,PI)
			for pitch in [-1.25,-.226,.49]:
				demo.pitch=pitch
				demo._camera(1./30.)
				lens()
				orbits+=1
	print("镜头中心线与半径 0.065 米球检查 ",ray_count,"，急转 ",orbits,"，眼点距离 %.4f 至 %.4f 米，异常 %d"%[minimum,maximum,fails])
	print("无窗口运动与避障测试。时步是预设输入，未测显卡帧间隔。")
	await demo.audio.drain()
	demo.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
