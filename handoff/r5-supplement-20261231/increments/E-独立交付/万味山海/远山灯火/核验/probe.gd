extends SceneTree
var folder:=OS.get_environment("RIDGE_EVIDENCE").replace("\\","/")
func _initialize()->void:
	main.call_deferred()
func main()->void:
	var island=preload("res://districts/glass_tide/island.tscn").instantiate()
	root.add_child(island);await process_frame
	var terrain=island.get_module_by_id("02")
	var sky=island.get_module_by_id("14")
	print("SKY PARENT ",sky.get_parent().name," materials ",sky._bay_materials.size())
	for label in ["clear_day","sunset","night_sailing","local_shower","dawn_fog"]:
		sky.set_preset(label)
		print(label," ",terrain._terrain_material.get_shader_parameter("bay_air")," ",terrain._terrain_material.get_shader_parameter("bay_density"))
	var f:=FileAccess.open(folder+"/land.dat",FileAccess.WRITE)
	for z in range(-250,350):
		var row:=PackedFloat32Array();row.resize(510)
		for i in row.size():row[i]=terrain.floor_height(Vector3(i-610,0,z))
		f.store_buffer(row.to_byte_array())
	f.close()
	var t:=FileAccess.open(folder+"/trees.csv",FileAccess.WRITE)
	for part:MultiMesh in terrain.groves.batches:
		for i in part.instance_count:
			var m:=part.get_instance_transform(i)
			t.store_line("%.3f,%.3f,%.3f,%.3f"%[m.origin.x,m.origin.y,m.origin.z,m.basis.y.length()])
	t.close()
	island.queue_free();await process_frame;await process_frame
	print("RIDGE PROBE PASS");quit()
