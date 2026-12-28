extends Node3D

const Plan = preload("16_plan.gd")
const Data = preload("16_catalog.gd")
const Surface = preload("16_surface.gd")
const Style = preload("16_materials.gd")
const Water = preload("16_water.gd")
var stone := Style.new()
var collision := StaticBody3D.new()
var visible_items := {}
var visual_index := {}
var templates := {}
var gardens := []
var lights := []
var occluders := []
var focus := Vector3.ZERO
var prior := Vector3.INF
var low := false
var darkness := 0.0
var ground: RefCounted
var phase := 0.0
var field_stamp := -1
var focus_in_well := true

func construct(s: RefCounted) -> void:
	ground = s
	name = "16_石井"
	position = Plan.SPAWN
	collision.name = "16_碰撞"
	add_child(collision)
	ground.register_solids(collision)
	for item in Data.MESHES:
		visual_index[item.name] = item
		match item.kind:
			"plant","crop":
				templates[item.name] = Surface.mesh_for(item)
			"vista","detail":
				continue
			_:
				create_mesh(item)
	for plot in Data.GARDEN:
		add_field(plot)
	for extra in Data.EXTRAS:
		if extra.type == "lamp":
			add_lamp(extra)
	# 遮挡盒内缩到不透光的厚岩根里。井口、桥洞和水面全部留空。
	for i in 4:
		var barrier := OccluderInstance3D.new()
		var box := BoxOccluder3D.new()
		box.size = Vector3(41.0,6.0,7.6)
		barrier.position = Plan.ROADS["p%d"%i][1] + Vector3(17.5,-5.25,-3)
		barrier.occluder = box
		barrier.name = "16_实岩遮挡_%d"%i
		add_child(barrier)
		occluders.append(barrier)
	adjust_distance(Vector3.ZERO,true)

