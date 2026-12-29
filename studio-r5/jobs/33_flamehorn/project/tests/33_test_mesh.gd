extends SceneTree
const Library := preload("res://districts/glass_deep/33_flamehorn/33_library.gd")
func _initialize():
	var lib := Library.new()
	for k in lib.book.keys():
		var mesh := lib.part(k)
		assert(mesh.get_surface_count()==1)
		assert(mesh.get_aabb().size.length()>.01)
	for s in [Library.ENAMEL,Library.LAND]:print(s.resource_path," ",s.get_shader_uniform_list().size())
	print("33_MESHES ",lib.meshes.size())
	quit(0)
