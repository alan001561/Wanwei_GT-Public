extends SceneTree

const B = preload("res://districts/glass_tide/modules/07_glacier/basin.gd")
const Scene = preload("res://districts/glass_tide/modules/07_glacier/module.tscn")
var module
var before := "before" in OS.get_cmdline_user_args()
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			printerr("FAIL ",what)

func hit(a: Vector3,b: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a,b)
	ray.hit_back_faces = true
	return module.get_world_3d().direct_space_state.intersect_ray(ray)

func corners(route: Array, label: String) -> void:
	var samples := 0
	var missed := 0
	var worst := 0.0
	var bad := []
	for i in range(1,route.size()-1):
		var pivot: Vector3 = route[i]
		var a: Vector3 = pivot-route[i-1]
		var b: Vector3 = route[i+1]-pivot
		a.y = 0
		b.y = 0
		var turn := a.signed_angle_to(b,Vector3.UP)
		if absf(turn)<0.01:
			continue
		var outer := a.normalized().cross(Vector3.UP)*signf(turn)
		for step in range(1,10):
			for offset in [0.35,0.7,1.0]:
				var p := pivot+outer.rotated(Vector3.UP,step*0.1*turn)*float(offset)
				var floor_at: float = module.floor_height(p)
				var cast := hit(p+Vector3.UP*0.54,p-Vector3.UP*0.13)
				samples += 1
				# 廊南已有回坡接入，允许 0.48 米以内上坡，但必须命中同一层。
				if p.y-floor_at>0.04 or floor_at-p.y>module.STEP_UP or cast.is_empty() or absf(cast.position.y-floor_at)>0.02:
					missed += 1
					worst = maxf(worst,p.y-floor_at)
					if i not in bad:
						bad.append(i)
	print("outer_arc ",label," samples=",samples," misses=",missed," worst_drop=",worst," pivots=",bad)
	if not before:
		expect(missed==0,label+" outer landing")

func sweep(route: Array,label: String) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.64
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.margin = 0.005
	var space: PhysicsDirectSpaceState3D = module.get_world_3d().direct_space_state
	var contacts := 0
	var lost := 0
	var first_hits := []
	var tested := 0
	var worst_rise := 0.0
	for i in range(1,route.size()):
		var a: Vector3 = route[i-1]
		var b: Vector3 = route[i]
		var n := ceili(a.distance_to(b)*3)
		var foot := a
		for j in n+1:
			var at := a.lerp(b,float(j)/n)
			var p := Vector3(at.x,foot.y,at.z)
			var y: float = module.floor_height(p)
			worst_rise = maxf(worst_rise,absf(y-foot.y))
			var ray := hit(at+Vector3.UP*0.42,at-Vector3.UP*0.09)
			if absf(y-at.y)>0.04 or module.blocked(at) or ray.is_empty() or absf(ray.position.y-y)>0.04:
				lost += 1
				if lost<4:
					print("  mismatch at ",at," height=",y," blocked=",module.blocked(at)," hit=",ray.get("position"))
			foot = at
			q.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*0.98)
			if not space.intersect_shape(q,1).is_empty():
				contacts += 1
				if first_hits.size()<4:
					first_hits.append(at)
			tested += 1
	print("sweep ",label," points=",tested," lost=",lost," body_hits=",contacts," first=",first_hits," max_step=",worst_rise)
	if not before:
		expect(lost==0 and contacts==0 and worst_rise<0.48,label+" body or step")

func inspect_meshes() -> void:
	var tally := 0
	var surfaces := 0
	for node in module.find_children("*","MeshInstance3D",true,false):
		var m: Mesh = node.mesh
		var count := 0
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			count += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
			expect(node.get_active_material(i)!=null,"material "+str(node.name))
		if node.visible:
			tally += count
			surfaces += m.get_surface_count()
		print("mesh ",node.name," tris=",count," visible=",node.visible," material=",node.get_active_material(0).get_class())
	var spray: MultiMesh = module.spray.multimesh
	var droplets := spray.visible_instance_count if module.spray.visible else 0
	tally += droplets * (spray.mesh.get_faces().size()/3)
	print("geometry low=",module.reduced," visible_triangles=",tally," surfaces_plus_batch=",surfaces+int(droplets>0)," spray=",droplets)

# 以真实三角面裁剪航道的两条侧界。不能只查中心线，也不能把斜撑当作竖墩。
func clip_x(input: PackedVector3Array,edge: float,side: float) -> PackedVector3Array:
	var output := PackedVector3Array()
	if input.is_empty():
		return output
	var a := input[-1]
	for b in input:
		var ain := (a.x-edge)*side >= 0
		var bin := (b.x-edge)*side >= 0
		if ain!=bin:
			output.append(a.lerp(b,(edge-a.x)/(b.x-a.x)))
		if bin:
			output.append(b)
		a = b
	return output

