extends RefCounted

const Mineral = preload("16_matter.gdshader")
const Water = preload("16_flow.gdshader")
const Light = preload("16_light.gdshader")
const Blade = preload("16_leaf.gdshader")
# 基色、高光色、工艺、粗糙度、金属度、自发光。颜色以 sRGB 输入。
const FINISH := {
	"deep_slate_01": ["455464","81948b",3,.84],
	"slate": ["44545a","a1a797",3,.79],
	"stratum": ["344957","79928c",0,.94],
	"canopy": ["29394a","638081",0,.97],
	"schist": ["354b59","758d8c",0,.88],
	"spar": ["64969d","a8dbd0",6,.32,.09,.469],
	"ore": ["44373b","a9755a",0,.85],
	"redpath": ["805a45","d6a36b",2,.8],
	"earth": ["744d34","ba8151",0,.92],
	"coping": ["665747","bc9974",2,.81],
	"masonry": ["665043","aa907b",2,.82],
	"bank": ["844f32","ca8556",2,.92],
	"bund": ["98724f","d6b67a",0,.85],
	"riverbed": ["4c5e60","849381",3,.52],
	"shingle": ["66716d","c1c6a6",0,.46],
	"mud": ["9f704b","453c34",5,.88],
	"moss": ["345637","839741",4,.87],
	"bamboo": ["788244","c6b35f",1,.58],
	"sapwood": ["cba465","ffe2a3",1,.59],
	"cut": ["c6a366","f5dfa2",1,.72],
	"wood": ["593f2f","a57550",1,.7],
	"redwood": ["763f2c","b96339",1,.61],
	"binding": ["644a2c","a78448",4,.9],
	"bridgewood": ["805734","c59c57",1,.78],
	"rope": ["a57540","eed896",4,.81],
	"redsilk": ["a9361c","e46d36",4,.78],
	"indigo": ["234554","4b7678",4,.52],
	"linen": ["edd99d","fff1d4",4,.91],
	"stitch": ["ecc473","fff2bf",4,.78],
	"rush": ["997040","efc575",4,.79],
	"straw": ["be8b45","f0c272",4,.87],
	"thatch": ["946336","d4a965",4,.93],
	"screen": ["433833","8d7056",4,.9],
	"gold": ["e7a53a","ffe198",4,.56,.06,.13],
	"brass": ["c78c40","e9c080",6,.332,.75,.148],
	"iron": ["404548","777965",6,.341,.83],
	"china": ["9ecbc4","fbf4d7",6,.234],
	"clay": ["782f22","ca7952",6,.453],
	"rice": ["f6e4be","fffbe9",6,.389,0,.224],
	"plaster": ["b49b78","ebd9b4",0,.951],
	"lacquer": ["692817","c6502d",1,.31],
	"paper": ["fc9741","ffe69c",7,.69,0,1.88],
	"ember": ["ff631d","ffd462",9,.83,0,2.31],
	"soot": ["221a1b","573429",0,.937],
	"roof": ["234454","496a6c",8,.54],
	"roofblue": ["225068","56918e",8,.5],
	"ridge": ["3e5b60","889384",6,.413],
	"skycap": ["a3cbd0","fff7d9",7,.67,0,1.58]
}
const LIQUIDS := {
	"water":["43898b","c0f4d5",0],"flood":["638672","caeac3",1],
	"running":["459da8","e1fff6",2],"drop":["7cc8cc","ecfff9",3],
	"mist":["fcf1c5","fbf7da",4],"deepwater":["163e51","649790",5]
}
const FOLIAGE := {
	"leaf":["68a244","c9ae4d",0],"stem":["99ac46","d7993d",1],
	"kernel":["acc64e","ffc252",1],"flower":["f4b96d","fff0a2",1],
	"reed":["487e48","8caf68",0]
}
var cache := {}
var night := 0.0
var low := false

func material(key: String, owner := "") -> ShaderMaterial:
	var id := key+"#"+owner
	if cache.has(id):
		return cache[id]
	var mat := ShaderMaterial.new()
	mat.resource_name = "16_" + id
	var spec: Array
	if FINISH.has(key):
		mat.shader = Mineral
		spec = FINISH[key]
		mat.set_shader_parameter("craft",spec[2])
		mat.set_shader_parameter("dry_roughness",spec[3])
		if spec.size()>4:
			mat.set_shader_parameter("metal",spec[4])
		if spec.size()>5:
			mat.set_shader_parameter("warmth",spec[5])
	elif LIQUIDS.has(key):
		spec = LIQUIDS[key]
		mat.shader = Water
		mat.set_shader_parameter("kind",spec[2])
		mat.render_priority = 2 if key=="mist" else 0
	elif FOLIAGE.has(key):
		spec = FOLIAGE[key]
		mat.shader = Blade
		mat.set_shader_parameter("kind",spec[2])
	elif key == "light" or key == "light_fine":
		mat.shader = Light
		mat.set_shader_parameter("fine",key=="light_fine")
		mat.render_priority = 1
	else:
		push_error("第 16 组未登记材质 "+key)
		return null
	if not spec.is_empty():
		mat.set_shader_parameter("pigment",Color(spec[0]))
		mat.set_shader_parameter("vein",Color(spec[1]))
		mat.set_shader_parameter("simple",low)
	mat.set_shader_parameter("night",night)
	cache[id] = mat
	return mat

func apply_to(node: MeshInstance3D, desc: Dictionary) -> void:
	for i in node.mesh.get_surface_count():
		var tag: String = node.mesh.surface_get_name(i).get_slice("@",0)
		var unique := tag in ["mud","flood","running"]
		node.set_surface_override_material(i,material(tag,desc.name if unique else ""))

func plot_mesh(mesh: ArrayMesh, id: String) -> ArrayMesh:
	var clone := mesh.duplicate() as ArrayMesh
	for i in clone.get_surface_count():
		var tag := clone.surface_get_name(i)
		clone.surface_set_material(i,material(tag,id if FOLIAGE.has(tag) else ""))
	return clone

func set_night(value: float) -> void:
	night = clampf(value,0,1)
	for mat in cache.values():
		mat.set_shader_parameter("night",night)

func set_low_detail(value: bool) -> void:
	low = value
	for mat in cache.values():
		if mat.shader != Light:
			mat.set_shader_parameter("simple",value)
