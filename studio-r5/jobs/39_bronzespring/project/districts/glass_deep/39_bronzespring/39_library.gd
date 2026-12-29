extends RefCounted

# 本地的材质与单件库。运行文件不含外部场景、插件、绝对路径或动态脚本。
const ROOT := "res://districts/glass_deep/39_bronzespring/"
const ART := ROOT+"art/39_"
var recipes:Dictionary={}
var textures:Dictionary={}
var surfaces:Dictionary={}
var models:Dictionary={}
var specs:Dictionary={}
var placements:Array=[]
var catalog:Dictionary={}
var light_items:Array=[]
var fonts:Dictionary={}
var low:=false
var night:=.0
var focus:=Vector3.INF
var unique_instantiated:Dictionary={}
var origin:Node3D

func _init() -> void:
	recipes=JSON.parse_string(FileAccess.get_file_as_string(ART+"surfaces.json"))
	assert(recipes.size()>=30)

func font(title:=false) -> SystemFont:
	if fonts.has(title):return fonts[title]
	var result:=SystemFont.new()
	result.font_names=PackedStringArray(["STKaiti","KaiTi","Kaiti SC","Noto Serif CJK SC","Microsoft YaHei","Noto Sans CJK SC"]) if title else PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","WenQuanYi Zen Hei","Droid Sans Fallback"])
	result.font_weight=600 if title else 500
	result.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
	fonts[title]=result
	return result

func _read_texture(key:String) -> Array:
	if textures.has(key):return textures[key]
	var file:=FileAccess.open(ART+key+".39map",FileAccess.READ)
	var magic:=file.get_buffer(4).get_string_from_ascii()
	assert(magic=="Q39T")
	var size:=file.get_32()
	var length:=file.get_32()
	assert(size==512 and length==7*size*size)
	var raw:=file.get_buffer(file.get_length()-12).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	file.close()
	assert(raw.size()==length)
	var split:=size*size*4
	var a:=Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,raw.slice(0,split))
	var b:=Image.create_from_data(size,size,false,Image.FORMAT_RGB8,raw.slice(split))
	a.generate_mipmaps()
	b.generate_mipmaps(true)
	var albedo:=ImageTexture.create_from_image(a)
	var normal:=ImageTexture.create_from_image(b)
	albedo.resource_name="39_"+key+"_色与粗糙度"
	normal.resource_name="39_"+key+"_法线"
	textures[key]=[albedo,normal]
	return textures[key]

func material(key:String) -> StandardMaterial3D:
	if surfaces.has(key):return surfaces[key]
	var data:Array=recipes[key]
	var tex:=_read_texture(data[0])
	var m:=StandardMaterial3D.new()
	m.resource_name="39_"+key
	m.albedo_color=Color.from_string(data[1],Color.DARK_SLATE_GRAY)
	m.albedo_texture=tex[0]
	m.roughness_texture=tex[0]
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	m.metallic=data[2]
	m.roughness=clampf(data[3]*.92,.06,1.0)
	m.normal_enabled=true
	m.normal_texture=tex[1]
	m.normal_scale=data[4]
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.metallic_specular=.365
	if data[5]>0:
		m.emission_enabled=true
		m.emission=m.albedo_color
		m.emission_texture=tex[0]
		m.emission_energy_multiplier=float(data[5])*(.62+.73*night)
	surfaces[key]=m
	return m

func _header(file:FileAccess) -> Dictionary:
	var magic:=file.get_buffer(4).get_string_from_ascii()
	assert(magic=="Q39M")
	var size:=file.get_32()
	assert(size>5 and size<65536)
	return JSON.parse_string(file.get_buffer(size).get_string_from_utf8())

func _known(key:String) -> bool:
	return key.is_valid_identifier() and not key.begins_with("_")

func info(key:String) -> Dictionary:
	if specs.has(key):return specs[key]
	assert(_known(key))
	var file:=FileAccess.open(ART+key+".39mesh",FileAccess.READ)
	specs[key]=_header(file)
	file.close()
	return specs[key]

func hook(key:String,label:String) -> Vector3:
	var a:Array=info(key).hooks[label]
	return Vector3(a[0],a[1],a[2])

