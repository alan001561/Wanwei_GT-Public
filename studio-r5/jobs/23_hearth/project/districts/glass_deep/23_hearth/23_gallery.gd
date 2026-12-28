extends Node3D

## 按当前焦点加载可拆卸装饰。所有资源从同级本地索引读取。
const PATH := "res://districts/glass_deep/23_hearth/"
const SHELL = preload("res://districts/glass_deep/23_hearth/23_porcelain.gdshader")
const VAPOUR = preload("res://districts/glass_deep/23_hearth/23_steam.gdshader")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const Cookware = preload("res://districts/glass_deep/23_hearth/23_cookware.gd")
const Leaf = preload("res://districts/glass_deep/23_hearth/23_leaf.gd")
const Arch = preload("res://districts/glass_deep/23_hearth/23_arch.gd")
var workshop := Workshop.new()
var cookware := Cookware.new()
var atlas: Dictionary
var source: FileAccess
var surface := ShaderMaterial.new()
var porcelain := ShaderMaterial.new()
var scenery := {}
var objects := {}
var samples := []
var latches := {}
var returns := []
var keepsakes := []
var offers := {}
var lights := []
var markings := []
var simmer := []
var serving: MeshInstance3D
var gift: MeshInstance3D
var cauldron: Vector3
var home: Vector3
var far := Vector3.INF
var low := false
var amount := .6
var last_phase := ""
var rise := 0.0
var bad_groups := PackedStringArray()
var tris := 0
var metric := 0
var txt: SystemFont
var signposts := true

func setup(data: Dictionary) -> void:
	atlas = data
	workshop.setup(data)
	surface.shader = SHELL
	surface.resource_name = "deep_slate_01"
	porcelain.shader = SHELL
	porcelain.resource_name = "23_hearth_ceramic"
	porcelain.set_shader_parameter("portable_piece", true)
	source = FileAccess.open(PATH + "23_hearth.meshbin", FileAccess.READ)
	if source == null or source.get_buffer(4).get_string_from_ascii() != "W23H" or source.get_32() != 5:
		bad_groups.append("23_hearth.meshbin 文件头不符")
		return
	for q in atlas.groups:
		if str(q.kind).begins_with("obj_"):
			objects[q.kind] = load_group(q)
	serving = _piece("", Vector3.ZERO)
	gift = _piece("", Vector3.ZERO)
	for e in atlas.sites:
		if e.kind == "harvest":
			var sample := _piece("obj_sample_" + str(int(e.item)), Walk.vec(e.prop))
			sample.position.y -= sample.mesh.get_aabb().position.y
			samples.append(sample)
		elif e.kind == "stove":
			cauldron = Walk.vec(e.prop) + Vector3(0,.25,-.43)
		elif e.kind == "home_table":
			home = Walk.vec(e.prop) + Vector3.DOWN * .01
		elif e.kind == "story":
			# 小灯压在案角，底座落到工作面。正面的手艺留给可动部件。
			var token := _piece("obj_offering", Walk.vec(e.prop) + Vector3(.03, 0, -.12))
			token.scale *= .48
			token.position.y = workshop.sites[int(e.story)].y - token.mesh.get_aabb().position.y * .48
			keepsakes.append(token)
			var idx := int(e.story)
			var ingredient: int = Workshop.GIFTS[idx]
			if ingredient >= 0:
				var offer := _piece("obj_sample_" + str(ingredient), workshop.sites[idx] + Vector3(1.47, 0, .49))
				offer.scale *= .86
				offer.position.y -= offer.mesh.get_aabb().position.y * .86
				offers[idx] = offer
	for q in atlas.ports:
		var latch := _piece("obj_latch", Walk.vec(q.position) - Walk.vec(q.normal) * 9.19)
		latch.rotation.y = PI * .5 if absf(q.normal[0]) > .5 else 0.0
		latches[q.id] = latch
	# 八盏灯从中央向两侧挂上接引台原有的十段灯索，不占用牌楼的门楣。
	for i in range(8):
		var x := (.41 + floori(i*.5) * .82) * (1 if i % 2 else -1)
		var along := (x+4.48) * 10.0 / 8.96
		var a := floorf(along)*.1
		var b := a+.1
		var sag := .872*lerpf(a*(1.0-a), b*(1.0-b), along-floorf(along))
		var lamp := _piece("obj_offering", Vector3(-32+x, -228+4.42-sag, 127))
		lamp.position.y -= lamp.mesh.get_aabb().end.y
		returns.append(lamp)
	cookware.name = "H23_Kitchen"
	add_child(cookware)
	cookware.setup(data, objects, porcelain, cauldron)
	for volume in atlas.volumes:
		if volume[0] in ["pot","steam"]:
			_vapour(volume)
	_labels()
	for j in range(5):
		var light := OmniLight3D.new()
		light.light_color = Color("ffac58")
		light.omni_range = 6.37
		light.light_energy = 1.06
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		lights.append(light)

