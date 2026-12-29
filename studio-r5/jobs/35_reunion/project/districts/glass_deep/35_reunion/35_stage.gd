extends Node3D

const Ground=preload("35_ground.gd")
const SURFACE=preload("art/35_surface.gdshader")
const STEAM=preload("art/35_steam.gdshader")
var land
var packs: Array=[]
var materials: Dictionary={}
var steam: Array=[]
var bulbs: Array=[]
var row_energy: Array=[0.,0.,0.,0.,0.,0.]
var row_goal: Array=[0.,0.,0.,0.,0.,0.]
var on: Dictionary={"base":true,"warm":true}
var last:=Vector3.INF
var low:=false
var night:=.44
var simmer:=.36
var target_heat:=.36
var tick:=0.
var visible_batches:=0
var started:=false
var wind: MultiMeshInstance3D
var petals: Array=[]
var sparks: Array=[]

func setup(g,chart: Dictionary) -> void:
	land=g
	for item in chart.areas:
		packs.append({"mesh":item[0],"group":"base","center":Ground.v(item[2]),"radius":float(item[3]),
			"reach":float(item[4]),"detail":int(item[5]),"poses":[],"node":null,"surface":item[1]})
	var by_name: Dictionary={}
	for raw in chart.props:
		var p:=Ground.v(raw[1])
		var id: String="%s_%s_%d_%d_%d_%d"%[raw[0],raw[5],int(raw[4]),floori(p.x/84.),floori(p.z/84.),int(raw[6])]
		if not by_name.has(id):
			var entry={"mesh":raw[0],"group":raw[5],"center":p,"radius":0.,
				"reach":float(raw[6]),"detail":int(raw[4]),"poses":[],"node":null,"surface":"object"}
			packs.append(entry)
			by_name[id]=entry
		var batch: Dictionary=by_name[id]
		var basis:=Basis(Vector3.UP,float(raw[2]))*Basis.from_scale(Ground.v(raw[3]))
		batch.poses.append(Transform3D(basis,p))
		batch.radius=maxf(batch.radius,p.distance_to(batch.center))
	_init_lights()
	_init_steam()
	_init_petals()
	started=true

func material(key: String) -> ShaderMaterial:
	if not materials.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=SURFACE
		mat.resource_name="35_fired_"+key
		mat.set_shader_parameter("lantern",1. if key in ["warm","base"] else 0.)
		mat.set_shader_parameter("evening",night)
		mat.set_shader_parameter("modest",low)
		mat.set_shader_parameter("supper",float(on.get("table",false)))
		if key.begins_with("row"):mat.set_shader_parameter("lantern",row_energy[int(key.right(1))])
		materials[key]=mat
	return materials[key]

func _build(batch: Dictionary) -> GeometryInstance3D:
	var model: ArrayMesh=land.model(batch.mesh)
	var geo: GeometryInstance3D
	if batch.poses.size()>1:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=model
		mm.instance_count=batch.poses.size()
		for i in batch.poses.size():mm.set_instance_transform(i,batch.poses[i])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		geo=inst
	else:
		var inst:=MeshInstance3D.new()
		inst.mesh=model
		if batch.poses.size()==1:inst.transform=batch.poses[0]
		geo=inst
	geo.name=batch.mesh+"_"+str(get_child_count())
	geo.material_override=material("deep_slate_01" if batch.mesh.ends_with("_deck") else batch.group)
	if batch.surface in ["water","trim"] or batch.detail>0 or low:
		geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.extra_cull_margin=.35
	add_child(geo)
	return geo

func refresh(p: Vector3,force:=false) -> void:
	if not started:return
	if not force and p.distance_squared_to(last)<6.25:return
	last=p
	visible_batches=0
	for entry: Dictionary in packs:
		var key: String=entry.group
		var d:=maxf(0.,p.distance_to(entry.center)-entry.radius)
		var range_scale:=.665 if low and entry.surface!="walk" else 1.
		var reach: float=entry.reach*range_scale
		var active: bool=on.get(key,key.begins_with("row")) and d<reach
		match int(entry.detail):
			1:active=active and not low
			2:active=active and not low and d<78.
			3:active=active and (low or d>=78.)
		# 同一棵古桂的叶片两档用相同轴心测距，切档不留空帧。
		if entry.mesh in ["35_gui_cloud","35_gui_plume"]:
			d=p.distance_to(Vector3(-8.59,11.,-30.57))
			active=(entry.detail==2 and not low and d<86.) or (entry.detail==3 and (low or d>=86.) and d<390.)
		if active:
			if entry.node==null:
				entry.node=_build(entry)
			entry.node.visible=true
			visible_batches+=1
		elif entry.node!=null:
			entry.node.visible=false
			if d>reach+93. or (low and entry.detail in [1.,2.]):
				entry.node.queue_free()
				entry.node=null
	for i in bulbs.size():
		var light: OmniLight3D=bulbs[i]
		light.visible=(not low or i<2) and p.distance_to(light.position)<61.
	for i in steam.size():
		steam[i].visible=(not low or i<5) and p.distance_to(steam[i].position)<62.
	wind.visible=p.distance_to(Vector3(0,2,-20))<58.

