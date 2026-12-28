extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/12_salt/module.tscn")
const R := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const Festival := preload("res://districts/glass_tide/modules/12_salt/festival/landmark.gd")
const O := R.ORIGIN
var salt = Scene.instantiate()
var space: PhysicsDirectSpaceState3D
var person := CapsuleShape3D.new()
var camera := SphereShape3D.new()
var checks := 0
var errors := 0
var sweeps := 0
var distance := 0.0
var max_step := 0.0
var worst_floor := 0.0
var bad_rays := 0
var retracted := 0
var min_arm := 3.2
var turns := 0

func _initialize() -> void:
	person.radius = 0.34
	person.height = 1.8
	camera.radius = 0.16
	call_deferred("verify")

func expect(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		if errors<15:
			push_error(label)
		errors += 1

func sweep(shape: Shape3D,from: Vector3,to: Vector3) -> float:
	sweeps += 1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY,from)
	if not space.intersect_shape(q,1).is_empty():
		return 0
	q.motion = to-from
	return space.cast_motion(q)[0]

func foot(at: Vector2) -> Vector3:
	var p := O+Vector3(at.x,0,at.y)
	p.y = salt.floor_height(p)
	return p

func walk(a: Vector2,b: Vector2) -> void:
	var length := a.distance_to(b)
	var steps := ceili(length/0.22)
	var previous := foot(a)
	distance += length
	for i in range(1,steps+1):
		var p := foot(a.lerp(b,i/float(steps)))
		expect(is_finite(p.y) and not salt.blocked(p),"地表 "+str(p-O))
		var off := Vector3.UP*0.928
		expect(sweep(person,previous+off,p+off)>0.999,"擦碰 "+str(p-O))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.1,p-Vector3.UP*0.33))
		expect(not hit.is_empty(),"落空 "+str(p-O))
		if not hit.is_empty():
			worst_floor = maxf(worst_floor,absf(hit.position.y-p.y))
			if absf(hit.position.y-p.y)>=0.02:
				if bad_rays<12:
					print("support mismatch ",p-O," hit=",hit.position-O," shape=",hit.shape)
				bad_rays += 1
		max_step = maxf(max_step,absf(p.y-previous.y))
		previous = p

func turn(at: Vector2) -> void:
	var eye := foot(at)+Vector3.UP*1.55
	for angle in 24:
		var back := Vector3.BACK.rotated(Vector3.UP,TAU*angle/24)
		var arm := back*3.2+Vector3.UP*0.77
		var t := sweep(camera,eye,eye+arm)
		if t<1:
			retracted += 1
			min_arm = minf(min_arm,3.2*t)
		expect(t>0.19,"镜头起点或净空不足 "+str(at))
		turns += 1

func walking() -> void:
	for x: float in [-71,-41]:
		var a := Vector2(x,-54)
		var b := Vector2(x,40)
		walk(a,b)
		walk(b,a)
		for z: float in R.ROWS:
			# 接近右侧池沿，尝试入池，被拦后沿原路径撤回；左右均检。
			var c := Vector2(x,z)
			for s: float in [-1,1]:
				var p := c+Vector2.RIGHT*s*1.83
				walk(c,p)
				var q := c+Vector2.RIGHT*s*2.61
				var offset := Vector3.UP*0.928
				expect(salt.blocked(foot(q)) and sweep(person,foot(p)+offset,foot(q)+offset)<1,"误入池")
				turn(p)
				walk(p,c)
				walk(c,c+Vector2.DOWN*s*0.8)
				walk(c+Vector2.DOWN*s*0.8,c)
			turn(c)
	for z: float in [-54,0,40]:
		var a := Vector2(-122 if z==40 else 0,z)
		var b := Vector2(140,z)
		walk(a,b)
		walk(b,a)
	for z: float in R.ROWS:
		walk(Vector2(-11.96,z-2),Vector2(-11.96,z+2))
		walk(Vector2(-11.96,z+2),Vector2(-11.96,z-2))
	for p: Vector2 in [Vector2(17,-12),Vector2(81,0),Vector2(90.8,2.6),Vector2(136,0),Vector2(-116,40)]:
		turn(p)
	expect(worst_floor<0.02 and max_step<0.08,"落脚误差或台阶异常")
	print("walk m=",distance," max_step_m=",max_step," bad_rays=",bad_rays," foot_ray_error_m=",worst_floor," turns=",turns,
		" clipped_camera_arms=",retracted," shortest_safe_arm_m=",min_arm," sweeps=",sweeps)

