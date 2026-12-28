extends RefCounted

const P = preload("19_plan.gd")
const M = preload("19_materials.gd")
const B = preload("19_mesh.gd")
const J = preload("19_joinery.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STAIR := [
	[0,-3.6,-60.5,0.0,1.0],
	[5.6,-1.5,-67.7,-0.25,1.03],
	[11.8,1.1,-73.5,-0.33,1.10],
	[18.7,4.3,-78.8,-0.41,1.17],
	[26.8,7.6,-83.4,-0.54,1.23],
	[34.9,11.2,-87.7,-0.57,1.29],
	[43.5,15.3,-94.8,-0.61,1.42],
	[53.4,19.8,-102.2,-0.71,1.58],
]
const LINER := Color("743a37")
const DARK := Color("352e3b")
const SOOT := Color("482f35")
const GLOW := Color("f88033")
const COAL := Color("d45625")
var materials: RefCounted
var stacks: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var flames: Array[Node3D] = []
var extras: Array[Node3D] = []
var peak_door: MeshInstance3D
var fan: MeshInstance3D
var elapsed := 0.0

func _init(root: Node3D, bank: RefCounted) -> void:
	materials = bank
	for i in range(STAIR.size()):
		_bake(root,i)

static func _coals(m: RefCounted) -> void:
	# 灰带留在前缘，炉内有支钉、炉床和积炭，不将明焰贴在窑口上。
	m.quad(M.ASH,SOOT,Vector3(-1.59,0.07,0.11),Vector3(1.59,0.07,0.11),Vector3(1.59,0.12,-4.87),Vector3(-1.59,0.12,-4.87))
	for j in range(14):
		var p := Vector3(1.23*sin(j*2.64),0.12+0.044*(j%3),-0.87-0.49*(j%5))
		m.rod(M.BASALT,SOOT.lightened(0.035*(j%3)),p-X*0.42,p+X*0.43+Y*0.054-Z*sin(j),0.123,0.098,7)
		m.rod(M.PAPER,COAL,p+X*0.412+Y*0.054-Z*sin(j),p+X*0.442+Y*0.054-Z*sin(j),0.094,0.073,7)
	for x in [-0.74,0.74]:
		m.rod(M.BISQUE,J.MARL,Vector3(x,0,-0.35),Vector3(x,0.54,-0.35),0.088,0.078)
	m.beam(M.BISQUE,Color("c78158"),Vector3(-1.0,0.554,-0.35),Vector3(1.0,0.554,-0.35),0.42,0.08)

