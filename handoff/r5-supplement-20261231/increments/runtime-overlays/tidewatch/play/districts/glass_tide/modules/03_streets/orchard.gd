extends Node3D
## 盐风林带。按街廓让路、按高度分树种；一小片林地只提交一批同类网格。
const ShoreProfile=preload("../02_harbor/terrain_profile.gd")
const LIB := "res://districts/glass_tide/modules/03_streets/wharf/"
const STORE := ["Canopy","Copse","Pine","Fir","Shrub","Sunray","Treasure","Sorrel","Tuft"]
const Market := preload("festival/landmark.gd")
var stock := {}
var plants := {}
var rooms := []
var streets: Node3D
var terrain: Node3D
var rng := RandomNumberGenerator.new()
var trunks := {}
var zones := {}
var low := false

func build(host: Node3D,ground: Node3D) -> void:
	streets=host
	terrain=ground
	terrain._terrain_material.set_shader_parameter("quay_stone",preload("surfaces/seaworn_stone_tiles/Diffuse.jpg"))
	terrain._terrain_material.set_shader_parameter("turf_rock",preload("surfaces/rock_pitted_mossy/Diffuse.jpg"))
	terrain._terrain_material.set_shader_parameter("dressed",true)
	_models()
	for spec in host._read("buildings").buildings:
		var axis := Vector2.RIGHT.rotated(-spec.yaw)
		var depth: Vector2 = Vector2.UP.rotated(-spec.yaw)*spec.depth
		var c := Vector2(spec.position[0],spec.position[1])+depth*.5
		var radius: Vector2 = (axis.abs()*spec.width+depth.abs())*.5
		rooms.append(Rect2(c-radius,radius*2).grow(1.1))
	rng.seed=170915
	for i in 540:
		_tree(Vector2(rng.randf_range(-128,280),rng.randf_range(-182,160)),false)
	for i in 75:
		_tree(Vector2(rng.randf_range(-108,26),rng.randf_range(9,120)),false)
	for i in 72:
		var p := Vector2(rng.randf_range(-392,622),rng.randf_range(-464,440))
		if Rect2(-126,-181,407,340).has_point(p):
			continue
		for j in rng.randi_range(4,10):
			_tree(p+Vector2(rng.randfn(0,12),rng.randfn(0,15)),true)
	for i in 640:
		_patch(Vector2(rng.randf_range(-107,126),rng.randf_range(-46,143)))
	for i in 98:
		var verge := Vector2(-65,64).lerp(Vector2(-16,45),rng.randf())
		verge += Vector2(.362,.932)*(1 if i%2 else -1)*rng.randf_range(5.2,9.55)
		if i%7==0:
			_tree(verge,false)
		else:
			_patch(verge)
	_salt_scrub()
	for bed: Vector2i in plants:
		for label: String in plants[bed]:
			_batch(bed,label,plants[bed][label])
	plants.clear()
	rooms.clear()
	streets=null
	terrain=null

func _salt_scrub() -> void:
	# Low windbreaks on the two arms of the bay. Never occupy the channel or paths.
	# Independent sampling leaves existing trees and gameplay collisions unchanged.
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 90331
	for bank: float in [-1.,1.]:
		for group in 11:
			var x := -133. - group*18. + scatter.randf_range(-6.,6.)
			var edge := 64. + bank * (74.*sqrt(maxf(.0,1.-pow((x+277.)/215.,2.)))+7.)
			for idx in scatter.randi_range(4,7):
				var pt := Vector3(x+scatter.randf_range(-9.,9.),0,edge+scatter.randf_range(-8.,11.))
				pt.y=terrain.floor_height(pt)
				if not is_finite(pt.y) or pt.y<1.36 or not _clear(Vector2(pt.x,pt.z),1.25):
					continue
				var height := scatter.randf_range(2.1,5.3)
				_plant("SaltScrub",pt-Vector3.UP*.09,height,scatter.randf()*TAU)

