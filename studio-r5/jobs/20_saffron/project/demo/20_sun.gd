extends Node3D
## 演示层照明。单一主光随冷暖交接，灯位复用最近的四个光源。
var env := Environment.new()
var sun := DirectionalLight3D.new()
var accents := []
var sources := []
var area
var last := Vector3.INF
var night := 0.0
var low := false

func setup(module) -> void:
	name = "20_saffron_演示照明"
	area = module
	var world := WorldEnvironment.new()
	world.name = "20_saffron_洞天"
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("6195ad")
	sky.sky_horizon_color = Color("ffe4a6")
	sky.ground_bottom_color = Color("413244")
	sky.ground_horizon_color = Color("df9274")
	sky.sun_angle_max = 9.6
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = .0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.04
	env.fog_enabled = true
	env.fog_density = .0062
	env.fog_sun_scatter = .115
	world.environment = env
	add_child(world)
	sun.name = "20_saffron_塔影"
	sun.rotation_degrees = Vector3(-47,168,-6)
	sun.shadow_enabled = true
	sun.shadow_bias = .044
	sun.shadow_normal_bias = 1.21
	sun.directional_shadow_max_distance = 93.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	for pos in [[-5.73,1.52,-4.16],[5.73,1.52,-4.16],[-3,2.24,-7.2],[4.3,2.3,-14.1],[-9.7,2.62,-15.0],[10.68,2.43,-7.85],[2.72,2,7.6],[0,15,-41],[-15.34,11.22,-28.46],[15.32,11.22,-28.45],[-10.68,-7.34,-10.91],[0,-6,14],[0,-6,54]]:
		sources.append(area.island(pos))
	for entry in area.index.houses:
		sources.append(area.island(entry.center)+Vector3.UP*3.04)
	for f in area.sites.values():
		if f.kind=="post":
			sources.append(f.position.lerp(f.stand,.35)+Vector3.UP*1.64)
	for key in area.index.junctions:
		sources.append(area.island(area.index.junctions[key])+Vector3.UP*5.7)
	for k in 4:
		var lamp := OmniLight3D.new()
		lamp.name = "20_saffron_焰%d" % k
		lamp.light_color = Color("ffba67")
		lamp.omni_range = 8.9
		lamp.omni_attenuation = 1.55
		lamp.shadow_enabled = false
		lamp.visible = false
		add_child(lamp)
		accents.append(lamp)
	update(Vector3(8192,-228,-4096),0.0,false)

func update(p: Vector3,dark: float,lite: bool) -> void:
	var refresh := low!=lite or last.distance_squared_to(p)>6.25
	if not refresh and is_equal_approx(night,dark):
		return
	low = lite
	night = dark
	env.ambient_light_color = Color("e1d9d9").lerp(Color("8c9ebf"),dark)
	env.ambient_light_energy = lerpf(.69,.47,dark)
	env.fog_light_color = Color("e3af88").lerp(Color("49516d"),dark)
	env.fog_light_energy = lerpf(.86,.51,dark)
	env.background_energy_multiplier = lerpf(1.02,.17,dark)
	env.fog_density = .0098 if lite else .0062
	sun.light_color = Color("ffdfac").lerp(Color("98b9eb"),dark)
	sun.light_energy = lerpf(1.22,.37,dark)
	sun.shadow_enabled = not lite
	if refresh:
		last = p
		sources.sort_custom(func(a,b): return a.distance_squared_to(p)<b.distance_squared_to(p))
	for i in accents.size():
		var ob: OmniLight3D = accents[i]
		ob.position = sources[i]
		var dist := ob.position.distance_to(p)
		ob.visible = dist<13.2 and (i==0 or not lite)
		ob.light_energy = lerpf(.91,2.25,dark)*(1.0-smoothstep(8.0,13.2,dist))