static func _furnace(m: RefCounted, detail: RefCounted, index: int) -> void:
	var pigment := LINER.lerp(Color("974d37"),float(index%3)*0.31)
	# 窑体为半筒拱，火眼和外拱都是有厚度的放射状楔砖。
	for side in [-1,1]:
		for row in range(6):
			var p := Vector3(2.44*side,row*0.229+0.115,-2.61)
			m.beam(M.BISQUE,pigment.lightened(row%2*0.03),p-Z*2.6,p+Z*2.61,1.71,0.23,0.058)
			for j in range(3):
				var x: float = side*(1.59+0.292+j*0.572)
				var q := Vector3(x,0.11+0.229*row,0.042)
				detail.beam(M.BISQUE,pigment.lightened(0.024*((row+j+index)%5)),q-X*0.28,q+X*0.28,0.11,0.215,0.042)
		m.beam(M.BASALT,DARK,Vector3(side*1.68,0,0.131),Vector3(side*1.68,1.38,0.131),0.21,0.23)
	J.arch(m,Y*1.36,1.57,3.29,5.28,M.BISQUE,pigment,25,0.0005)
	J.arch(m,Y*1.36+Z*0.244,1.54,1.82,0.4,M.BASALT,SOOT,21,0.0037)
	J.arch(m,Y*1.36+Z*0.105,1.83,2.0,0.22,M.BRONZE,J.GOLD.darkened(0.34),19,0.006)
	J.arch(m,Y*1.36+Z*0.132,2.96,3.39,5.55,M.TILE,J.INK,31,0.002)
	for j in range(3):
		J.arch(detail,Y*1.36-Z*(0.58+j*1.83),3.38,3.46,0.15,M.TILE,Color("4b4d59"),30,0.001)
	# 每座窑的拱心有一眼琥珀窑灯。铜瓣数随阶次递增，桥上能分清被步道遮住的首窑。
	# 首窑有前廊，将这一盏嵌在瓦脊最高处。
	var eye := Vector3(0,4.86 if index==0 else 3.83,0.154)
	if index==0:
		m.beam(M.TILE,J.INK,Vector3(-0.47,4.68,-0.023),Vector3(0.47,4.68,-0.023),0.414,0.266)
	var face := Transform3D(Basis(X,PI*0.5),eye)
	var saved: Transform3D = m.xf
	m.xf = saved*face
	m.spin(M.TILE,J.INK,Vector3.ZERO,[[0,-0.171],[0.48,-0.167],[0.467,0.023],[0.38,0.077],[0.335,0.048],[0,0.048]],24,8,0.038)
	m.spin(M.PAPER,Color("ff9e42"),Vector3.ZERO,[[0.342,0.051],[0.284,0.104],[0.164,0.139],[0,0.147]],20,6,0.02)
	m.band(M.BRONZE,J.GOLD,Y*0.067,0.363,0.026,24)
	for j in range(5+index):
		var angle := TAU*j/(5+index)
		var dir := Vector3(sin(angle),0,cos(angle))
		m.rod(M.BRONZE,J.GOLD,dir*0.36+Y*0.077,dir*0.144+Y*0.15,0.024,0.006,6)
	m.xf = saved
	for j in range(7):
		var a := PI*j/7
		var b := PI*(j+1)/7
		m.tri(M.BASALT,DARK,Vector3(0,1.36,-5.16),Vector3(cos(a)*1.63,1.36+sin(a)*1.63,-5.16),Vector3(cos(b)*1.63,1.36+sin(b)*1.63,-5.16))
	m.quad(M.BASALT,DARK,Vector3(-1.64,0,-5.16),Vector3(1.64,0,-5.16),Vector3(1.64,1.36,-5.16),Vector3(-1.64,1.36,-5.16))
	var p := Vector3(0.33,4.13,-3.95)
	var h := 3.4 + 0.31*(index%3)
	m.spin(M.BISQUE,Color("714442"),p,[[0,0],[0.69,0],[0.657,0.53],[0.49,h-0.29],[0.54,h-0.24],[0.55,h],[0.359,h],[0.34,h-0.56],[0,h-0.56]],14)
	m.band(M.BRONZE,J.GOLD.darkened(0.26),p+Y*(h-0.21),0.548,0.041,14)
	m.band(M.TILE,J.INK,p+Y*(h-1.94),0.62,0.088,14)
	for side in [-1,1]:
		var q := Vector3(side*2.48,1.83,0.02)
		J.arch(m,q,0.217,0.34,0.16,M.TILE,DARK,9)
		m.quad(M.PAPER,Color("e4622a"),q-X*0.20-Y*0.33,q+X*0.20-Y*0.33,q+X*0.20+Y*0.033,q-X*0.20+Y*0.033)
		for j in range(3):
			var t := q+X*0.14*(j-1)
			detail.rod(M.BRONZE,SOOT,t-Y*0.36+Z*0.032,t+Y*0.04+Z*0.032,0.016)
	_coals(m)

