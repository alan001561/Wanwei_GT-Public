extends RefCounted

## 从原件的蒸汽、吊点和炉沿挂点定位。滴水只在露天浅池，不穿亭顶和沉廊。
const Sheet=preload("42_mesh.gd")
const L=preload("42_layout.gd")
const Vapor=preload("shaders/42_steam.gdshader")
const Drops=preload("shaders/42_drops.gdshader")
const UP:=Vector3.UP
const LIFE:=.32
const FLAKES:=14
const THREADS:=216
var root:Node3D
var vapor:MeshInstance3D
var dishes:Node3D
var steam_material:=ShaderMaterial.new()
var bowl_material:=ShaderMaterial.new()
var falls:=ShaderMaterial.new()
var flecks:=ShaderMaterial.new()
var weather:MultiMeshInstance3D
var sparks:MultiMeshInstance3D
var age:=LIFE
var struck:=4.
var clock:=0.
var flash_count:=0
var rain_count:=0
var bell_basis:=Transform3D.IDENTITY
var bell_hook:=Vector3.ZERO
var parent

func _init(module) -> void:
	parent=module
	root=Node3D.new()
	root.name="42_雨落与炉息"
	parent.add_child(root)
	var bank=parent.palette
	steam_material.shader=Vapor
	bowl_material.shader=Vapor
	bowl_material.set_shader_parameter("warmth",.91)
	falls.shader=Drops
	falls.set_shader_parameter("shower",true)
	flecks.shader=Drops
	flecks.set_shader_parameter("shower",false)
	vapor=_steam(steam_material,7,.98)
	vapor.name="42_潮霭灶"
	vapor.position=parent.layout.places.cook.position+bank.socket("stove","steam")
	root.add_child(vapor)
	dishes=Node3D.new()
	dishes.name="42_双席热气"
	root.add_child(dishes)
	for code in ["seat_w","seat_e"]:
		var bowl:=_steam(bowl_material,4,.48)
		bowl.position=L.p(0.,8.37)+bank.socket("table",code)+bank.socket("bowl","steam")
		bowl.name="42_潮霭"+code
		dishes.add_child(bowl)
	bell_basis=Transform3D(Basis.IDENTITY,L.p(-14.,-29.,2.335))
	bell_hook=bank.socket("bell","hang")
	sparks=_batch("42_瞬光",FLAKES,flecks,false)
	sparks.visible=false
	weather=_batch("42_岩隙雨丝",THREADS,falls,true)
	weather.custom_aabb=AABB(L.p(-44.,-60.,-4.),Vector3(88.,46.,68.))
	_rain()

func _steam(material:ShaderMaterial,n:int,h:float) -> MeshInstance3D:
	var pts:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var color:=PackedColorArray()
	var face:=PackedInt32Array()
	for j in n:
		var a:=j*2.4
		var foot:=Vector3(cos(a),0,sin(a))*.127*h
		for i in 15:
			var t:=i/14.
			var base:=pts.size()
			for s in 2:
				pts.append(foot+UP*(t*h)+Vector3.RIGHT*(s-.5)*.002)
				uv.append(Vector2(s,t))
				color.append(Color((j+.5)/n,.51,.46))
			if i>0: face.append_array(PackedInt32Array([base-2,base,base-1,base-1,base,base+1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_COLOR]=color
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=face
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.extra_cull_margin=.39
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=28.
	return node

func _batch(title:String,qty:int,m:ShaderMaterial,falling:bool) -> MultiMeshInstance3D:
	var form:=Sheet.new()
	# 细长雨滴，尾尖接水珠，破开时散成更短的金色水粒。
	var r:=.009 if falling else .024
	for j in 7:
		var a:=TAU*j/7.
		var b:=TAU*(j+1)/7.
		var p:=Vector3(cos(a),0,sin(a))*r
		var q:=Vector3(cos(b),0,sin(b))*r
		form.tri(p,q,UP*r*3.43,Color.WHITE,p)
		form.tri(p,q,-UP*r*.83,Color.WHITE,p)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=form.as_mesh(m)
	mm.instance_count=qty
	var instance:=MultiMeshInstance3D.new()
	instance.name=title
	instance.multimesh=mm
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance

func _rain() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=422198
	for i in THREADS:
		var k:=i%4
		var origin:=L.point(k,i*2.4,rng.randf_range(.1,.68))
		var top:Vector3=parent.building._ceiling(origin.x-L.S.x,origin.z-L.S.z)
		var travel:=top.y-L.tide(k,0.)-.22
		var duration:=sqrt(travel*2./9.81)
		weather.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,top-UP*.22))
		weather.multimesh.set_instance_custom_data(i,Color(rng.randf(),travel,L.PONDS[k][6],duration))
		rain_count+=1

