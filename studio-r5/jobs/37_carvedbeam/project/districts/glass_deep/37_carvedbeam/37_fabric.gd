extends Node3D
## 仅承管模块内的实物、材质和分组显隐。宿主控制相机、光照与环境。

const Walk := preload("37_walk.gd")
const ROOT := "res://districts/glass_deep/37_carvedbeam/"
const SHADER := ROOT+"37_surface.gdshader"
var surface := ShaderMaterial.new()
var pages := {}
var active := {}
var refs := {}
var levels := {}
var forms := {}
var backlog: Array = []
var target := Vector3.INF
var low := false
var made := 0
var freed := 0
var all_keys := {}
var marks3d: Node3D
var last_error := ""
var pages_busy := false
var shader_ready := false
var typeface := SystemFont.new()

func _texture(name37: String) -> Texture2D:
	var bytes := FileAccess.get_file_as_bytes(ROOT+"37_field/37_"+name37+".tex37")
	var im := Image.new()
	if im.load_png_from_buffer(bytes) != OK:
		last_error = "无法解码材质 "+name37
		push_error(last_error)
		return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func build(meta: Dictionary) -> void:
	# 着色器请求先发，贴图和索引同步解码期间不提前 get。
	var err := ResourceLoader.load_threaded_request(SHADER,"Shader")
	var layout := Walk.data("layout")
	levels = layout.parts
	for item in layout.objects:
		var p := Walk.vec(item[1])
		var span := 32 if absf(p.x)<128 and absf(p.z)<208 else 128
		var key := Vector3i(floori(p.x/span),span,floori(p.z/span))
		if item[4] == 3 or item[4] == 4:
			key = Vector3i(0,-int(item[4]),0)
		if not pages.has(key):
			pages[key] = []
		pages[key].append(item)
	var color_tex := _texture("color")
	var field_tex := _texture("micro")
	surface.resource_local_to_scene = true
	if err==OK and ResourceLoader.load_threaded_get_status(SHADER)==ResourceLoader.THREAD_LOAD_LOADED:
		surface.shader = ResourceLoader.load_threaded_get(SHADER)
	else:
		# 极慢介质时优先保证实物已有原材质，避免任何一帧默认材质。
		surface.shader = Shader.new()
		surface.shader.code = FileAccess.get_file_as_string(SHADER)
	shader_ready = surface.shader != null
	surface.set_shader_parameter("body_tex",color_tex)
	surface.set_shader_parameter("micro_tex",field_tex)
	typeface.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","SimHei"])
	marks3d=Node3D.new()
	marks3d.name = "37_Plaques"
	add_child(marks3d)
	for s in meta.signs:
		var plate := Label3D.new()
		plate.text = s[0]
		plate.position = Walk.vec(s[1])
		plate.rotation.y = s[2]
		plate.font = typeface
		plate.font_size = 37
		plate.pixel_size = s[3]
		plate.modulate = Color("f6d18b")
		plate.outline_modulate = Color("36190f")
		plate.outline_size = 4
		plate.double_sided = false
		plate.visibility_range_end = 58
		plate.visibility_range_end_margin = 5.0
		marks3d.add_child(plate)

func get_form(key: String, level: int) -> ArrayMesh:
	var list: Array=levels.get(key,[0,1,2])
	var label := key+"_"+str(int(list[mini(level,list.size()-1)]))
	if forms.has(label):
		return forms[label]
	var path := ROOT+"37_form/37_"+label+".m37"
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		last_error = "缺少原件 "+path
		push_error(last_error)
		return null
	var size := file.get_32()
	var n := file.get_32()
	var elements := file.get_32()
	var raw := file.get_buffer(file.get_length()-12).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	file.close()
	if raw.size()!=n*40+elements*4 or n<3:
		last_error = "网格字节数异常 "+path
		push_error(last_error)
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=raw.slice(0,n*12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=raw.slice(n*12,n*24).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV]=raw.slice(n*24,n*32).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2]=raw.slice(n*32,n*40).to_vector2_array()
	a[Mesh.ARRAY_INDEX]=raw.slice(n*40).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.resource_name = "37_"+label
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,surface)
	forms[label]=mesh
	all_keys[key]=true
	return mesh