static func _fire(m: RefCounted, count: int) -> void:
	for j in range(count):
		var p := Vector3(sin(1.41*j)*1.069,0,-1.64+cos(j*2.11)*0.83)
		var r := 0.15+0.117*(0.5+0.5*sin(j*3.11))
		var h := 0.75+0.97*(0.5+0.5*cos(j*1.86))
		m.spin(M.FLAME,COAL.lerp(GLOW,float(j%4)*0.17),p,
			[[0,0],[r,0.07],[r*1.15,h*0.27],[r*0.79,h*0.55],[r*0.36,h*0.86],[0,h]],9,3,0.09,
			Color("bd3423"),Vector2(0.22*sin(3.4*j),-0.17))

func _bake(parent: Node3D, index: int) -> void:
	var row: Array = STAIR[index]
	var hub := Node3D.new()
	hub.name = "19_阶窑_%02d" % (index+1)
	hub.position = P.place(row)
	hub.rotation.y = row[3]
	hub.scale = Vector3.ONE*float(row[4])
	parent.add_child(hub)
	stacks.append(hub)
	var shell := B.new(materials)
	var trim := B.new(materials)
	var fire := B.new(materials)
	_furnace(shell,trim,index)
	if index>0:
		# 每层台基咬进下一道火山岩台地。
		shell.beam(M.BASALT,Color("463842"),Vector3(-3.53,-0.55,-2.62),Vector3(3.53,-0.55,-2.62),6.67,1.1,0.067)
		for j in range(7):
			var p := Vector3(-3.05+j*1.02,-0.87,0.24)
			var r := 0.56+0.09*sin(j*3.68)
			shell.rod(M.BASALT,Color("54414a").lightened(0.025*(j%3)),p-Y*(6.7+0.67*cos(index+j)),p,r*1.31,r,6)
	_fire(fire,10 if index>0 else 15)
	shell.mount(hub,"抱火筒拱",Vector3.ZERO,490)
	extras.append(trim.mount(hub,"压顶砖带",Vector3.ZERO,87))
	flames.append(fire.mount(hub,"火舌",Y*0.179,323))
	var lamp := OmniLight3D.new()
	lamp.name = "19_炉光"
	lamp.light_color = Color("ff9048")
	lamp.light_energy = 1.35
	lamp.omni_range = 6.2
	lamp.position = Vector3(0,1.3,0.37)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 34.0 if index>0 else 56.0
	lamp.distance_fade_length = 18.0
	lamp.shadow_enabled = false
	hub.add_child(lamp)
	lamps.append(lamp)
	if index == 0:
		var baffle := B.new(materials)
		for i in range(5):
			var a := Vector3(-1.54,i*0.137,0)
			baffle.beam(M.BISQUE,Color("904533"),a,a+X*3.08,0.14,0.133)
		peak_door = baffle.mount(hub,"收火闸",Vector3(0,2.16,0.10),65)
		var f := B.new(materials)
		for side in [-1,1]:
			var q := Vector3(side*1.63,0.6,0.25)
			f.beam(M.BRONZE,J.GOLD,q-Y*0.6,q+Y*0.85,0.085,0.069)
		fan = f.mount(hub,"挡风扇",Vector3.ZERO,60)

func set_detail(low: bool) -> void:
	for q in extras:
		q.visible = not low
	for i in range(lamps.size()):
		lamps[i].visible = not low or i == 0

func tick(delta: float, power: float, reduction: bool, night: float) -> void:
	elapsed = fmod(elapsed+delta,460.0)
	materials.heat(power)
	for i in range(stacks.size()):
		var pulse := 0.94+0.07*sin(elapsed*5.3+i*3.47)+0.034*cos(elapsed*11.4+i)
		var intensity := power if i == 0 else 0.48+0.21*cos(i*2.55)
		flames[i].scale.y = pulse*(0.14+intensity*1.08)
		lamps[i].light_energy = (0.38+1.78*intensity)*pulse*(1.0-0.12*night)
	peak_door.position.y = 2.13-power*(0.79 if reduction else 0.38)
	fan.scale.x = 1.0-0.14*power if reduction else 1.0
