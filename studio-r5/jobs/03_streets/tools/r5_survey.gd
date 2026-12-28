extends SceneTree

const BASE := "res://districts/glass_tide/modules/03_streets/"
const ENTRY := preload(BASE+"module.tscn")
var module
var before := OS.get_cmdline_user_args().has("before")
var failed := 0
var checks := 0


class LayoutCheck extends Node3D:
	var walls: Array = []
	func wall(_network: Node3D,tag: String,p: Vector3,size: Vector3) -> void:
		walls.append([tag,p,size])


func verify(ok: bool,what: String) -> void:
	checks += 1
	if ok:
		return
	failed += 1
	if failed < 22:
		print("FAIL: ",what)


func _initialize() -> void:
	module = ENTRY.instantiate()
	root.add_child(module)
	await physics_frame
	await physics_frame
	for batch in ["timber","quay","slate"]:
		for suffix in ["_d","_r","_n"]:
			var tex: Texture2D = module._finish.get_shader_parameter(batch+suffix)
			verify(tex!=null and tex.get_width()>16 and tex.get_height()>16,batch+suffix)
			if tex:
				print("map ",batch+suffix," ",tex.get_size()," ",tex.get_class())
	var all: Array = module.find_children("*","MeshInstance3D",true,false)
	var unique := {}
	var cargo := 0
	for item: MeshInstance3D in all:
		for i in item.mesh.get_surface_count():
			var mat := item.get_active_material(i)
			verify(mat!=null,"missing material "+str(item.get_path()))
			if mat is StandardMaterial3D:
				verify(mat.albedo_texture!=null,"missing stock texture")
				unique[mat.resource_name]=true
		var p := item.position
		if p.x < -83. and p.y>1.2:
			var bounds := item.transform*item.mesh.get_aabb()
			print("stock ",p," y_min=%.6f "%bounds.position.y," extent=",bounds.size)
			cargo+=1
			if not before:
				verify(absf(bounds.position.y-1.25)<.0002,"cargo bottom "+str(p))
	var groups: Array=module.find_children("*","MultiMeshInstance3D",true,false)
	var instances := 0
	var stock = load(BASE+"quay_stock.gd").new()
	if not before:
		var probe := LayoutCheck.new()
		for item: MultiMeshInstance3D in groups:
			stock.models[String(item.name)]=item.multimesh.mesh
		stock._layout(probe,module._network)
		for spec in probe.walls:
			var actual := false
			for node in module._network.get_children():
				if node is StaticBody3D and node.position.is_equal_approx(spec[1]) and node.get_child(0).shape.size.is_equal_approx(spec[2]):
					actual=true
					break
			verify(actual,"missing physical stock "+str(spec))
		probe.free()
		verify(groups.size()==13,"13 batched stock meshes")
		print("multimesh path=",DisplayServer.get_name()," first readback=",groups[0].multimesh.get_instance_transform(0)," first custom bounds=",groups[0].multimesh.custom_aabb)
	var hardware_read := DisplayServer.get_name()!="headless"
	for item: MultiMeshInstance3D in groups:
		var mm := item.multimesh
		instances+=mm.instance_count
		var mat := mm.mesh.surface_get_material(0) as StandardMaterial3D
		verify(mat!=null and mat.albedo_texture!=null,"untextured "+str(item.name))
		if mat:
			unique[mat.resource_name]=true
		for i in mm.instance_count:
			var pose: Transform3D = stock.batches[String(item.name)][i]
			if hardware_read:
				verify(pose.is_equal_approx(mm.get_instance_transform(i)),"render buffer pose")
			var bounds := pose*mm.mesh.get_aabb()
			verify(mm.custom_aabb.grow(.0001).encloses(bounds),"culling bounds "+str(item.name))
			if str(item.name).begins_with("Hoop") or str(item.name).begins_with("Cask"):
				print("stock ",pose.origin," y_min=%.6f "%bounds.position.y," extent=",bounds.size)
				verify(absf(bounds.position.y-1.25)<.0002,"cargo bottom "+str(pose.origin))
				verify(module.blocked(pose.origin+Vector3.UP*.5),"cargo collision "+str(pose.origin))
				cargo+=1
	print("stock batches=",groups.size()," instances=",instances)
	if not before:
		print("CPU layout vs physics; render buffer readback verified=",hardware_read)
		verify(instances==39,"all stock instances")
	verify(cargo==9,"loaded 9 barrels")
	print("material names=",unique.keys())
	all.append_array(groups)
	_cost(all)
	_contacts()
	print("R5_SURVEY_","PASS" if not failed else "FAIL"," checks=",checks," failures=",failed," before=",before)
	quit(1 if failed else 0)


func _cost(all: Array) -> void:
	var total := Vector2i.ZERO
	var counts := {}
	for item in all:
		var grouped := item is MultiMeshInstance3D
		var mesh: ArrayMesh = item.multimesh.mesh if grouped else item.mesh
		var cost := Vector2i(0,mesh.get_surface_count())
		for j in cost.y:
			var triangles := mesh.surface_get_array_index_len(j)
			if triangles<=0:
				triangles=mesh.surface_get_array_len(j)
			cost.x += int(triangles/3.0)
		if grouped:
			cost.x *= item.multimesh.instance_count
		counts[item] = cost
		total+=cost
		if str(item.get_path()).contains("H01_") or str(item.get_path()).contains("H02_") or item.name=="MooringTimbersAndStone":
			print("part ",item.get_path()," triangles=",cost.x," surfaces=",cost.y)
	print("allocated triangles=",total.x," surfaces=",total.y)
	for low in [false,true]:
		module.set_low_detail(low)
		module.set_night(1)
		for key in ["dock","H01","H02","H06"]:
			var focus: Vector3 = module.SPAWN if key=="dock" else module._doors[key]
			module.set_focus(focus)
			var count := Vector2i.ZERO
			var lit := 0
			for item in all:
				if item.is_visible_in_tree():
					count+=counts[item]
			for light in module._lights:
				if light.visible:
					lit+=1
			print("budget ",key," low=",low," triangles=",count.x," surfaces=",count.y," lights=",lit)
			verify(not low or lit==0,"low light budget")


func _contacts() -> void:
	var q := Vector3(-67.16449,2.442105,57.01307)
	var ray := PhysicsRayQueryParameters3D.create(q+Vector3.UP*.75,q-Vector3.UP*.6)
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		verify(false,"NetLane floor missing")
		return
	var error: float = hit.position.y-module.floor_height(q)
	print("NetLane y_error=%.6f collider_center="%error,hit.collider.position," size=",hit.collider.get_child(0).shape.size)
	verify(absf(error)<.035 if not before else error>.035,"NetLane measured delta")
