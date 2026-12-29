extends Node3D
## 独立演示负责环境。光源距离按室内外分开选择，墙内无无影补光。

const Walk := preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const TIMES := ["晴昼","逆光","檐雨","灯暮","夜宴"]
var region
var driver
var mood:=0
var sky: Environment
var key: DirectionalLight3D
var lights: Array[OmniLight3D] = []
var lamp_points: Array[Vector3] = []
var drops: MeshInstance3D
var vapour: MeshInstance3D
var rain_mat: StandardMaterial3D
var steam_mat: StandardMaterial3D
var last:=Vector3.INF
var elapsed:=0.0
var base_angle:=0.0
var frozen:=false
var covered:=false
var last_lit:=-1

func setup(m, actor) -> void:
	region=m
	driver=actor
	position=region.START
	sky=Environment.new()
	sky.background_mode=Environment.BG_SKY
	var overhead:=Sky.new()
	var air:=ProceduralSkyMaterial.new()
	air.sky_top_color=Color("163041")
	air.sky_horizon_color=Color("d49665")
	air.ground_horizon_color=Color("5c4443")
	air.ground_bottom_color=Color("15232d")
	air.sun_angle_max=8.0
	overhead.sky_material=air
	sky.sky=overhead
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_sky_contribution=0.0
	sky.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	sky.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	sky.tonemap_exposure=1.0
	sky.tonemap_white=4.0
	sky.fog_enabled=true
	sky.fog_sky_affect=.69
	sky.fog_aerial_perspective=.211
	var backdrop:=WorldEnvironment.new()
	backdrop.name="37_层雾"
	backdrop.environment=sky
	add_child(backdrop)
	key=DirectionalLight3D.new()
	key.name="37_裂隙天光"
	key.shadow_enabled=true
	key.light_angular_distance=.41
	key.directional_shadow_max_distance=94.0
	key.directional_shadow_blend_splits=true
	key.directional_shadow_split_1=.082
	key.directional_shadow_split_2=.246
	key.directional_shadow_split_3=.571
	key.shadow_bias=.025
	key.shadow_normal_bias=.61
	key.shadow_blur=.892
	add_child(key)
	for p in region.district.lights: lamp_points.append(Walk.vec(p))
	for j in 4:
		var lamp:=OmniLight3D.new()
		lamp.name="37_近灯"+str(j)
		lamp.light_color=Color("ffae58")
		lamp.shadow_enabled=true
		lamp.shadow_bias=.02
		lamp.shadow_normal_bias=.62
		lamp.omni_range=5.29
		lamp.omni_attenuation=1.48
		lamp.light_size=.096
		add_child(lamp)
		lights.append(lamp)
	rain_mat=_air_mat(Color(.671,.884,.919,.424))
	steam_mat=_air_mat(Color(1,.834,.612,.531))
	drops=_air_node("37_檐雨")
	vapour=_air_node("37_热饭")
	set_time(0)