func load_group(q: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	source.seek(int(q.offset))
	var raw := source.get_buffer(int(q.packed)).decompress(int(q.bytes), FileAccess.COMPRESSION_DEFLATE)
	var n: int = q.n
	var k: int = q.k
	if raw.size() != n * 40 + k * 4 or k % 3 != 0:
		bad_groups.append(str(q.kind) + " 段长错误")
		return mesh
	var list := []
	list.resize(Mesh.ARRAY_MAX)
	list[Mesh.ARRAY_VERTEX] = raw.slice(0, n * 12).to_vector3_array()
	list[Mesh.ARRAY_NORMAL] = raw.slice(n * 12, n * 24).to_vector3_array()
	list[Mesh.ARRAY_TEX_UV] = raw.slice(n * 24, n * 32).to_vector2_array()
	list[Mesh.ARRAY_TEX_UV2] = raw.slice(n * 32, n * 40).to_vector2_array()
	list[Mesh.ARRAY_INDEX] = raw.slice(n * 40).to_int32_array()
	if not Arch.shift(q, list):
		bad_groups.append("水市牌楼剖分错误 " + str(q.kind))
	Leaf.rebuild(list, q.kind)
	if q.kind == "close" and not workshop.separate(q, list, porcelain):
		bad_groups.append("工作台剖分不符 " + str(q.cell))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, list)
	if mesh.get_surface_count() == 0:
		bad_groups.append(str(q.kind) + " 未生成网格")
		return mesh
	mesh.surface_set_material(0, porcelain if str(q.kind).begins_with("obj_") else surface)
	mesh.resource_name = "23_hearth_" + str(q.kind)
	return mesh

