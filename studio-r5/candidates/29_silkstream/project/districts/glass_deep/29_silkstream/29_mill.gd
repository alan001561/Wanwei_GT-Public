extends RefCounted
const M = preload("29_mesh.gd")
const D = preload("29_finishes.gd")
const P = preload("29_craft.gd")
const W = preload("29_waterway.gd")
const Work = preload("29_weaver.gd")
const HUB := Vector3(-9.0,2.58,-17.0)
const GEAR := Vector3(-4.14,2.58,-17.0)
const PINION := Vector3(-4.14,0.98,-17.0)
const PRESS := Vector3(12.0,0,-21.0)
const BATH := Vector3(11.83,0,-6)
const REEL := Vector3(-3.195,0.98,-17)
const RATIO := -3.0
const RATE := -0.372

var dye: D
var wheel: Node3D
var fast: Node3D
var reel: Node3D
var reel_yarn: MeshInstance3D
var vat: MeshInstance3D
var sliver: Node3D
var pedals := []
var heddles := []
var warps := []
var ties := []
var reed: Node3D
var shuttle: Node3D
var roll: Node3D
var webbing: MeshInstance3D
var detail: Node3D
var ground: Node3D
var loom: Node3D
var sprays := []
var vapors := []
var bubble: Node3D
var bells := []
var theta := 0.0
var spool_theta := 0.0
var clutch := 0.0
var last_turn := -1
var last_shuttle := -1
var active_tone := -1
var active_motif := -1
var last_phase := 0.0
var cycle_events := 0

func make(parent: Node3D,fin: D,world: W) -> void:
	dye = fin
	ground = M.group(parent,"泉轮染织")
	detail = M.group(ground,"润丝细部")
	_watermill(world)
	_reeler(world)
	_frame(world)
	_vat(world)
	_foam()

func _gear(b: M,c: Vector3,radius: float,teeth: int,phase: float=0.0) -> void:
	b.rim(c,Vector3.RIGHT,radius-0.035,0.121,0.18,M.CEDAR,M.WOOD,teeth)
	b.rim(c+Vector3.RIGHT*0.092,Vector3.RIGHT,radius-0.086,0.02,0.014,M.GOLD,M.COPPER,teeth)
	for k in teeth:
		var a := TAU*k/teeth+phase
		var rot := Basis(Vector3.RIGHT,a)
		b.timber(c+rot.y*(radius-0.014),Vector3(0.168,0.134,0.086),M.TEA,M.WOOD,rot,0.012)
		if k%(6 if teeth==36 else 3)==0:
			b.beam(c,c+rot.y*(radius-0.078),0.086,0.096,M.TEA)
	b.spindle(c-Vector3.RIGHT*0.131,c+Vector3.RIGHT*0.139,0.158,M.GOLD,M.COPPER,14)