func single(to: Node3D, key: String, loc: Vector3, level:=0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "37_"+key
	node.mesh = get_form(key,level)
	node.position=loc
	if key=="lamp":node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(node)
	return node

func _page_lod(k: Vector3i, p: Vector3) -> int:
	if k.y == -4:
		return 0
	if k.y == -3:
		var d := Vector2(p.x,p.z+60.0).length()
		return 3 if d>810 else (int(low) if d<185 else 2)
	var size := k.y
	var d2 := Vector2(p.x-(float(k.x)+0.5)*size,p.z-(float(k.z)+0.5)*size).length()
	var far := size==128
	var prev: int = active.get(k,{"level":3}).level
	var pad := 6.0 if prev!=3 else 0.0
	if d2>(485.0 if far else 315.0)+pad:
		return 3
	var first := 139.0 if far else 52.0
	var second := 278.0 if far else 117.0
	if d2<first+(6.0 if prev==0 else 0.0):
		return int(low)
	return 1 if d2<second+(7.0 if prev==1 else 0.0) and not low else 2

func _drop(k: Vector3i) -> void:
	if not active.has(k):
		return
	var old: Dictionary = active[k]
	old.node.free()
	for label in old.used:
		refs[label] -= 1
		if refs[label]<=0:
			refs.erase(label)
			if label.begins_with("way") or label.begins_with("hall") or label.begins_with("gutter"):
				forms.erase(label)
	active.erase(k)
	freed += 1

func _set_page(k: Vector3i, level: int) -> void:
	if level==3:
		_drop(k)
		return
	if active.has(k) and active[k].level==level and active[k].simple==low:
		return
	var groups := {}
	var holder := Node3D.new()
	holder.name = "37_Page_%d_%d_%d_L%d"%[k.x,k.z,k.y,level]
	for item in pages[k]:
		var kind := int(item[4])
		if (kind==2 and (low or level==2)) or (kind==6 and (level>0 or low)) or (kind==1 and level==2):
			continue
		var key: String=item[0]
		if not groups.has(key):
			groups[key]=[]
		var tr:=Transform3D(Basis(Vector3.UP,item[2]).scaled_local(Walk.vec(item[3])),Walk.vec(item[1]))
		groups[key].append(tr)
	var used: Array = []
	for key in groups:
		var mesh := get_form(key, level)
		if mesh==null:
			continue
		var label := mesh.resource_name.trim_prefix("37_")
		refs[label]=refs.get(label,0)+1
		used.append(label)
		var items: Array = groups[key]
		var node: GeometryInstance3D
		if items.size()==1:
			var ins := MeshInstance3D.new()
			ins.mesh=mesh
			ins.transform=items[0]
			node=ins
		else:
			var multi := MultiMeshInstance3D.new()
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh=mesh
			batch.instance_count=items.size()
			for j in items.size():
				batch.set_instance_transform(j,items[j])
			multi.multimesh=batch
			node=multi
		node.name="37_"+key
		if k.y==-4 or level==2 or key=="lamp":
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		holder.add_child(node)
	_drop(k)
	add_child(holder)
	active[k]={"node":holder,"level":level,"used":used,"simple":low}
	made+=1

func focus(p: Vector3, immediately:=false) -> void:
	if not immediately and target.distance_squared_to(p)<25.0:
		return
	target=p
	backlog.clear()
	for key in pages:
		var next := _page_lod(key,p)
		if next==3:
			if active.has(key): _drop(key)
		elif not active.has(key) or active[key].level!=next or active[key].simple!=low:
			backlog.append([key,next])
	backlog.sort_custom(func(a,b): return a[1]<b[1])
	pages_busy=not backlog.is_empty()
	if immediately:
		flush()

func flush() -> void:
	while not backlog.is_empty():
		var pair: Array=backlog.pop_front()
		_set_page(pair[0],pair[1])
	pages_busy=false

func _process(_dt: float) -> void:
	if backlog.is_empty(): return
	var start := Time.get_ticks_usec()
	while not backlog.is_empty() and Time.get_ticks_usec()-start<3200:
		var pair: Array = backlog.pop_front()
		_set_page(pair[0],pair[1])
	pages_busy=not backlog.is_empty()

func quality(value: bool) -> void:
	if low==value: return
	low=value
	surface.set_shader_parameter("simple",value)
	focus(target,true)