func _piece(key: String, p: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = "H23_" + key
	if objects.has(key):
		item.mesh = objects[key]
	else:
		item.visible = false
	item.position = p
	add_child(item)
	return item

func _labels() -> void:
	txt = SystemFont.new()
	txt.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","PingFang SC","WenQuanYi Micro Hei"])
	for a in atlas.cues:
		var plate := Label3D.new()
		var big: bool = a[0] == "arch"
		plate.font = txt
		plate.text = str(a[2])
		plate.position = Walk.vec(a[1])
		plate.font_size = 64 if big else 44
		plate.outline_size = 5 if big else 7
		plate.pixel_size = .012 if big else .0072
		plate.modulate = Color("ffdc95") if big else Color("ffe7bb")
		plate.outline_modulate = Color("45232b")
		plate.visibility_range_end = 85 if big else 22
		if a[0] == "market":
			plate.position.y += .39
			plate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		if a.size() == 4:
			plate.rotation.y = a[3]
		markings.append(plate)
		add_child(plate)

func _vapour(volume: Array) -> void:
	var small: bool = volume[0] == "pot"
	var r: float = volume[2]
	for j in range(3):
		var mesh := ArrayMesh.new()
		var points := PackedVector3Array()
		var coords := PackedVector2Array()
		var faces := PackedInt32Array()
		for k in range(19):
			var t := k / 18.0
			var angle := t * 3.62 + j * 2.09
			var e := Vector3(cos(angle),0,sin(angle))
			var center := Vector3(.17 * sin(t * 8 + j),t,.11 * cos(t * 9.8))
			for sign_x in [-1,1]:
				points.append(center + e * sign_x * (.37 + .53 * t))
				coords.append(Vector2(0 if sign_x < 0 else 1,t))
			if k > 0:
				var m := k * 2
				faces.append_array(PackedInt32Array([m-2,m-1,m,m,m-1,m+1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = coords
		arrays[Mesh.ARRAY_INDEX] = faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var flow := ShaderMaterial.new()
		flow.shader = VAPOUR
		flow.set_shader_parameter("seed", j * .33 + r * .07)
		flow.set_shader_parameter("drift", 1.66 if small else .33)
		if small:
			simmer.append(flow)
		mesh.surface_set_material(0,flow)
		var item := MeshInstance3D.new()
		item.mesh = mesh
		item.scale = Vector3(r,volume[3],r)
		item.position = Walk.vec(volume[1])
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.extra_cull_margin = r
		item.visibility_range_end = 38 if small else 430
		add_child(item)

func change_night(value: float) -> void:
	amount = value
	for mat in [surface,porcelain]:
		mat.set_shader_parameter("night", amount)
	for l in lights:
		l.light_energy = .77 + .68 * amount

func _radius(kind: String) -> float:
	match kind:
		"trim": return 0.0 if low else 87.0
		"close": return 26.0 if low else 71.0
		"artery", "border": return 235.0 if low else 386.0
		"city": return 164.0 if low else 288.0
		"leaf": return 88.0 if low else 194.0
		"hero", "vault": return 465.0 if low else 683.0
		"deck": return 276.0 if low else 390.0
		_: return 263.0 if low else 478.0

func focus(p: Vector3, force := false) -> void:
	if not force and p.distance_squared_to(far) < 16:
		return
	far = p
	metric += 1
	for i in range(atlas.groups.size()):
		var q: Dictionary = atlas.groups[i]
		if str(q.kind).begins_with("obj_"):
			continue
		var r := _radius(q.kind)
		var near := p.clamp(Walk.vec(q.lo),Walk.vec(q.hi))
		var d := p.distance_to(near)
		if scenery.has(i):
			if r <= 0.0 or d > r + 37.0:
				var item: MeshInstance3D = scenery[i]
				if q.kind == "close":
					workshop.detach(q)
				remove_child(item)
				item.free()
				scenery.erase(i)
				tris -= int(q.k) / 3
			continue
		if r > 0.0 and d < r:
			var part := MeshInstance3D.new()
			part.name = "H23_%s_%04d" % [q.kind,i]
			part.mesh = load_group(q)
			if q.kind in ["trim","leaf","vault","artery","close"]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			scenery[i] = part
			add_child(part)
			if q.kind == "close":
				workshop.attach(q, part)
			tris += int(q.k) / 3
	_adjust_lights(p)

func _adjust_lights(p: Vector3) -> void:
	var points := []
	for a in atlas.lanterns:
		var loc := Walk.vec(a)
		var d := p.distance_squared_to(loc)
		if d < 18 * 18 and absf(p.y - loc.y) < 7:
			points.append([d, loc])
	for v in [Vector3(-32,-195.65,-105.23),Vector3(-28,-225.64,105.22),Vector3(-36,-225.64,96.75)]:
		if p.distance_squared_to(v) < 244:
			points.append([p.distance_squared_to(v) * .64, v])
	for lamp in returns + keepsakes:
		if not lamp.visible:
			continue
		var where: Vector3 = lamp.position + Vector3.UP * .27
		if p.distance_squared_to(where) < 68 and absf(p.y - where.y) < 5:
			points.append([p.distance_squared_to(where), where])
	points.sort_custom(func(a,b): return a[0] < b[0])
	for j in range(lights.size()):
		lights[j].visible = j < points.size() and (j < 2 or not low)
		if lights[j].visible:
			lights[j].position = points[j][1]

func detail(enabled: bool, p: Vector3) -> void:
	low = enabled
	surface.set_shader_parameter("simple", enabled)
	porcelain.set_shader_parameter("simple", enabled)
	focus(p,true)

func show_meal(s: Dictionary, restored := false) -> void:
	for i in range(samples.size()):
		samples[i].visible = (s.pantry & (1 << i)) == 0
	for j in range(keepsakes.size()):
		keepsakes[j].visible = (s.stories & (1 << j)) != 0
		if offers.has(j):
			offers[j].visible = keepsakes[j].visible and (s.pantry & (1 << Workshop.GIFTS[j])) == 0
	var count := 0
	for i in range(8):
		returns[i].visible = (s.shared & (1 << i)) != 0
		if returns[i].visible:
			count += 1
	surface.set_shader_parameter("festival",count * .125)
	if far.is_finite():
		_adjust_lights(far)
	gift.visible = s.last >= 0
	if gift.visible:
		gift.mesh = objects["obj_dish_" + str(s.last)]
		gift.position = home
	serving.visible = s.phase in ["ready","feast"]
	var serving_at := Walk.vec(atlas.seats[s.seat].serving) if s.phase == "feast" else cauldron
	cookware.follow(s, serving_at)
	if serving.visible:
		serving.mesh = objects["obj_dish_" + str(s.dish)]
		serving.position = serving_at
		serving.scale = Vector3.ONE
		serving.rotation = Vector3.ZERO
		if restored:
			rise = 0.0
		elif s.phase != last_phase:
			rise = .46
	else:
		rise = 0
		serving.rotation = Vector3.ZERO
		serving.scale = Vector3.ONE
	for mat in simmer:
		mat.set_shader_parameter("heat",1.0 if s.phase == "simmer" else .52 if s.phase == "ready" else .08)
	last_phase = s.phase

func animate(dt: float, s: Dictionary) -> void:
	workshop.advance(dt)
	if s.phase == "simmer":
		cookware.seethe(float(s.heat))
	if rise <= 0.0 or not serving.visible:
		return
	rise = maxf(0.0,rise-dt)
	var t := 1.0 - rise / .46
	var base := Walk.vec(atlas.seats[s.seat].serving) if s.phase == "feast" else cauldron
	serving.position = base + Vector3.UP * (.29 * sin(t*PI))
	serving.scale = Vector3.ONE * (1.0 + .12 * sin(t*PI*2.0) * (1.0-t))
	serving.rotation.y = -.45 * (1.0 - t)