func pans() -> void:
	var arrays: Array = salt.site.get_node("BrineMirrors").mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tags: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var edges := 0
	var corners := 0
	var falls := 0
	for col in 3:
		for z: float in R.ROWS:
			var x: float = R.BASINS[col]
			var y := R.brine(col)
			var pan := Vector3(x,y,z)
			var center := 0
			var bank := 0
			var stream := 0
			var start := x-10.0 if col==0 else x-11.88
			var end := x-9.18 if col==0 else x-10.87
			var height := y+(0.44 if col==0 else 0.27)
			for k in verts.size():
				var v := verts[k]
				if absf(v.x-x)>12.01 or absf(v.z-z)>9.51:
					continue
				if tags[k].a>0.4:
					expect(absf(v.y-y)<0.0001 and absf(tags[k].a-0.5-0.25*col)<0.005,"卤池平面或盐度")
					expect(uv[k].distance_to(Vector2(v.x-x,v.z-z))<0.0001,"池局部坐标")
					if v.is_equal_approx(pan):
						center += 1
					else:
						bank += 1
				elif tags[k].a>0.26 and v.x>=start-0.001 and v.x<=end+0.001:
					expect(v.y<=height+0.0001 and v.y>=y-0.0001,"落水反坡")
					if stream==0:
						expect(absf(v.y-height)<0.0001,"水头")
					if stream%4==3:
						expect(absf(v.y-height)<0.0001 and absf(verts[k-1].y-verts[k-2].y)<0.0001,"落水断段")
						height = verts[k-1].y
					stream += 1
			expect(center==8 and bank==16 and stream==24 and absf(height-y)<0.0001,"水路接缝 "+str(pan))
			falls += stream/4
			for sx: float in [-1,1]:
				for sz: float in [-1,1]:
					var out := pan+Vector3(12.0*sx,0.15,9.5*sz)
					var back := out-Vector3(sx,0,sz)*0.46
					var result := space.intersect_ray(PhysicsRayQueryParameters3D.create(O+out,O+back))
					expect(not salt.blocked(O+out) and salt.blocked(O+back) and not result.is_empty(),"池切角")
					if not result.is_empty():
						expect(absf(result.position.distance_to(O+out)-0.3*sqrt(2.0))<0.02,"八角碰撞面")
					corners += 1
			for d: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
				var edge := pan+d*(12.7 if d.x else 10.2)+Vector3.UP*0.17
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(O+edge+d*0.39,O+edge-d*0.24))
				expect(not hit.is_empty() and hit.position.distance_to(O+edge)<0.02,"池直边")
				edges += 1
	print("pans=9 y=3.02/2.54/2.06 cascade_segments=",falls," octagon_corners=",corners," straight_edges=",edges)

func contact(mesh: TriangleMesh,p: Vector3,lower: float,upper: float,dy: float) -> void:
	var hit := mesh.intersect_segment(p+Vector3.UP*lower,p+Vector3.UP*upper)
	expect(not hit.is_empty() and absf(hit.position.y-p.y-dy)<0.002,"接触误差 "+str(p)+" "+str(hit))

func supports() -> void:
	var timber := TriangleMesh.new()
	var dishes := TriangleMesh.new()
	timber.create_from_faces(salt.site.get_node("TimberAndTools").mesh.get_faces())
	dishes.create_from_faces(salt.site.get_node("PantileRoofs").mesh.get_faces())
	for z: float in R.ROWS:
		for x: float in [-13.4,-10.58]:
			for s: float in [-1,1]:
				var at := Vector3(x,salt.land.height(x,z+s*0.59),z+s*0.59)
				contact(timber,at,-0.18,0.05,-0.085)
		for col in 2:
			var lamp := Vector3(R.BASINS[col]+18.52+0.15,R.brine(col+1),z+0.91)
			contact(timber,lamp,2.02,1.56,1.70)
	for sx: float in [-1,1]:
		for sz: float in [-1,1]:
			contact(timber,Vector3(17+sx*1.12,6.30,-16+sz*1.12),-0.30,0.08,-0.13)
		var table := Vector3(137,R.TOP+1.0,4.5*sx)
		contact(timber,table+Vector3.RIGHT*0.3,0.21,-0.08,0)
		contact(dishes,table+Vector3.RIGHT*0.04,0.3,-0.08,0.064)
		for i in 5:
			var point := table+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/5)*0.263
			contact(dishes,point,0.3,0.1,0.196)
	print("support probes: outlet feet=12 lamp seats=6 mill feet=4 tables=2 platters=2 portions=10")

