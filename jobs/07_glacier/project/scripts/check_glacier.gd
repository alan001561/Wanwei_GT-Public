extends SceneTree

const B = preload("res://districts/glass_tide/modules/07_glacier/basin.gd")
const Scene = preload("res://districts/glass_tide/modules/07_glacier/module.tscn")
var module
var failures := 0
var checks := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 80:
			printerr("FAIL ",description)

func _initialize() -> void:
	call_deferred("run")

func hit(a: Vector3,b: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a,b)
	ray.hit_back_faces = true
	return module.get_world_3d().direct_space_state.intersect_ray(ray)

func walk(path: Array) -> void:
	for i in range(1,path.size()):
		var a: Vector3 = path[i-1]
		var b: Vector3 = path[i]
		var n := ceili(a.distance_to(b)*2)
		for j in n+1:
			var p := a.lerp(b,float(j)/n)
			var y: float = module.floor_height(p)
			check(absf(y-p.y)<0.03 and not module.blocked(p),"walk %s floor %.3f" % [p,y])
			if j%4==1:
				var ray := hit(p+Vector3.UP*1.7,p-Vector3.UP*0.1)
				check(not ray.is_empty() and absf(ray.position.y-p.y)<0.06,"walk collider %s %s" % [p,ray.get("position")])

func run() -> void:
	module = Scene.instantiate()
	root.add_child(module)
	await physics_frame
	await physics_frame
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors"]:
		check(module.has_method(method),method)
	check(module.position==Vector3.ZERO,"island origin")
	for p in [Vector3.ZERO,Vector3(256,0,-9728),Vector3(0,0,-9472),Vector3(0,0,-9985)]:
		check(module.floor_height(p)==-INF and not module.blocked(p),"bounds "+str(p))
	var ids := {}
	for anchor in module.anchors():
		check(anchor.id.begins_with("07_glacier") and not ids.has(anchor.id),anchor.id)
		ids[anchor.id] = true
		if anchor.kind in ["safe_room","respawn","safe_port","interior"]:
			check(anchor.safe and anchor.cold==0 and anchor.warmth>0 and not anchor.allow_spawn,anchor.id)
	for mesh in module.find_children("*","MeshInstance3D",true,false):
		check(mesh.get_active_material(0)!=null,mesh.name)
	for kind in ["WorldEnvironment","Camera3D","DirectionalLight3D","Label3D"]:
		check(module.find_children("*",kind,true,false).is_empty(),kind)
	var start: float = module.flow_time
	module._process(0.25)
	check(module.flow_time>start and module.Fjord.droplet_at(1,start)!=module.Fjord.droplet_at(1,module.flow_time),"animated spray")
	check(module.Fjord.droplet_at(0,0.4).origin.z>module.Fjord.droplet_at(0,0).origin.z,"downstream")
	module.set_focus(Vector3.ZERO)
	check(not module.is_processing(),"distant spray")
	module.set_focus(B.VIEW)
	module.set_night(1.0)
	module.set_low_detail(true)
	check(module.spray.multimesh.visible_instance_count==30 and module.is_processing(),"reduced spray")
	check(module.embers.emission_energy_multiplier>3 and module.get_node("LarchAndBells").visible,"night lights")
	var clearance := 100.0
	for x in range(0,13):
		for z in range(-9760,-9649):
			var p := Vector3(x,0,z)
			check(module.floor_height(p)<-1.5 and not module.blocked(p),"channel "+str(p))
		for y in [-1,0,2,4,6]:
			var a := Vector3(x,y,-9760)
			var b := Vector3(x,y,-9650)
			check(hit(a,b).is_empty() and hit(b,a).is_empty(),"sailing %s" % a)
		for z in [-9708.63,-9706.0,-9703.37]:
			var r := hit(Vector3(x,0,z),Vector3(x,12,z))
			check(not r.is_empty() and r.position.y>6,"overhead "+str(x))
			if not r.is_empty():
				clearance = minf(clearance,r.position.y)
	check(module.blocked(Vector3(6,8.8,-9706)),"solid deck")
	check(module.floor_height(Vector3(6,2,-9706))<0 and module.floor_height(Vector3(6,10,-9706))==9,"bridge levels")
	for route in [B.DOCK,B.CROSSING,B.GALLERY,B.ASCENT]:
		walk(route)
	for room: Vector3 in B.ROOMS:
		walk([room+Vector3.LEFT*10,room])
		check(module.blocked(room+Vector3(-5,1,3)) and not module.blocked(room+Vector3(-5,1,0)),"door")
		check(hit(room+Vector3(-10,1.4,0),room+Vector3.UP*1.4).is_empty(),"indoor access")
	check(hit(B.VIEW,B.LOOK).is_empty(),"viewpoint")
	module.set_night(0)
	module.set_low_detail(false)
	check(module.spray.multimesh.visible_instance_count==144 and module.detail.visible,"restore detail")
	print("07_glacier checks=",checks," failures=",failures," anchors=",ids.size()," min_clearance=",clearance," m")
	quit(1 if failures else 0)
