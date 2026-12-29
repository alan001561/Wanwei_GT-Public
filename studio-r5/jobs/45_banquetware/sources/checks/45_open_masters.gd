extends SceneTree
## 只在内存解读本组 glTF，不执行导入、渲染、缓存或另存。
var count:=0
var hooks:=0
var worst:=0.
var bad:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,why:String):
	if not ok:
		bad+=1
		print("45_MASTER_FAIL | ",why)

func as_vec(v:Array)->Vector3:
	return Vector3(v[0],v[1],v[2])

func study(folder:String,row:Dictionary):
	var loader:=GLTFDocument.new()
	var data:=GLTFState.new()
	data.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var err:=loader.append_from_file(folder.path_join(row.gltf),data)
	check(err==OK,"无法读入 "+row.gltf+" · "+str(err))
	if err!=OK:return
	var scene:=loader.generate_scene(data)
	check(scene!=null,"没有生成场景 "+row.gltf)
	if not scene:return
	var meshes:=scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:
		meshes.append(scene)
	check(meshes.size()==row.pieces.size(),"网格数量 "+row.gltf)
	for desc in row.pieces:
		var obj: MeshInstance3D
		for child in meshes:
			if child.name==desc.key:
				obj=child
		check(is_instance_valid(obj),"缺独立节点 "+desc.key)
		if not is_instance_valid(obj):continue
		count+=1
		var mesh:=obj.mesh
		var delta: float=mesh.get_aabb().size.distance_to(as_vec(desc.size_m))
		worst=maxf(worst,delta)
		check(delta<.00003 and obj.transform.is_equal_approx(Transform3D.IDENTITY),desc.key+" 尺寸或归一化")
		for i in mesh.get_surface_count():
			var mat=mesh.surface_get_material(i)
			check(mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null,desc.key+" 纹理未指派")
			var arrays:=mesh.surface_get_arrays(i)
			check(arrays[Mesh.ARRAY_TEX_UV]!=null and arrays[Mesh.ARRAY_COLOR]!=null,desc.key+" UV 或顶点色")
		for key in desc.sockets:
			var joint: Node3D=obj.get_node_or_null(NodePath(desc.socket_names[key]))
			check(joint!=null and joint.position.distance_to(as_vec(desc.sockets[key]))<.00001,desc.key+" 挂点 "+key)
			hooks+=1
	print("45_GLTF | ",row.gltf," | 网格 ",meshes.size()," | 材质 ",data.get_materials().size())
	scene.free()

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var folder:=ProjectSettings.globalize_path("res://").get_base_dir().path_join("../sources/masters").simplify_path()
	var path:=folder.path_join("45_measure.json")
	if not FileAccess.file_exists(path):
		print("45_MASTER_FAIL | 缺本组母件尺寸记录")
		quit(1)
		return
	var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	for k in doc:
		for item in doc[k]:
			study(folder,item)
			await process_frame
	check(count==28 and hooks==48,"总数")
	print("45_FIXTURES_OK" if not bad else "45_FIXTURES_FAIL"," | ",Engine.get_version_info().string,
		" | ",count," 个网格，",hooks," 个实际挂点，包围尺寸差最大 %.7f 米"%worst,
		" | 无窗口内存实例化，未运行项目导入")
	quit(1 if bad else 0)
