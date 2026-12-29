extends SceneTree
## 仅供本组离线重建。导入自制结构和材质场，运行时完全不访问工坊目录。
const Shelf = preload("res://districts/glass_deep/40_bluecloth/40_shelf.gd")
const DEST = "res://districts/glass_deep/40_bluecloth/40_workshop.res"
var file:FileAccess
var shelf:=Shelf.new()

func _initialize() -> void:
	var root_dir:=ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var src:=root_dir.path_join(".local")
	var model_dir:=src.path_join("40_models")
	var field_dir:=src.path_join("40_matdata")
	var index:Array=JSON.parse_string(FileAccess.get_file_as_string(model_dir.path_join("40_models.json")))
	var atlas:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(field_dir.path_join("40_fields.json")))
	shelf.palette=JSON.parse_string(FileAccess.get_file_as_string(root_dir.path_join("sources/atelier/40_palette.json")))
	for mat in atlas:
		var d:Dictionary=atlas[mat]
		var pixels:=FileAccess.get_file_as_bytes(field_dir.path_join(d.file))
		assert(pixels.size()==int(d.bytes),mat)
		shelf.fields[mat]=[int(d.width),int(d.height),pixels]
	file=FileAccess.open(model_dir.path_join("40_arrays.bin"),FileAccess.READ)
	for d:Dictionary in index:
		var key:String=d.key
		if not shelf.forms.has(key):
			shelf.forms[key]={"title":d.title,"family":d.family,"traits":d.traits,"hooks":{}}
			for h in d.hooks:
				var p:Array=d.hooks[h]
				shelf.forms[key].hooks[h]=Vector3(p[0],p[1],p[2])
		var item:Dictionary=shelf.forms[key]
		var mesh:=ArrayMesh.new()
		mesh.resource_name="40_"+key+("_远" if d.low else "_近")
		var mats:Dictionary={}
		for part:Dictionary in d.parts:
			assert(shelf.palette.has(part.mat),part.mat)
			if not mats.has(part.mat): mats[part.mat]=[]
			mats[part.mat].append(part)
		for k in mats:
			var arrays:=assemble(mats[k])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_name(mesh.get_surface_count()-1,k)
		item["low" if d.low else "high"]=mesh
		item["low_triangles" if d.low else "triangles"]=int(d.triangles)
	file.close()
	var err:=ResourceSaver.save(shelf,DEST,ResourceSaver.FLAG_COMPRESS)
	print("40 内置器物 ",shelf.forms.size()," 材质场 ",shelf.fields.size()," 配方 ",shelf.palette.size()," 保存 ",error_string(err))
	if err!=OK: quit(1)
	else: quit()

func assemble(parts:Array) -> Array:
	var pts:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var weight:=PackedVector2Array()
	var ids:=PackedInt32Array()
	var color:=PackedColorArray()
	for part:Dictionary in parts:
		var pinned:=Color(1,1,1,0) if part.part=="横撑" else Color.WHITE
		var off:=pts.size()
		file.seek(int(part.offset))
		var data:=file.get_buffer(int(part.points)*40).to_float32_array()
		for i in int(part.points):
			var j:=i*10
			pts.append(Vector3(data[j],data[j+1],data[j+2]))
			ns.append(Vector3(data[j+3],data[j+4],data[j+5]))
			uv.append(Vector2(data[j+6],data[j+7]))
			weight.append(Vector2(data[j+8],data[j+9]))
			color.append(pinned)
		var indices:=file.get_buffer(int(part.indices)*4).to_int32_array()
		for j in range(0,indices.size(),3):
			ids.append(off+indices[j])
			ids.append(off+indices[j+2])
			ids.append(off+indices[j+1])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_COLOR]=color
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_NORMAL]=ns
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=weight
	arrays[Mesh.ARRAY_INDEX]=ids
	return arrays