func mesh(key:String,simple:=false) -> ArrayMesh:
	var id:=key+("_low" if simple else "")
	if models.has(id):return models[id]
	assert(_known(key))
	var file:=FileAccess.open(ART+id+".39mesh",FileAccess.READ)
	var spec:=_header(file)
	specs[id]=spec
	assert(spec.key=="39_"+id)
	var payload:=file.get_buffer(file.get_length()-file.get_position()).decompress(int(spec.bytes),FileAccess.COMPRESSION_DEFLATE)
	file.close()
	assert(payload.size()==int(spec.bytes))
	var stream:=StreamPeerBuffer.new()
	stream.data_array=payload
	var target:=ArrayMesh.new()
	target.resource_name=spec.key
	for slot in spec.slots:
		var attr: Array=[]
		attr.resize(Mesh.ARRAY_MAX)
		var count:=int(slot[1])
		var idx_count:=int(slot[2])
		var positions:=PackedVector3Array()
		var normals:=PackedVector3Array()
		var uvs:=PackedVector2Array()
		positions.resize(count)
		normals.resize(count)
		uvs.resize(count)
		var points: PackedFloat32Array=stream.get_data(count*12)[1].to_float32_array()
		var ns: PackedFloat32Array=stream.get_data(count*12)[1].to_float32_array()
		attr[Mesh.ARRAY_TANGENT]=stream.get_data(count*16)[1].to_float32_array()
		var maps: PackedFloat32Array=stream.get_data(count*8)[1].to_float32_array()
		for j in range(count):
			positions[j]=Vector3(points[3*j],points[3*j+1],points[3*j+2])
			normals[j]=Vector3(ns[3*j],ns[3*j+1],ns[3*j+2])
			uvs[j]=Vector2(maps[2*j],maps[2*j+1])
		attr[Mesh.ARRAY_VERTEX]=positions
		attr[Mesh.ARRAY_NORMAL]=normals
		attr[Mesh.ARRAY_TEX_UV]=uvs
		attr[Mesh.ARRAY_INDEX]=stream.get_data(idx_count*4)[1].to_int32_array()
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attr)
		var last:=target.get_surface_count()-1
		target.surface_set_material(last,material(slot[0]))
		target.surface_set_name(last,"39_"+slot[0])
	models[id]=target
	return target

func place(parent:Node3D,key:String,p:Vector3,angle:=0.,cut:=42.,label:="",ornament:=false) -> MeshInstance3D:
	var model:=MeshInstance3D.new()
	model.name="39_"+(label if label!="" else key)+"_%04d"%placements.size()
	model.transform=Transform3D(Basis(Vector3.UP,angle),p)
	model.set_meta("_39_key",key)
	model.set_meta("_39_cut",cut)
	var centre:Vector3=parent.global_transform*p if parent.is_inside_tree() else p
	if is_instance_valid(origin) and origin.is_inside_tree():centre=origin.to_local(centre)
	var simple:=low or centre.distance_squared_to(focus)>cut*cut
	model.mesh=mesh(key,simple)
	model.visibility_range_end=maxf(45.,cut*3.2)
	model.visibility_range_end_margin=4.
	model.visible=not (ornament and low)
	parent.add_child(model)
	placements.append([model,key,cut,ornament,simple,centre])
	unique_instantiated[key]=true
	catalog[model.name]=key
	return model

func detach(instance:Node3D) -> void:
	for j in range(placements.size()-1,-1,-1):
		if placements[j][0]==instance:
			placements.remove_at(j)
	if is_instance_valid(instance):instance.queue_free()

func set_focus(p:Vector3,force:=false) -> void:
	if not force and p.distance_squared_to(focus)<9.:return
	focus=p
	for entry in placements:
		var n:MeshInstance3D=entry[0]
		if not is_instance_valid(n):continue
		var dist:float=entry[5].distance_squared_to(p)
		var scale_range:float=.93 if entry[4] else 1.08
		var simple:bool=low or dist>pow(entry[2]*scale_range,2)
		if entry[4]!=simple or force:
			n.mesh=mesh(entry[1],simple)
			entry[4]=simple
		if entry[3] and force:n.visible=not low
	_update_lights()

func set_low_detail(value:bool) -> void:
	low=value
	set_focus(focus,true)

func lamp(parent:Node3D,p:Vector3,tint:Color,radius:float,power:float,day:=.27) -> OmniLight3D:
	var n:=OmniLight3D.new()
	n.name="39_灯火_%03d"%light_items.size()
	n.light_color=tint
	n.position=p
	n.omni_range=radius
	n.omni_attenuation=1.55
	n.light_indirect_energy=.0
	n.shadow_enabled=false
	parent.add_child(n)
	light_items.append([n,p,power,day])
	return n

func _update_lights() -> void:
	for meta in light_items:
		var light:OmniLight3D=meta[0]
		if not is_instance_valid(light):continue
		light.visible=focus.distance_squared_to(meta[1])<(324. if low else 1849.)
		light.light_energy=meta[2]*lerpf(meta[3],1.,night)

func set_night(amount:float) -> void:
	night=clampf(amount,0.,1.)
	for k in surfaces:
		if recipes[k][5]>0.:
			surfaces[k].emission_energy_multiplier=recipes[k][5]*(.62+.73*night)
	_update_lights()

func sign_text(parent:Node3D,p:Vector3,angle:float,title:String,size_m:=.255,distance:=34.) -> Label3D:
	var n:=Label3D.new()
	n.name="39_题字_"+title
	n.font=font(true)
	n.font_size=78
	n.outline_size=10
	n.modulate=Color("f4d39a")
	n.outline_modulate=Color("231b17")
	n.pixel_size=size_m/78.
	n.text=title
	n.position=p
	n.rotation.y=angle
	n.double_sided=false
	n.shaded=false
	n.visibility_range_end=distance
	parent.add_child(n)
	return n
