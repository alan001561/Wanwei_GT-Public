extends Node3D
## 只拥有区内实物与状态。镜头、输入、环境、声音总线和磁盘存档均由外层决定。

signal changed(result: Dictionary)
signal drying_ready

const BASE := "res://districts/glass_deep/20_saffron/"
const ORIGIN := Vector3(8192,-228,-4096)
const WALK = preload("20_walk.gd")
const LEDGER = preload("20_ledger.gd")
const FLAIR = preload("20_flair.gd")
const SOUND = preload("20_sound.gd")
const STONE = preload("20_stone.gdshader")
const PORTS := ["D19_20","D20_25"]
const ZERO := Vector3.ZERO
var walk = WALK.new()
var ledger = LEDGER.new()
var flair
var sound
var index := {}
var sites := {}
var _origin: Node3D
var _rock := ShaderMaterial.new()
var _visual := {}
var _locks := {}
var _ranges := {}
var _disc: MeshInstance3D
var _data = preload("20_stream.gd").new()
var _loaded := false
var _focus := ORIGIN
var _last := Vector3.INF
var _night := 0.0
var _low := false
var build_error := ""
var error := ""
var physics_faces := 0
var total_faces := 0
var cached_bytes := 0
var timer := 0.0

func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func island(a: Array) -> Vector3:
	return ORIGIN + vec(a)

func _ready() -> void:
	_origin = Node3D.new()
	_origin.name = "20_saffron_City"
	_origin.position = ORIGIN
	add_child(_origin)
	_rock.shader = STONE
	_rock.resource_name = "20_saffron_矿彩木釉"
	_rock.set_shader_parameter("night",_night)
	_rock.set_shader_parameter("simple",_low)
	index = JSON.parse_string(FileAccess.get_file_as_string(BASE+"20_saffron_index.json"))
	if not _data.open("mesh"):
		build_error = _data.error
		push_error(build_error)
		return
	if index.get("format",-1)!=5 or vec(index.origin)!=ORIGIN:
		build_error = "20_saffron 图集、格式或原点不符"
		push_error(build_error)
		return
	walk.build(index)
	for f in index.features:
		var q: Dictionary = f.duplicate(true)
		q.position = island(f.pos)
		q.stand = island(f.stand)
		sites[f.id] = q
	sites["20_saffron_return"] = {"id":"20_saffron_return","kind":"return","title":"归灯台 · 留档歇脚","position":$Return.position+Vector3(0,1.1,0),"stand":$Return.position,"body":"留下一盏归灯，明天还能接着走。"}
	for i in index.groups.size():
		var g: Dictionary = index.groups[i]
		var lo := vec(g.bounds[0])
		var hi := vec(g.bounds[1])
		_ranges[i] = AABB(lo,hi-lo)
		total_faces += int(g.v)/3
		if int(g.h)+int(g.l)>0:
			var raw := _read(g)
			if raw.is_empty():
				return
			var off := int(g.v)*48
			if int(g.h)>0:
				_body(g,raw.slice(off,off+int(g.h)*12).to_vector3_array(),1)
				off += int(g.h)*12
			if int(g.l)>0:
				_body(g,raw.slice(off).to_vector3_array(),8)
			if _in_range(i,g):
				_mesh(i,g,raw)
	flair = FLAIR.new()
	flair.name = "20_saffron_火候"
	add_child(flair)
	flair.setup(self)
	sound = SOUND.new()
	sound.name = "20_saffron_声景"
	add_child(sound)
	if not sound.error.is_empty():
		build_error = sound.error
		push_error(build_error)
		return
	sound.setup(index,ORIGIN)
	_loaded = true
	_synchronize()

