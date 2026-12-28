extends SceneTree

const MODULE_SCENE := preload("res://districts/glass_tide/modules/03_streets/module.tscn")
const BASE := "res://districts/glass_tide/modules/03_streets/"
const PADS := [Vector3(-16,2.8,40),Vector3(44,4.6,26),Vector3(84,6.5,6),
	Vector3(136,14,-44),Vector3(-32,5.2,116),Vector3(210,56,-158)]
var module
var failures := {}
var steps := 0
var checks := 0


func check(ok: bool,key: String,p := Vector3.ZERO) -> void:
	checks += 1
	if not ok and not failures.has(key):
		failures[key] = p
		print("FAIL: ",key," @ ",p)


func _initialize() -> void:
	module = MODULE_SCENE.instantiate()
	module.position = Vector3(287.25,-.15,95.5)
	root.add_child(module)
	await process_frame
	await physics_frame
	await physics_frame
	var houses := get_nodes_in_group("building_roots")
	var gates := get_nodes_in_group("independent_entrances")
	check(houses.size()==60,"60 houses")
	check(gates.size()==20,"20 entrances")
	for key in ["set_focus","set_night","set_low_detail","anchors","blocked","floor_height"]:
		check(module.has_method(key),key)
	if houses.size()!=60 or gates.size()!=20:
		quit(1)
		return
	var anchors := {}
	for entry in module.anchors():
		check(entry.id.begins_with("03_streets_") and not anchors.has(entry.id),"anchor ID")
		anchors[entry.id] = entry.position
	check(anchors.size()>=69,"anchor count")
	var shells: Array = JSON.parse_string(FileAccess.get_file_as_string(BASE+"shells.json")).shells
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(BASE+"buildings.json")).buildings
	var sites := {}
	for house in houses:
		var id: String = house.get_meta("building_id")
		sites[id] = house
		check(house.has_meta("purpose") and house.has_meta("address"),id+" identity")
		check(anchors["03_streets_building_"+id]==house.position,id+" anchor")
		check(house.has_node("BentEavesAndFrame") and house.has_node("TileEndsAndLattice"),id+" mesh")
		check(house.has_node("CarvedShopName"),id+" sign")
	check(sites.size()==60,"unique houses")
	_spacing(sites,catalog)
	for gate in gates:
		var house: Node3D = gate.get_parent()
		var id: String = house.get_meta("building_id")
		var idx := int(id.substr(1))-1
		var spec: Dictionary = shells[idx]
		var p := house.position
		var pos: Array = spec.threshold_world
		check(p==Vector3(pos[0],pos[1],pos[2]) and house.rotation==Vector3.ZERO,id+" threshold")
		check(spec.door_clear_height_m==3.2 and spec.door_clear_width_m==2.4,id+" dimensions")
		if idx<6:
			check(p==PADS[idx],id+" 02 pad")
		for dx in [-1.14,0.,1.14]:
			for dz in range(-12,21):
				var q := p+Vector3(dx,0,dz*.25)
				check(absf(module.floor_height(q)-q.y)<.32,id+" floor",q)
				check(not module.blocked(q+Vector3.UP*1.3),id+" door",q)
				check(not module.blocked(q+Vector3.UP*3.12),id+" camera",q)
		check(module.blocked(p+Vector3(1.32,1.6,.24)),id+" jamb")
		for angle in range(0,91,5):
			var turn := Basis(Vector3.UP,deg_to_rad(angle))
			for radius in [.025,.16,.6,1.2,1.8,2.38]:
				for dz in [-.07,.07]:
					var edge := p+Vector3(-1.2,1.6,0)+turn*Vector3(radius,0,dz)
					check(not module.blocked(edge),id+" door leaf sweep",edge)
		check(module.blocked(p+Vector3(0,3.25,.14)),id+" lintel")
		check(_ray(p+Vector3(0,1.55,4),p+Vector3(0,1.55,-3)).is_empty(),id+" physical clearance")
		var win: Array = spec.window
		var data: Dictionary = catalog[idx]
		var eye := p+Vector3(win[0]*(data.width*.5-1),2.51,-data.depth*.5+win[1])
		check(_ray(eye,eye+Vector3.RIGHT*win[0]*2).is_empty(),id+" window")
	_walk()
	_dock()
	module.set_low_detail(true)
	module.set_night(1.)
	module.set_focus(PADS[0])
	check(sites.H01.get_node("TileEndsAndLattice").visible and not sites.H06.get_node("TileEndsAndLattice").visible,"LOD")
	check(module._finish.get_shader_parameter("night")==1.0,"night")
	module.set_focus(PADS[5])
	check(sites.H06.get_node("TileEndsAndLattice").visible and sites.H01.get_node("BentEavesAndFrame").visible,"silhouette")
	module.set_low_detail(false)
	module.set_night(0)
	var outside := Vector3(-990,0,990)
	check(module.floor_height(outside)==-INF and not module.blocked(outside),"outside")
	print("Houses=",houses.size()," gates=",gates.size()," anchors=",anchors.size()," segments=",module._street_segments.size()," samples=",steps," checks=",checks)
	print("Godot headless validation: ","PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)


func _ray(a: Vector3,b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(module.to_global(a),module.to_global(b))
	return root.world_3d.direct_space_state.intersect_ray(query)


func _walk() -> void:
	var edges := {}
	for seg in module._street_segments:
		var a: Vector3 = seg.a
		var b: Vector3 = seg.b
		var cross := (b-a).cross(Vector3.UP).normalized()
		var count := ceili(a.distance_to(b)*4)
		for key in [a,b]:
			if not edges.has(key):
				edges[key] = []
		edges[a].append(b)
		edges[b].append(a)
		for offset: float in [0.,-.6,.6,-1.1,1.1]:
			var last := -INF
			for i in range(count+1):
				var p := a.lerp(b,float(i)/count)+cross*offset
				var y: float = module.floor_height(p)
				steps += 1
				check(absf(y-p.y)<.34,seg.name+" deck",p)
				if module.blocked(p+Vector3.UP*.93):
					check(false,seg.name+" blocked",p)
					for box in module._walls.get(module._cell(p),[]):
						var q: Vector3 = (box.inv*(p+Vector3.UP*.93)).abs()-box.half
						if maxf(q.x,maxf(q.y,q.z))<=.001:
							check(false,seg.name+" clear "+str(box.inv.inverse().origin),p)
				if i>0:
					check(absf(y-last)<.185,seg.name+" step",p)
				last = y
				if offset==0 and i%8==0:
					var hit := _ray(p+Vector3.UP*.75,p-Vector3.UP*.6)
					var collider := "miss" if hit.is_empty() else str(hit.collider.get_parent().name,"/",hit.collider.name)
					check(not hit.is_empty() and absf(module.to_local(hit.position).y-y)<.035,seg.name+" collider "+collider,p)
	var queue := [module.DOCK]
	var visited := {}
	while not queue.is_empty():
		var point: Vector3 = queue.pop_back()
		if visited.has(point):
			continue
		visited[point] = true
		queue.append_array(edges[point])
	for p in module._doors.values():
		check(visited.has(p),"unreachable from dock",p)
	check(visited.size()==edges.size(),"disconnected")
	check(module._street_segments.size()-edges.size()+1>=2,"two loops")


func _dock() -> void:
	for p in [module.DOCK,module.SPAWN,Vector3(-77.5,1.825,64)]:
		check(absf(module.floor_height(p)-p.y)<.01,"dock grade",p)
	for p in [Vector3(-92,2,56.3),Vector3(-88,2,71.7),Vector3(-77.5,2.35,67.88),Vector3(153,32.6,-95.06)]:
		check(module.blocked(p),"rail",p)
		check(not _ray(p-Vector3.BACK*.5,p+Vector3.BACK*.5).is_empty(),"physical rail",p)
	for x in range(-192,-96):
		for z in range(40,89,2):
			var p := Vector3(x,1,z)
			check(not module.blocked(p),"channel",p)
			check(_ray(p-Vector3.UP*4,p+Vector3.UP*5).is_empty(),"channel clearance",p)


func _spacing(sites: Dictionary,specs: Array) -> void:
	for a in specs:
		for b in specs:
			if a.id>=b.id:
				continue
			var ta: Transform3D = sites[a.id].transform
			var tb: Transform3D = sites[b.id].transform
			var delta: Vector3 = ta*Vector3(0,0,-a.depth*.5)-tb*Vector3(0,0,-b.depth*.5)
			var overlap := INF
			for axis in [ta.basis.x,ta.basis.z,tb.basis.x,tb.basis.z]:
				var ra := absf(axis.dot(ta.basis.x))*float(a.width)*.5+absf(axis.dot(ta.basis.z))*float(a.depth)*.5
				var rb := absf(axis.dot(tb.basis.x))*float(b.width)*.5+absf(axis.dot(tb.basis.z))*float(b.depth)*.5
				overlap = minf(overlap,ra+rb-absf(axis.dot(delta)))
			check(overlap< -1.0,"spacing %s/%s %.2f"%[a.id,b.id,overlap])
