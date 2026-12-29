# 范围渲染与可拆装饰。碰撞和交互独立于显示档位。
extends Node3D
const Library = preload("41_mesh.gd")
const Geo = preload("41_ground.gd")
const Crafts=preload("41_crafts.gd")
var library := Library.new()
var crafts:=Crafts.new()
var plan: Dictionary
var batches := []
var cords := {}
var lights := []
var wheel: MeshInstance3D
var mill: MeshInstance3D
var food: MeshInstance3D
var extra_food := []
var embers: MultiMeshInstance3D
var last_focus := Vector3.INF
var economical := false
var night := 0.0
var rain := 0.0
var t := 0.0
var turn_left := 0.0
var puff_time := 0.0
var active_groups := 0
var bowl: MeshInstance3D
var display_stage := -1
var baking:=0.
var radial_nodes := []
var inner: Node3D

func setup(city: Dictionary) -> void:
	plan = city
	library.prepare()
	library.stone.set_shader_parameter("district_origin",global_position)
	var footprints:=PackedVector4Array()
	for room in plan.blocks:
		if room.indoors:footprints.append(Vector4(room.pos[0],room.pos[2],room.dims[0]*.5,room.dims[2]*.5))
	library.stone.set_shader_parameter("roofs",footprints)
	set_notify_transform(true)
	inner = Node3D.new()
	inner.name="41_Fittings"
	add_child(inner)
	var index := {}
	for row in plan.instances:
		var pos := Geo.vec(row,1)
		var rotation_y := float(row[4])
		var size := Geo.vec(row,5)
		var tr := Transform3D(Basis(Vector3.UP,rotation_y).scaled_local(size),pos)
		var key := "%s_%s_%s" % [row[0],floori(pos.x/72.0),floori(pos.z/72.0)]
		if not index.has(key):
			index[key] = {"asset":row[0],"local":pos,"frames":[],"near":row[8],"far":row[9],"node":null,"detail":""}
		index[key].frames.append(tr)
	batches=index.values()
	for id in plan.gates:
		var g: Dictionary=plan.gates[id]
		cords[id]=library.single("last_cord",self,Geo.vec(g.cord),g.yaw)
	wheel=library.single("wheel",self,Geo.vec(plan.markers.wheel))
	mill=library.single("mill_runner",self,Vector3(4,1.07,-45.416))
	food=library.single("bread",self,Vector3(-25,.9815,-72.502))
	for i in 4:
		var p := Vector3(-103+(i%2*2-1)*.532,.926,-46.183+(floori(i/2.0)*2-1)*.373)
		var piece := library.single("bread",self,p,i*1.74)
		piece.scale=Vector3.ONE*.56
		extra_food.append(piece)
	bowl=library.single("bag",self,Vector3(-4.717,.8985,-11.924))
	crafts.setup(self)
	for i in 7:
		var point_light := OmniLight3D.new()
		point_light.name="41_Wick_%d" % i
		point_light.omni_attenuation=1.34
		point_light.shadow_enabled=false
		point_light.visible=false
		add_child(point_light)
		lights.append(point_light)
	for i in 12:
		var crumb := library.single("crumb",inner,Vector3.ZERO)
		crumb.visible=false
		radial_nodes.append(crumb)
	focus(Vector3.ZERO,true)

func _notification(what:int) -> void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and library.stone!=null and is_inside_tree():
		library.stone.set_shader_parameter("district_origin",global_position)

func _batch_model(g: Dictionary, key: String) -> void:
	var model: ArrayMesh = library.read(key)
	if g.node==null:
		var first: Vector3=g.local
		if g.frames.size()==1:
			var single := MeshInstance3D.new()
			single.transform=g.frames.front()
			g.node=single
		else:
			var group:=MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=model
			mm.instance_count=g.frames.size()
			for j in mm.instance_count:
				var tr: Transform3D=g.frames[j]
				tr.origin-=first
				mm.set_instance_transform(j,tr)
			group.multimesh=mm
			group.position=first
			g.node=group
		g.node.name="41_"+g.asset
		inner.add_child(g.node)
	if g.frames.size()==1: g.node.mesh=model
	else: g.node.multimesh.mesh=model
	g.detail=key

