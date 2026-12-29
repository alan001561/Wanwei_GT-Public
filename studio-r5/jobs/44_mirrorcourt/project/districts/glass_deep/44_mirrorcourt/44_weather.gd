extends Node3D

## 塌口凝雨、荷缸溅水、蒸笼出汽。发射点与屋顶剔除均为区内米制。
const Mist:=preload("44_mist.gdshader")
const N:=136
const BURST:=17
const FALL:=.97
const SPAN:=.346
var rain:MultiMeshInstance3D
var burst:MultiMeshInstance3D
var mat:ShaderMaterial
var roof:Array[Dictionary]=[]
var positions:=PackedVector3Array()
var last:=Vector3(INF,INF,INF)
var seconds:=0.0
var _step:=0.0
var _effect:=""
var _elapsed:=1.0
var last_count:=0
var _ready_fx:=false
var _low:=false
var _dewdrop:ArrayMesh
var _steam:ArrayMesh

func configure(display) -> void:
	mat=ShaderMaterial.new()
	mat.shader=Mist
	mat.resource_name="44_凝露与热气"
	_dewdrop=_skin(false)
	_steam=_skin(true)
	rain=_cloud("44_天井细雨",_dewdrop,N)
	burst=_cloud("44_采莲与出笼",_steam,BURST)
	for prop in display.library.terrain.props:
		if prop.m not in ["44_roof","44_walk","44_pavilion"]:continue
		var area:=Vector2(6.78,5.04) if prop.m=="44_roof" else (Vector2(2.844,3.08) if prop.m=="44_walk" else Vector2(4.35,3.61))
		roof.append({"p":prop.v,"to_local":display.transform_for(prop).affine_inverse(),"area":area})
	_ready_fx=true

func _skin(curl:bool) -> ArrayMesh:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands:=6 if curl else 4
	var n:=9 if curl else 6
	for j in range(bands+1):
		var t:=float(j)/bands
		var r:=maxf(.001,sin(t*PI))*(.71+.29*sin(PI*t)) if curl else maxf(.001,pow(1.0-t,1.75)*sin(t*PI)*2.85)
		for i in n:
			var a:=TAU*i/n+.38*t
			var radius:=r*(1.0+.13*sin(3*a+8*t) if curl else 1.0)
			var offset:=Vector3(.31*sin(6*t),0,.18*cos(5*t)) if curl else Vector3.ZERO
			mesh.add_vertex(offset+Vector3(cos(a)*radius,t*2.0-1.0,sin(a)*radius))
	for j in bands:
		for i in n:
			var v:=j*n+i
			var w:=j*n+(i+1)%n
			for ix in [v,w,w+n,v,w+n,v+n]:mesh.add_index(ix)
	mesh.generate_normals()
	mesh.set_material(mat)
	var result:=mesh.commit()
	result.resource_name="44_绵汽" if curl else "44_水珠"
	return result

func _cloud(label:String,mesh:ArrayMesh,n:int) -> MultiMeshInstance3D:
	var obj:=MultiMeshInstance3D.new()
	obj.name=label
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_colors=true
	group.mesh=mesh
	group.instance_count=n
	group.visible_instance_count=0
	group.custom_aabb=AABB(Vector3(-11,-6,-11),Vector3(22,17,22))
	obj.multimesh=group
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	obj.hide()
	return obj

func sheltered(point:Vector3) -> bool:
	if point.y< -1.6 and absf(point.x-1.3)<1.86 and absf(point.z+23.1)<2.27:return true
	if point.length_squared()>18000.0:return false
	for item in roof:
		if point.distance_squared_to(item.p)>160.0:continue
		var v:Vector3=item.to_local*point
		if absf(v.x)<item.area.x and absf(v.z)<item.area.y:return true
	return false