func _tuft_material(atlas: Texture2D) -> ShaderMaterial:
	# The grass atlas has a black matte and no alpha. Clip the matte before
	# lighting, use the leaf value for coverage, and lift the backlit side.
	var code := Shader.new()
	code.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
varying float tips;
void vertex() {
	tips = smoothstep(.0,.085,VERTEX.y);
	vec2 root = MODEL_MATRIX[3].xz;
	VERTEX.x += .005*tips*tips*sin(TIME*1.7+dot(root,vec2(.83,1.3)));
}
void fragment() {
	vec3 leaf = texture(leaves,UV).rgb;
	float v = max(leaf.g,leaf.r);
	if (v < .041) { discard; }
	vec3 green = mix(vec3(.08,.125,.037),vec3(.29,.37,.115),smoothstep(.047,.48,v));
	ALBEDO = mix(green,leaf,.38)*(.61+.39*tips);
	ROUGHNESS = .86;
	vec3 up = mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	NORMAL = normalize(mix(NORMAL,up,.65));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = code
	mat.set_shader_parameter("leaves",atlas)
	return mat

func _models() -> void:
	for label in STORE:
		var asset: PackedScene = load(LIB+label+".glb")
		var root := asset.instantiate()
		var grass: ShaderMaterial
		for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			var mesh: Mesh = part.mesh.duplicate() if label=="Tuft" else part.mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as StandardMaterial3D
				if mat:
					if label=="Tuft" and mat.albedo_texture:
						if not grass:
							grass = _tuft_material(mat.albedo_texture)
						mesh.surface_set_material(i,grass)
						continue
					if mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA:
						mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						mat.alpha_scissor_threshold=.36
					mat.roughness=maxf(.7,mat.roughness)
					mat.metallic=0.0
			stock[String(part.name)]=mesh
		root.free()

func _clear(p: Vector2,r: float) -> bool:
	if p.x < -76 and absf(p.y-64)<32:
		return false
	if Rect2(-60,51,42,24).grow(r+4).has_point(p):
		# 桥面、灯杆和摊架共用地标的米制占地；留出成年树冠和伞沿。
		var margin:=r*(1.9 if r>1.0 else 1.0)
		for i in range(1,Market.SECTIONS.size()):
			var a:Vector4=Market.SECTIONS[i-1]
			var b:Vector4=Market.SECTIONS[i]
			var nearest:=Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z))
			if p.distance_to(nearest)<maxf(a.w,b.w)+margin+.78:
				return false
		for tower:Vector3 in Market.TOWERS:
			if p.distance_to(Vector2(tower.x,tower.z))<3.3+margin:
				return false
		for stand:Vector3 in Market.STOVES:
			if p.distance_to(Vector2(stand.x,stand.z))<2.8+margin:
				return false
	if Rect2(-27,39,14,11).grow(r).has_point(p) or p.distance_to(Vector2(-66,64))<6+r:
		return false
	if p.x>320 or p.y>165 or p.y< -290:
		return absf(p.x+p.y)>34
	for box: Rect2 in rooms:
		if box.grow(r).has_point(p):
			return false
	for seg in streets._street_segments:
		var a := Vector2(seg.a.x,seg.a.z)
		var b := Vector2(seg.b.x,seg.b.z)
		if not Rect2(a,Vector2.ZERO).expand(b).grow(seg.width*.5+r).has_point(p):
			continue
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<seg.width*.5+r:
			return false
	return true

func _plant(label: String,pos: Vector3,k: float,angle: float) -> void:
	var bed := Vector2i(floori(pos.x/80),floori(pos.z/80))
	if not plants.has(bed):
		plants[bed]={}
	if not plants[bed].has(label):
		plants[bed][label]=[]
	plants[bed][label].append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*k),pos))