func mesh_fit() -> void:
	# 检查实际齿面而非碰撞盒。24:16 每 15° 重复一次啮合，取 32 个子相位。
	var main_faces: PackedVector3Array = salt.sails.get_node("RadialFrame").mesh.get_faces()
	var driven_faces: PackedVector3Array = salt.drive.get_node("DrivenCogs").mesh.get_faces()
	var main := TriangleMesh.new()
	var driven := TriangleMesh.new()
	expect(main.create_from_faces(main_faces) and driven.create_from_faces(driven_faces),"构建齿面树")
	var saved: Basis = salt.drive.basis
	var rotor: Basis = salt.sails.basis
	var impacts := 0
	for step in 32:
		var angle := TAU*step/(24.0*32)
		var a := Transform3D(rotor*Basis(Vector3.BACK,-angle),salt.sails.position)
		var b := Transform3D(saved*Basis(Vector3.UP,1.5*angle),salt.drive.position)
		for side in 2:
			var points := driven_faces if side==0 else main_faces
			var tree := main if side==0 else driven
			var relative := a.inverse()*b if side==0 else b.inverse()*a
			for k in range(0,points.size(),3):
				var p := relative*points[k+2]
				for j in 3:
					var q := relative*points[k+j]
					var hit := tree.intersect_segment(p,q)
					if not hit.is_empty():
						if impacts<3:
							print("interference ",step," local=",(a if side==0 else b)*hit.position)
						impacts += 1
					p = q
	print("gear tooth subphases=32 segment_pairs=",(main_faces.size()+driven_faces.size())*32," intersections=",impacts)
	expect(impacts==0,"齿面互穿")

func motion() -> void:
	salt.set_focus(O)
	salt.set_process(false)
	var sails0: Basis = salt.sails.basis
	var spindle0: Basis = salt.drive.basis
	var bounds := AABB()
	var clearance := INF
	var furthest := 0.0
	var axis_error := 0.0
	var total := 0.0
	var moving := {}
	for node: Node3D in [salt.sails,salt.runner,salt.drive]:
		for piece: MeshInstance3D in node.get_children():
			moving[piece] = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fabric: MeshInstance3D = salt.sails.get_node("ReefedCanvas")
	var runner: MeshInstance3D = salt.runner.get_node("RunnerStone")
	for i in 144:
		var dt := 2.0*TAU/(144.0*0.31)
		total += dt
		salt._process(dt)
		for piece: MeshInstance3D in moving:
			var pose := (piece.get_parent() as Node3D).transform
			for vertex: Vector3 in moving[piece]:
				var p := pose*vertex
				if piece==fabric:
					bounds = AABB(p,Vector3.ZERO) if bounds.size==Vector3.ZERO and bounds.position==Vector3.ZERO else bounds.expand(p)
					clearance = minf(clearance,p.y-salt.land.height(p.x,p.z))
				if piece==runner:
					furthest = maxf(furthest,Vector2(p.x-17,p.z+16).length())
		axis_error = maxf(axis_error,salt.drive.basis.y.distance_to(spindle0.y))
		expect(salt.runner.basis.is_equal_approx(Basis(Vector3.UP,total*0.465)),"磨盘滑移")
		expect(salt.drive.basis.is_equal_approx(spindle0*salt.runner.basis),"斜轴滑移")
	expect(salt.sails.basis.is_equal_approx(sails0) and salt.runner.basis.is_equal_approx(Basis.IDENTITY),"两圈复位")
	expect(clearance>3.0 and furthest<1.31 and axis_error<0.0001,"扫掠")
	expect(fabric.extra_cull_margin>=0.12,"迎风裁剪")
	print("sweep poses=144 sail_bounds=",bounds," blade_clearance_m=",clearance," runner_radius_m=",furthest," axis_error=",axis_error," fabric_margin=",fabric.extra_cull_margin)
	for dt: float in [0.008,0.017,0.34,1.393,127.6,3600.0]:
		total += dt
		salt._process(dt)
		expect(salt.runner.basis.is_equal_approx(Basis(Vector3.UP,fposmod(total*0.465,TAU))),"长帧")