func _read(g: Dictionary) -> PackedByteArray:
	var raw: PackedByteArray = _data.bytes(int(g.offset),int(g.size)).decompress(int(g.raw),FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=int(g.raw):
		build_error = "%s 解压长度不符" % g.name
		push_error(build_error)
	return raw

func _body(g: Dictionary, faces: PackedVector3Array, layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = g.name+"_体_"+str(layer)+"_"+str(_origin.get_child_count())
	body.collision_layer = layer
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.name = "20_saffron_实体"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	col.shape = shape
	body.add_child(col)
	_origin.add_child(body)
	physics_faces += faces.size()/3
	if g.state in PORTS:
		_locks[g.state] = col
		col.disabled = walk.gates[g.state]

func _mesh(i: int,g: Dictionary,raw: PackedByteArray) -> void:
	var n := int(g.v)
	if n==0 or raw.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = raw.slice(0,n*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = raw.slice(n*12,n*24).to_vector3_array()
	arrays[Mesh.ARRAY_COLOR] = raw.slice(n*24,n*40).to_color_array()
	arrays[Mesh.ARRAY_TEX_UV] = raw.slice(n*40,n*48).to_vector2_array()
	var mesh := ArrayMesh.new()
	mesh.resource_name = g.name
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_rock)
	var ob := MeshInstance3D.new()
	ob.name = g.name+"_"+str(i)
	ob.mesh = mesh
	ob.extra_cull_margin = .25
	_origin.add_child(ob)
	_visual[i] = ob
	if g.state=="turn":
		_disc = ob
	cached_bytes += n*48

func _radius(tier: int) -> float:
	if tier==2:
		return 0.0 if _low else 22.0
	if tier==1:
		return 45.0 if _low else 88.0
	return 171.0 if _low else 292.0

func _show(key: String) -> bool:
	var d: Dictionary = ledger.data
	match key:
		"","turn": return true
		"bloom": return d.cooldown<=0
		"cut": return d.cooldown>0
		"served": return not d.tastes.is_empty()
		"perfect": return d.perfect>0
		"D19_20","D20_25": return not walk.gates[key]
	if key.begins_with("dry_"):
		return d.racks[int(key.right(1))]>=0
	if key.begins_with("sale_"):
		return int(key.right(1))==d.rotation
	if key.begins_with("visit_") or key.begins_with("before_"):
		return (int(key.get_slice("_",1)) in d.stories)==key.begins_with("visit_")
	if key=="indigo":
		return 9 in d.stories
	if key=="bleached":
		return 9 not in d.stories
	if key.begins_with("ready_"):
		return d.racks[int(key.right(1))]==0.0
	if key.begins_with("stamp_"):
		return int(key.get_slice("_",1)) in d.stamps
	return false

func _in_range(i: int,g: Dictionary) -> bool:
	var r := _radius(int(g.tier))
	if r<=0 or not _show(g.state):
		return false
	var a: AABB = _ranges[i]
	var p := _focus-ORIGIN
	return p.distance_squared_to(p.clamp(a.position,a.end)) < (r+16.0)*(r+16.0)

func _synchronize() -> void:
	if not _loaded:
		return
	_last = _focus
	flair.refresh(_focus,_low,not ledger.data.tastes.is_empty())
	for i in index.groups.size():
		var g: Dictionary = index.groups[i]
		if _in_range(i,g):
			if not _visual.has(i):
				_mesh(i,g,_read(g))
			if _visual.has(i):
				var v: MeshInstance3D = _visual[i]
				var a: AABB = _ranges[i]
				v.visibility_range_end = _radius(int(g.tier))+.5*a.size.length()
				v.visibility_range_end_margin = 5.0
				v.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _low or int(g.tier)>0 or g.name=="20_saffron_bowl" else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		elif _visual.has(i):
			var ob: MeshInstance3D = _visual[i]
			if ob==_disc:
				_disc = null
			ob.visible = false
			ob.queue_free()
			_visual.erase(i)
			cached_bytes -= int(g.v)*48

func _process(delta: float) -> void:
	if not _loaded:
		return
	timer += delta
	sound.blend(_focus,delta)
	# 收干铃只在有筛子由晾晒转为待收时响。等候收取的旧筛不随复花重复报时。
	var finished := false
	for seconds in ledger.data.racks:
		if seconds>0.0 and seconds<=delta:
			finished = true
	if ledger.advance(delta):
		_synchronize()
		drying_ready.emit()
		if finished:
			sound.cue("ready")
	if is_instance_valid(_disc):
		var pivot := Vector3(0,42.07,-47.71)
		var rot := Basis(Vector3.UP,fmod(timer*.241,TAU))
		_disc.transform = Transform3D(rot,pivot-rot*pivot)

# GT-D1.0 的九个入口，均为岛内米制。宿主自己的 Transform3D 不参与区域采样。
func set_focus(p: Vector3) -> void:
	if not p.is_finite():
		return
	_focus = p
	if _last.distance_squared_to(p)>100:
		_synchronize()

func set_night(amount: float) -> void:
	_night = clampf(amount,0.0,1.0)
	_rock.set_shader_parameter("night",_night)

func set_low_detail(enabled: bool) -> void:
	if _low!=enabled:
		_low = enabled
		_rock.set_shader_parameter("simple",enabled)
		_synchronize()

func floor_height(p: Vector3) -> float:
	return walk.height(p)

func blocked(p: Vector3) -> bool:
	return walk.occupied(p)

func anchors() -> Array:
	var result := []
	for key in ["Spawn","Return","D19_20","D20_25"]:
		var a := {"id":key,"position":get_node(key).position,"kind":"gate" if key in PORTS else key.to_lower()}
		if key in PORTS:
			a.normal = Vector3.LEFT if key=="D19_20" else Vector3.BACK
			a.open = walk.gates[key]
		result.append(a)
	for p in sites.values():
		if p.kind!="return":
			result.append({"id":p.id,"position":p.position,"kind":p.kind,"stand":p.stand})
	return result

func set_gate_open(id: String,enabled: bool) -> void:
	if not id in PORTS:
		return
	walk.gates[id] = enabled
	if _locks.has(id):
		_locks[id].set_deferred("disabled",enabled)
	_synchronize()

func snapshot() -> Dictionary:
	return ledger.data.duplicate(true)

func restore(state: Dictionary) -> bool:
	var accepted: bool = ledger.restore(state)
	error = ledger.error
	if accepted:
		_synchronize()
	return accepted

func site_at(p: Vector3) -> Dictionary:
	var best := {}
	var best_gap := 2.27
	for f in sites.values():
		if f.kind=="end" and walk.gates[f.gate]:
			continue
		if absf(f.stand.y-p.y)>.79:
			continue
		var gap: float = f.stand.distance_to(p)
		if gap<best_gap:
			best_gap = gap
			best = f
	return best.duplicate(true)

func use_site(id: String, p: Vector3, options: Dictionary={}, serial: int=-1) -> Dictionary:
	var nearby := site_at(p)
	if nearby.is_empty() or id!=nearby.id or blocked(p):
		return ledger.result(false,"请在同一层靠近这件实物。")
	# 只信任站位处实物声明的行当。外部传入的店号和服务名不能改变本店的能力。
	if options.get("workshop",false):
		if nearby.kind!="story" or int(nearby.shop) not in ledger.data.stories or nearby.service not in ["mill","taste","blend","trade"]:
			return ledger.result(false,"这间铺子还没有借出工具。")
		nearby.kind = nearby.service
	var ticket: int = int(ledger.data.serial)+1 if serial<0 else serial
	var info: Dictionary = ledger.act(nearby,options,ticket)
	if info.ok:
		_synchronize()
		sound.cue(nearby.kind)
		if nearby.kind=="story":
			_animate_counter(int(nearby.shop))
		elif nearby.kind not in ["trade","post"]:
			flair.burst(nearby.position)
	changed.emit(info)
	return info

func _animate_counter(shop: int) -> void:
	for i in _visual:
		if index.groups[i].state!="visit_"+str(shop):
			continue
		var item: MeshInstance3D = _visual[i]
		# 顶点是全城相对坐标，绕案面落脚点展开，不能绕世界原点缩放。
		var box: AABB = _ranges[i]
		var seat := Vector3(box.get_center().x,box.position.y,box.get_center().z)
		var reveal := func(t: float) -> void:
			if is_instance_valid(item):
				item.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*t),seat*(1.0-t))
		reveal.call(.72)
		var tw := item.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(reveal,.72,1.0,.33)
		break

func active_tags() -> Array:
	var tags := []
	for i in _visual:
		var tag: String = index.groups[i].state
		if not tag.is_empty():
			tags.append(tag)
	return tags
