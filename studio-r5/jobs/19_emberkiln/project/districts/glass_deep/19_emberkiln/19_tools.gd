extends RefCounted

const P = preload("19_plan.gd")
const M = preload("19_materials.gd")
const B = preload("19_mesh.gd")
const J = preload("19_joinery.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WET := Color("427474")
const WINE := Color("842f25")
const HONEY := Color("d9a254")
const GRAIN := Color("d4b08a")
const TILE := Color("354659")
var bank: RefCounted
var joinery: RefCounted
var pottery: RefCounted
var fine: Array[Node3D] = []
var benches: Array[Node3D] = []
var wheel: MeshInstance3D
var player: AnimationPlayer
var tree: AnimationTree
var dip_liquid: Array[MeshInstance3D] = []
var table_spots: Array[Vector3] = []
var old_tile: MeshInstance3D
var new_seam: MeshInstance3D
var glint: MeshInstance3D
var wet_patches: MeshInstance3D

func _init(root: Node3D, materials: RefCounted, carpenter: RefCounted, bowls: RefCounted) -> void:
	bank = materials
	joinery = carpenter
	pottery = bowls
	for i in range(P.WORK.size()):
		var room: Node3D = joinery.building(root,i)
		benches.append(room)
		var kit := B.new(bank)
		var small := B.new(bank)
		match i:
			0: _clay(kit,small,room)
			1: _turn(kit,small,room)
			2: _glaze(kit,small,room)
			3: _stoke(kit,small,room)
			4: _rest(kit,small,room)
			5: _cook(kit,small,room)
			6: _eat(kit,small,room)
		kit.mount(room,"营生",Vector3.ZERO,110)
		fine.append(small.mount(room,"手迹",Vector3.ZERO,31))

static func jar(m: RefCounted, p: Vector3, scale: float, pigment: Color, k: int, wide := false) -> void:
	var save: Transform3D = m.xf
	m.xf = save*Transform3D(Basis.IDENTITY,p)
	var profile := [[0,0],[0.176,0],[0.18,0.036],[0.274,0.165],[0.296,0.31],[0.257,0.412],
		[0.149,0.478],[0.151,0.53],[0.171,0.538],[0.175,0.555],[0.135,0.559],
		[0.131,0.48],[0.23,0.396],[0.24,0.2],[0.15,0.06],[0,0.06]]
	if wide:
		profile = [[0,0],[0.166,0],[0.184,0.023],[0.27,0.143],[0.31,0.285],[0.32,0.29],
			[0.32,0.311],[0.298,0.315],[0.283,0.287],[0.249,0.145],[0.15,0.04],[0,0.041]]
	for a in profile:
		a[0] *= scale
		a[1] *= scale
	m.spin(k,pigment,Vector3.ZERO,profile,24,0,0.0,pigment.lightened(0.11))
	if not wide:
		m.band(M.BRONZE,J.GOLD,Y*0.417*scale,0.255*scale,0.009*scale,24)
	m.xf = save

static func _scoop(m: RefCounted, p: Vector3, heading: Vector3) -> void:
	m.rod(M.CEDAR,J.LIGHT_WOOD,p,p+heading,0.014,0.021)
	m.spin(M.BRONZE,J.GOLD,p,[[0,0],[0.034,0.004],[0.052,0.022],[0.056,0.041],[0.051,0.041],[0.032,0.008],[0,0.006]],16)

static func _old_shingle(m: RefCounted, p: Vector3, tint: Color, length: float) -> void:
	for i in range(8):
		var a := -0.9+i*0.225
		var b := a+0.225
		var s := p+Vector3(sin(a)*0.127,(cos(a)-0.621)*0.127,0)
		var t := p+Vector3(sin(b)*0.127,(cos(b)-0.621)*0.127,0)
		m.quad(M.TILE,tint,s,s+Z*length,t+Z*length,t)
		m.quad(M.BISQUE,J.BRICK,s-Y*0.012,t-Y*0.012,t+Z*length-Y*0.012,s+Z*length-Y*0.012)
		m.quad(M.TILE,tint,s,t,t-Y*0.012,s-Y*0.012)
		m.quad(M.TILE,tint,s+Z*length,t+Z*length,t+Z*length-Y*0.012,s+Z*length-Y*0.012)

func _clay(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3.ZERO,2.48,1.0,0.72,true)
	jar(m,Vector3(-0.49,0.72,0),1.28,Color("815039"),M.BISQUE,true)
	m.spin(M.WELL,Color("83877b"),Vector3(-0.49,1.031,0),[[0.351,0.006],[0.347,0],[0,0]],32)
	for j in range(5):
		var p := Vector3(0.25+(j%3)*0.29,0.72+0.056*(j/3),-0.135+0.31*(j/3))
		m.spin(M.BISQUE,Color("ae6949").lightened(j*0.013),p,[[0,0],[0.125,0],[0.136,0.071],[0.092,0.133],[0.03,0.16],[0,0.143]],11,4,0.108)
		for k in range(3):
			d.band(M.BISQUE,Color("844132"),p+Y*(0.03+k*0.017),0.135,0.0018,12)
	_scoop(d,Vector3(-0.49,1.035,0.141),Vector3(-0.38,0.194,0.17))
	jar(m,Vector3(-1.79,0,-0.92),1.65,Color("a05541"),M.BISQUE)
	joinery._block(r.transform,Vector3(-1.79,0.46,-0.92),Vector3(0.78,0.9,0.78),"土瓮")
	var drips := B.new(bank)
	for i in range(7):
		var p := Vector3(sin(i*3.71)*0.33,0.002,0.64+i*0.178)
		var rad := 0.081-0.0056*i
		drips.spin(M.WELL,Color("575156"),p,[[0,0],[rad,0.001]],14,3,0.16)
	wet_patches = drips.mount(r,"泥点",Vector3.ZERO,18)

func _turn(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	var center := Vector3(0,0.795,0.14)
	for j in range(3):
		var dir := Vector3(cos(TAU*j/3),0,sin(TAU*j/3))
		var foot := dir*0.44+Z*0.14
		m.beam(M.CEDAR,J.WOOD,foot,center+dir*0.21-Y*0.13,0.115,0.121)
	m.spin(M.CEDAR,J.LIGHT_WOOD,Z*0.14,[[0,0.1],[0.48,0.1],[0.5,0.15],[0.48,0.19],[0,0.19]],36)
	m.rod(M.BRONZE,J.GOLD,Z*0.14+Y*0.086,center,0.059)
	m.band(M.BRONZE,J.GOLD,center-Y*0.145,0.295,0.047)
	joinery._block(r.transform,Vector3(0,0.41,0.14),Vector3(0.95,0.82,0.95),"转轮")
	var moving := B.new(bank)
	moving.spin(M.CEDAR,J.LIGHT_WOOD,Vector3.ZERO,[[0,-0.081],[0.31,-0.081],[0.423,-0.055],[0.426,0.019],[0.396,0.037],[0,0.037]],48)
	moving.band(M.BRONZE,J.GOLD,Y*0.012,0.425,0.012,48)
	for j in range(5):
		moving.band(M.BISQUE,Color("8f5340"),Y*0.038,0.13+j*0.047,0.0017,48)
	moving.rod(M.CEDAR,J.WOOD,Vector3(0.33,0.032,0),Vector3(0.33,0.179,0),0.026,0.021,10)
	moving.spin(M.BRONZE,J.GOLD,Vector3(0.33,0.169,0),[[0,0],[0.032,0],[0.032,0.034],[0,0.046]],12)
	for i in range(8):
		var dir := Vector3(cos(TAU*i/8),0,sin(TAU*i/8))
		moving.beam(M.CEDAR,J.WOOD,dir*0.045-Y*0.138,dir*0.399-Y*0.051,0.057,0.054)
	wheel = moving.mount(r,"手轮",center,63)
	_animate_wheel(r)
	joinery.desk(m,r.transform,Vector3(-1.53,0,-0.21),1.17,0.66,0.79)
	jar(d,Vector3(-1.69,0.79,-0.16),0.52,Color("5d8178"),M.JADE,true)
	for j in range(4):
		var p := Vector3(-1.42+j*0.093,0.804,-0.15)
		d.rod(M.CEDAR,J.LIGHT_WOOD,p-Z*0.123,p+Z*0.145,0.009,0.018)
		d.beam(M.BRONZE,J.GOLD,p-Z*0.124,p-Z*0.215,0.027,0.005)

func _animate_wheel(r: Node3D) -> void:
	var clip := Animation.new()
	clip.length = 2.35
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track,NodePath(str(wheel.name)+":rotation:y"))
	for j in range(49):
		var t := float(j)/48.0
		clip.track_insert_key(track,t*clip.length,TAU*4.0*(t-sin(t*TAU)/TAU))
	var library := AnimationLibrary.new()
	library.add_animation("turn",clip)
	player = AnimationPlayer.new()
	player.name = "19_WheelPlayer"
	r.add_child(player)
	player.add_animation_library("",library)
	var anim := AnimationNodeAnimation.new()
	anim.animation = "turn"
	var timeline := AnimationNodeTimeSeek.new()
	var mix := AnimationNodeBlendTree.new()
	mix.add_node("Clip",anim,Vector2(-435,92))
	mix.add_node("Clock",timeline,Vector2(-185,92))
	mix.connect_node("Clock",0,"Clip")
	mix.connect_node("output",0,"Clock")
	tree = AnimationTree.new()
	tree.name = "19_WheelTree"
	tree.tree_root = mix
	tree.anim_player = NodePath("../19_WheelPlayer")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	r.add_child(tree)
	tree.active = true

func seek(t: float) -> void:
	tree.set("parameters/Clock/seek_request",clampf(t,0,1)*2.35)
	tree.advance(0.0)

func _glaze(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3.ZERO,2.6,1.1,0.66,true)
	for i in range(2):
		var p := Vector3(-0.57+1.14*i,0.66,-0.048)
		jar(m,p,1.27,Color("644544"),M.BISQUE,true)
		var pool := B.new(bank)
		pool.spin(M.WELL,Color("58a69b") if i==0 else Color("a45843"),Vector3.ZERO,[[0.36,0.005],[0.343,0],[0,0]],36)
		dip_liquid.append(pool.mount(r,"釉缸_%d" % i,p+Y*0.326,60))
		_scoop(d,p+Vector3(0.194,0.334,0),Vector3(0.24,0.225,-0.15))
	for i in range(12):
		var p := Vector3(-1.61+0.292*i,1.76-0.086*(i%3),-2.107)
		d.rod(M.SILK,J.STRING,p,p+Y*(0.82+0.086*(i%3)),0.004,0.004,5)
		d.beam(M.BISQUE,GRAIN,p,p-Y*0.29,0.156,0.037)
		var color := WET if i%2==0 else WINE
		d.beam(M.JADE if i%2==0 else M.RED,color.lightened(0.054*(i%5)),p-Y*0.119,p-Y*0.291,0.162,0.043)

func _stoke(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3(-2.09,0,1.01),1.4,0.73,0.75,true)
	for i in range(3):
		var p := Vector3(-2.51+i*0.23,0.75,0.95)
		d.spin(M.BISQUE,Color("d9aa78"),p,[[0,0],[0.05,0],[0.037,0.135],[0.01,0.241]],5,0,0,Color("a46145"),Vector2(i*0.05,0))
	for i in range(7):
		var p := Vector3(1.69+0.245*(i%3),0.1+0.22*(i/3),1.22)
		m.rod(M.CEDAR,J.WOOD,p-Z*0.57,p+Z*0.52,0.135,0.111,9)
		d.rod(M.CEDAR,J.LIGHT_WOOD,p+Z*0.519,p+Z*0.53,0.10,0.093,10)
	joinery._block(r.transform,Vector3(1.94,0.32,1.2),Vector3(0.79,0.64,1.14),"薪垛")
	for side in [-1,1]:
		var a := Vector3(-1.8+0.095*side,0.771,1.23)
		d.rod(M.BRONZE,Color("715855"),a,a+Vector3(-0.44,0,-0.19*side),0.012)
		d.rod(M.BRONZE,J.GOLD,a,a+Y*0.062,0.011)

func _rest(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3.ZERO,2.8,1.05,0.84,true)
	for i in range(11):
		var p := Vector3(-0.49+0.098*i,0.86947,0.01)
		# 中央用一整根耐火托条承受十二种圈足。两侧保留退热缝，防止小足陷入栅间。
		var center := i==5
		m.beam(M.BISQUE if center else M.CEDAR,J.MARL if center else J.WOOD,p-Z*0.4,p+Z*0.4,0.138 if center else 0.054,0.05894)
	for j in range(9):
		var q := Vector3(0,0.8992,0.181+j*0.023)
		d.rod(M.BRONZE,J.GOLD,q-X*0.049,q+X*0.049,0.0012,0.0012,5)
	for side in [-1,1]:
		m.beam(M.BRONZE,J.GOLD,Vector3(-0.57,0.852,0.32*side),Vector3(0.57,0.852,0.32*side),0.051,0.024)
	var tile := B.new(bank)
	_old_shingle(tile,Vector3.ZERO,TILE,0.335)
	old_tile = tile.mount(r,"旧瓦",Vector3(0.93,0.853,-0.133),42)
	var repair := B.new(bank)
	var points := [Vector3(-0.096,0.008,0.08),Vector3(-0.055,0.037,0.119),Vector3(0.002,0.051,0.107),Vector3(0.041,0.045,0.156),Vector3(0.096,0.008,0.19)]
	for i in range(4):
		repair.rod(M.BRONZE,Color("efd28b"),points[i],points[i+1],0.004,0.0045,7)
	new_seam = repair.mount(r,"锔钉与金线",old_tile.position,42)
	for j in range(7):
		var p := Vector3(-1.21+0.17*(j%3),0.843+0.031*(j%2),-0.36+0.149*(j/3))
		d.spin(M.ASH,Color("443640"),p,[[0,0],[0.075,0],[0.063,0.045],[0,0.059]],7,3,0.24)
	var light := B.new(bank)
	light.spin(M.PAPER,Color("f08045"),Vector3.ZERO,[[0,0],[0.123,0.001]],26)
	glint = light.mount(r,"余炭反光",Vector3(0,0.899,0.046),30)

func _cook(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3.ZERO,2.95,1.05,0.762)
	var p := Vector3(-0.42,0.762,-0.062)
	jar(m,p,1.37,Color("9a4238"),M.RED,true)
	m.spin(M.BROTH,Color("de9141"),p+Y*0.355,[[0.39,0.011],[0.37,0],[0,0]],36)
	_scoop(d,p+Vector3(0.19,0.361,0.074),Vector3(0.357,0.287,0.08))
	for i in range(8):
		var q := p+Vector3(cos(i*2.47)*0.238,0.357,sin(i*2.47)*0.209)
		d.spin(M.BISQUE,Color("f8c982"),q,[[0,0],[0.029,0],[0.018,0.018],[0,0.022]],12,4,0.087)
	for i in range(2):
		var q := Vector3(0.718+0.35*i,0.762,-0.27)
		jar(d,q,0.49+0.064*i,WET if i==1 else WINE,M.JADE if i==1 else M.RED)
		for j in range(9):
			d.rod(M.CEDAR,J.LIGHT_WOOD,q+Y*0.211,q+Vector3(0.087*cos(j*1.99),0.454+0.067*sin(j*6.1),0.066*sin(j*1.99)),0.005,0.007,6)
	var cloth := B.new(bank)
	for j in range(6):
		var q := Vector3(0.41+j*0.091,0.767,0.14)
		cloth.quad(M.SILK,Color("376864").lightened((j%2)*0.043),q,q+Z*0.384,q+Z*0.384+X*0.091,q+X*0.091)
		cloth.quad(M.SILK,Color("376864"),q+Z*0.53-Y*0.25,q+Z*0.53-Y*0.25+X*0.091,q+Z*0.384+X*0.091,q+Z*0.384)
	cloth.mount(r,"盛汤巾",Vector3.ZERO,44)
	jar(m,Vector3(-2.17,0,-1.17),2.13,Color("694643"),M.TILE)
	joinery._block(r.transform,Vector3(-2.17,0.59,-1.17),Vector3(1.09,1.19,1.09),"汤瓮")

func _eat(m: RefCounted, d: RefCounted, r: Node3D) -> void:
	joinery.desk(m,r.transform,Vector3.ZERO,2.62,1.17,0.731)
	for side in [-1,1]:
		joinery.desk(m,r.transform,Vector3(side*0.77,0,-0.911),0.82,0.41,0.413)
		var p := Vector3(side*0.77,0.735,-0.31)
		d.quad(M.SILK,Color("bd5f3d"),p-X*0.31-Z*0.17,p-X*0.31+Z*0.17,p+X*0.31+Z*0.17,p+X*0.31-Z*0.17)
		for j in [0,1]:
			var q: Vector3 = p+X*(0.214+j*0.021)*side+Y*0.009
			d.rod(M.CEDAR,J.LIGHT_WOOD,q-Z*0.141,q+Z*0.141,0.004,0.006,7)
	for row in range(2):
		for i in range(6):
			table_spots.append(Vector3(-0.955+i*0.382,0.73109,0.085+0.303*row))
	jar(m,Vector3(0,0.731,-0.31),0.55,WET,M.JADE)
	for j in range(7):
		var a := Vector3(0,1.016,-0.31)
		var b := a+Vector3(0.125*cos(j*2.63),0.31+0.097*sin(j*3.894),0.13*sin(j*2.63))
		d.rod(M.CEDAR,Color("728553"),a,b,0.003,0.002,5)
		d.spin(M.SILK,Color("e69344"),b,[[0,0],[0.014,0.006],[0.027,0.024],[0.019,0.027],[0,0.018]],14,5,0.4)

func detail(low: bool) -> void:
	for node in fine:
		node.visible = not low
	for node in joinery.close_nodes:
		node.visible = not low
