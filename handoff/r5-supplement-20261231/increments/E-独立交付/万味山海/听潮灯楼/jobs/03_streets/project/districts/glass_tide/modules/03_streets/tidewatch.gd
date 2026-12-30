extends Node3D
## 单一的灯向与天气来源，供镜片、空气散射和海面高光共用。
const Tower=preload("beacon_house.gd")
const Kit=preload("joinery.gd")
const LIGHT:=Tower.CENTER+Vector3.UP*Tower.LENS_Y
const ROTATION_SECONDS:=18.0
const LENS=preload("glass_lens.gdshader")
const BEAM=preload("sea_beam.gdshader")
const HALO=preload("lens_halo.gdshader")
var lens:=ShaderMaterial.new()
var beam:=ShaderMaterial.new()
var halo:=ShaderMaterial.new()
var shaft:MeshInstance3D
var glow:MeshInstance3D
var lamp:OmniLight3D
var elapsed:=0.
var strength:=0.
var close:=true
var low:=false
var shore:Node3D
var ocean:Node3D
var skiff:Node3D
var bearing:=Vector2.UP
var steps:Array[Dictionary]=[]

func build(street:Node3D,terrain:Node3D,sea:Node3D)->void:
	ocean=sea
	lens.shader=LENS
	beam.shader=BEAM
	halo.shader=HALO
	var house:=Tower.new()
	house.build(self,street._finish,lens,terrain)
	steps=house.steps
	_optics()
	if ocean: ocean._material.set_shader_parameter("watch_origin",LIGHT)
	shore=preload("tideland.gd").new()
	shore.name="岬湾与芦汀"
	add_child(shore)
	shore.build(street,terrain)
	skiff=preload("net_boat.gd").new()
	skiff.name="网寮篷船"
	add_child(skiff)
	skiff.build(street,terrain)
	_rotate_light()

func _optics()->void:
	var volume:=Kit.new()
	for i in 32:
		var a:=Vector3(0.,cos(TAU*i/32.),sin(TAU*i/32.))
		var b:=Vector3(0.,cos(TAU*(i+1)/32.),sin(TAU*(i+1)/32.))
		volume.quad(a*1.1,b*1.1,Vector3.RIGHT*118.+b*12.,Vector3.RIGHT*118.+a*12.,Color.WHITE)
	shaft=volume.bake(self,"海雾灯束",beam)
	shaft.position=LIGHT
	shaft.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow=MeshInstance3D.new()
	glow.name="镜面散光"
	var quad:=QuadMesh.new();quad.size=Vector2.ONE*17.
	glow.mesh=quad;glow.material_override=halo;glow.position=LIGHT
	glow.extra_cull_margin=10.
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	lamp=OmniLight3D.new();lamp.name="灯室内照";lamp.position=LIGHT
	lamp.light_color=Color("#ffba61");lamp.omni_range=8.2;lamp.shadow_enabled=false
	add_child(lamp)

func weather(night:float,rain:bool)->void:
	strength=1. if night>.72 else .83 if rain else .95 if night>0. and night<.18 else .61 if night>.26 else .024
	lens.set_shader_parameter("power",strength)
	beam.set_shader_parameter("power",strength*(1.40 if night<.2 or rain else 1.))
	halo.set_shader_parameter("power",strength)
	lamp.light_energy=2.2*strength
	if ocean: ocean._material.set_shader_parameter("watch_power",strength)
	if skiff: skiff.lamp.light_energy=night*1.93
	if shore: shore.weather(night,rain)
	_vis()

func detail(economy:bool,focus:Vector3)->void:
	low=economy
	close=focus.distance_squared_to(Tower.CENTER)<540.*540.
	if shore: shore.detail(economy)
	if skiff:
		skiff.visible=focus.distance_squared_to(skiff.position)<358.*358.
		skiff.lamp.visible=not low
	_vis()

func _vis()->void:
	shaft.visible=close and strength>.05 and not low
	glow.visible=close and strength>.05
	lamp.visible=close and not low and strength>.05
	set_process(close)

func _process(dt:float)->void:
	elapsed=fposmod(elapsed+dt,ROTATION_SECONDS)
	_rotate_light()
	if skiff and skiff.visible: skiff.float_on_sea(ocean)

func _rotate_light()->void:
	var a:=2.64+TAU*elapsed/ROTATION_SECONDS
	bearing=Vector2(cos(a),sin(a))
	shaft.rotation=Vector3(0.,-a,-.064)
	lens.set_shader_parameter("direction",bearing)
	halo.set_shader_parameter("direction",bearing)
	if ocean: ocean._material.set_shader_parameter("watch_direction",bearing)

func blocked(p:Vector3)->bool:
	if p.x> -68. or p.x< -385. or p.z< -97. or p.z>193.:return false
	var q:=Vector2(p.x-Tower.CENTER.x,p.z-Tower.CENTER.z)
	var axis:=q.rotated(-PI/8.).abs()
	var extent:=maxf(maxf(axis.x,axis.y),(axis.x+axis.y)*.70710678)
	if extent<7.72 and p.y<31.:return true
	var step:=q.rotated(PI*3./8.)
	if step.x>6.1 and step.x<10.25 and absf(step.y)<1.98 and p.y<4.11:return true
	if skiff and skiff.contains(p):return true
	return shore!=null and shore.blocked(p)
