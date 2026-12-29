extends Node3D

var zone
var shower:MultiMeshInstance3D
var petals:MultiMeshInstance3D
var bits:MultiMeshInstance3D
var clocks:=0.
var origin:=Vector3.ZERO
var pulse:=1.
var radius:=.48
var rng:=RandomNumberGenerator.new()
var seeds:=[]

func _group(label:String,m:Mesh,count:int) -> MultiMeshInstance3D:
	var result:=MultiMeshInstance3D.new()
	result.name="38_"+label
	result.multimesh=MultiMesh.new()
	result.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	result.multimesh.mesh=m
	result.multimesh.instance_count=count
	result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(result)
	return result

func begin(z):
	zone=z
	rng.seed=381114
	for i in 460:
		seeds.append(Vector3(rng.randf_range(-8.,8.),rng.randf_range(.0,8.),rng.randf_range(-8.,8.)))
	var stream:=ImmediateMesh.new()
	var m:=StandardMaterial3D.new()
	m.resource_name="38_纤雨"
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=Color(.73,.92,.91,.28)
	stream.surface_begin(Mesh.PRIMITIVE_TRIANGLES,m)
	for k in 4:
		var a:=Vector3(.005,0,0).rotated(Vector3.UP,PI*.5*k)
		var b:=Vector3(.005,0,0).rotated(Vector3.UP,PI*.5*(k+1))
		stream.surface_add_vertex(a)
		stream.surface_add_vertex(b)
		stream.surface_add_vertex(Vector3(-.032,.281,.021))
	stream.surface_end()
	shower=_group("细雨",stream,460)
	shower.visible=false
	petals=_group("落花",zone.forms.mesh("petals_1"),49)
	bits=_group("手边飞花",zone.forms.mesh("petals_1"),9)
	bits.visible=false

func flick(where:Vector3,size:float):
	pulse=0.
	radius=size
	origin=where

func update(delta:float,foot:Vector3):
	clocks+=delta
	shower.position=foot
	petals.position=foot
	var low:bool=zone.low_detail
	shower.visible=zone.rain>.3
	if shower.visible:
		var count:=197 if low else 460
		shower.multimesh.visible_instance_count=count
		for j in count:
			var p:Vector3=seeds[j]
			p.y=fposmod(p.y-clocks*(10.+j%4),8.)
			p.x+=.107*p.y*zone.wind
			var local:Vector3=foot+p-zone.O
			for i in 4:
				var q:Vector3=(local-zone.Land.SHOP[i]).rotated(Vector3.UP,-zone.Land.ROT[i])
				if absf(q.x)<4.84 and absf(q.z)<4.2 and q.y<4.1:
					p.y+=7.
			shower.multimesh.set_instance_transform(j,Transform3D(Basis.IDENTITY,p))
	var num:=16 if low else (49 if zone.harvest.data.season==1 else 27)
	petals.multimesh.visible_instance_count=num
	for j in num:
		var p:Vector3=seeds[j]
		var t:=clocks*(.46+float(j%4)*.057)+2.4*j
		p.y=fposmod(p.y-t,7.)
		p.x+=sin(2.1*t)*(.36+.89*zone.wind)
		p.z+=.48*cos(1.36*t)
		var spin:=Basis.from_euler(Vector3(t*1.63,j*.86,.91*sin(t)))
		petals.multimesh.set_instance_transform(j,Transform3D(spin.scaled(Vector3.ONE*.27),p))
	pulse+=delta
	bits.visible=pulse<.34
	if bits.visible:
		bits.position=origin
		var f:=pulse/.34
		for j in 9:
			var a:=TAU*j/9.+.35*f
			var p:=Vector3(cos(a)*radius*f,.51*(1.-(2.*f-1.)**2),sin(a)*radius*f)
			bits.multimesh.set_instance_transform(j,Transform3D(Basis(UP_AXIS,a+f*4.).scaled(Vector3.ONE*.34*(1.-f)),p))

const UP_AXIS:=Vector3.UP
