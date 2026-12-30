extends SceneTree
func _initialize()->void:
	var coast := preload("res://districts/glass_tide/modules/02_harbor/harbor_module.gd").new()
	coast.build_runtime_mesh=false
	var n:=Vector3(cos(-1.5*PI/4.),0,sin(-1.5*PI/4.))
	for i in 13:
		var q:=Vector3(-207,0,4)+n*(6.8+.41*i)
		print("STEP ",i," ",coast.floor_height(q-n.cross(Vector3.UP)*1.8)," ",coast.floor_height(q)," ",coast.floor_height(q+n.cross(Vector3.UP)*1.8))
	coast.free()
	for file in ["Canopy","Copse","Pine","Fir","Shrub","Tuft","Sunray","Sorrel","Treasure","Frond","Boulder","Hoop"]:
		var tree=load("res://districts/glass_tide/modules/03_streets/wharf/"+file+".glb").instantiate()
		for node:MeshInstance3D in tree.find_children("*","MeshInstance3D",true,false):
			var count:=0
			for i in node.mesh.get_surface_count():count+=node.mesh.surface_get_array_index_len(i)/3
			print(node.name," ",node.get_aabb()," ",count)
		tree.free()
	quit()
