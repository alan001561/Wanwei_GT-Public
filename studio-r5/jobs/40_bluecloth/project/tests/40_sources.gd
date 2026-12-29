extends SceneTree
## 离线资料核对，不是游戏启动依赖。直接读本组已生成的 Blender 和 Godot 数据块。
const WORKSHOP=preload("res://districts/glass_deep/40_bluecloth/40_workshop.res")
const NATIVE:="res://districts/glass_deep/40_bluecloth/40_workshop.res"
var root40:=""
var targets:=[]
var failures:=PackedStringArray()
var blocks:=0
var tail:=PackedByteArray()
var bytes:=0

func _initialize() -> void:
	root40=ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for pattern:String in [":/Users/",":\\Users\\",":/users/",":\\users\\","/home/","/Users/",root40,root40.replace("/","\\")]:
		targets.append(pattern.to_utf8_buffer().hex_encode())
		targets.append(pattern.to_utf16_buffer().hex_encode())
	_blend()
	_binary()
	_fields()
	_forms()
	print("40 母件与运行库 共查 ",blocks," 个压缩块，解压 ",bytes," 字节。个人目录与本组绝对路径、数据一致性异常 ",failures)
	quit(0 if failures.is_empty() else 1)

func _decompress(chunk:PackedByteArray,n:int,source:String) -> void:
	if n<1 or n>32*1024*1024:
		failures.append(source+" 非预期尺寸")
		return
	var unpacked:=chunk.decompress(n,FileAccess.COMPRESSION_ZSTD)
	if unpacked.size()!=n:
		failures.append(source+" 资源块长度不一致")
		return
	for j in range(0,unpacked.size(),65536):
		var section:=tail+unpacked.slice(j,mini(j+65536,unpacked.size()))
		var hex:=section.hex_encode()
		for needle:String in targets:
			if hex.contains(needle):
				failures.append(source+" 第 "+str(blocks)+" 块可能含个人目录")
				break
		tail=section.slice(maxi(section.size()-512,0))
	bytes+=n
	blocks+=1

func _blend() -> void:
	var path:=root40.path_join("sources/masters/40_靛雨灯街_工坊.blend")
	var data:=FileAccess.get_file_as_bytes(path)
	if data.size()<16 or data.decode_u32(data.size()-4)!=0x8f92eab1:
		failures.append("母件缺少 Zstd 索引")
		return
	var footer:=data.size()-9
	var count:=data.decode_u32(footer)
	var stride:=12 if data[footer+4]&128 else 8
	var table:=footer-count*stride
	var pos:=0
	for i in count:
		var h:=table+i*stride
		var compressed:=data.decode_u32(h)
		var expanded:=data.decode_u32(h+4)
		_decompress(data.slice(pos,pos+compressed),expanded,"Blender")
		pos+=compressed
	if pos!=table-8:failures.append("母件末块边界")
	print("40 Blender Zstd 分块 ",count," 文件摘要 ",FileAccess.get_sha256(path))

func _binary() -> void:
	tail.clear()
	var data:=FileAccess.get_file_as_bytes(NATIVE)
	if data.slice(0,4).get_string_from_ascii()!="RSCC" or data.decode_u32(4)!=FileAccess.COMPRESSION_ZSTD:
		failures.append("运行库压缩格式")
		return
	var length:=data.decode_u32(8)
	var body:=data.decode_u32(12)
	var count:=floori(float(body)/length)+1
	var pos:=16+count*4
	var remaining:=body
	for i in count:
		var span:=data.decode_u32(16+i*4)
		if remaining>0:_decompress(data.slice(pos,pos+span),mini(remaining,length),"Godot")
		pos+=span
		remaining-=mini(remaining,length)
	if data.size()!=pos+4:failures.append("运行库末块边界")
	for dependency in ResourceLoader.get_dependencies(NATIVE):
		if not dependency.contains("res://districts/glass_deep/40_bluecloth/"):failures.append("运行库依赖越界")
	print("40 Godot RSCC 分块 ",count," 文件摘要 ",FileAccess.get_sha256(NATIVE))

func _fields() -> void:
	var folder:=root40.path_join("sources/masters/40_channels")
	var export_fields:=OS.get_cmdline_user_args().has("--fields40") and not FileAccess.file_exists(root40.path_join("ready.json"))
	if export_fields:DirAccess.make_dir_recursive_absolute(folder)
	var channels:={}
	var hashes:={}
	for name:String in WORKSHOP.fields:
		var data:Array=WORKSHOP.fields[name]
		var file:="40_"+name+".rgba"
		var dest:=folder.path_join(file)
		if export_fields:
			var output:=FileAccess.open(dest,FileAccess.WRITE)
			if output==null:
				failures.append("材质场写入 "+file)
				continue
			output.store_buffer(data[2])
			output.close()
		if not FileAccess.file_exists(dest) or data[2].size()!=4*data[0]*data[1] or data[2]!=FileAccess.get_file_as_bytes(dest):
			failures.append(file+" 与运行场不一致")
			continue
		var sha:=FileAccess.get_sha256(dest)
		hashes[sha]=true
		channels[name]={"file":file,"width":data[0],"height":data[1],"bytes":data[2].size(),"sha256":sha}
	if export_fields:
		var f:=FileAccess.open(folder.path_join("40_channels.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"格式":"RGBA8 无文件头，自顶向下，线性数据。R 明度，GB 取 2x-1 得坡度，A 染色权重。","材质场":channels},"\t"))
		f.close()
	if hashes.size()!=14 or WORKSHOP.forms.size()!=38 or WORKSHOP.palette.size()!=54:failures.append("原件数与台账不符")
	print("40 独立材质场逐字节回读 ",channels.size(),"，唯一摘要 ",hashes.size(),"；母件键 ",WORKSHOP.forms.size(),"；配方 ",WORKSHOP.palette.size())

func _forms() -> void:
	# 摘要只由实际网格内容产生，不掺入名称、文件名、节点、摆放位置和材质名。
	var details:={}
	var distinct:={}
	for key:String in WORKSHOP.forms:
		var form:Dictionary=WORKSHOP.forms[key]
		var row:={}
		for lod:String in ["high","low"]:
			var mesh:ArrayMesh=form[lod]
			var ctx:=HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			for i in mesh.get_surface_count():
				var a:=mesh.surface_get_arrays(i)
				for slot:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]:
					ctx.update(a[slot].to_byte_array())
			var digest:=ctx.finish().hex_encode()
			if distinct.has(digest):failures.append("重复几何 "+key+" 与 "+distinct[digest])
			distinct[digest]=key+"_"+lod
			row[lod]=digest
		details[key]=row
	if OS.get_cmdline_user_args().has("--fields40") and not FileAccess.file_exists(root40.path_join("ready.json")):
		var f:=FileAccess.open(root40.path_join("sources/design/40_geometry.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(details,"\t"))
		f.close()
	var path:=root40.path_join("sources/design/40_geometry.json")
	if not FileAccess.file_exists(path) or JSON.parse_string(FileAccess.get_file_as_string(path))!=details:failures.append("运行几何与单件摘要不符")
	print("40 近远两档独立几何摘要 ",distinct.size(),"，按用途合并为 ",details.size()," 个唯一原件")