func _shower(q:Vector3,land,low:bool) -> void:
	positions.clear()
	last=q
	_low=low
	rain.position=q
	var limit:=49 if low else N
	var seed44:=Vector2(floorf(q.x*.25),floorf(q.z*.25))
	for j in limit:
		var a:=j*2.399963+seed44.x*.036+seed44.y*.124
		var r:=8.7*sqrt((j+.33)/limit)
		var v:=q+Vector3(r*cos(a),0,r*sin(a))
		var h:float=land.floor_at(v)
		if not is_finite(h):
			if absf(v.x)<100 and absf(v.z)<96:h=-2.817
			else:continue
		v.y=h
		if sheltered(v):continue
		positions.append(v-q)
	rain.multimesh.visible_instance_count=positions.size()
	last_count=positions.size()

func emit(kind:String,p:Vector3) -> void:
	if not _ready_fx:return
	_effect=kind
	_elapsed=0.0
	burst.position=p
	burst.multimesh.mesh=_steam if kind=="cook" else _dewdrop
	burst.multimesh.visible_instance_count=0
	burst.show()

func reset() -> void:
	if not _ready_fx:return
	burst.hide()
	_elapsed=1
	last=Vector3(INF,INF,INF)
	rain.hide()

func update(dt:float,q:Vector3,wet:float,night:float,low:bool,land) -> void:
	if not _ready_fx:return
	seconds=fmod(seconds+dt,FALL*4096.0)
	if _elapsed<SPAN:
		_elapsed+=dt
		_motes(_elapsed,low)
	if wet<.01:
		if rain.visible:rain.hide()
		return
	_step+=dt
	if rain.visible and _low==low and _step<(1.0/25.0 if low else 1.0/56.0):return
	_step=0.0
	if q.distance_squared_to(last)>6.25 or _low!=low or not rain.visible:_shower(q,land,low)
	rain.show()
	var hue:=Color("bce0d7").lerp(Color("86b0c5"),night)
	var b:=Basis(Vector3.BACK,-.072).scaled_local(Vector3(.006,.103,.006))
	for i in positions.size():
		var t:=fposmod(seconds/FALL+.618034*i,1)
		var v:=positions[i]+Vector3(.428*(t-1),6.15-1.34*t-4.69*t*t,0)
		rain.multimesh.set_instance_transform(i,Transform3D(b,v))
		hue.a=.38*wet*smoothstep(.0,.18,t)*(1-smoothstep(.923,1,t))
		rain.multimesh.set_instance_color(i,hue)

func _motes(time:float,low:bool) -> void:
	if time>=SPAN:
		burst.multimesh.visible_instance_count=0
		burst.hide()
		return
	var count:=7 if low else BURST
	var steam:=_effect=="cook"
	burst.multimesh.visible_instance_count=count
	for j in count:
		var a:=j*2.399963
		var age:=maxf(.0,time-fposmod(.0146*j,.072))
		var q:=age/SPAN
		var spread:float
		var lift:float
		var b:Basis
		if steam:
			spread=.036+.075*q+.038*sin(4.3*a)
			lift=.94*age+.58*age*age
			b=Basis(Vector3.UP,a+q).scaled_local(Vector3(.046,.067,.033)*(.19+1.09*q))
		else:
			spread=(.32+.37*absf(cos(4*a)))*age
			lift=(1.364+.61*absf(sin(a)))*age-4.905*age*age
			b=Basis(Vector3.UP,a)*Basis(Vector3.FORWARD,q*.85)
			b=b.scaled_local(Vector3(.012,.021,.012))
		var p:=Vector3(spread*cos(a+q*.35),lift,spread*sin(a+q*.35))
		var tint:=Color("fff2db") if steam else Color("a8edf2")
		tint.a=(.21 if steam else .79)*smoothstep(.0,.17,q)*(1.0-smoothstep(.43,1.0,time/SPAN))
		burst.multimesh.set_instance_transform(j,Transform3D(b,p))
		burst.multimesh.set_instance_color(j,tint)