func bridge() -> void:
	for name in ["LarchAndBells","ButterLamps"]:
		var vertices: PackedVector3Array = module.get_node(name).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var min_y := INF
		var point := Vector3.ZERO
		var supports := {}
		for i in range(0,vertices.size(),3):
			var a := vertices[i]
			var b := vertices[i+1]
			var c := vertices[i+2]
			if minf(a.z,minf(b.z,c.z))>-9703.0 or maxf(a.z,maxf(b.z,c.z)) < -9709.0:
				continue
			var x0 := minf(a.x,minf(b.x,c.x))
			var x1 := maxf(a.x,maxf(b.x,c.x))
			if x1-x0>10.0 and minf(a.y,minf(b.y,c.y))<2.0 and maxf(a.y,maxf(b.y,c.y))>7.0:
				var key := ("W" if a.x<6 else "E")+("N" if a.z<B.BRIDGE_Z else "S")
				var bounds: AABB = supports.get(key,AABB(a,Vector3.ZERO))
				supports[key] = bounds.expand(a).expand(b).expand(c)
			if x1<0 or x0>12:
				continue
			var face := clip_x(clip_x(PackedVector3Array([a,b,c]),0,1),12,-1)
			for v in face:
				if v.y < min_y:
					min_y = v.y
					point = v
		print("bridge_mesh ",name," x=[0,12] lowest_y=",min_y," at=",point)
		expect(min_y>7.4 and min_y<9,"visual "+name)
		if name=="LarchAndBells":
			expect(supports.size()==4,"four angled supports")
			for key in supports:
				var box: AABB = supports[key]
				print("abutment ",key," min=",box.position," max=",box.end)
				expect(box.end.x<0 or box.position.x>12,"abutment outside")
	var count := 0
	var lowest := INF
	var here := Vector3.ZERO
	var center := INF
	for i in 49:
		for z in [-9708.75,-9708.63,-9706.0,-9703.37,-9703.25]:
			var p := Vector3(i*0.25,0,z)
			var cast := hit(p,p+Vector3.UP*12)
			expect(not cast.is_empty(),"underside "+str(p))
			if cast.is_empty():
				continue
			count += 1
			if cast.position.y<lowest:
				lowest = cast.position.y
				here = cast.position
			if z==-9706.0:
				center = minf(center,cast.position.y)
	var hull := BoxShape3D.new()
	hull.size = Vector3(12,7,110)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hull
	query.transform = Transform3D(Basis.IDENTITY,Vector3(6,2.5,-9705))
	var hits: Array = module.get_world_3d().direct_space_state.intersect_shape(query,8)
	print("channel X[0,12] Y[-1,6] Z[-9760,-9650] hull_hits=",hits.size()," upward=",count," underside_min=",lowest," at=",here," centerline_z_min=",center)
	expect(hits.is_empty() and lowest>7.4 and center>8.2,"shipping volume")

func _run() -> void:
	module = Scene.instantiate()
	root.add_child(module)
	await physics_frame
	await physics_frame
	print("snapshot=","before" if before else "after"," anchors=",module.anchors().size()," decks=",module.decks.size()," barriers=",module.barriers.size())
	for low in [false,true]:
		module.set_low_detail(low)
		module.set_night(1)
		module.set_focus(B.VIEW)
		inspect_meshes()
		var lamp: OmniLight3D = module.lamps[0]
		for r in [48.0,64.99,65.01,160.01]:
			module.set_focus(lamp.position+Vector3.RIGHT*r)
			print("lamp low=",low," distance=",r," effective_energy=",lamp.light_energy if lamp.visible else 0)
	corners(B.DOCK,"dock")
	corners(B.GALLERY,"gallery")
	corners(B.ASCENT,"ascent")
	for entry in [[B.DOCK,"dock"],[B.CROSSING,"bridge"],[B.GALLERY,"gallery"],[B.ASCENT,"ascent"]]:
		sweep(entry[0],entry[1])
		var reverse: Array = entry[0].duplicate()
		reverse.reverse()
		sweep(reverse,entry[1]+"_back")
	for p: Vector3 in B.ROOMS:
		sweep([p+Vector3.LEFT*10,p,p+Vector3.LEFT*10],"room%.0f" % p.z)
	bridge()
	print("07_glacier probe checks=",checks," failures=",failures)
	quit(int(failures>0))
