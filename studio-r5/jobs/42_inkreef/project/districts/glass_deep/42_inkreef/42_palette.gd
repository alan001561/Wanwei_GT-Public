extends RefCounted

## 仅解码本组有目录索引的静态字节。没有动态脚本加载，也不执行外部归档。
const L=preload("42_layout.gd")
const PATINA=preload("shaders/42_patina.gdshader")
const TIDE=preload("shaders/42_lagoon.gdshader")
const BROOK=preload("shaders/42_brook.gdshader")
const PATH="res://districts/glass_deep/42_inkreef/art/42_atelier.reef"
var archive:=ZIPReader.new()
var catalog:Dictionary
var mats:Dictionary={}
var textures:Dictionary={}
var meshes:Dictionary={}
var water:Array[ShaderMaterial]=[]
var origin:=L.S
var low:=false
var rain:=0.
var night:=0.
var current:=0.
var centers:=PackedVector4Array()
var levels:=PackedVector2Array()

func _init() -> void:
	var err:=archive.open(PATH)
	assert(err==OK,"42：运行母件读取失败")
	catalog=JSON.parse_string(archive.read_file("42_catalog.json").get_string_from_utf8())
	assert(catalog.owner==L.ID)
	for pond in L.PONDS:
		centers.append(Vector4(pond[0],pond[1],pond[2],pond[3]))
		levels.append(Vector2(pond[4],pond[6]))
		var material:=ShaderMaterial.new()
		material.shader=TIDE
		material.resource_name="42_water_"+str(water.size()+1)
		material.set_shader_parameter("level",L.S.y+pond[4])
		material.set_shader_parameter("amplitude",pond[6])
		material.render_priority=-1
		water.append(material)

func _tex(key:String) -> Texture2D:
	if not textures.has(key):
		var img:=Image.new()
		var error:=img.load_png_from_buffer(archive.read_file(key))
		assert(error==OK and not img.is_empty(),key)
		img.generate_mipmaps()
		var t:=ImageTexture.create_from_image(img)
		t.resource_name=key
		textures[key]=t
	return textures[key]

func mat(key:String,sway:=false) -> ShaderMaterial:
	var name:=key+("_tide" if sway else "")
	if mats.has(name): return mats[name]
	var desc:Dictionary=catalog.materials[key]
	var material:=ShaderMaterial.new()
	material.shader=PATINA
	material.resource_name="deep_slate_01" if key=="slate" else "42_"+name
	material.set_shader_parameter("pigment",_tex(desc.base))
	material.set_shader_parameter("relief",_tex(desc.detail))
	material.set_shader_parameter("metal",desc.metal)
	material.set_shader_parameter("sway",1. if sway else 0.)
	material.set_shader_parameter("reef",1. if key=="reef" else 0.)
	material.set_shader_parameter("rock",1. if key in ["slate","rock"] else 0.)
	material.set_shader_parameter("glaze",1. if key in ["glaze","nacre","brass"] else 0.)
	material.set_shader_parameter("warm",1. if key=="paper" else 0.)
	material.set_shader_parameter("basins",centers)
	material.set_shader_parameter("level",levels)
	material.set_shader_parameter("origin",origin)
	_sync(material,true)
	mats[name]=material
	return material

func _sync(m:ShaderMaterial,all:bool) -> void:
	m.set_shader_parameter("seconds",current)
	m.set_shader_parameter("swell",L.phase(current))
	if all:
		m.set_shader_parameter("simple",low)
		m.set_shader_parameter("rain",rain)
		m.set_shader_parameter("dusk",night)

func floor_mat() -> ShaderMaterial:
	if not mats.has("road"):
		var m:=mat("slate").duplicate() as ShaderMaterial
		m.resource_name="deep_slate_01"
		m.set_shader_parameter("paved",true)
		mats["road"]=m
	return mats["road"]

func channel() -> ShaderMaterial:
	if not mats.has("brook"):
		var m:=ShaderMaterial.new()
		m.resource_name="42_涌泉沟"
		m.shader=BROOK
		m.set_shader_parameter("origin",origin)
		m.set_shader_parameter("stone",_tex(catalog.materials.slate.base))
		_sync(m,true)
		mats["brook"]=m
	return mats["brook"]

func tick(sec:float) -> void:
	current=sec
	for m in mats.values(): _sync(m,false)
	for m in water: _sync(m,false)

func optics(pos:Vector3,is_low:bool,dark:float,shower:float) -> void:
	origin=pos
	low=is_low
	night=dark
	rain=shower
	for m in mats.values():
		m.set_shader_parameter("origin",origin)
		_sync(m,true)
	for m in water: _sync(m,true)

func model(key:String,lite:bool) -> ArrayMesh:
	var entry:Dictionary=catalog.models[key]["low" if lite else "high"]
	var id:String=entry.name
	if meshes.has(id): return meshes[id]
	var result:=ArrayMesh.new()
	result.resource_name=id
	var buf:=archive.read_file(entry.file)
	var offset:=0
	for s in entry.surfaces:
		var count:=int(s[1])
		var size:=count*12
		var v:=buf.slice(offset,offset+size).to_float32_array()
		offset+=size
		var n:=buf.slice(offset,offset+size).to_float32_array()
		offset+=size
		var u:=buf.slice(offset,offset+count*8).to_float32_array()
		offset+=count*8
		var c:=buf.slice(offset,offset+size).to_float32_array()
		offset+=size
		var indices:=buf.slice(offset,offset+int(s[2])*4).to_int32_array()
		offset+=int(s[2])*4
		var pos:=PackedVector3Array()
		var normal:=PackedVector3Array()
		var paint:=PackedColorArray()
		var uv:=PackedVector2Array()
		pos.resize(count)
		normal.resize(count)
		paint.resize(count)
		uv.resize(count)
		for i in count:
			var a:=3*i
			pos[i]=Vector3(v[a],v[a+1],v[a+2])
			normal[i]=Vector3(n[a],n[a+1],n[a+2])
			paint[i]=Color(c[a],c[a+1],c[a+2])
			uv[i]=Vector2(u[i*2],u[i*2+1])
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=pos
		arrays[Mesh.ARRAY_NORMAL]=normal
		arrays[Mesh.ARRAY_COLOR]=paint
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=indices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var bends:bool=(key.begins_with("fan") and s[0]=="reef") or (key=="kelp" and s[0]=="leaf")
		result.surface_set_material(result.get_surface_count()-1,mat(s[0],bends))
	assert(offset==buf.size(),id)
	meshes[id]=result
	return result

func socket(key:String,hook:String,lite:=false) -> Vector3:
	var pos:Array=catalog.models[key]["low" if lite else "high"].sockets[hook]
	return Vector3(pos[0],pos[1],pos[2])
