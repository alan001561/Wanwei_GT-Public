extends SceneTree
## 一次性母件转换，不参与模块运行。输入为同组工房导出的浮点数组。
const TARGET:="res://districts/glass_deep/24_fanwood/24_workshop.res"
func _initialize() -> void:
	var path:=ProjectSettings.globalize_path("res://").path_join("../.scratch/24_parts.bin").simplify_path()
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_buffer(4).get_string_from_ascii()!="QF24":
		printerr("母件流缺失")
		quit(1)
		return
	var count:=file.get_32()
	var lib:=MeshLibrary.new()
	var total:=0
	for j in count:
		var chars:=file.get_32()
		var nv:=file.get_32()
		var ni:=file.get_32()
		var name_:=file.get_buffer(chars).get_string_from_utf8()
		var data:Array=[]
		data.resize(Mesh.ARRAY_MAX)
		var tags:=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]
		var types:=[PackedVector3Array(),PackedVector3Array(),PackedColorArray(),PackedVector2Array(),PackedVector2Array(),PackedInt32Array()]
		var sizes:=[12,12,16,8,8,4]
		for k in tags.size():
			# 内存结构按 Godot 浮点打包数组逐元素填充，不引入外部脚本依赖。
			var buf:=file.get_buffer((ni if k==5 else nv)*int(sizes[k]))
			var arr=types[k]
			if k==5:
				arr=buf.to_int32_array()
			else:
				var floats:=buf.to_float32_array()
				arr.resize(nv)
				for i in nv:
					match k:
						0,1:
							arr[i]=Vector3(floats[3*i],floats[3*i+1],floats[3*i+2])
						2:
							arr[i]=Color(floats[4*i],floats[4*i+1],floats[4*i+2],floats[4*i+3])
						3,4:
							arr[i]=Vector2(floats[2*i],floats[2*i+1])
			data[tags[k]]=arr
		var mesh:=ArrayMesh.new()
		mesh.resource_name=name_
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		lib.create_item(j)
		lib.set_item_name(j,name_)
		lib.set_item_mesh(j,mesh)
		total+=ni/3
		print(name_," V ",nv," F ",ni/3," AABB ",mesh.get_aabb())
	if file.get_position()!=file.get_length():
		printerr("流长度不符")
		quit(2)
		return
	var err:=ResourceSaver.save(lib,TARGET,ResourceSaver.FLAG_COMPRESS)
	var check=ResourceLoader.load(TARGET,"MeshLibrary",ResourceLoader.CACHE_MODE_IGNORE)
	if err!=OK or not check or check.get_item_list().size()!=count:
		quit(3)
		return
	print("母件回读数量 ",count,"，三角总数 ",total,"，转换状态 ",error_string(err))
	quit()
