extends Node3D
class_name KilnModule08

const Ring := preload("ring.gd")
const Clay := preload("clay.gd")
const Workshop := preload("workshop.gd")
const Rim := preload("rim.gd")
const TeaPath := preload("tea_path.gd")
const FEATURE_CENTER := Ring.ORIGIN
const GATE_NE := Vector3(4096,0,-9600)
const GATE_EN := Vector3(10496,0,-4096)
const COVER := [Vector2(-88,-142), Vector2(51,-93)]
const RECOVERY := [Vector2(-73,-96),Ring.REST]
const RESCUE := [Vector2(-69,-96),Vector2(88,-89)]
const DROPS := [Vector2(99,-94),Vector2(76,-77)]
const VENTS := [Ring.STEAM,Ring.FIRE]
const DECK_HALF := Vector2(5,4)
const PREFIX := "08_kiln_"

var _focus := FEATURE_CENTER
var _night_amount := 0.0
var _low_detail := false
var _tier := -1
var _local := Node3D.new()
var _physics := StaticBody3D.new()
var _art := Workshop.new()
var _solids := []
var _anchors := []
var _routes := []
var _hazards := []
var _cues := []
var _lights := []
var _detail: MeshInstance3D
var _pavers: MeshInstance3D
var _paving_strip: MeshInstance3D
var _smoke: MeshInstance3D
var _rice_steam: MeshInstance3D
var _heat := []
var _embers := []
var _flame := StandardMaterial3D.new()
var _fault := StandardMaterial3D.new()
var _bounce := 1.0
var _clock := 0.0
var _ground := Clay.new()
var _deck_top := 0.0

func _ready() -> void:
	_local.name = "Caldera"
	_local.position = Ring.ORIGIN
	add_child(_local)
	_local.add_child(_physics)
	_build_ground()
	_art.town()
	_art.valley()
	Rim.new().build(_art)
	var tea := TeaPath.new()
	tea.build(_art)
	var haze := _material(1.0)
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rice_steam = tea.vapour.surface(_local,"SharedSteam",haze)
	_rice_steam.position = tea.tray
	_rice_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in COVER.size():
		_art.rock(COVER[i],2.25,4.7)
		_art.lamp(Ring.at(RECOVERY[i]+Vector2(0,3.7)))
	for i in DROPS.size(): _art.pot(Ring.at(DROPS[i]),i,false)
	_build_deck()
	_build_road()
	_build_hazards()
	for box in _art.solids: _block(box.p,box.half,box.h)
	_build_anchors()
	_art.body.surface(_local,"DragonKilnsAndBasalt",_material(0.91))
	_art.glaze.surface(_local,"Celadon",_material(0.24))
	_detail = _art.trim.surface(_local,"RaftersAndBrickCourses",_material(0.7))
	var pane := _material(0.22)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(1,1,1,0.24)
	_art.glass.surface(_local,"GardenGlass",pane)
	# 亮部取手绘色阶，不再将直射光、近灯、自发光三次叠到火面上。
	_flame = _material(0.95)
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_art.fire.surface(_local,"KilnFire",_flame).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fault = _material(0.88)
	_fault.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_art.fault.surface(_local,"FaultHeat",_fault).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_effects()
	_art = null
	_ground = null
	set_night(_night_amount)
	_update_tier()

