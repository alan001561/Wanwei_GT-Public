extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
var district = Scene.instantiate()
var failures := 0
var samples := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func visible_faces(focus: Vector3, low: bool, tier: int) -> int:
	district.set_focus(focus)
	district.set_low_detail(low)
	check(district._tier==tier,"tier %d"%tier)
	check(district._pavers.visible==(tier==2) and district._paving_strip.visible==(tier!=2),"road tier")
	check(district._detail.visible==(tier>0),"trim tier")
	for part in district._lights+district._heat+district._embers:
		check(part.is_visible_in_tree()==(tier==2),str(part.name))
	for cue in district._cues:
		check(cue.ring.is_visible_in_tree() and cue.plume.visible==(tier>0),"warning tier")
	var count := 0
	for mesh in district.find_children("*","MeshInstance3D",true,false):
		check(mesh.get_active_material(0)!=null and mesh.get_aabb().is_finite(),mesh.name)
		if mesh.is_visible_in_tree():
			count += mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	return count

func run() -> void:
	root.add_child(district)
	await physics_frame
	await physics_frame
	var ids := {}
	for a in district.anchors():
		check(a.id.begins_with("08_kiln_") and not ids.has(a.id) and a.position.is_finite(),a.id)
		ids[a.id] = a.position
		if a.kind in ["rescue","recovery","lookout","inn","shelter","drop_candidate"]:
			check(not district.blocked(a.position) and district.hazard_at(a.position,2.6).is_empty(),a.id)
	check(district.floor_height(Vector3.ZERO)==-INF and not district.blocked(Vector3.ZERO),"ocean")
	check(district.blocked(Vector3(10408,31,-10638)),"cover")
	check(not district.blocked(Vector3(10372,31,-10636)),"open")
	check(district.position==Vector3.ZERO and district.find_children("*","WorldEnvironment",true,false).is_empty(),"root")
	for route in district.route_records():
		var points: PackedVector3Array = route.points
		check(points[0]==ids[route.start] and points[-1]==ids[route.end],route.kind)
		for signum in [1,-1]:
			if signum<0: points.reverse()
			var blocked := 0
			var steep := 0.0
			var hot := 0
			var missing := 0
			var worst := Vector3.ZERO
			var hit := Vector3.ZERO
			for i in range(1,points.size()):
				var a := points[i-1]
				var b := points[i]
				var width := (b-a).cross(Vector3.UP).normalized()*1.1
				var steps := ceili(a.distance_to(b)*2)
				for lane in [-1,0,1]:
					var prev: float = district.floor_height(a+width*lane)
					for j in range(1,steps+1):
						var p: Vector3 = a.lerp(b,float(j)/steps)+width*lane
						p.y = district.floor_height(p)
						if not p.is_finite(): missing += 1
						if district.blocked(p):
							blocked += 1
							hit = p-Ring.ORIGIN
						if absf(prev-p.y)>steep:
							steep = absf(prev-p.y)
							worst = p-Ring.ORIGIN
						prev = p.y
						if district.hazard_at(p,2.6).get("hot",false): hot+=1
						samples+=1
			var expected: bool = route.kind in ["challenge","quarry"]
			check(blocked==0 and steep<0.27 and missing==0 and (hot>0)==expected,
				"%s block=%d at %s step=%.3f at %s hot=%d"%[route.kind,blocked,hit,steep,worst,hot])
	for low in [true,false]:
		district.set_low_detail(low)
		district.set_night(1.0 if low else 0.0)
		district.set_focus(Ring.ORIGIN+Ring.EYE)
		district._process(0.1)
		check(district._detail.visible!=low and district._lights[0].visible!=low,"tier")
		for h in district.hazard_records():
			check(not district.hazard_at(h.position,0.5).hot and district.hazard_at(h.position,2.6).hot
				and not district.hazard_at(h.position,4.8).hot,"phase")
			check(district.hazard_at(h.position+Vector3.RIGHT*13,2.6).is_empty(),"cancel")
			check(district.hazard_at(h.position+Vector3.RIGHT*5,2.6).hot==false,"gap")
			var safe: Vector3 = district.recovery_for(h.position-Vector3.UP*30)
			check(not district.blocked(safe) and district.hazard_at(safe,2.6).is_empty(),"fall")
		for cue in district._cues:
			check(cue.ring.is_visible_in_tree() and cue.plume.visible!=low,"warning")
			var colors := []
			for phase_time in [0.5,2.6,4.8]:
				district._clock = phase_time
				district._process(0.0)
				check(cue.ring.is_visible_in_tree() and not cue.mat.albedo_color in colors,"phase color")
				colors.append(cue.mat.albedo_color)
	var total := visible_faces(Ring.ORIGIN+Ring.EYE,false,2)
	var mid := visible_faces(Ring.ORIGIN+Ring.AIM+Vector3.RIGHT*231,false,1)
	var far := visible_faces(Vector3.ZERO,false,0)
	var low_total := visible_faces(Ring.ORIGIN+Ring.EYE,true,0)
	check(total>mid and mid>low_total and low_total==far,"LOD counts")
	print("near/mid/low=",total,"/",mid,"/",low_total," hearth=",district._lights[0].position+Ring.ORIGIN)
	for row in 2:
		var h := -INF
		for j in (7 if row==0 else 5):
			var y := Ring.height(Ring.CHAMBERS[row]+Ring.RISE*j)
			check(y>h,"chamber rise %s:%s"%[row,j])
			h = y
	var space := district.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var ray := PhysicsRayQueryParameters3D.create(Ring.ORIGIN+Ring.EYE,Ring.ORIGIN+Ring.AIM)
	var view := space.intersect_ray(ray)
	# 近景还要检查无物理碰撞的装饰，不能只验证包围盒。
	for label in ["DragonKilnsAndBasalt","Celadon","RaftersAndBrickCourses","GardenGlass"]:
		var mesh: MeshInstance3D = district._local.get_node(label)
		var faces := mesh.mesh.get_faces()
		for j in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(Ring.EYE,Ring.AIM,faces[j],faces[j+1],faces[j+2])!=null:
				check(false,"sightline "+label)
				break
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.72
	query.shape = capsule
	for route in district.route_records():
		var path: PackedVector3Array = route.points
		var occluded := 0
		var obstacle := Vector3.ZERO
		for i in range(1,path.size()):
			var n := ceili(path[i-1].distance_to(path[i])/2.0)
			var side: Vector3 = (path[i]-path[i-1]).cross(Vector3.UP).normalized()*(route.width_m*0.5-0.42)
			for j in n:
				var p := path[i-1].lerp(path[i],float(j)/n)
				p.y = district.floor_height(p)
				var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.8,p-Vector3.UP*0.23))
				check(not ground.is_empty() and absf(ground.position.y-p.y)<0.03,"physics %s"%p)
				for lane in [-1,0,1]:
					var center: Vector3 = p+lane*side
					center.y = district.floor_height(center)+1.05
					query.transform = Transform3D(Basis.IDENTITY,center)
					if not space.intersect_shape(query,1).is_empty():
						occluded+=1
						obstacle = center-Ring.ORIGIN
		check(occluded==0,"%s capsule hits=%d at %s"%[route.kind,occluded,obstacle])
	if not view.is_empty():
		print("sightline hits ",view.position-Ring.ORIGIN)
		check(view.position.distance_to(Ring.ORIGIN+Ring.AIM)<6,"sightline")
	print("08_kiln samples=",samples," anchors=",ids.size()," triangles=",total," failures=",failures)
	quit(0 if failures==0 else 1)