func _tree(center: Vector2,outside: bool) -> void:
	var size := rng.randf_range(1.75,3.05) if outside else rng.randf_range(1.08,1.87)
	var p := Vector3(center.x,0,center.y)
	p.y=terrain.floor_height(p)
	if p.y<1.65 or not _clear(center,size*1.6):
		return
	var cell := Vector2i(floori(p.x/4),floori(p.z/4))
	if trunks.has(cell):
		return
	trunks[cell]=p
	var angle := rng.randf()*TAU
	var point := p-Vector3.UP*(.16 if not outside else .47)
	if p.y>30 or rng.randf()<.2:
		_plant("Fir0" if rng.randf()<.56 else "Pine0",point,size*4.8,angle)
	else:
		if not outside:
			_plant("Copse0",point,size,angle)
			_plant("Canopy0",point,size,angle)
		else:
			_plant("Distant",point,size,angle)

func _patch(center: Vector2) -> void:
	if not _clear(center,.7):
		return
	var p := Vector3(center.x,0,center.y)
	p.y=terrain.floor_height(p)
	if p.y<1.62:
		return
	var species := ["Shrub","Shrub","Sunray","Treasure","Sorrel"][rng.randi_range(0,4)] as String
	for i in 16:
		var offset := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*sqrt(rng.randf())*1.32
		var q := p+offset
		if not _clear(Vector2(q.x,q.z),.76 if i<4 else .28):
			continue
		q.y=terrain.floor_height(q)
		if absf(q.y-p.y)>.68:
			continue
		var tag := species if i<4 else "Tuft"
		var scale_m: float = {"Shrub":1.84,"Sorrel":3.1,"Tuft":2.8,"Treasure":1.1,"Sunray":.91}[tag]
		_plant(tag+str(i%2),q-Vector3.UP*.024,scale_m*rng.randf_range(.65,1.6),rng.randf()*TAU)

func _batch(bed: Vector2i,label: String,items: Array) -> void:
	# Cull after scatter so plants on unrelated streets keep their old seed and transform.
	var tree:=label in ["Copse0","Canopy0","Distant","Pine0","Fir0"]
	var kept:=[]
	for pose:Transform3D in items:
		var p:=Vector2(pose.origin.x,pose.origin.z)
		if p.x>=-152. and p.x<=788. and p.y>=-786. and p.y<=157. and ShoreProfile.surface(p).z<(.91 if tree else .5):
			if tree:trunks.erase(Vector2i(floori(p.x/4),floori(p.y/4)))
			continue
		kept.append(pose)
	if kept.is_empty():return
	items=kept
	var mm := MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=stock[{"Distant":"Copse0","SaltScrub":"Shrub0"}.get(label,label)]
	mm.instance_count=items.size()
	for i in items.size():
		mm.set_instance_transform(i,items[i])
	var draw := MultiMeshInstance3D.new()
	draw.name = "%s_%d_%d"%[label,bed.x,bed.y]
	draw.multimesh=mm
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var max_range := 135.0
	if label=="Canopy0":
		max_range=88.0
	elif label=="Copse0":
		draw.visibility_range_begin=88.0
		max_range=615.0
	elif label in ["Distant","Pine0","Fir0"]:
		max_range=760.0
	elif label=="SaltScrub":
		max_range=323.
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.visibility_range_end=max_range
	draw.visibility_range_end_margin=4.0 if max_range>100 else 0.0
	add_child(draw)
	zones[draw]=label

func set_low_detail(value: bool) -> void:
	low=value
	for draw in zones:
		var label: String=zones[draw]
		draw.visible = not low or label in ["Distant","Copse0","Fir0","Pine0","Shrub0"]
		if label=="Copse0":
			draw.visibility_range_begin=0 if low else 88

func blocked(p: Vector3) -> bool:
	var cell := Vector2i(floori(p.x/4),floori(p.z/4))
	for z in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			var q: Vector3=trunks.get(Vector2i(x,z),Vector3.INF)
			if absf(p.y-q.y)<2.5 and Vector2(p.x-q.x,p.z-q.z).length_squared()<.34:
				return true
	return false
