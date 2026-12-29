extends RefCounted

const ClothShader = preload("40_fabric.gdshader")
const Workshop = preload("40_workshop.res")
var library:Dictionary=Workshop.forms
var textures:Dictionary={}
var materials:Dictionary={}
var mobile:Array=[]
var mounted:Array=[]
var lamplight:Array=[]
var silks:Array=[]
var budget:=false
var weather:=Vector3(-2.,-2.,-2.)
var last_focus:=Vector3(1.e6,0,0)
var allocated:Array=[]
var count_by_key:Dictionary={}
var night:=.86

func _init() -> void:
	for key in Workshop.fields:
		var f:Array=Workshop.fields[key]
		var im:=Image.create_from_data(f[0],f[1],false,Image.FORMAT_RGBA8,f[2])
		im.generate_mipmaps()
		textures[key]=ImageTexture.create_from_image(im)
	for i in 20: lamplight.append([])
	for i in 8: silks.append([])

func material(key:String) -> ShaderMaterial:
	if materials.has(key):return materials[key]
	var desc:Array=Workshop.palette[key]
	var m:=ShaderMaterial.new()
	m.shader=ClothShader
	m.resource_name="40_"+key
	m.set_shader_parameter("channels",textures[desc[0]])
	m.set_shader_parameter("dye",Color(desc[1]))
	m.set_shader_parameter("overdye",Color(desc[2]))
	m.set_shader_parameter("flame",Color(desc[1]))
	m.set_shader_parameter("nap",desc[3])
	m.set_shader_parameter("metal",desc[4])
	m.set_shader_parameter("absorption",desc[5])
	m.set_shader_parameter("emission_strength",desc[6])
	m.set_shader_parameter("paving",key in ["board","bed","deep_slate_01","oldstone"])
	m.set_shader_parameter("economy",budget)
	m.set_shader_parameter("damp",maxf(0.,weather.x))
	m.set_shader_parameter("rain",maxf(0.,weather.y))
	m.set_shader_parameter("evening",night)
	if key=="water" or key=="foam":m.set_shader_parameter("motion",5)
	if key=="leaf" or key=="grass":m.set_shader_parameter("motion",6)
	materials[key]=m
	allocated.append(m)
	return m

func variation(key:String,label:String) -> ShaderMaterial:
	var m:=material(key).duplicate(false) as ShaderMaterial
	m.resource_name="40_"+label
	allocated.append(m)
	return m

func _overrides(form:Dictionary,key:String,actor:int) -> Dictionary:
	var mats:Dictionary={}
	for mesh:ArrayMesh in [form.high,form.low]:
		for k in mesh.get_surface_count():
			var name:=mesh.surface_get_name(k)
			if mats.has(name): continue
			var m:ShaderMaterial
			if form.family=="lights" and name=="wick":
				m=variation("wick",key+"_灯火")
				m.set_shader_parameter("flame",Color(form.traits.colour))
				m.set_shader_parameter("lit_silk",true)
				m.set_shader_parameter("emission_strength",.956*float(form.traits.energy))
				m.set_shader_parameter("phase",actor*1.578)
				lamplight[actor].append(m)
			elif form.family=="silk":
				m=variation(name,key+"_"+name)
				var mode:=2
				match form.traits.cut:
					"roll","fringe":mode=1
					"split":mode=4
					"umbrella":mode=3
				m.set_shader_parameter("phase",actor*1.76)
				m.set_shader_parameter("span",float(form.traits.width))
				m.set_shader_parameter("motion",mode)
				silks[actor].append(m)
			else:m=material(name)
			mats[name]=m
	return mats

func _bind(entry:Dictionary,low:bool) -> void:
	var body:MeshInstance3D=entry.node
	var form:Dictionary=library[entry.key]
	var mesh:ArrayMesh=form.low if low else form.high
	if form.family not in ["lights","silk"]:
		# 放置点表示承放面。编条比篮足稍低，低档删掉编条后应重新贴合。
		var lift:float=-mesh.get_aabb().position.y
		body.position.y+=lift-float(entry.get("lift",0.))
		entry["lift"]=lift
	body.mesh=mesh
	for j in mesh.get_surface_count():
		body.set_surface_override_material(j,entry.mats[mesh.surface_get_name(j)])
	entry.low=low

func place(parent:Node3D,key:String,p:Vector3,yaw:=0.,limit:=86.,force_low:=false) -> MeshInstance3D:
	var form:Dictionary=library[key]
	var inst:=MeshInstance3D.new()
	var n:int=count_by_key.get(key,0)+1
	count_by_key[key]=n
	inst.name="40_"+key+"_"+str(n)
	inst.position=p
	inst.rotation.y=yaw
	inst.visibility_range_end=limit
	inst.visibility_range_end_margin=4.
	inst.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if form.family=="silk":
		inst.extra_cull_margin=.98
	var index:=-1
	if form.family in ["lights","silk"]: index=int(key.right(2))-1
	var entry:={"node":inst,"key":key,"low":false,"mats":_overrides(form,key,index),"fixed":force_low}
	_bind(entry,budget or force_low)
	parent.add_child(inst)
	if not force_low and key!="fern":
		for tag:String in form.hooks:
			var h:=Marker3D.new()
			h.name="40_"+tag
			h.position=form.hooks[tag]
			inst.add_child(h)
	mounted.append(entry)
	return inst

func focus(anchor:Node3D,local:Vector3,low:bool,force:=false) -> void:
	if not force and low==budget and local.distance_squared_to(last_focus)<3.24:return
	if budget!=low or force:
		budget=low
		for m:ShaderMaterial in allocated:m.set_shader_parameter("economy",budget)
	last_focus=local
	var target:=anchor.to_global(local)
	for e:Dictionary in mounted:
		if e.fixed:continue
		var p:Vector3=e.node.global_position
		var threshold:float=19.0 if e.low else 24.0
		if e.key.begins_with("lamp") or e.key.begins_with("cloth"):threshold+=8.
		var far:=budget or p.distance_squared_to(target)>threshold*threshold
		if far!=e.low:_bind(e,far)

func apply_climate(wet:float,rain:float,amount:float,force:=false) -> void:
	if not force and absf(weather.x-wet)<.008 and absf(weather.y-rain)<.008 and is_equal_approx(amount,night):return
	night=amount
	weather=Vector3(wet,rain,amount)
	for m:ShaderMaterial in allocated:
		m.set_shader_parameter("rain",rain)
		m.set_shader_parameter("damp",wet)
		m.set_shader_parameter("evening",amount)
		m.set_shader_parameter("breeze",.34+.62*rain)

func shine(index:int,value:float) -> void:
	for m:ShaderMaterial in lamplight[index]:m.set_shader_parameter("shine",value)

func reveal(index:int,value:float) -> void:
	for m:ShaderMaterial in silks[index]:m.set_shader_parameter("reveal",value)

func ensure_assigned() -> PackedStringArray:
	var errors:=PackedStringArray()
	for e:Dictionary in mounted:
		for i in e.node.mesh.get_surface_count():
			var m:Material=e.node.get_active_material(i)
			if m==null or not m is ShaderMaterial or m.get_shader_parameter("channels")==null:
				errors.append("%s/%d 缺材质"%[e.key,i])
	return errors