func _watermill(world: W) -> void:
	wheel = M.group(ground,"水轮_大齿三十六",HUB)
	var b := M.new()
	for side in [-1,1]:
		var o := Vector3(side*0.94,0,0)
		b.rim(o,Vector3.RIGHT,3.363,0.262,0.205,M.CEDAR,M.WOOD,48)
		b.rim(o+Vector3.RIGHT*side*0.106,Vector3.RIGHT,3.315,0.039,0.018,M.GOLD,M.COPPER,48)
		b.rim(o,Vector3.RIGHT,1.285,0.131,0.177,M.RED,M.LACQUER,32)
		b.spindle(o-Vector3.RIGHT*0.22,o+Vector3.RIGHT*0.22,0.49,M.DARK,M.WOOD,18,0.43)
		b.rim(o+Vector3.RIGHT*side*0.205,Vector3.RIGHT,0.405,0.064,0.085,M.GOLD,M.COPPER,18)
		for j in 12:
			var a := TAU*j/12.0
			var u := Vector3(0,cos(a),sin(a))
			var v := Vector3(0,cos(a+TAU/12),sin(a+TAU/12))
			b.beam(o+u*0.3,o+u*3.34,0.193,0.15,M.TEA)
			b.beam(o+u*1.26,o+v*2.36,0.081,0.077,M.CEDAR)
			for radius in [1.23,3.2]:
				var pin: Vector3 = o+u*radius+Vector3.RIGHT*side*0.09
				b.spindle(pin,pin+Vector3.RIGHT*side*0.085,0.059,M.GOLD,M.COPPER,8,0.042)
	for j in 24:
		var angle := TAU*j/24.0
		var base := Basis(Vector3.RIGHT,angle)
		var turn := Basis(Vector3.RIGHT,angle+0.118)
		var c := base.y*3.414
		b.timber(c,Vector3(2.28,0.511,0.086),M.TEA.darkened(j%3*0.047),M.WOOD,turn)
		b.timber(c+turn.y*0.239+turn.z*0.043,Vector3(2.296,0.056,0.108),M.DARK,M.WOOD,turn)
		for side in [-1,1]:
			b.beam(c+Vector3.RIGHT*0.82*side-turn.y*0.187,c+Vector3.RIGHT*0.82*side-turn.y*0.43+turn.z*0.324,0.075,0.062,M.RED)
	b.spindle(Vector3(-5.08,0,0),Vector3(5.036,0,0),0.188,M.DARK,M.WOOD,14)
	_gear(b,GEAR-HUB,1.20,36)
	b.create(wheel,"双辋二十四叶与轴",dye.mat)
	var bearing := M.new()
	for x in [-13.33,-4.92]:
		var crossbeam := Vector3(x,HUB.y-0.23,HUB.z)
		for s in [-1,1]:
			var foot := Vector3(x,-0.22,HUB.z+s*1.68)
			bearing.spindle(foot,foot+Vector3.UP*0.73,0.394,M.SLATE,M.STONE,8,0.333)
			bearing.beam(foot+Vector3.UP*0.43,crossbeam+Vector3.BACK*s*0.046,0.289,0.281,M.CEDAR)
			bearing.beam(foot+Vector3.UP*0.67,Vector3(x,0.96,HUB.z),0.142,0.155,M.TEA)
			world.add_solid(foot+Vector3.UP*0.614,Vector3(0.78,1.21,0.78),0,"水轮脚")
		bearing.timber(crossbeam,Vector3(0.47,0.222,1.51),M.DARK)
		bearing.rim(crossbeam+Vector3.UP*0.23,Vector3.RIGHT,0.311,0.112,0.36,M.GOLD,M.COPPER,18)
	bearing.create(ground,"水轮叉架",dye.mat)
	world.add_solid(Vector3(-4.61,1.89,-17),Vector3(1.27,3.78,2.71),0,"齿盘与轴承")