func focus(p: Vector3, force:=false) -> void:
	if not force and last_focus.distance_squared_to(p)<24.0: return
	last_focus=p
	crafts.focus(p,economical)
	active_groups=0
	for g in batches:
		var d: float = p.distance_to(g.local)
		var cap: float = g.far if not economical else minf(536.0,g.far*.782)
		if g.asset in ["base","sink","podium"]: cap=g.far
		var show_it:= d < cap
		if economical and g.asset in ["marks","orchard_edges","bush"]: show_it=d<49.0
		if show_it:
			var model_key: String = g.asset
			if plan.catalog.has(model_key+"_lo") and (economical or d>g.near): model_key+="_lo"
			if g.detail!=model_key: _batch_model(g,model_key)
			active_groups+=1
		if g.node!=null:
			g.node.visible=show_it
			g.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d<124.0 and not economical else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light_at(p)

func _light_at(p: Vector3) -> void:
	var source:=[]
	for row in plan.light:
		var q:=Geo.vec(row)
		if q.distance_squared_to(p)<964.0:source.append(row)
	source.sort_custom(func(a,b):return p.distance_squared_to(Geo.vec(a))<p.distance_squared_to(Geo.vec(b)))
	for i in lights.size():
		var wick: OmniLight3D=lights[i]
		wick.visible=i<source.size() and (i<2 or not economical)
		if wick.visible:
			var row: Array=source[i]
			wick.position=Geo.vec(row)
			wick.light_color=Color("ffab62") if row[4]=="fire" else Color("ffcf93")
			wick.omni_range=row[3]
			wick.light_energy=row[5]*(.63+night*1.53+rain*.18)

func climate(late: float, wet: float) -> void:
	night=clampf(late,0,1)
	rain=clampf(wet,0,1)
	library.stone.set_shader_parameter("night",night)
	library.stone.set_shader_parameter("damp",rain)
	_light_at(last_focus)

func quality(low: bool) -> void:
	economical=low
	library.stone.set_shader_parameter("economical",low)
	focus(last_focus,true)

func update_meal(stage: int, animate:=false) -> void:
	display_stage=stage
	crafts.mark_meal(stage,animate)
	bowl.visible=stage==0
	food.visible=stage==3 or stage>=6
	food.position=Vector3(-25,.9815,-72.502) if stage<6 else Vector3(-103,.98,-46.183)
	food.scale=Vector3.ONE
	if stage==3:food.scale=Vector3(.93,.39,.93)
	for extra in extra_food:extra.visible=stage>=6
	library.stone.set_shader_parameter("feast",1.0 if stage>=6 else 0.0)
	if not animate:
		puff_time=0.
		turn_left=0.
		mill.rotation.y=0.
		for flake in radial_nodes:flake.visible=false
		return
	if stage==2:turn_left=2.61
	if stage in [1,2,3,4,6]:
		puff_time=.34
		var site: String={1:"buy",2:"mill",3:"oven",4:"oven",6:"table"}[stage]
		for j in radial_nodes.size():
			radial_nodes[j].visible=true
			radial_nodes[j].position=Geo.vec(plan.sites[site].p)

func _process(delta: float) -> void:
	t+=delta
	crafts.run(delta)
	if wheel.visible: wheel.rotation.x=fmod(t*-.49,TAU)
	if turn_left>0:
		turn_left=maxf(0,turn_left-delta)
		mill.rotate_y(delta*turn_left*1.82)
	if display_stage==3:
		food.scale=Vector3(.93,.39+.681*baking+.023*sin(t*4.0),.93)
	elif display_stage>=6:food.scale=Vector3.ONE*(1+.021*sin(t*2.8))
	if puff_time>0:
		puff_time=maxf(0,puff_time-delta)
		for j in radial_nodes.size():
			var flake: Node3D=radial_nodes[j]
			flake.visible=puff_time>0
			flake.position+=Vector3(sin(2.4*j),1.32-6.37*(.34-puff_time),cos(2.4*j))*delta*(.628+.17*(j%4))
			flake.scale=Vector3.ONE*maxf(.001,puff_time*3)