func _material(roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func set_focus(p: Vector3) -> void:
	if not p.is_finite(): return
	_focus = p
	_update_tier()

func set_low_detail(enabled: bool) -> void:
	_low_detail = enabled
	_update_tier()

func set_night(amount: float) -> void:
	_night_amount = clampf(amount,0,1)
	_flame.albedo_color = Color("#f8edde").lerp(Color("#ebd4bd"),_night_amount)
	_fault.albedo_color = Color("#f4e9da").lerp(Color("#e9d4bf"),_night_amount)
	if is_instance_valid(_smoke):
		_smoke.get_active_material(0).albedo_color = Color.WHITE.lerp(Color("#a3afc8"),_night_amount)
		_rice_steam.get_active_material(0).albedo_color = Color.WHITE.lerp(Color("#e4ab7e"),_night_amount)
	_apply_bounce()

func _apply_bounce() -> void:
	# 炉墙承接稳定余光。风动只留在火舌，重复同步日夜不会覆盖瞬时动画。
	for i in _lights.size():
		_lights[i].light_energy = lerpf(0.49,0.94,_night_amount)*_bounce*(1.0-i*0.084)

func _update_tier() -> void:
	if not is_instance_valid(_detail): return
	var distance := _focus.distance_to(Ring.ORIGIN+Ring.AIM)
	# 进、出采用不同半径。大幅传送一次直达目标档，低配仍即时生效。
	var near_end := 194.0+(6.0 if _tier==2 else -6.0 if _tier>=0 else 0.0)
	var mid_end := 335.0+(-8.0 if _tier==0 else 8.0 if _tier>=0 else 0.0)
	var tier := 0 if _low_detail or distance>mid_end else (1 if distance>near_end else 2)
	var bounce := 1.0-smoothstep(154.0,187.0,distance) if tier==2 else 0.0
	if not is_equal_approx(_bounce,bounce):
		_bounce=bounce
		_apply_bounce()
	if _tier == tier: return
	_tier = tier
	_detail.visible = tier>0
	_pavers.visible = tier==2
	_paving_strip.visible = tier!=2
	_smoke.visible = tier>0
	_rice_steam.visible = tier==2
	for heart in _heat: heart.visible = tier==2
	for light in _lights: light.visible = tier==2
	for effect in _embers:
		effect.visible = tier==2
		effect.emitting = false
	for cue in _cues: cue.plume.visible = tier>0

func floor_height(p: Vector3) -> float:
	var q := Vector2(p.x-Ring.ORIGIN.x,p.z-Ring.ORIGIN.z)
	if not _inside(q): return -INF
	return _deck_top if _deck_top>0 and _on_deck(q) else Ring.height(q)

func blocked(p: Vector3) -> bool:
	var q := Vector2(p.x-Ring.ORIGIN.x,p.z-Ring.ORIGIN.z)
	if not _inside(q): return false
	for rect in _solids:
		if rect.has_point(q): return true
	return false

func _inside(q: Vector2) -> bool:
	return q.x>=-256 and q.x<256 and q.y>=-256 and q.y<256

func _on_deck(q: Vector2) -> bool:
	return absf(q.x-Ring.DECK.x)<=DECK_HALF.x and absf(q.y-Ring.DECK.y)<=DECK_HALF.y

func anchors() -> Array:
	return _anchors.duplicate(true)

func route_records() -> Array:
	return _routes.duplicate(true)

func hazard_records() -> Array:
	return _hazards.duplicate(true)

func cover_records() -> Array:
	return _of_kind("basalt_cover")

func drop_records() -> Array:
	return _of_kind("drop_candidate")

func _of_kind(kind: String) -> Array:
	return _anchors.filter(func(a): return a.kind==kind).duplicate(true)

func _position(q: Vector2) -> Vector3:
	var p := Ring.ORIGIN+Vector3(q.x,0,q.y)
	p.y = floor_height(p)
	return p

func _anchor(id: String,kind: String,p: Vector3,fields := {}) -> void:
	var record := {"id":PREFIX+id,"kind":kind,"position":p,
		"tile_id":"x%03d_z%03d"%[floori((p.x+16384)/256),floori((p.z+16384)/256)]}
	record.merge(fields)
	_anchors.append(record)

func _build_ground() -> void:
	var shades := [Color.BLACK, Color.BLACK, Color("#60656a"), Color("#42645f"), Color("#394554"), Color("#352c35")]
	var side := 129
	for iz in side:
		for ix in side:
			var p := Vector2(ix*4-256,iz*4-256)
			var h := Ring.summit(p.x,p.y)
			var n := Vector3(Ring.summit(p.x-1,p.y)-Ring.summit(p.x+1,p.y),2,
				Ring.summit(p.x,p.y-1)-Ring.summit(p.x,p.y+1)).normalized()
			var base: Color = shades[Ring.state(p)]
			_ground.vertices.append(Vector3(p.x,h,p.y))
			_ground.normals.append(n)
			_ground.colors.append(base.lightened(0.08+0.04*sin(p.x*7+p.y*1.71)).darkened(0.3*(1-n.y)))
			if ix>0 and iz>0:
				var j := iz*side+ix
				_ground.indices.append_array(PackedInt32Array([j-side-1,j-side,j,j-side-1,j,j-1]))
	var basalt:=ShaderMaterial.new()
	basalt.shader=preload("basalt.gdshader")
	var stone:="res://districts/glass_tide/modules/03_streets/surfaces/rock_face_03/"
	if ResourceLoader.exists(stone+"Diffuse.jpg"):
		basalt.set_shader_parameter("face",load(stone+"Diffuse.jpg"))
		basalt.set_shader_parameter("normal_map",load(stone+"nor_gl.jpg"))
		basalt.set_shader_parameter("textured",true)
	var terrain := _ground.surface(_local,"CalderaGround",basalt)
	var shape := CollisionShape3D.new()
	shape.shape = terrain.mesh.create_trimesh_shape()
	_physics.add_child(shape)

func _collision(q: Vector2,half: Vector2,base: float,top: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half.x*2,top-base,half.y*2)
	shape.shape = box
	shape.position = Vector3(q.x,(base+top)*0.5,q.y)
	_physics.add_child(shape)

func _block(q: Vector2,half: Vector2,h: float) -> void:
	_solids.append(Rect2(q-half,half*2))
	var y := Ring.height(q)
	_collision(q,half,y-maxf(h,1),y+h)

func _build_deck() -> void:
	var q := Ring.DECK
	_deck_top = Ring.height(q)+0.14
	var p := Vector3(q.x,_deck_top,q.y)
	for i in 10:
		_art.body.slab(p+Vector3(i-4.5,0,0),1.001,8,1.7,Workshop.ASH.lightened(0.09*(i%3)))
	_collision(q,DECK_HALF,_deck_top-1.7,_deck_top)
	for i in 5:
		var base := p+Vector3(-4+2*i,0,-3.8)
		_art.body.rod(base,base+Vector3.UP*1.24,0.14,Workshop.WOOD)
		_art.glaze.rod(base+Vector3.UP*1.24,base+Vector3.UP*1.44,0.22,Workshop.JADE,0.07)
	for h in [0.58,1.09]:
		_art.body.rod(p+Vector3(-4,h,-3.8),p+Vector3(4,h,-3.8),0.09,Workshop.WOOD)
	_block(q+Vector2(0,-3.8),Vector2(4.15,0.16),1.5)

func _build_road() -> void:
	var inlay := Clay.new()
	var flag := Clay.new()
	var ribbon := Clay.new()
	for route in Ring.paths():
		var pts: PackedVector2Array = route.points
		var hot: bool = route.kind in ["challenge","quarry"]
		var safe: bool = route.kind=="safe"
		var stripe := Workshop.HONEY if hot else Workshop.JADE
		var width: float = route.width*0.5
		var line := PackedVector3Array()
		for q in pts: line.append(_position(q))
		_routes.append({"id":route.id,"kind":route.kind,"width_m":route.width,"points":line,
			"start":route.start,"end":route.end,"fallback":route.fallback})
		for i in range(1,pts.size()):
			# 回撤最后一段与出发道共用，保留逆行记录，不叠铺两层石面。
			if route.kind=="return" and i==pts.size()-1: continue
			var a := pts[i-1]
			var b := pts[i]
			var step := maxi(1,ceili(a.distance_to(b)/2.0))
			var right := (b-a).normalized().orthogonal()*width
			if safe and i%4==0: _art.lamp(Ring.at(a+right*1.33))
			for j in step:
				var start := a.lerp(b,float(j)/step)
				var end := a.lerp(b,float(j+1)/step)
				var up := 0.077+0.009*(j%2)
				var u := Ring.at(start-right,up)
				var v := Ring.at(start+right,up)
				var w := Ring.at(end+right,up)
				var t := Ring.at(end-right,up)
				var c := Color("#926654") if hot else Color("#777d78")
				ribbon.quad(t,w,v,u,c.darkened(0.07*(j%2)),c)
				flag.stone(PackedVector3Array([u,v,w,t]),0.27,c.lightened(0.023*((i+j)%4)),0.035)
				for side in [0.075,0.925]:
					var off := Vector3.UP*0.034
					inlay.quad(u.lerp(v,side)+off,t.lerp(w,side)+off,t.lerp(w,side+0.027)+off,
						u.lerp(v,side+0.027)+off,stripe.darkened((j%3)*0.08))
	_pavers = flag.surface(_local,"FlagstoneRoad",_material(0.84))
	_paving_strip = ribbon.surface(_local,"DistantPaving",_material(0.85))
	var line_mat := _material(0.31)
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inlay.surface(_local,"RouteInlays",line_mat)

func _build_anchors() -> void:
	for key in Ring.GATES:
		var gate: Vector3 = Ring.GATES[key]
		_anchor("gate_"+key,"water_gate",gate,{"gate_id":"gt_gate_"+key,"width_m":128})
		var lee := Vector3(160,0,0) if key=="NE" else Vector3(0,0,-160)
		_anchor("lee_"+key,"anchorage",gate+lee)
	for row in [
		["guesthouse_start","guesthouse_start",Ring.INN],["camp_guesthouse","inn",Vector2(-146,-156)],
		["fork","fork",Ring.FORK],["cooling_exit","cooling_exit",Vector2(112,-38)],
		["cooling_terrace","cooling_terrace",Vector2(46,-48)],["steam_band","hazard_warning",Ring.STEAM],
		["lookout","lookout",Ring.DECK],["furnace_lookout","furnace_lookout",Ring.DECK],
		["shelter_corridor","shelter",Vector2(-200,-5)],["shelter_exit","shelter_exit",Vector2(-200,11)],
		["greenhouse_a","greenhouse",Vector2(-140,114)],["glaze_drop","drop_candidate",DROPS[0]],
		["sugar_drop","drop_candidate",DROPS[1]],["kiln_house_a","kiln",Ring.CHAMBERS[0]],
		["kiln_house_b","kiln",Ring.CHAMBERS[1]],["rest_cooling","recovery",RECOVERY[0]],
		["rest_kiln","recovery",RECOVERY[1]],["rescue_steam","rescue",RESCUE[0]],
		["rescue_kiln","rescue",RESCUE[1]],["cover_slab_01","basalt_cover",COVER[0]],
		["cover_slab_02","basalt_cover",COVER[1]]]:
		_anchor(row[0],row[1],_position(row[2]))
	_anchor("vista","viewpoint",Ring.ORIGIN+Ring.EYE,{"look_at":Ring.ORIGIN+Ring.AIM})

func _build_hazards() -> void:
	for i in 2:
		var q: Vector2 = VENTS[i]
		var p := Ring.at(q)
		var id := PREFIX+("hazard_steam_forewarning" if i==0 else "hazard_kiln_fireline")
		var warn := 2.5 if i==0 else 1.7
		_hazards.append({"id":id,"position":p+Ring.ORIGIN,"radius_m":4.0,"warning_radius_m":12.0,
			"stage":"approach" if i==0 else "challenge","stages":["warning","active","cooling"],
			"trigger":AABB(Ring.ORIGIN+p-Vector3(4,1,4),Vector3(8,5,8)),
			"warning_seconds":warn,"active_seconds":1.2,"cycle_seconds":7.0,"avoid_gap_m":12 if i==0 else 8,
			"cover_id":PREFIX+"cover_slab_0"+str(i+1),"recovery_id":PREFIX+("rest_cooling" if i==0 else "rest_kiln"),
			"rescue":_position(RESCUE[i]),"recovery":_position(RECOVERY[i])})
		var cue := Clay.new()
		var plume := Clay.new()
		for j in 18:
			var a := Vector2.from_angle(j*TAU/18)
			var b := a.rotated(0.21)
			cue.quad(Ring.at(q+a*4,0.18),Ring.at(q+b*4,0.18),Ring.at(q+b*4.31,0.18),
				Ring.at(q+a*4.31,0.18),Color.WHITE,Color("#ffe5c0"))
		for s in [-1,1]:
			_art.lamp(Ring.at(q+Vector2(s*10,3.1)),true)
			_art.lamp(Ring.at(q+Vector2(0,s*3.3)),true)
			for j in 3:
				var v := Vector3(s*2.48,0,j-1)
				plume.turn(v,PackedVector2Array([Vector2(0.12,0),Vector2(0.39,1.3),
					Vector2(0.23,2.5), Vector2(0,3.9)]),Color("#daffed") if i==0 else Workshop.HONEY,
					7,{},Vector3(0.1*sin(j),0,0.06))
		var mat := _material(0.53)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Workshop.HONEY
		var vapor := _material(1)
		vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		vapor.albedo_color = Color(1,1,1,0.45)
		var jet := plume.surface(_local,"Jet"+str(i),vapor)
		jet.position = p
		_cues.append({"mat":mat,"ring":cue.surface(_local,"Warning"+str(i),mat),"plume":jet})

func _phase(h: Dictionary,seconds: float) -> String:
	var t := fposmod(seconds,h.cycle_seconds)
	if t<h.warning_seconds: return "warning"
	return "active" if t<h.warning_seconds+h.active_seconds else "cooling"

func hazard_at(p: Vector3, seconds := -1.0) -> Dictionary:
	for h in _hazards:
		var d: Vector3 = p-h.position
		var r := Vector2(d.x,d.z).length()
		if r>h.warning_radius_m or d.y< -2 or d.y>5: continue
		var stage := _phase(h,_clock if seconds<0 else seconds)
		return {"id":h.id,"stage":stage,"hot":stage=="active" and r<=h.radius_m,
			"rescue":h.rescue,"recovery":h.recovery}
	return {}

func recovery_for(p: Vector3) -> Vector3:
	var best := _position(Ring.INN)
	for q in RECOVERY+[Ring.DECK,Vector2(112,-38)]:
		var candidate := _position(q)
		if p.distance_squared_to(candidate)<p.distance_squared_to(best): best = candidate
	return best

func _build_smoke() -> void:
	# 四支烟柱共享一个透明面批次。根部藏进烟道，深褐芯和冷灰边缘错开消散。
	var trails := Clay.new()
	var pivot := Vector3.UP*44
	for i in _art.stacks.size():
		var base: Vector3 = _art.stacks[i]-pivot-Vector3.UP*0.32
		for layer in 2:
			var side := Vector3.RIGHT.rotated(Vector3.UP,0.42+layer*1.48)
			var prev := base
			var half_width := side*0.54
			var color := Color("#664c4a",0.36)
			for k in range(1,13):
				var u := k/12.0
				var curl := i*0.91+u*10.0+layer*0.73
				var height := (11.8+2.2*(i%2)-layer*2.1)*u
				var point := base+Vector3(6.2*u*u+1.52*u*sin(curl),height,
					1.3*u*cos(curl*0.76)-u*u*2.0)
				var radius := 0.52+u*(2.32+0.88*sin(curl*1.3))
				var edge := side*radius
				var tint := Color("#6b514a").lerp(Color("#a9bec3"),smoothstep(0,0.68,u))
				tint.a = (1.0-u)*(0.32+0.08*sin(curl*1.3))
				for s in [-1,1]:
					trails.quad(prev,prev+s*half_width,point+s*edge,point,color,tint)
					trails.colors[-3] = Color(color,0)
					trails.colors[-2] = Color(tint,0)
					trails.colors[-1] = tint
				prev = point
				half_width = edge
				color = tint
	# 近窑淡色热气随同一股风偏转，合并在烟迹批次内。
	for p in _art.mouths:
		for s in [-1,1]:
			var start: Vector3 = p-pivot+Vector3(0.47*s,1.03,0.51)
			for k in 9:
				var a := start+Vector3(sin(k*1.23+s)*0.12,k*0.23,0)
				var b := start+Vector3(sin((k+1)*1.23+s)*0.12,(k+1)*0.23,0)
				var w := Vector3.RIGHT*(0.11-k*0.009)
				trails.quad(a,a+w,b+w,b,Color(1,0.74,0.48,0.095-k*0.011))
				trails.colors[-2] = Color(1,0.74,0.48,0)
				trails.colors[-3] = Color(1,0.74,0.48,0)
	var mat := _material(1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke = trails.surface(_local,"KilnSmoke",mat)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.position = pivot
	_smoke.extra_cull_margin = 1.0

func _build_effects() -> void:
	var spark := Clay.new()
	spark.tri(Vector3(-0.038,0,0),Vector3(0.038,0,0),Vector3(0,0.19,0),Color("#ffd185"))
	spark.tri(Vector3(0,0,-0.038),Vector3(0,0,0.038),Vector3(0,0.19,0),Color("#ffa398"))
	var seed_mesh := spark.surface(_local,"SparkShape",_flame)
	_build_smoke()
	for i in _art.mouths.size():
		var tongues := Clay.new()
		var p: Vector3 = _art.mouths[i]
		for j in 6:
			var h: float = [0.52,0.87,1.33,0.74,1.02,0.42][j]
			_art.tongue(tongues,Vector3((j-2.5)*0.32,0,0.046+j*0.018),h,0.202,
				0.094*sin(j*2.7+i),Color("#ffc45c"),Color("#ed662a"))
		var heart := tongues.surface(_local,"FlameHearts"+str(i),_flame)
		heart.position = p
		heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_heat.append(heart)
		var light := OmniLight3D.new()
		light.position = p+Vector3(0,0.84,0.74)
		light.light_color = Color("#ff8442")
		light.omni_range = 5.6
		light.light_specular = 0.14
		_local.add_child(light)
		_lights.append(light)
		var burst := CPUParticles3D.new()
		burst.mesh = seed_mesh.mesh
		burst.position = p+Vector3(0,0.64,0.38)
		burst.amount = 6
		burst.lifetime = 0.32+0.035*i
		burst.one_shot = true
		burst.emitting = false
		burst.explosiveness = 0.87
		burst.direction = Vector3(0,1,0.31)
		burst.initial_velocity_min = 2.1
		burst.initial_velocity_max = 4.7
		burst.gravity = Vector3(0.34,-2.4,0.32)
		_local.add_child(burst)
		_embers.append(burst)
	seed_mesh.free()

func _process(delta: float) -> void:
	var t := fposmod(_clock,7.0)
	_clock += delta
	if _tier>0:
		_smoke.basis = Basis(Vector3.RIGHT,Vector3(0.016*sin(_clock*0.72),1,0.009*cos(_clock*0.57)),Vector3.BACK)
	if _tier==2:
		_rice_steam.basis = Basis(Vector3.RIGHT,
			Vector3(0.084*sin(_clock*1.78),1.0+0.086*cos(_clock*2.12),0.075*cos(_clock*1.54)),Vector3.BACK)
		if t<1.7 and t+delta>=1.7:
			for burst in _embers: burst.restart()
		for i in _heat.size():
			var u := _clock*(1.0+i*0.067)+i*2.19
			var lean := 0.036*sin(u*3.73)+0.018*cos(u*9.2)
			var rise := 0.98+0.039*sin(u*6.75)+0.017*cos(u*12.8)
			_heat[i].basis = Basis(Vector3.RIGHT,Vector3(lean,rise,0),Vector3.BACK)
	for i in _cues.size():
		var phase := _phase(_hazards[i],_clock)
		var cue: Dictionary = _cues[i]
		cue.mat.albedo_color = Color("#ff5332") if phase=="active" else (Workshop.HONEY if phase=="warning" else Color("#749b97"))
		if _tier>0:
			cue.plume.scale.y = (1.0 if phase=="active" else 0.36 if phase=="warning" else 0.065) + 0.045*sin(_clock*5)
