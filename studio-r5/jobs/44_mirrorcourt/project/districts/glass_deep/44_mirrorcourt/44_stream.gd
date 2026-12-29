extends RefCounted

const Surface := preload("44_surface.gd")
const ORIGIN := Vector3(4096,-228,-8192)
const LOD_META := &"mc44_lod"
var root: Node3D
var library
var low := false
var focus := Vector3(INF,INF,INF)
var address := Vector2i(-1,-1)
var chunks: Dictionary = {}
var assets: Dictionary = {}
var live: Dictionary = {}
var marks: Dictionary = {}
var seen: Dictionary = {}
var world_bounds: Array[AABB] = []
var gates: Dictionary = {}
var rotations: Dictionary = {}
var special: Dictionary = {}
var _pages: Dictionary = {}
var _page_objects: Array = []
var _always: Array = []
var _lights: Array[OmniLight3D] = []
var _max_lights := 5
var night := 0.0
var wet := 0.0
var time := 0.0
var _tick := 0.0

static func page_at(local: Vector3) -> Vector2i:
	var p := local+ORIGIN
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

func attach(parent: Node3D, lib) -> void:
	root = Node3D.new()
	root.name = "44_可拆卸陈设与地景"
	parent.add_child(root)
	library = lib
	for x in range(72,88):
		for z in range(24,40):
			_pages[Vector2i(x,z)] = []
	for row in library.terrain.chunks:
		var lo := Surface.vec(row.min)
		var hi := Surface.vec(row.max)
		world_bounds.append(AABB(lo,hi-lo))
	for i in library.terrain.props.size():
		var row: Dictionary = library.terrain.props[i]
		row.v = Surface.vec(row.p)
		row.scale = Surface.vec(row.s)
		var key := str(row.get("id",""))
		if not key.is_empty():
			marks[key] = row
		var page := page_at(row.v)
		assert(_pages.has(page))
		if row.m in ["44_crown","44_crag"]:
			_always.append(i)
		else:
			_pages[page].append(i)
	for i in _max_lights:
		var light := OmniLight3D.new()
		light.name = "44_灯影_"+str(i)
		light.light_color = Color("ffbb75")
		light.omni_range = 5.65
		light.omni_attenuation = 1.53
		light.shadow_enabled = false
		light.visible = false
		root.add_child(light)
		_lights.append(light)

func _pages_for(p: Vector3) -> void:
	address = page_at(p)
	_page_objects.clear()
	for x in range(address.x-2,address.x+3):
		for y in range(address.y-2,address.y+3):
			_page_objects.append_array(_pages.get(Vector2i(x,y),[]))
	_page_objects.append_array(_always)

func _draw_land(p: Vector3) -> void:
	for i in world_bounds.size():
		var bounds := world_bounds[i]
		var nearest := p.clamp(bounds.position,bounds.end)
		var row: Dictionary = library.terrain.chunks[i]
		var max_dist := 312.0 if low else 526.0
		if row.kind=="shell" or nearest.distance_squared_to(p)<max_dist*max_dist:
			if not chunks.has(i):
				var node := MeshInstance3D.new()
				node.name = "44_岩水_"+str(i)
				node.mesh = library.ground(i)
				if row.kind in ["water","shell","butte"]:
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunks[i] = node
				root.add_child(node)
		elif chunks.has(i):
			chunks[i].queue_free()
			chunks.erase(i)

static func _limits(code: String) -> Vector3:
	if code.begins_with("44_taste_"):return Vector3(3.8,8.8,18)
	match code:
		"44_crown":return Vector3(86,304,3600)
		"44_crag":return Vector3(32,123,598)
		"44_roof","44_hall","44_pavilion","44_moon","44_walk":return Vector3(26,78,342)
		"44_wall","44_screen","44_stop":return Vector3(21,64,175)
		"44_plum","44_willow","44_bamboo":return Vector3(9.8,35,154)
		"44_gong","44_pier","44_casement","44_beacon","44_sign","44_skiff":return Vector3(16,49,141)
		"44_lily","44_reed","44_lotus","44_shore":return Vector3(7.6,23,63)
		"44_mark","44_cake","44_mold","44_tea","44_jar","44_cup","44_tray":return Vector3(5.8,16,37)
		"44_letter","44_shellcoat","44_hook":return Vector3(5.6,15,34)
		"44_buttress","44_archshoe":return Vector3(16,48,344)
		"44_skirt":return Vector3(9,31,144)
		"44_cattail":return Vector3(6.2,18.3,43)
	return Vector3(11,38,93)

func transform_for(row: Dictionary) -> Transform3D:
	var key: String = row.get("id","")
	var b := Basis(Vector3.UP,float(row.a)+float(rotations.get(key,0.0)))
	if row.has("pitch"):
		b = b*Basis(Vector3.BACK,float(row.pitch))
	if row.has("tilt"):
		b = b*Basis(Vector3.RIGHT,float(row.tilt))
	return Transform3D(b.scaled_local(row.scale),row.v)