func appearance(state: Dictionary,instant:=false) -> void:
	var placed: bool=state.menu>=0
	on.table=placed
	var count: int=state.plates.count(true)
	var served: bool=state.completed.max()>0
	for i in 9:
		on["dish"+str(i)]=placed and int(i/3)==state.menu and state.plates[i%3]
	for i in 4:on["seat"+str(i)]=state.chairs[i]!=""
	on["received"]=served
	var warmth:=0
	if placed:warmth=1
	if count>0:warmth=1+count
	if served:warmth=4
	if state.ending:warmth=5
	for i in range(1,6):
		row_goal[i]=1.0 if i<=warmth else .0
		if instant:row_energy[i]=row_goal[i]
		material("row"+str(i)).set_shader_parameter("lantern",row_energy[i])
	for mat: ShaderMaterial in materials.values():
		mat.set_shader_parameter("supper",float(placed))
	target_heat=.41 if not placed else .61+.084*count
	refresh(last if last.is_finite() else Vector3.ZERO,true)

func detail(enabled: bool) -> void:
	if low==enabled:return
	low=enabled
	for mat: ShaderMaterial in materials.values():mat.set_shader_parameter("modest",low)
	for batch in packs:
		if batch.node!=null and batch.surface not in ["trim","water"] and batch.detail==0:
			batch.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	refresh(last,true)

func dusk(amount: float) -> void:
	night=clampf(amount,0.,1.)
	for mat: ShaderMaterial in materials.values():mat.set_shader_parameter("evening",night)

func _init_lights() -> void:
	for p in [Vector3(.1,3.36,-13.27),Vector3(6.51,1.81,-16.02),Vector3(-5.1,2.11,-5.67),
			Vector3(-6.55,3.18,-28.2),Vector3(0,5.1,-52.935),Vector3(21.12,1.61,-6.18)]:
		var light:=OmniLight3D.new()
		light.name="35_Ember_"+str(bulbs.size())
		light.light_color=Color("ffbc69") if bulbs.size()!=5 else Color("77e1da")
		light.omni_range=8.4 if bulbs.size()!=3 else 14.6
		light.omni_attenuation=1.46
		light.light_energy=.76
		light.shadow_enabled=false
		light.position=p
		add_child(light)
		bulbs.append(light)

func _init_steam() -> void:
	var mesh:=QuadMesh.new()
	mesh.size=Vector2.ONE
	for i in 12:
		var mat:=ShaderMaterial.new()
		mat.shader=STEAM
		mat.set_shader_parameter("phase",float(i)/12.)
		var inst:=MeshInstance3D.new()
		inst.name="35_Mist_"+str(i)
		inst.mesh=mesh
		inst.extra_cull_margin=2.1
		inst.position=Vector3(6.69,.978,-16.46)
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.material_override=mat
		add_child(inst)
		steam.append(inst)

func _init_petals() -> void:
	wind=MultiMeshInstance3D.new()
	wind.name="35_FallingGui"
	wind.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind.material_override=material("warm")
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=land.model("35_loose_flower")
	mm.instance_count=96
	wind.multimesh=mm
	add_child(wind)
	var rng:=RandomNumberGenerator.new()
	rng.seed=350735
	for i in 68:
		petals.append([Vector3(rng.randf_range(-15.7,5.1),0.,rng.randf_range(-37.1,-14.8)),
			rng.randf_range(.117,.346),rng.randf_range(0.,8.8),rng.randf_range(.58,1.23)])
	_step_petals()

func bloom(p: Vector3) -> void:
	for i in 12:
		var a:=float(i)*2.39996
		sparks.append([tick,p+Vector3.UP*.69,Vector3(sin(a),1.73+.69*cos(a*2.),cos(a))*(1.12+.073*i)])
	if sparks.size()>28:sparks=sparks.slice(-28)

func _step_petals() -> void:
	if not wind.visible:return
	var mm:=wind.multimesh
	var count:=19 if low else 68
	for i in count:
		var f: Array=petals[i]
		var a: float=tick*f[1]+f[2]
		var height:=fposmod(12.6-a*2.37,12.6)
		var p: Vector3=f[0]+Vector3(1.04*sin(a*2.),height,.792*cos(a*1.637))
		var b:=Basis.from_euler(Vector3(a*3.19,a*2.21,sin(a)))*Basis.from_scale(Vector3.ONE*f[3])
		mm.set_instance_transform(i,Transform3D(b,p))
	while not sparks.is_empty() and tick-sparks[0][0]>.36:sparks.pop_front()
	for item in sparks:
		var t: float=tick-item[0]
		var p: Vector3=item[1]+item[2]*t+Vector3.DOWN*6.98*t*t
		var b:=Basis(Vector3.RIGHT,t*17.)*Basis.from_scale(Vector3.ONE*maxf(.01,1.26-t*3.4))
		mm.set_instance_transform(count,Transform3D(b,p))
		count+=1
	mm.visible_instance_count=count

func _process(delta: float) -> void:
	if not started:return
	tick+=delta
	simmer=move_toward(simmer,target_heat,.683*delta)
	for i in range(1,6):
		if row_energy[i]==row_goal[i]:continue
		if i>1 and row_goal[i]>0. and row_energy[i-1]<.642:continue
		row_energy[i]=move_toward(row_energy[i],row_goal[i],delta*1.48)
		material("row"+str(i)).set_shader_parameter("lantern",row_energy[i])
	for i in bulbs.size():
		var light: OmniLight3D=bulbs[i]
		if not light.visible:continue
		var strength: float=[.33+.96*row_energy[1],1.139+.22*simmer,.72,.41+row_energy[3],.159+1.71*row_energy[5],.71][i]
		light.light_energy=strength*(.912+.39*night)*(.977+.023*sin(tick*4.8+i*2.94))
	if absf(simmer-target_heat)>.001 or fmod(tick,.31)<delta:
		for puff in steam:puff.material_override.set_shader_parameter("heat",simmer)
	_step_petals()