func apply() -> void:
	dishes.visible=parent.served
	steam_material.set_shader_parameter("warmth",.86 if parent.cooked else .23)
	for m in [steam_material,bowl_material,falls,flecks]: m.set_shader_parameter("simple",parent.lite)
	for m in [falls,flecks]: m.set_shader_parameter("dark",parent.dark)
	weather.visible=parent.rain>.015
	weather.multimesh.visible_instance_count=roundi(THREADS*parent.rain*(.46 if parent.lite else 1.))
	sparks.multimesh.visible_instance_count=8 if parent.lite else FLAKES

func cue(code:String,a:Vector3) -> void:
	if code=="chime": struck=0.
	if code not in ["shell","leaf","cook","served","chime","inlay","share","join","hang"]: return
	var tip:=a
	match code:
		"cook": tip=vapor.position
		"served": tip=L.p(0.,8.37,.94)
		"shell": tip+=UP*.104
		"leaf": tip+=UP*.38
		"chime": tip=bell_basis.origin+UP*.26
		"share": tip=L.p(-28.,-206.23,.3)
		"join": tip=L.p(28.,-205.,.89)
		"inlay": tip=L.p(-31.,-9.35,1.217)
		"hang": tip=L.p(32.,-14.3,1.64)
	sparks.position=tip
	age=0.
	sparks.visible=true
	flash_count+=1
	_update_cluster()

func _update_cluster() -> void:
	var t:=age/LIFE
	var n:=sparks.multimesh.visible_instance_count
	for i in n:
		var a:=i*2.4
		var direction:=Vector3(cos(a),0,sin(a))
		var shift:=direction*t*(.242+.18*sin(i*.92))
		shift.y=age*(1.51+.76*sin(a*1.43))-4.905*age*age
		var scale:=maxf(.002,(1.-smoothstep(.18,1.,t))*(.73+.26*cos(i*.67)))
		var basis:=Basis(direction.cross(UP),t*2.81).scaled(Vector3.ONE*scale)
		sparks.multimesh.set_instance_transform(i,Transform3D(basis,shift))

func clear() -> void:
	age=LIFE
	struck=4.
	sparks.visible=false
	_update_bell()

func _update_bell() -> void:
	if not is_instance_valid(parent.decor.bell): return
	var role:=Basis(Vector3.FORWARD,.27*sin(struck*8.31)*exp(-struck*1.83)) if struck<3.4 else Basis.IDENTITY
	parent.decor.bell.transform=Transform3D(role,bell_basis.origin+bell_hook-role*bell_hook)

func advance(delta:float) -> void:
	clock+=delta
	if clock>=.03 or delta==0.:
		clock=0.
		for m in [steam_material,bowl_material,falls]:
			m.set_shader_parameter("seconds",parent.seconds)
			m.set_shader_parameter("swell",L.phase(parent.seconds))
	if age<LIFE:
		age=minf(LIFE,age+delta)
		if age>=LIFE: sparks.visible=false
		else: _update_cluster()
	if struck<3.4:
		struck+=delta
		_update_bell()