func _air_node(title: String) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.name=title
	n.mesh=ImmediateMesh.new()
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _air_mat(tint: Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=tint
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	return m

func set_time(index: int) -> void:
	mood=posmod(index,TIMES.size())
	var darkness:float=[0.0,.09,.251,.611,1.0][mood]
	region.set_night(darkness)
	region.set_rain(1.0 if mood==2 else 0.0)
	key.light_energy=[1.428,1.362,.677,1.139,.419][mood]
	key.light_color=Color(["ffe3b5","ffd094","c4d8de","ffad65","a1bbe0"][mood])
	base_angle=deg_to_rad([39.0,-139.0,58.0,68.0,113.0][mood])
	key.rotation=Vector3(deg_to_rad([-36.0,-29.0,-52.0,-21.7,-41.0][mood]),base_angle,0)
	sky.ambient_light_color=Color(["c2d7e5","c6c6de","c9deeb","d7c5cb","99b0da"][mood])
	sky.ambient_light_energy=[.491,.527,.58,.477,.389][mood]
	sky.fog_density=[.0032,.0036,.0062,.0043,.0049][mood]
	sky.fog_light_color=Color(["826666","9e7060","566777","8d5652","28364a"][mood])
	sky.fog_light_energy=.832
	sky.background_energy_multiplier=lerpf(.9,.228,darkness)
	last=Vector3.INF
	refresh_lights(driver.position-region.START)

func _inside_roof(p: Vector3) -> bool:
	for h in region.district.roof_lines:
		if absf(p.x-h[0])<h[2]*.5+.88 and absf(p.z-h[1])<h[3]*.5+.88 and p.y<h[4]+.3: return true
	for bay in region.district.landings:
		if int(bay[0]) not in [1,3]:continue
		var edge:=Walk.vec(bay[3])
		var forward:=(Walk.vec(bay[4])-edge).normalized()
		var v:=p-edge
		if v.dot(forward)>1.79 and v.dot(forward)<7.12 and absf(v.dot(forward.cross(Vector3.UP)))<3.914 and v.y<4.0:
			return true
	return (absf(p.x)<3.1 and p.z< -61.0 and p.z> -77.0) or (absf(p.x)<5.0 and absf(p.z+5.73)<1.5)

func refresh_lights(p: Vector3) -> void:
	if p.distance_squared_to(last)<1.67 and last_lit==region.lit_count: return
	last_lit=region.lit_count
	last=p
	covered=_inside_roof(p)
	var points:Array[Vector3]=[]
	for q in lamp_points:
		if q.distance_squared_to(p)<17.5*17.5: points.append(q)
	for slot in last_lit:
		var loc:Vector3=region._signal_lamps.get_child(slot).position+Vector3.UP*.362
		if loc.distance_squared_to(p)<17.5*17.5:points.append(loc)
	points.sort_custom(func(a,b):return p.distance_squared_to(a)<p.distance_squared_to(b))
	for i in lights.size():
		var lamp:=lights[i]
		lamp.visible=i<points.size() and (not region.low_detail or i<2)
		if lamp.visible:
			lamp.position=points[i]
			var fade:=1.0-smoothstep(10.0,16.6,p.distance_to(points[i]))
			lamp.light_energy=(.547+region.night*1.713)*fade

func _rain(p: Vector3) -> void:
	drops.visible=mood==2 and not covered
	if not drops.visible: return
	drops.position=p
	var g:=drops.mesh as ImmediateMesh
	g.clear_surfaces()
	g.surface_begin(Mesh.PRIMITIVE_TRIANGLES,rain_mat)
	var thick: Vector3=driver.eye.global_basis.x*.009
	for j in (93 if region.low_detail else 252):
		var x:=sin(138.112*j)*6.88
		var z:=cos(279.23*j)*6.422
		var h:=fposmod(128.85*j-elapsed*(10.9+sin(j)*1.11),6.6)
		var a:=Vector3(x-.087*h,h,z)
		g.surface_set_color(Color(1,1,1,.493))
		g.surface_add_vertex(a)
		g.surface_set_color(Color(1,1,1,.052))
		g.surface_add_vertex(a+Vector3(-.011,.196,0)-thick)
		g.surface_add_vertex(a+Vector3(-.011,.196,0)+thick)
	g.surface_end()

func _steam(p: Vector3) -> void:
	vapour.position=Vector3(-2.68,9.553,-86.6)
	vapour.visible=region.stage>=3 and p.distance_squared_to(vapour.position)<564
	if not vapour.visible: return
	var g:=vapour.mesh as ImmediateMesh
	g.clear_surfaces()
	g.surface_begin(Mesh.PRIMITIVE_TRIANGLES,steam_mat)
	var side:Vector3=driver.eye.global_basis.x
	for k in 4:
		var start:=Vector3(.064*cos(k*4),0,.071*sin(k*4))
		for j in 12:
			for id in [0,1,2,0,2,3]:
				var t:float=(j+int(id>1))/12.0
				var x:=sin(7.74*t-elapsed*2.111+k*2.189)*(.022+.059*t)
				var width:float=(.009+.022*t)*(-1 if id==0 or id==3 else 1)
				g.surface_set_color(Color(1,1,1,.372*pow(1-t,1.62)))
				g.surface_add_vertex(start+Vector3(x,t*.688,.021*cos(12*t+elapsed))+side*width)
	g.surface_end()

func _process(dt: float) -> void:
	if not is_instance_valid(driver): return
	if not frozen:
		elapsed+=dt
		key.rotation.y=base_angle+sin(elapsed*.029)*.111
	var p:Vector3=driver.position-region.START
	refresh_lights(p)
	_rain(p)
	_steam(p)
