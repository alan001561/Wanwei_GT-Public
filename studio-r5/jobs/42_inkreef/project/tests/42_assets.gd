extends SceneTree

const Atelier=preload("res://districts/glass_deep/42_inkreef/42_palette.gd")
var failures:Array=[]

func test(value:bool,key:String) -> void:
	if not value: failures.append(key)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var bank:=Atelier.new()
	var n:=0
	var counts:=[0,0]
	var start:=Time.get_ticks_msec()
	var panel:=Node3D.new()
	root.add_child(panel)
	for key in bank.catalog.models:
		for i in 2:
			var model:=bank.model(key,i==1)
			var meta:Dictionary=bank.catalog.models[key]["low" if i==1 else "high"]
			var path:String=meta.name
			var instance:=MeshInstance3D.new()
			instance.name=path
			instance.mesh=model
			panel.add_child(instance)
			var bound:=instance.get_aabb()
			var size:Array=meta.dimensions_m
			test(bound.size.distance_to(Vector3(size[0],size[1],size[2]))<.00007,path+" size")
			test(absf(bound.position.y)<.00005,path+" floor")
			test(model.get_surface_count()==meta.surfaces.size(),path+" materials")
			var n_tris:=0
			for j in model.get_surface_count():
				var s:=model.surface_get_arrays(j)
				n_tris+=s[Mesh.ARRAY_INDEX].size()/3
				var m:=model.surface_get_material(j) as ShaderMaterial
				test(m!=null and m.shader!=null and m.get_shader_parameter("pigment") is Texture2D,path+" shader")
				test(s[Mesh.ARRAY_VERTEX].size()==s[Mesh.ARRAY_TEX_UV].size(),path+" UV")
			test(n_tris==int(meta.triangles),path+" faces")
			counts[i]+=n_tris
			for h in meta.sockets: test(bank.socket(key,h,i==1).is_finite(),path+" socket")
			n+=1
	print("42 逐件回读及实例化 ",n," 件次，唯一母件 ",bank.catalog.models.size(),"，两档三角形总数 ",counts,"，纹理 ",bank.textures.size(),"，毫秒 ",Time.get_ticks_msec()-start)
	print("异常 ",failures)
	panel.queue_free()
	await process_frame
	quit(0 if failures.is_empty() and n==70 else 1)