func _reeler(world: W) -> void:
	fast = M.group(ground,"小齿十二与离合",PINION)
	var b := M.new()
	_gear(b,Vector3.ZERO,0.4,12,PI/12)
	b.spindle(Vector3(-0.76,0,0),Vector3(0.306,0,0),0.088,M.DARK,M.WOOD,12)
	b.create(fast,"小齿轮",dye.mat)
	reel = M.group(ground,"经轴收线笼",REEL)
	b = M.new()
	b.spindle(Vector3(-0.685,0,0),Vector3(0.74,0,0),0.066,M.CEDAR,M.WOOD,12)
	for x in [-0.435,0.435]:
		var at := Vector3(x,0,0)
		b.rim(at,Vector3.RIGHT,0.464,0.044,0.05,M.RED,M.WOOD,12)
		b.rim(at+Vector3.RIGHT*0.029,Vector3.RIGHT,0.45,0.009,0.008,M.GOLD,M.COPPER,12)
		for i in 6:
			var dir := Vector3(0,cos(i*PI/3),sin(i*PI/3))
			b.beam(at,at+dir*0.434,0.043,0.036,M.TEA)
			if x>0:
				b.beam(at+dir*0.369,at+dir*0.369-Vector3.RIGHT*0.863,0.047,0.049,M.CEDAR)
	b.spindle(Vector3(0.74,0,0),Vector3(0.74,0.32,0),0.037,M.GOLD,M.COPPER,8)
	b.spindle(Vector3(0.74,0.32,0),Vector3(0.942,0.32,0),0.038,M.TEA,M.WOOD,9)
	b.create(reel,"六骨绞笼与手摇",dye.mat)
	var twine := M.new()
	for j in 20:
		twine.rim(Vector3(-0.335+j*0.035,0,0),Vector3.RIGHT,0.396+0.005*sin(j*2.0),0.013,0.033,M.MILK if j%4!=0 else M.GOLD,M.ROPE,12)
	reel_yarn = twine.create(reel,"新绕绫丝",dye.mat)
	var frame := M.new()
	for s in [-1,1]:
		var foot: Vector3 = REEL+Vector3.RIGHT*0.574*s-Vector3.UP*0.98
		frame.timber(foot+Vector3.UP*0.09,Vector3(0.245,0.18,1.26),M.CEDAR)
		frame.spindle(foot,foot+Vector3.UP*0.939,0.093,M.TEA,M.WOOD,8,0.079)
		frame.rim(foot+Vector3.UP*0.98,Vector3.RIGHT,0.12,0.048,0.149,M.GOLD,M.COPPER,12)
	var top := Vector3(-3.0,3.37,-17.0)
	for i in [-1,1]:
		var foot := Vector3(-2.57,0,-17+i*1.83)
		frame.spindle(foot,foot+Vector3.UP*3.46,0.098,M.BAMBOO,M.WOOD,9,0.076)
		frame.beam(foot+Vector3.UP*2.91,foot+Vector3.UP*3.39+Vector3.FORWARD*i*0.605,0.081,0.092,M.TEA)
		world.add_solid(foot+Vector3.UP*1.64,Vector3(0.202,3.28,0.202),0,"收线架")
	frame.spindle(top+Vector3(0.43,0,-2.16),top+Vector3(0.43,0,2.16),0.108,M.BAMBOO,M.WOOD,8)
	for i in 10:
		var x := -2.43+i*0.078
		frame.cord([Vector3(x,3.32,-19.17),Vector3(x+0.27,3.04,-17),Vector3(x,3.32,-14.83)],0.009,M.TEA,M.ROPE,5)
	frame.create(ground,"压轴承与苇棚",dye.mat)
	world.add_solid(REEL-Vector3.UP*0.19,Vector3(1.44,1.58,1.26),0,"收线笼")