func states() -> void:
	var hooks: Array = salt.anchors()
	var saved: Basis = salt.runner.basis
	var floor0 := foot(Vector2(-71,-14))
	salt.set_focus(O+Vector3.RIGHT*551.0)
	await process_frame
	await process_frame
	expect(not salt.is_processing() and saved==salt.runner.basis and not salt.detail.visible,"远处停帆")
	for low in [false,true,false]:
		salt.set_low_detail(low)
		for dist: float in [550,549.99,380,379.99,0]:
			salt.set_focus(O+Vector3.RIGHT*dist)
			expect(salt.is_processing()==(dist<550) and salt.detail.visible==(not low and dist<380),"分档")
			for t: float in [-0.2,0,0.52,1,1.2,0.0]:
				salt.set_night(t)
				for mat: ShaderMaterial in salt.finishes.values():
					expect(is_equal_approx(mat.get_shader_parameter("dusk"),clampf(t,0,1)),"昼夜")
					expect(mat.get_shader_parameter("simple")==not salt.detail.visible,"材质降档")
				expect(salt.runner.is_visible_in_tree() and salt.sails.is_visible_in_tree() and salt.drive.is_visible_in_tree(),"低档动力")
				expect(foot(Vector2(-71,-14))==floor0 and salt.anchors()==hooks,"挂点/地面")
	expect(saved==salt.runner.basis,"启停跳帧")
	await process_frame
	await process_frame
	expect(saved!=salt.runner.basis,"近处恢复")
	salt.free()
	salt = Scene.instantiate()
	salt.set_low_detail(true)
	salt.set_night(0.52)
	salt.set_focus(O)
	root.add_child(salt)
	salt.set_process(false)
	await physics_frame
	await physics_frame
	space = salt.get_world_3d().direct_space_state
	expect(salt.anchors()==hooks and salt.runner.basis.is_equal_approx(Basis.IDENTITY),"重载漂移")
	expect(not salt.detail.visible and is_equal_approx(salt.finishes.window.get_shader_parameter("dusk"),0.52),"预置状态")
	expect(salt.position==Vector3.ZERO and salt.site.position==O,"坐标偏移")
	salt.set_low_detail(false)
	print("high/low/far/night switches=90, reload=1 hooks=",hooks.size())

func festival() -> void:
	var place := Festival.new()
	root.add_child(place)
	await physics_frame
	await physics_frame
	var step := 0.0
	for path: PackedVector3Array in [place.trail(),place.return_walk()]:
		var length := 0.0
		var before := path[0]
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			length += a.distance_to(b)
			var n := ceili(a.distance_to(b)/0.14)
			for j in range(1,n+1):
				var p := a.lerp(b,j/float(n))
				var height := place.floor_height(p)
				expect(is_finite(height) and absf(height-p.y)<0.002 and not place.blocked(p) and not salt.blocked(p),"糖霜步道 "+str(p-O))
				var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.65,p-Vector3.UP*0.1))
				expect(not ray.is_empty() and absf(ray.position.y-p.y)<0.012,"桥板接缝")
				step = maxf(step,absf(p.y-before.y))
				before = p
		print("festival from=",path[0]," to=",path[-1]," length_m=",length," max_step_m=",step)
	expect(step<0.05,"桥阶")
	for x: float in [-82,-15]:
		var at := foot(Vector2(x,44.5))
		expect(absf(at.y-place.floor_height(at))<0.001,"接街")
	for z: float in [0.0,0.52,1.0]:
		place.set_night(z)
		place.set_low_detail(z>0.0)
		expect(place.trail()[0].is_equal_approx(O+Vector3(-82,1.955,44.5)),"地标入口")
	place.free()

func verify() -> void:
	root.add_child(salt)
	salt.set_process(false)
	await physics_frame
	await physics_frame
	space = salt.get_world_3d().direct_space_state
	walking()
	pans()
	supports()
	mesh_fit()
	motion()
	await states()
	await festival()
	print("checks=",checks," errors=",errors)
	print("VERIFY_OK" if errors==0 else "VERIFY_FAILED")
	quit(0 if errors==0 else 1)
