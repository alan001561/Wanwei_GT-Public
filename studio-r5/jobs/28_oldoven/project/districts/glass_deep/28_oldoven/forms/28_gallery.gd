extends RefCounted

const BANK = "res://districts/glass_deep/28_oldoven/forms/"
const SURFACE = preload("28_surface.gdshader")
var material := ShaderMaterial.new()
var valid := ShaderMaterial.new()
var invalid := ShaderMaterial.new()
var cache: Dictionary = {}
var active_keys: Dictionary = {}
var _near: Array = []
var _trim := false
var _dusk := 0.0

func _init() -> void:
	for m in [material,valid,invalid]:
		m.shader = SURFACE
	valid.set_shader_parameter("preview",1.0)
	invalid.set_shader_parameter("preview",-1.0)

func get_form(key: String) -> ArrayMesh:
	if cache.has(key):
		return cache[key]
	if not key.is_valid_identifier():
		push_error("28 网格名不可用 " + key)
		return null
	var f := FileAccess.open(BANK+"28_"+key+".m28",FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii() != "OV28":
		push_error("28 网格标记损坏 " + key)
		return null
	var count := f.get_32()
	var ic := f.get_32()
	if count < 3 or ic % 3 != 0 or f.get_length() != 12 + count*56 + ic*4:
		push_error("28 网格长度错误 " + key)
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=f.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=f.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=f.get_buffer(count*8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=f.get_buffer(count*8).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=f.get_buffer(count*16).to_color_array()
	arrays[Mesh.ARRAY_INDEX]=f.get_buffer(ic*4).to_int32_array()
	f.close()
	var form := ArrayMesh.new()
	form.resource_name="28_"+key
	form.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	form.surface_set_material(0,material)
	cache[key]=form
	return form

func put(parent: Node3D, key: String, p := Vector3.ZERO, yaw := 0.0, scale_by := Vector3.ONE, limit := 0.0, trim := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = get_form(key)
	mi.name="28_"+key
	mi.position=p
	mi.rotation.y=yaw
	mi.scale=scale_by
	mi.visibility_range_end=limit
	mi.visibility_range_end_margin=minf(3.0,limit*.07)
	parent.add_child(mi)
	active_keys[key]=true
	if trim:
		decorate(mi,limit)
	return mi

func cluster(parent: Node3D, key: String, transforms: Array, limit: float, trim := true) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=get_form(key)
	multi.instance_count=transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i,transforms[i])
	node.name="28_cluster_"+key
	node.multimesh=multi
	node.visibility_range_end=limit
	parent.add_child(node)
	if trim:
		decorate(node,limit)
	active_keys[key]=true
	return node

func decorate(node: GeometryInstance3D, limit: float) -> void:
	_near.append([weakref(node),limit])
	node.visibility_range_end=limit*.47 if _trim else limit
	node.visible=not _trim or limit>=52.0

func detail(enabled: bool) -> void:
	_trim=enabled
	for i in range(_near.size()-1,-1,-1):
		var target = _near[i][0].get_ref()
		if target==null:
			_near.remove_at(i)
			continue
		var limit: float=_near[i][1]
		target.visibility_range_end=limit*.47 if _trim else limit
		target.visible=not _trim or limit>=52.0
	for m in [material,valid,invalid]:
		m.set_shader_parameter("simple",enabled)

func night(amount: float) -> void:
	_dusk=clampf(amount,0,1)
	for m in [material,valid,invalid]:
		m.set_shader_parameter("dusk",_dusk)
