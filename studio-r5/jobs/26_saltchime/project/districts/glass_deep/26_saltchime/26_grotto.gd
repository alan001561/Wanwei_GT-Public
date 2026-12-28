extends RefCounted
## 分片读取母件。不走导入器、不依赖运行平台的盘符，材质和网格在本区实例内复用。

const Surface = preload("26_surface.gd")
const Salt = preload("26_salt.gd")
const STONE = preload("26_saltstone.gdshader")
const MIST = preload("26_mist.gdshader")
const ARCHIVE := "res://districts/glass_deep/26_saltchime/26_vault.bin"
var archive := ZIPReader.new()
var layout := {}
var defs := {}
var objects := []
var active := {}
var meshes := {}
var shaders := {}
var light_sites := []
var lamps := []
var view: Node3D
var local_focus := Vector3(100000,0,0)
var low := false
var night := 0.
var season := {}
var terrain := Surface.new()
var waterticks := 0
var gate_bits := {}
var spindles := {}
var liquids := {}
var turn := 0.
var font := SystemFont.new()
var has_opened := false
var fault := ""

func load_into(parent: Node3D, home: Vector3) -> bool:
	view=Node3D.new()
	view.name = "26_雪盐层"
	view.position = home
	parent.add_child(view)
	font.font_names = PackedStringArray(["Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans SC","sans-serif"])
	if archive.open(ARCHIVE) != OK:
		fault = "26_vault.bin 无法读取"
		return false
	var manifest: Variant = JSON.parse_string(archive.read_file("26_index.json").get_string_from_utf8())
	if not manifest is Dictionary or manifest.get("version") != 5:
		fault = "26_index.json 版本错误"
		return false
	has_opened = true
	layout = manifest.layout
	defs = manifest.surfaces
	terrain.configure(view,layout)
	for item in manifest.places:
		var name: String = item[0]
		var meta: Array = defs[name]
		var pos := Surface.vec(item,1)
		var xf := Transform3D(Basis(Vector3.UP,item[4]).scaled(Vector3.ONE*item[5]),pos)
		objects.append([name,xf,item[6],item[7],item[8]])
		if meta[1][0]+meta[1][1]>0 or not meta[2].is_empty() or not meta[3].is_empty():
			var raw := PackedByteArray()
			if meta[1][0]+meta[1][1]>0:
				raw = archive.read_file("p/"+name)
			terrain.add_piece(name,meta,raw,xf)
		for data in meta[4]:
			light_sites.append([xf * Surface.vec(data),data[3],data[4]*item[5]])
	for i in 5:
		var light := OmniLight3D.new()
		light.name = "26_檐灯%d"%i
		light.light_color = Color("ffb16c")
		light.shadow_enabled = false
		light.visible = false
		view.add_child(light)
		lamps.append(light)
	for room in layout.rooms:
		signboard(room.name,Surface.vec(room.placard),room.rot,.34)
	for item in layout.get("signs",[]):
		signboard(item[0],Surface.vec(item[1]),item[2],item[3])
	for gate in layout.gates:
		gate_bits[gate.id] = false
	return true

func signboard(words: String, pos: Vector3, yaw: float, size: float) -> Label3D:
	var label := Label3D.new()
	label.name = "26_匾_"+words
	label.font = font
	label.font_size = 60
	label.pixel_size = size/60.
	label.outline_size = 5
	label.modulate = Color("ffe2a4")
	label.outline_modulate = Color("522b2a")
	label.position = pos
	label.text = words
	label.rotation.y = yaw
	label.visibility_range_end = 38.
	label.visibility_range_end_margin = 2.
	view.add_child(label)
	return label

func finish(kind: int) -> ShaderMaterial:
	if not shaders.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = MIST if kind == 16 else STONE
		mat.resource_name = "deep_slate_01" if kind == 1 else "26_"+str(layout.kinds[kind])
		if kind != 16:
			mat.set_shader_parameter("family",kind)
			mat.set_shader_parameter("origin_m",view.global_position)
		mat.set_shader_parameter("economical",low)
		mat.set_shader_parameter("night",night)
		shaders[kind] = mat
	return shaders[kind]

func follow_origin() -> void:
	for kind in shaders:
		if kind!=16: shaders[kind].set_shader_parameter("origin_m",view.global_position)
	for mat in liquids.values(): mat.set_shader_parameter("origin_m",view.global_position)

func read_mesh(key: String) -> ArrayMesh:
	if meshes.has(key):
		return meshes[key]
	var data := archive.read_file("g/"+key)
	var off := 0
	var mesh := ArrayMesh.new()
	mesh.resource_name = key
	for batch in defs[key][0]:
		var kind := int(batch[0])
		var n := int(batch[1])
		var count := int(batch[2])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var vv := data.slice(off,off+n*12).to_float32_array()
		off += n*12
		var nn := data.slice(off,off+n*12).to_float32_array()
		off += n*12
		var tt := data.slice(off,off+n*8).to_float32_array()
		off += n*8
		var cc := data.slice(off,off+n*12).to_float32_array()
		off += n*12
		var v := PackedVector3Array()
		var nor := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		v.resize(n)
		nor.resize(n)
		uv.resize(n)
		col.resize(n)
		for i in n:
			var j := i*3
			v[i] = Vector3(vv[j],vv[j+1],vv[j+2])
			nor[i] = Vector3(nn[j],nn[j+1],nn[j+2])
			uv[i] = Vector2(tt[i*2],tt[i*2+1])
			col[i] = Color(cc[j],cc[j+1],cc[j+2])
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nor
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = data.slice(off,off+count*4).to_int32_array()
		off += count*4
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		mesh.surface_set_material(mesh.get_surface_count()-1,finish(kind))
	assert(off == data.size())
	meshes[key] = mesh
	return mesh

