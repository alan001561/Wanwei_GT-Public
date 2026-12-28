extends SceneTree

const Base := "res://districts/glass_deep/16_cloudwell/"
const Style = preload(Base+"16_materials.gd")
const Map = preload(Base+"16_catalog.gd")

func _initialize() -> void:
	var style := Style.new()
	var total := 0
	var problems := 0
	for shader in [Style.Mineral,Style.Blade,Style.Water,Style.Light]:
		var parameters := []
		for p in shader.get_shader_uniform_list():
			parameters.append(p.name)
		print(shader.resource_path.get_file()," · 对外参数 ",parameters)
	for desc in Map.MESHES:
		var mesh := load(Base+"models/16_"+str(desc.name)+".res") as ArrayMesh
		for i in mesh.get_surface_count():
			var tag := mesh.surface_get_name(i).get_slice("@",0)
			var material := style.material(tag)
			if not material or not material.shader:
				problems += 1
			total += 1
	print("材质登记 · ",style.cache.size()," 类，",total," 个表面，未登记 ",problems)
	quit(0 if problems==0 else 1)
