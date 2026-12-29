extends RefCounted

const DIR := "res://districts/glass_deep/30_honeyreef/art/30_"
const AMBER=preload("res://districts/glass_deep/30_honeyreef/art/30_amber.gdshader")
const SPAN:=96.
const HI:=[570.,274.,151.,61.]
const LO:=[323.,157.,107.,41.]
var stock:={}
var opened:={}
var cache:={}
var material:=ShaderMaterial.new()
var country:Dictionary
var groups:={}
var active:={}
var last:=Vector3.INF
var low:=false
var owner:Node3D
var misses:=[]

func start(root: Node3D) -> void:
	owner=root
	material.shader=AMBER
	material.resource_name="30_层岩蜂蜡"
	for tag in ["craft","flora","shelter","reef","land"]:
		var f:=FileAccess.open(DIR+tag+".h30",FileAccess.READ)
		assert(f!=null)
		var header:=f.get_buffer(7).get_string_from_ascii()
		assert(header=="HONEY30")
		opened[tag]=f
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+tag+".json"))
		for name in data:
			assert(not stock.has(name))
			stock[name]=[tag,data[name]]
	country=JSON.parse_string(FileAccess.get_file_as_string(DIR+"country.json"))
	for item in country.objects:
		var name:String=item[0]
		var p:=vec(item[1])
		var center:=vec(country.terrain[name]) if country.terrain.has(name) else p
		var tier:=int(item[4])
		var key:=Vector3i(floori(center.x/SPAN),tier,floori(center.z/SPAN))
		if not groups.has(key): groups[key]={}
		if not groups[key].has(name): groups[key][name]=[]
		var rotation:=Basis(Vector3.UP,float(item[2]))
		groups[key][name].append(Transform3D(rotation*Basis.from_scale(vec(item[3])),p))

static func vec(q: Array) -> Vector3:
	return Vector3(q[0],q[1],q[2])

func mesh(name: String) -> ArrayMesh:
	if cache.has(name): return cache[name]
	if not stock.has(name):
		misses.append(name)
		push_error("本区缺件 "+name)
		return null
	var f:FileAccess=opened[stock[name][0]]
	var info:Array=stock[name][1]
	f.seek(int(info[0]))
	var n:=int(info[1])
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
	arr[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
	arr[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
	arr[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
	arr[Mesh.ARRAY_INDEX]=f.get_buffer(int(info[2])*4).to_int32_array()
	var res:=ArrayMesh.new()
	res.resource_name="30_"+str(info[3])
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	res.surface_set_material(0,material)
	cache[name]=res
	return res

func piece(parent: Node3D, name: String, p: Vector3=Vector3.ZERO, angle: float=0., scale: Vector3=Vector3.ONE) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name="30_"+name
	node.mesh=mesh(name)
	node.transform=Transform3D(Basis(Vector3.UP,angle)*Basis.from_scale(scale),p)
	node.extra_cull_margin=.19
	parent.add_child(node,true)
	return node

func batch(parent: Node3D, name: String, transforms: Array, shadows: bool=true) -> MultiMeshInstance3D:
	var inst:=MultiMeshInstance3D.new()
	var many:=MultiMesh.new()
	many.transform_format=MultiMesh.TRANSFORM_3D
	many.mesh=mesh(name)
	many.instance_count=transforms.size()
	for i in transforms.size(): many.set_instance_transform(i,transforms[i])
	inst.multimesh=many
	inst.name="30_"+name+"_集"
	inst.extra_cull_margin=.24
	if not shadows: inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst,true)
	return inst

func _add(key: Vector3i) -> void:
	var node:=Node3D.new()
	node.name="30_分带_%d_%d_%d"%[key.x,key.y,key.z]
	owner.add_child(node,true)
	active[key]=node
	for name in groups[key]:
		var list:Array=groups[key][name]
		if list.size()>1:
			batch(node,name,list,key.y==1 and not low)
		else:
			var single:=piece(node,name)
			single.transform=list[0]
			if key.y<0 or key.y>=2 or low: single.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _drop(key: Vector3i) -> void:
	var node:Node3D=active[key]
	owner.remove_child(node)
	node.queue_free()
	active.erase(key)
	for name in groups[key]:
		if country.terrain.has(name): cache.erase(name)

func focus(p: Vector3, force: bool=false) -> void:
	if not force and p.distance_squared_to(last)<54.: return
	last=p
	for key in groups:
		var center:=Vector2((key.x+.5)*SPAN,(key.z+.5)*SPAN)
		var dist:=Vector2(p.x,p.z).distance_to(center)
		var reach:float=10000. if key.y<0 else (LO[key.y] if low else HI[key.y])
		reach+=SPAN*.717
		if active.has(key):
			if dist>reach+21.: _drop(key)
		elif dist<=reach:
			_add(key)

func set_low(enabled: bool) -> void:
	if low==enabled: return
	low=enabled
	material.set_shader_parameter("thrift",low)
	for key in active.keys(): _drop(key)
	if last.is_finite(): focus(last,true)

func dispose() -> void:
	for f in opened.values(): f.close()
	opened.clear()
	cache.clear()
	active.clear()
	groups.clear()
	owner=null