func _frame(world: W) -> void:
	loom = M.group(ground,"足踏双综木织机",PRESS,-PI/2)
	var b := M.new()
	for signum in [-1,1]:
		var x: float = signum*0.929
		b.timber(Vector3(x,0.104,-0.04),Vector3(0.171,0.208,2.46),M.DARK)
		for z in [-0.91,0.71]:
			var foot := Vector3(x,0.18,z)
			b.timber(foot+Vector3.UP*1.008,Vector3(0.155,2.016,0.155),M.CEDAR)
			b.timber(foot+Vector3.UP*1.905,Vector3(0.193,0.119,0.185),M.GOLD,M.COPPER)
			b.timber(foot+Vector3.UP*0.644,Vector3(0.183,0.19,0.192),M.TEA)
		b.timber(Vector3(x,2.116,-0.1),Vector3(0.164,0.169,2.294),M.TEA)
		b.timber(Vector3(x,0.941,-0.113),Vector3(0.142,0.112,2.14),M.CEDAR)
		b.beam(Vector3(x,0.19,-0.58),Vector3(x,0.88,0.67),0.097,0.085,M.TEA)
		b.beam(Vector3(x,1.65,-0.91),Vector3(x,2.118,-0.404),0.083,0.085,M.TEA)
		for z in [-0.85,0.71]:
			b.rim(Vector3(x,1.116,z),Vector3.RIGHT,0.146,0.059,0.214,M.GOLD,M.COPPER,14)
	for z in [-0.872,0.705]:
		b.timber(Vector3(0,0.71,z),Vector3(2.025,0.12,0.136),M.CEDAR)
		b.timber(Vector3(0,2.127,z),Vector3(2.099,0.11,0.14),M.RED)
		b.spindle(Vector3(-1.19,1.116,z),Vector3(1.19,1.116,z),0.081,M.TEA,M.WOOD,15)
	P.spool(b,Vector3(0,1.116,-0.85),Vector3.RIGHT,1.492,0.147,M.MILK)
	b.spindle(Vector3(-0.14,1.938,-0.133),Vector3(-0.14,1.938,0.12),0.089,M.GOLD,M.COPPER,12)
	for x in [-0.671,0.671]:
		b.spindle(Vector3(x,1.998,-0.232),Vector3(x,1.998,0.216),0.067,M.CEDAR,M.WOOD,12)
	b.create(loom,"榫架经轴与顶梁",dye.mat)
	for layer in 2:
		var side := 1.0 if layer==0 else -1.0
		var x := side*0.204
		var z := -0.122+0.186*layer
		var pedal := M.group(loom,"踏杆_%d"%layer,Vector3(x,0.176,-0.60))
		var step := M.new()
		step.timber(Vector3(0,0,0.833),Vector3(0.181,0.076,1.781),M.TEA)
		for i in 6:
			step.timber(Vector3(0,0.043,1.29+i*0.068),Vector3(0.158,0.015,0.023),M.DARK)
		step.create(pedal,"踏纹",dye.mat)
		pedals.append(pedal)
		var frame := M.group(loom,"综框_%d"%layer,Vector3(0,1.18,z))
		var loom_part := M.new()
		for mult in [-1,1]:
			loom_part.timber(Vector3(0,mult*0.381,0),Vector3(1.622,0.045,0.048),M.TEA)
			loom_part.timber(Vector3(mult*0.789,0,0),Vector3(0.042,0.765,0.048),M.CEDAR)
		for k in 23:
			var tx := -0.707 + (k*2+layer)*0.0314
			loom_part.spindle(Vector3(tx,-0.369,0),Vector3(tx,0.369,0),0.0036,M.MILK,M.ROPE,4,-1.0,false)
			if k%3==0:
				loom_part.rim(Vector3(tx,0,0),Vector3.BACK,0.013,0.004,0.008,M.GOLD,M.COPPER,7)
		loom_part.create(frame,"综眼与绳",dye.mat)
		heddles.append(frame)
		for end in 2:
			var section := M.new()
			for k in 23:
				var tx := -0.707 + (k*2+layer)*0.0314
				section.spindle(Vector3(tx,0,0),Vector3(tx,0,1),0.0046,M.MILK if k%4!=0 else M.GOLD,M.ROPE,4,-1.0,false)
			var warp := section.create(loom,"经丝_%d_%d"%[layer,end],dye.mat,Vector3(0,1.18,z))
			warps.append(warp)
		for j in [-1,1,0]:
			var tie := M.new()
			tie.spindle(Vector3.ZERO,Vector3.UP,0.009,M.GOLD,M.ROPE,5,-1,false)
			ties.append(tie.create(loom,"提综索_%d_%d"%[layer,j],dye.mat))
	shuttle = M.group(loom,"梭口中穿纬",Vector3(0,1.182,0.303))
	b = M.new()
	var prof := [[0,-0.231],[0.043,-0.145],[0.052,-0.062],[0.055,0.061],[0.043,0.145],[0,0.231]]
	b.turn(Vector3.ZERO,prof,M.RED,M.LACQUER,9,Vector3.RIGHT)
	P.spool(b,Vector3.UP*0.043,Vector3.RIGHT,0.175,0.028,M.MILK)
	b.create(shuttle,"枣木梭与纡管",dye.mat)
	reed = M.group(loom,"打纬筘座",Vector3(0,2.02,0.481))
	b = M.new()
	for x in [-0.797,0.797]:
		b.timber(Vector3(x,-0.49,0),Vector3(0.054,1.008,0.061),M.RED)
	for y in [-0.707,-1.017]:
		b.timber(Vector3(0,y,0),Vector3(1.651,0.062,0.067),M.TEA)
	for i in 38:
		var x := i*0.04-0.74
		b.spindle(Vector3(x,-0.732,0),Vector3(x,-1.003,0),0.0048,M.GOLD,M.COPPER,4,-1,false)
	b.create(reed,"细竹筘",dye.mat)
	roll = M.group(loom,"卷取轴",Vector3(0,1.116,0.71))
	b = M.new()
	P.spool(b,Vector3.ZERO,Vector3.RIGHT,1.51,0.138,M.MILK)
	b.rim(Vector3(1.151,0,0),Vector3.RIGHT,0.249,0.033,0.052,M.GOLD,M.COPPER,14)
	for i in 4:
		b.beam(Vector3(1.149,0,0),Vector3(1.149,cos(PI*0.5*i)*0.235,sin(PI*0.5*i)*0.235),0.027,0.031,M.TEA)
	b.create(roll,"布轴与手轮",dye.mat)
	webbing = dye.fabric(loom,"梭下新绫",Vector3(0,1.142,0.867),1.43,0.69,0,0,false,0.043,0,4)
	world.add_solid(PRESS+Vector3(0,1.1,0),Vector3(2.52,2.2,2.45),0,"织机脚与动梭")

