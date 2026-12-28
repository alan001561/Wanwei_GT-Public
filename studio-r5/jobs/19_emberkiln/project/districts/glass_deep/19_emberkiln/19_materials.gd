extends RefCounted

const FIREGLAZE = preload("19_surface.gdshader")
enum {SLATE, BASALT, CEDAR, BRONZE, SILK, BISQUE, TILE, JADE, RED, PAPER, WELL, FISSURE, BROTH, FLAME, ASH, LEAF, FIBRE}
const RECIPES := [
	["deep_slate_01",0.73,0.025,0.0],["19_玄柱",0.86,0.01,0.0],
	["19_烟杉",0.69,0.0,0.0],["19_斑铜",0.37,0.71,0.0],
	["19_麻布",0.94,0.0,0.0],["19_素胎",0.83,0.0,0.0],
	["19_乌瓦",0.23,0.085,0.0],["19_松石釉",0.16,0.036,0.0],
	["19_柿红釉",0.32,0.012,0.0],["19_灯绡",0.67,0.0,0.95],
	["19_井涟",0.125,0.17,0.035],["19_地脉",0.54,0.0,1.14],
	["19_杏羹",0.22,0.0,0.078],["19_明焰",0.62,0.0,1.3],["19_灰",0.91,0.0,0.0],
	["19_泉边凤尾",0.51,0.0,0.025],["19_草绳",0.88,0.0,0.0],
]
var table: Array[ShaderMaterial] = []

func _init() -> void:
	for i in range(RECIPES.size()):
		var v: Array = RECIPES[i]
		var m := ShaderMaterial.new()
		m.shader = FIREGLAZE
		m.resource_name = v[0]
		m.set_shader_parameter("recipe", i)
		m.set_shader_parameter("roughness", v[1])
		m.set_shader_parameter("metal", v[2])
		m.set_shader_parameter("shine", v[3])
		table.append(m)

func lighting(night: float, simple: bool) -> void:
	for m in table:
		m.set_shader_parameter("dusk", night)
		m.set_shader_parameter("simple", simple)

func heat(value: float) -> void:
	table[FLAME].set_shader_parameter("warmth", value)