func _sync_lights() -> void:
	var nearby: Array = []
	for i in assets:
		var row: Dictionary = library.terrain.props[i]
		if row.get("light",false) and focus.distance_to(row.v)<18.0:
			if row.get("id","")=="home_lamp" and not special.get("feast",false):
				continue
			nearby.append(row)
	nearby.sort_custom(func(a,b):return focus.distance_squared_to(a.v)<focus.distance_squared_to(b.v))
	for i in _lights.size():
		var lamp := _lights[i]
		lamp.visible = i<nearby.size() and (not low or i<2)
		if not lamp.visible:continue
		var row: Dictionary = nearby[i]
		lamp.position = row.v+Vector3.UP*(1.59 if row.m=="44_beacon" else -0.72)
		lamp.light_energy = (0.32+night*1.09)*(1.45 if row.get("id","")=="home_lamp" else 1.0)

func update(p: Vector3, force: bool = false) -> void:
	var changed := address!=page_at(p)
	if not force and not changed and focus.distance_squared_to(p)<5.29:
		return
	if changed:
		_pages_for(p)
	var far := focus.distance_squared_to(p)>64.0
	focus = p
	if force or changed or far or _tick>9.6:
		_draw_land(p)
		_tick = 0.0
	_tick += 2.3
	var active: Dictionary = {}
	for i in _page_objects:
		var row: Dictionary = library.terrain.props[i]
		var code: String = row.m
		var key: String = row.get("id","")
		if (low and row.get("extra",false)) or (key.begins_with("stop_") and gates.get(key.substr(5),false)):
			continue
		if key=="pod" and special.get("harvested",false):
			continue
		if key=="home_lamp" and not special.get("feast",false):
			continue
		if key.begins_with("souvenir_") and not special.get("cooked",{}).has(key.trim_prefix("souvenir_").to_int()):
			continue
		if key.begins_with("taste_") and special.get("cooked",{}).has(key.trim_prefix("taste_").to_int()):
			continue
		var limits := Vector3(13,34,92) if key.begins_with("crest_") else _limits(code)
		var dist := p.distance_to(row.v)
		if low and code!="44_crown":limits *= 0.71
		if dist>limits.z:
			continue
		var lod := 0 if dist<limits.x else (1 if dist<limits.y else 2)
		if low:lod = maxi(lod,1)
		if assets.has(i) and not force:
			var before: int = assets[i].get_meta(LOD_META,lod)
			if before!=lod and absf(dist-(limits.x if mini(before,lod)==0 else limits.y))<1.82:
				lod = before
		active[i] = true
		var obj: MeshInstance3D
		if not assets.has(i):
			obj = MeshInstance3D.new()
			obj.name = code+"_"+str(i)
			obj.transform = transform_for(row)
			root.add_child(obj)
			assets[i] = obj
			seen[code] = true
			if not key.is_empty(): live[key] = obj
			if row.has("col"):obj.material_override = library.colors[int(row.col)]
			obj.visibility_range_end = limits.z+9.0
			obj.visibility_range_end_margin = 1.84
		else:
			obj = assets[i]
		if force or obj.get_meta(LOD_META,-1)!=lod:
			obj.mesh = library.form(code,lod)
			obj.set_meta(LOD_META,lod)
			obj.visibility_range_end = limits.z+9.0
			obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (low or lod==2) else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for i in assets.keys():
		if active.has(i):continue
		var dead: MeshInstance3D = assets[i]
		var key: String = library.terrain.props[i].get("id","")
		if not key.is_empty():live.erase(key)
		dead.queue_free()
		assets.erase(i)
	_sync_lights()

func change(key: String, a: float) -> void:
	rotations[key] = a
	if live.has(key):
		live[key].transform = transform_for(marks[key])

func animate(dt: float) -> void:
	time = fmod(time+dt,4096.0)
	library.set_weather(time,night,wet,low)
	for key in live:
		if key.begins_with("drape_") or "bell_" in key or key.begins_with("lamp_") or key in ["pod","bloom"]:
			var xform := transform_for(marks[key])
			var amount := 0.007 if key.begins_with("drape_") else (0.057 if "bell_" in key else 0.024)
			var phase := time*(1.58 if "bell_" in key else 1.13)+xform.origin.x*0.63
			amount *= 1.0+wet*0.47
			if key.begins_with("drape_") or key.begins_with("bell_"):
				var prefix := "window_"+str(key.get_slice("_",1))+"_"
				amount *= 1.0+0.31*(absf(rotations.get(prefix+"l",0.0))+absf(rotations.get(prefix+"r",0.0)))
			xform.basis *= Basis(Vector3.BACK,amount*(sin(phase)+0.32*sin(phase*1.74)))
			live[key].transform = xform