func _vat(world: W) -> void:
	var b := M.new()
	b.turn(BATH,[[0.74,0.0],[0.88,0.0],[0.86,0.22],[0.81,0.362],[0.696,0.38],[0.45,0.27]],M.SLATE,M.STONE,20)
	b.turn(BATH,[[0.44,0.34],[0.679,0.43],[0.778,0.719],[0.754,0.951],[0.804,1.01],[0.794,1.076],[0.725,1.066],[0.691,1.012],[0.683,0.841]],Color("5a4941"),M.COPPER,24)
	for i in 14:
		var a := TAU*i/14
		var p := BATH+Vector3(cos(a)*0.739,0.31,sin(a)*0.739)
		b.spindle(p-Vector3.UP*0.089,p+Vector3.UP*0.066,0.048,Color("ed6e2f"),M.LAMP,6,0.019)
	for h in [0.52,0.826,1.039]:
		b.rim(BATH+Vector3.UP*h,Vector3.UP,0.733+0.083*(h-0.5)*1.9,0.038,0.036,M.GOLD,M.COPPER,24)
	for signum in [-1,1]:
		var peg: Vector3 = BATH+Vector3.BACK*1.06*signum
		b.spindle(peg,peg+Vector3.UP*1.93,0.063,M.CEDAR,M.WOOD,9)
		b.rim(peg+Vector3.UP*1.905,Vector3.BACK,0.114,0.036,0.108,M.GOLD,M.COPPER,10)
	b.spindle(BATH+Vector3(0,1.906,-1.25),BATH+Vector3(0,1.906,1.26),0.067,M.TEA,M.WOOD,10)
	b.create(ground,"石灶铜染缸与提杆",dye.mat)
	world.add_solid(BATH+Vector3.UP*0.95,Vector3(1.74,1.91,2.27),0,"煮染灶")
	b = M.new()
	b.spindle(Vector3.ZERO,Vector3.UP*0.032,0.696,Color.WHITE,M.WATER,24)
	vat = b.create(ground,"染汤",dye.mat,BATH+Vector3.UP*0.91)
	var vat_fx := dye.mat[M.WATER].duplicate() as ShaderMaterial
	vat_fx.resource_name = "29_变色染汤"
	vat.set_surface_override_material(0,vat_fx)
	sliver = M.group(ground,"浸缕",BATH)
	b = M.new()
	for i in 9:
		var z := -0.27+i*0.062
		b.cord([Vector3(0,0.72,z),Vector3(-0.226,0.167,z),Vector3(-0.116,0.087,z+0.024),Vector3(0.129,0.094,z),Vector3(0,0.72,z+0.02)],0.021,M.MILK,M.ROPE,6)
	b.create(sliver,"经束",dye.mat)
	bubble = M.group(detail,"染汽")
	var steam := M.new()
	steam.turn(Vector3.ZERO,[[0,-0.034],[0.041,0.0],[0.016,0.065],[0,0.106]],M.MILK,M.PAPER,5)
	var puff := steam.create(bubble,"汽零",dye.mat)
	vapors.append(puff)
	for j in range(1,13):
		var copy := puff.duplicate()
		bubble.add_child(copy)
		vapors.append(copy)

func _foam() -> void:
	var b := M.new()
	b.turn(Vector3.ZERO,[[0,-0.02],[0.038,0],[0.015,0.063],[0,0.086]],Color("abdcd6"),M.FOAM,5)
	var drop := b.create(detail,"轮下飞白",dye.mat)
	sprays.append(drop)
	for j in range(1,26):
		var copy := drop.duplicate()
		detail.add_child(copy)
		sprays.append(copy)