func create_mesh(desc: Dictionary) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Surface.mesh_for(desc)
	node.name = "16_"+str(desc.name)
	node.position = desc.position
	stone.apply_to(node,desc)
	if desc.kind in ["spill","cascade","steam","inlet","leak","wheelstream"] or desc.name in ["sun","sun_ribs","sump","ford_sheet"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if desc.far > 0:
		node.visibility_range_end = float(desc.far)
		node.visibility_range_end_margin = 3.0
	if desc.kind == "carried":
		node.visible = false
	add_child(node)
	visible_items[desc.name] = node
	if desc.kind != "detail":
		ground.mesh_shape(collision,desc,node.mesh)

func add_lamp(desc: Dictionary) -> void:
	var light := OmniLight3D.new()
	light.position = desc.p
	light.omni_range = desc.radius
	light.light_color = Color("ffba62")
	light.light_energy = desc.power
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20
	light.distance_fade_length = 9
	light.name = "16_檐灯_%d"%lights.size()
	add_child(light)
	lights.append([light,desc.power])

func add_field(plot: Dictionary) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = "16_%s_%d" % [plot.name,plot.id+1]
	node.position = plot.center
	node.extra_cull_margin = .46
	node.visibility_range_end = 183 if plot.id >= 0 else 96
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = plot.tufts.size()
	for i in plot.tufts.size():
		var tuft: Array = plot.tufts[i]
		var b := Basis(Vector3.UP,float(tuft[1])).scaled(Vector3.ONE*float(tuft[2]))
		mm.set_instance_transform(i,Transform3D(b,tuft[0]-plot.center))
	var id := str(plot.id)
	var meshes := {}
	if plot.id>=0:
		for item in ["sheaf","sheaf_far","stubble"]:
			meshes[item] = stone.plot_mesh(templates[item],id)
	else:
		meshes[plot.name] = stone.plot_mesh(templates[plot.name],id)
	mm.mesh = meshes[plot.name]
	node.multimesh = mm
	add_child(node)
	gardens.append({"node":node,"id":plot.id,"meshes":meshes,"cut":false})

func adjust_distance(local: Vector3, force := false) -> void:
	focus = local
	if not force and local.distance_squared_to(prior)<36.0:
		return
	prior = focus
	focus_in_well = focus.distance_to(Vector3(8,-6,-39)) < (163.0 if low else 255.0)
	for d in Data.MESHES:
		if d.kind not in ["detail","vista"]:
			continue
		var distance := focus.distance_to(d.get("focus",Vector3(0,-4,-34)))
		var active: bool = (not low and distance < d.far+46) if d.kind=="detail" else distance < (260.0 if low else d.far+98.0)
		if active and not visible_items.has(d.name):
			create_mesh(d)
		elif not active and visible_items.has(d.name):
			var mi: MeshInstance3D = visible_items[d.name]
			mi.visible = false
			mi.queue_free()
			visible_items.erase(d.name)
			if ground.nodes.has(d.name):
				var shape: CollisionShape3D = ground.nodes[d.name]
				shape.queue_free()
				ground.nodes.erase(d.name)
	for plant in gardens:
		var node: MultiMeshInstance3D = plant.node
		if plant.id < 0:
			node.visible = not low and focus_in_well
			continue
		node.visible = focus_in_well
		var reduced := low or node.position.distance_to(focus)>37.0
		var asset := "stubble" if plant.cut else ("sheaf_far" if reduced else "sheaf")
		node.multimesh.mesh = plant.meshes[asset]
	for lamp in lights:
		var light: OmniLight3D = lamp[0]
		light.visible = light.position.distance_to(focus)<(9 if low else 34)

func set_low_detail(enabled: bool) -> void:
	if low == enabled:
		return
	low = enabled
	stone.set_low_detail(low)
	adjust_distance(focus,true)

func set_night(value: float) -> void:
	darkness = clampf(value,0.0,1.0)
	stone.set_night(darkness)
	for lamp in lights:
		lamp[0].light_energy = lamp[1]*(1.0+darkness*.44)

func update_water(w: RefCounted, force := false) -> void:
	visible_items.mended.visible = w.joined
	visible_items.leak.visible = not w.joined and not low
	visible_items.second_setting.visible = w.meal == Water.Meal.SHARED
	visible_items.cinders.visible = w.meal == Water.Meal.COOKING
	visible_items.rice_steam.visible = w.meal in [Water.Meal.COOKING,Water.Meal.DONE]
	visible_items.wheel_water.visible = w.tier()>=2
	visible_items.float.position.y = visual_index.float.position.y + .273*float(w.elapsed_ms)/Water.LIMIT
	visible_items.lid.position.y = visual_index.lid.position.y + (.081 if w.meal==Water.Meal.DONE else 0.0)
	if field_stamp == w.elapsed_ms and not force:
		return
	field_stamp = w.elapsed_ms
	for r in 4:
		var t: float = w.elapsed_ms-r*Plan.PERIOD
		var name_a := "fall_%d"%r
		var name_b := "spill_%d"%r
		visible_items[name_a].visible = w.joined and t >= 0
		visible_items[name_b].visible = w.joined and t >= 0
		stone.material("running",name_a).set_shader_parameter("progress",clampf(t/270.0,0,1))
		stone.material("running",name_b).set_shader_parameter("progress",clampf((t-270.0)/1600.0,0,1))
	for g in gardens:
		var i: int = g.id
		if i<0:
			continue
		var moisture: float = w.wet[i]/1000.0
		var id := "plot_%d"%i
		stone.material("mud",id).set_shader_parameter("wet",moisture)
		stone.material("flood",id).set_shader_parameter("progress",moisture)
		visible_items["inlet_%d"%i].visible = moisture>0
		var ripe := smoothstep(.56,.99,moisture)
		for key in ["kernel","leaf","stem"]:
			stone.material(key,str(i)).set_shader_parameter("ripe",ripe)
		var cut: bool = w.crop(i)==Water.Crop.STUBBLE
		if cut != g.cut:
			g.cut = cut
			var node: MultiMeshInstance3D = g.node
			var asset := "stubble" if cut else ("sheaf_far" if low or node.position.distance_to(focus)>37.0 else "sheaf")
			node.multimesh.mesh = g.meshes[asset]

func animate(dt: float, w: RefCounted) -> void:
	phase = fmod(phase+dt,TAU*100.0)
	if not focus_in_well:
		return
	if w.tier()>=2:
		visible_items.scoop.rotate_z(dt*.55)
	if w.meal == Water.Meal.COOKING:
		visible_items.lid.position.y = visual_index.lid.position.y + .008*absf(sin(phase*14.3))

func carry(p: Vector3, yaw: float, show: bool) -> void:
	var tray: MeshInstance3D = visible_items.rice_tray
	tray.visible = show
	if show:
		tray.rotation.y = yaw
		tray.position = p-Plan.SPAWN + Vector3(.29,1.046+.013*sin(phase*4.1),-.35).rotated(Vector3.UP,yaw)