func _place(i: int, item: Array) -> void:
	var node := MeshInstance3D.new()
	node.name = item[0]+"_"+str(i)
	node.mesh = read_mesh(item[0])
	node.transform = item[1]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if item[4] or low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	view.add_child(node)
	active[i] = node
	if str(item[3]).begins_with("wheel"):
		spindles[i]=node
	if str(item[3]).begins_with("brine"):
		# 每池的时间不同。兼容渲染器下仅复制这一层液面的材质。
		var key: String=item[3]
		if not liquids.has(key): liquids[key]=finish(17).duplicate()
		node.set_surface_override_material(0,liquids[key])
	_apply(node,item)

func animate(dt: float) -> void:
	turn=fposmod(turn+dt*.114,TAU)
	for key in spindles:
		spindles[key].rotation.z=turn if objects[key][3]=="wheel0" else -turn

func _apply(node: MeshInstance3D, item: Array) -> void:
	var key: String = item[3]
	if key.is_empty():
		return
	node.visible = season.get(key,true)
	if key.begins_with("brine") or key.begins_with("mark"):
		var depth: int = season.get("level_"+key,0)
		var weight := float(depth)/9.
		var radius := .49+.437*weight
		var mark:=key.begins_with("mark")
		if not mark:
			liquids[key].set_shader_parameter("pond_progress",season.get("progress_"+key,0.))
		node.scale = Vector3(radius,radius if mark else 1.,radius)
		node.position.y = -.37+.357*weight+(.005 if mark else .002)
	elif key.begins_with("sluice"):
		node.rotation.z = 1.02 if season.get("open_"+key,false) else 0.
		node.position.y = .474 if season.get("open_"+key,false) else .03
	elif key.begins_with("D"):
		node.visible = not gate_bits.get(key,false)

func sync(state: Dictionary) -> void:
	var keys := {}
	for i in state.ponds.size():
		var data: Dictionary = state.ponds[i]
		var depth := Salt.water(data.age) if data.load else 0
		keys["brine%d"%i] = depth>0
		keys["level_brine%d"%i] = depth
		keys["progress_brine%d"%i]=float(data.age)/float(Salt.END)
		keys["mark%d"%i] = data.mark>0
		keys["level_mark%d"%i] = int(data.mark)
		keys["rime%d"%i] = data.load and depth==0
		keys["open_sluice%d"%i] = data.cut
		terrain.waterline(i,depth)
	keys.built = state.built
	keys.soup = state.pan>=0 and state.pan<Salt.END
	keys.steam = keys.soup or state.roast>0
	keys.done = state.pan==Salt.END
	keys.fire0 = keys.steam and state.heat==0
	keys.fire1 = keys.steam and state.heat==1
	keys.steep = Salt.total(state.food)>0
	keys.empty_pail = state.pail<0
	for i in 4:
		keys["plate%d"%i] = state.sold[i]>0
	if season == keys:
		return
	season = keys
	for i in active:
		_apply(active[i],objects[i])

func switch_gate(id: String, enabled: bool) -> void:
	gate_bits[id] = enabled
	for i in active:
		if objects[i][3] == id:
			_apply(active[i],objects[i])

func stream(focus: Vector3, force: bool = false) -> void:
	if not has_opened or (not force and focus.distance_squared_to(local_focus)<16.):
		return
	local_focus = focus
	var cache := {}
	for i in objects.size():
		var item: Array = objects[i]
		var far: float = item[2]
		if low and far<300.:
			far *= .74
		if active.has(i):
			far+=8.
		var include: bool = (not low or not item[4]) and focus.distance_squared_to(item[1].origin) < far*far
		if include:
			cache[item[0]] = true
			if not active.has(i):
				_place(i,item)
		elif active.has(i):
			active[i].queue_free()
			active.erase(i)
			spindles.erase(i)
	for key in meshes.keys():
		if not cache.has(key):
			meshes.erase(key)
	_update_lights(focus)

func _update_lights(focus: Vector3) -> void:
	var near := []
	for spot in light_sites:
		var dist := focus.distance_squared_to(spot[0])
		if dist<1960.:
			near.append([dist,spot])
	near.sort_custom(func(a,b): return a[0]<b[0])
	for i in lamps.size():
		var lamp: OmniLight3D = lamps[i]
		lamp.visible = i<near.size() and (not low or i<2)
		if lamp.visible:
			var data: Array = near[i][1]
			lamp.position = data[0]
			lamp.light_energy = data[1]*(.78+.33*night)
			lamp.omni_range = data[2]
			lamp.omni_attenuation = 1.33

func tune(amount: float, economy: bool) -> void:
	var detail_change := low != economy
	night = amount
	low = economy
	for mat in shaders.values():
		mat.set_shader_parameter("economical",low)
		mat.set_shader_parameter("night",night)
	for mat in liquids.values():
		mat.set_shader_parameter("economical",low)
		mat.set_shader_parameter("night",night)
	if detail_change:
		stream(local_focus,true)
		for i in active:
			active[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low or objects[i][4] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		_update_lights(local_focus)

func suspend() -> void:
	if has_opened:
		archive.close()
	has_opened=false

func resume() -> bool:
	if archive.open(ARCHIVE)!=OK:
		fault="26_vault.bin 重新挂入时无法读取"
		return false
	has_opened=true
	follow_origin()
	return true

func close() -> void:
	suspend()
	active.clear()
	spindles.clear()
	meshes.clear()
	liquids.clear()
	shaders.clear()