func _string(node: Node3D,start: Vector3,end: Vector3) -> void:
	var delta := end-start
	var dir := M.axis(delta)
	node.transform = Transform3D(Basis(dir.x,delta,dir.z),start)

func _drive_loom(q: float,progress: float) -> void:
	var lift := sin(q)*0.143
	for k in 2:
		var dy := lift*(1.0 if k==0 else -1.0)
		var z: float = heddles[k].position.z
		pedals[k].rotation.x = 0.023+dy*0.49
		heddles[k].position.y = 1.18+dy
		for end in 2:
			var run := Vector3(0,(0.061 if end==0 else 0.039)-dy,(-0.85 if end==0 else 0.703)-z)
			var hinge: Node3D = warps[2*k+end]
			hinge.position.y = 1.18+dy
			hinge.basis = Basis(Vector3.RIGHT,run.cross(Vector3.RIGHT).normalized(),run)
		_string(ties[k*3],Vector3(-0.671,1.998,z),Vector3(-0.671,1.561+dy,z))
		_string(ties[k*3+1],Vector3(0.671,1.998,z),Vector3(0.671,1.561+dy,z))
		var x: float = pedals[k].position.x
		_string(ties[k*3+2],pedals[k].transform*Vector3(0,0,0.60+z),Vector3(x,0.799+dy,z))
	shuttle.position.x = 0.795*cos(q)
	shuttle.position.y = 1.199+absf(sin(q))*0.004
	reed.rotation.x = -0.147*pow(absf(cos(q)),6.0)+0.029
	roll.rotation.x = progress*TAU*1.64
	webbing.scale.y = 0.41+0.59*progress
	last_phase = q

func tick(dt: float,t: float,order: Work) -> void:
	var s := order.s
	var speed := RATE*(1.0+0.038*sin(t*0.57))
	theta = fposmod(theta+speed*dt,TAU)
	wheel.rotation.x = theta
	fast.rotation.x = theta*RATIO
	if clutch>0.0:
		spool_theta = fposmod(spool_theta+speed*RATIO*dt,TAU)
		clutch = maxf(0.0,clutch-dt)
	reel.rotation.x = spool_theta
	reel_yarn.scale.x = 1.0-clampf(clutch/2.55,0,0.94)
	reel_yarn.visible = s.stage in ["spool","weaving"] or clutch>0
	var progress: float = s.progress if s.stage=="weaving" else (1.0 if s.finished>0 else 0.0)
	_drive_loom(progress*TAU*3.0,progress)
	var silk_fx: ShaderMaterial = webbing.mesh.surface_get_material(0)
	var vat_fx: ShaderMaterial = vat.get_surface_override_material(0)
	if active_tone!=s.dye or active_motif!=s.motif:
		active_tone = s.dye
		active_motif = s.motif
		silk_fx.set_shader_parameter("motif",s.motif)
		silk_fx.set_shader_parameter("pigment",D.PALETTE[s.dye])
		silk_fx.set_shader_parameter("floss",D.THREAD[s.dye])
		vat_fx.set_shader_parameter("tint",D.PALETTE[s.dye])
	vat_fx.set_shader_parameter("epoch",t)
	vat_fx.set_shader_parameter("evening",dye.night)
	sliver.visible = s.stage=="bath"
	sliver.position.y = 0.761 + 0.41*(0.5+0.5*cos(s.progress*TAU*3.0))
	bubble.visible = sliver.visible and not s.paused
	if detail.visible:
		for i in sprays.size():
			var age := fposmod(t*3.43+i*0.553,1.0)
			sprays[i].position = Vector3(-9.0+sin(i*34.19)*1.02,-0.752+0.34*4*age*(1.0-age),-15.9+0.59*age+0.26*sin(i*4.51))
			sprays[i].scale = Vector3.ONE*(0.1+0.94*sin(PI*age))
		if bubble.visible:
			for i in vapors.size():
				var age := fposmod(t*2.9+i*0.305,1.0)
				vapors[i].position = BATH+Vector3(cos(i*31.77)*0.406+0.16*age,0.94+age*0.6,sin(i*33.8)*0.392)
				vapors[i].scale = Vector3.ONE*(0.14+0.7*sin(PI*age))
