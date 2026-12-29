extends Node3D

const SKY:=["天井晴","背光晴","井雨","暮色","归灯夜"]
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
var world:WorldEnvironment
var sun:DirectionalLight3D
var bounce:DirectionalLight3D
var camera:Camera3D
var area
var mode:=0
var drops:MultiMeshInstance3D
var current_distance:=3.08
var target_distance:=3.08
var _phase:=.0
var _last_focus:=T.BASE
var _motion:=.0
var _last_pitch:=.0
var _first:=true
var _ball:SphereShape3D
var cinema:=false

func setup(part) -> void:
	area=part
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("638080")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bfd9da")
	env.ambient_light_energy=.73
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_white=4.13
	env.tonemap_exposure=1.
	env.fog_enabled=true
	env.fog_light_color=Color("658382")
	env.fog_density=.00433
	env.fog_sky_affect=.78
	env.fog_aerial_perspective=.2
	world=WorldEnvironment.new()
	world.name="39_独立环境"
	world.environment=env
	add_child(world)
	sun=DirectionalLight3D.new()
	sun.name="39_天井斜照"
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=71.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_normal_bias=1.17
	sun.shadow_bias=.047
	add_child(sun)
	bounce=DirectionalLight3D.new()
	bounce.name="39_池面反照"
	bounce.light_color=Color("92c8cb")
	bounce.rotation_degrees=Vector3(-37.,-136.,.0)
	bounce.shadow_enabled=false
	bounce.light_specular=.144
	add_child(bounce)
	camera=Camera3D.new()
	camera.name="39_肩后镜头"
	camera.fov=63.
	camera.near=.059
	camera.far=471.
	add_child(camera)
	camera.current=true
	_ball=SphereShape3D.new()
	_ball.radius=.182
	_rain_mesh()
	set_mode(0)

func _rain_mesh() -> void:
	var mesh:=ArrayMesh.new()
	var arr:Array=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.004,.13,0),Vector3(.004,.13,0),Vector3(.013,-.13,0),Vector3(0,.13,-.004),Vector3(0,.13,.004),Vector3(.013,-.13,0)])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var mat:=StandardMaterial3D.new()
	mat.resource_name="39_雨丝"
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(.692,.847,.867,.368)
	mesh.surface_set_material(0,mat)
	var bunch:=MultiMesh.new()
	bunch.transform_format=MultiMesh.TRANSFORM_3D
	bunch.mesh=mesh
	bunch.instance_count=288
	drops=MultiMeshInstance3D.new()
	drops.name="39_天井落雨"
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.multimesh=bunch
	add_child(drops)

func set_mode(next:int) -> void:
	mode=posmod(next,SKY.size())
	var env:=world.environment
	sun.rotation_degrees=[Vector3(-66.,-23.,0.),Vector3(-53.,154.,0.),Vector3(-79.,-33.,0.),Vector3(-41.,42.,0.),Vector3(-69.,53.,0.)][mode]
	sun.light_color=Color(["ffe2ac","ffe3b9","c4e1e9","ffab65","91bcd2"][mode])
	sun.light_energy=[1.21,1.23,.68,1.081,.217][mode]
	sun.light_specular=.44
	bounce.light_energy=[.282,.33,.339,.265,.166][mode]
	env.ambient_light_energy=[.687,.692,.643,.539,.417][mode]
	env.ambient_light_color=Color(["d0dfda","d6e2dc","b9d2d3","b4b5c9","80a9c2"][mode])
	env.background_color=Color(["a9cace","aec7c8","6c959d","cc9176","30445e"][mode])
	env.fog_light_color=Color(["618283","688281","739396","946e64","283f53"][mode])
	env.fog_density=[.00392,.00392,.00571,.00426,.00476][mode]
	area.set_night([.08,.08,.267,.72,1.][mode])
	area.set_rain(1. if mode==2 else 0.)
	drops.visible=mode==2

func _rain(p:Vector3) -> void:
	if mode!=2:return
	var centre:=T.BASE+Vector3(0,0,-12.)
	for hall in area.palace.halls:
		var dist:Vector3=p-hall.p
		if absf(dist.x)<8.2 and absf(dist.z)<6.57:
			drops.visible=false
			return
	drops.visible=p.distance_to(centre)<38.
	if not drops.visible:return
	drops.position=Vector3(p.x,p.y,p.z)
	var count:=89 if area.simple else 288
	drops.multimesh.visible_instance_count=count
	for j in count:
		var y:=fposmod(12.61*j-_phase*(6.13+fmod(j*1.618,3.67)),9.76)
		var v:=Vector3(sin(j*3.494)*8.58-y*.047,y,.0)
		v.z=cos(j*8.379)*9.13
		drops.multimesh.set_instance_transform(j,Transform3D(Basis.IDENTITY,v))

func _safe_distance(start:Vector3,offset:Vector3) -> float:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.transform=Transform3D(Basis.IDENTITY,start)
	query.shape=_ball
	query.collision_mask=3
	query.margin=.022
	query.motion=offset
	var cast:=get_world_3d().direct_space_state.cast_motion(query)
	var d:=offset.length()
	if cast.size()>=1:d=minf(d,maxf(.126,d*cast[0]-.077))
	var ray:=PhysicsRayQueryParameters3D.create(start,start+offset,3)
	ray.hit_from_inside=true
	var hits:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hits.is_empty():d=minf(d,maxf(.112,start.distance_to(hits.position)-.184))
	return d

func follow(walk,dt:float) -> void:
	if cinema:return
	_phase+=dt
	var p:Vector3=walk.position
	var r:=Basis(Vector3.UP,walk.yaw)*Basis(Vector3.RIGHT,walk.pitch)
	var aim:=p+Vector3.UP*1.512
	var offset:=r*Vector3(.289,.137,target_distance)
	var limit:=_safe_distance(aim,offset)
	if _first or p.distance_squared_to(_last_focus)>36.:
		current_distance=limit
		_first=false
	else:
		current_distance=minf(limit,lerpf(current_distance,limit,1.-exp(-dt*7.473)))
	var pace:float=clampf(walk.velocity.length()/5.,0.,1.)
	_motion=lerpf(_motion,pace,1.-exp(-dt*7.9))
	var rise:float=.012*_motion*sin(walk.stride*PI*1.871)
	camera.transform=Transform3D(r,aim+offset.normalized()*current_distance+Vector3.UP*rise)
	_last_focus=p
	_rain(p)
