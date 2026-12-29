extends SceneTree

const Art = preload("res://districts/glass_deep/45_banquetware/45_art.gd")

func _initialize():
	var lib = Art.new()
	var instances := 0
	var morphs := 0
	var tris := 0
	for key in lib.index:
		if lib.index[key].bank == "45_valley":
			continue
		var obj := MeshInstance3D.new()
		obj.mesh = lib.mesh(key)
		if obj.get_blend_shape_count():
			obj.set_blend_shape_value(0, 0.75)
			assert(is_equal_approx(obj.get_blend_shape_value(0), 0.75))
			morphs += 1
		assert(obj.mesh.get_surface_count() == lib.index[key].s.size())
		for j in obj.mesh.get_surface_count():
			assert(obj.mesh.surface_get_material(j) != null)
			tris += obj.mesh.surface_get_array_index_len(j) / 3
		instances += 1
		obj.free()
	print("45 | 加载网格 ", instances, " | 三角形 ", tris, " | 形态键 ", morphs, " | 材质 ", lib.library.size())
	quit(0 if morphs == 8 and lib.failures.is_empty() else 1)
