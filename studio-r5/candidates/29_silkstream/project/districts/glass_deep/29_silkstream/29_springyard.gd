extends RefCounted
const M = preload("29_mesh.gd")
const Road = preload("29_waterway.gd")
const Dye = preload("29_finishes.gd")
const P = preload("29_craft.gd")
const HEMP := Vector3(-4.028,0,-7.7)
const RETURN := Vector3(0,0,8)
const BEACON := Vector3(-12,21,-76)

var root: Node3D
var grove: Node3D
var hemps: Node3D
var flotsam := []
var lights := []
var d: Dye
var w: Road

func make(parent: Node3D,paint: Dye,terrain: Road) -> void:
	d = paint
	w = terrain
	root = M.group(parent,"泉眼与笼灯")
	grove = M.group(root,"岸草与水沫")
	_lotus_falls()
	_canal()
	_fibre_patch()
	_quay()
	_grotto()

func _lotus_falls() -> void:
	var b := M.new()
	var mist := M.new()
	var facade := M.group(root,"倒悬莲泉")
	# 上游分水槽跨越北道与岩肩，落水经三层铜瓣收束。
	for i in 6:
		var x := -61.0+i*18.0
		var base := Vector3(x,-6.1,-80.9)
		b.spindle(base,base+Vector3.UP*30.19,1.92,M.SLATE,M.STONE,8,1.49)
		for k in 4:
			var y := 4.0+6.31*k
			b.spindle(base+Vector3.UP*y,base+Vector3.UP*(y+0.48),1.994,M.JADE,M.PORCELAIN,8,1.887)
			b.rim(base+Vector3.UP*(y+0.43),Vector3.UP,2.02,0.172,0.091,M.GOLD,M.COPPER,8)
		if i<5:
			var prev := Vector3.ZERO
			for j in 19:
				var t := PI*j/18
				var loc := base+Vector3(9.0+9.0*cos(t),19.01+9.3*sin(t),0)
				if j>0:
					b.beam(prev,loc,1.206,1.344,Color("756660"),M.STONE)
					b.spindle(prev+Vector3.BACK*0.673,loc+Vector3.BACK*0.673,0.14,M.GOLD,M.COPPER,7)
				if j%2==0:
					b.beam(loc,Vector3(loc.x,23.18,loc.z),0.51,0.49,M.RED)
				prev = loc
		if i!=3:
			var banner := d.fabric(facade,"悬泉引绫_%d"%i,base+Vector3(0,27.8,2.15),3.671,9.06+i%3*1.406,i,(i+2)%4,false,1.51,0.336,7)
			banner.mesh.surface_get_material(0).set_shader_parameter("repeats",Vector2(3,7))
	b.timber(Vector3(-16,23.5,-80.9),Vector3(97.116,1.191,4.316),M.SLATE,M.STONE)
	for z in [-82.8,-79.0]:
		b.beam(Vector3(-63,24.72,z),Vector3(31,24.72,z),0.546,0.985,M.JADE,M.PORCELAIN)
		for j in 31:
			var x := -61+j*3.0
			b.spindle(Vector3(x,24.119,z),Vector3(x,26.124,z),0.145,M.RED,M.WOOD,9,0.11)
			if j%3==0:
				P.lamp(b,Vector3(x,24.64,z+0.44),2.246,j%2==0)
		b.beam(Vector3(-62,26.112,z),Vector3(30,26.112,z),0.136,0.149,M.TEA)
	# 日轮以铜条弯成，水幕从轮心透出。
	for radius in [8.217,8.753,9.8]:
		b.rim(Vector3(-12,21.39,-78.138),Vector3.BACK,radius,0.186,0.294,M.GOLD,M.COPPER,48)
	for i in 24:
		var ang := i*TAU/24
		var tip := Vector3(cos(ang),sin(ang),0)
		var start := Vector3(-12,21.39,-78.138)
		b.spindle(start+tip*8.38,start+tip*(9.8+0.837*(i%2)),0.115,M.GOLD,M.COPPER,7,0.041)
	for lift in 3:
		var center := Vector3(-12+lift*1.333,17.49-lift*6.116,-76.69+lift*3.088)
		var r := 4.3+lift*0.743
		b.turn(center,[[0,-2.701],[r*0.36,-2.127],[r*0.799,-1.431],[r,-0.156],[r+0.037,0.162],[r-0.25,0.16],[r*0.33,-1.136],[0,-1.15]],M.JADE,M.PORCELAIN,30)
		b.rim(center,Vector3.UP,r+0.13,0.281,0.187,M.GOLD,M.COPPER,36)
		for i in 18:
			var angle := TAU*i/18
			var dir := Vector3(cos(angle),0,sin(angle))
			var side := Vector3(-sin(angle),0,cos(angle))
			var base := center-Vector3.UP*2.59+dir*r*0.288
			var tip := center+dir*(r+0.61)+Vector3.UP*(0.53+0.276*(i%2))
			var middle := center+dir*(r-0.504)-Vector3.UP*1.216
			var left := middle-side*0.957
			var right := middle+side*0.957
			var ridge := middle+dir*0.392
			b.tri(base,left,ridge,M.CELADON,M.PORCELAIN,dir)
			b.tri(base,ridge,right,M.JADE,M.PORCELAIN,dir)
			b.tri(left,tip,ridge,M.CELADON,M.PORCELAIN,dir)
			b.tri(right,ridge,tip,M.JADE,M.PORCELAIN,dir)
			b.cord([base,ridge,tip],0.048,M.GOLD,M.COPPER,6)
		b.spindle(center,center+Vector3.UP*0.115,r-0.202,Color("75c7b5"),M.WATER,30)
		var start := Vector3(-12,24.799,-78.796) if lift==0 else Vector3(center.x-1.333,center.y+6.116,center.z-3.088+r-0.643)
		_sheet(mist,start,center+Vector3(0,0.02,1.942),2.41+lift*0.49)
		if lift==2:
			_sheet(mist,center+Vector3.BACK*r,Vector3(-9,-0.74,-59.974),5.017)
	b.create(facade,"铜莲三盏与跨岩引渠",d.mat)
	mist.create(facade,"落泉四叠",d.mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _sheet(b: M,a: Vector3,base: Vector3,width: float) -> void:
	for j in 8:
		var u := (j-3.5)*width*0.126
		var last := a+Vector3.RIGHT*u
		var tone := Color("74c7c7").lightened(0.025*(j%3))
		for k in range(1,8):
			var t := k/7.0
			var p := a.lerp(base,t)
			p.y = lerpf(a.y,base.y,t*t)
			p.x += u*(1.0+0.12*t)+0.084*sin(j*2.136)*t
			p.z += 0.618*sin(t*PI)+0.101*sin(j*3.388)
			var dx := Vector3.RIGHT*(width*0.068)
			b.quad(last-dx,last+dx,p+dx,p-dx,tone,M.CASCADE,Vector3.BACK)
			last = p
		b.spindle(last-Vector3.UP*0.093,last+Vector3.UP*0.236,width*0.172,Color("c3efe0"),M.FOAM,7,width*0.077)

func _canal() -> void:
	var b := M.new()
	var fine := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 291378
	for k in 109:
		var z := -69.5+k*1.15
		var widening := maxf(0.0,absf(z+14)-40)*0.235
		for j in 6:
			var x := -13.02-widening+j*(8.04+widening*2)/6
			var next := -13.02-widening+(j+1)*(8.04+widening*2)/6
			var tint := Color("268182").lightened(0.033*absf(j-2.5))
			b.quad(Vector3(x,-0.747,z),Vector3(next,-0.747,z),Vector3(next,-0.747,z+1.16),Vector3(x,-0.747,z+1.16),tint,M.WATER,Vector3.UP)
		if k%2==0:
			var s := 1 if k%4==0 else -1
			var loc := Vector3(-9+(3.892+widening)*s,-1.087,z)
			if absf(z+17)>4.28:
				fine.crag(loc,Vector3(0.461,0.607,0.726),k,Color("657776"),6,2)
				P.grass(fine,loc+Vector3.UP*0.451,k,0.738,k%3==0)
		if k>39 and k%9==0:
			var base := Vector3(-11.74+rng.randf_range(-0.656,0.646),-0.688,z)
			for j in 3:
				var p := base+Vector3(0.538*sin(2.1*j),0,0.48*cos(j*2.1))
				fine.spindle(p,p+Vector3.UP*0.018,0.238,Color("65a573"),M.LEAF,11)
				if j==0:
					for i in 7:
						var tip := Vector3(sin(i*0.898),0,cos(i*0.898))
						fine.leaf(p,p+tip*0.2+Vector3.UP*0.128,0.061,Vector3.UP*0.043,Color("facb9e"))
	b.create(root,"长渠水镜",d.mat)
	fine.create(grove,"洄水苇塘",d.mat)
	var petal := M.new()
	petal.leaf(Vector3.ZERO,Vector3(0.11,0.005,0.091),0.037,Vector3.UP*0.035,Color("ffb470"))
	var node := petal.create(grove,"浮花",d.mat)
	flotsam.append(node)
	for i in 22:
		var copy := node.duplicate()
		grove.add_child(copy)
		flotsam.append(copy)

func _fibre_patch() -> void:
	var b := M.new()
	var fresh := M.new()
	hemps = M.group(root,"泉麻可收")
	b.turn(HEMP,[[0,0],[0.449,0],[0.651,0.47],[0.666,0.542],[0.611,0.578],[0.556,0.439],[0,0.422]],M.TEA,M.ROPE,18)
	for j in 6:
		b.rim(HEMP+Vector3.UP*(0.115+j*0.086),Vector3.UP,0.516+j*0.034,0.024,0.033,M.BAMBOO,M.WOOD,18)
	for i in 24:
		var phi := TAU*i/24.0
		var u := Vector3(cos(phi),0,sin(phi))
		var p := HEMP+u*0.34+Vector3.UP*0.389
		var top := p+Vector3.UP*(0.534+0.396*absf(sin(i*43.11)))+u*0.189
		fresh.spindle(p,top,0.017,M.BAMBOO,M.WOOD,6,0.008)
		for j in 3:
			var knot := p.lerp(top,0.323+j*0.25)
			fresh.leaf(knot,knot+u*(0.297-0.036*j)+Vector3.UP*0.178,0.076,Vector3.UP*0.109,M.MOSS.lightened(j*0.132))
		fresh.turn(top,[[0,-0.087],[0.061,0.021],[0.057,0.098],[0.018,0.137],[0,0.147]],M.MILK,M.ROPE,6)
	fresh.create(hemps,"麻穗与初纤",d.mat)
	b.create(root,"浅麻篓",d.mat)
	w.add_solid(HEMP+Vector3.UP*0.414,Vector3(1.343,0.829,1.343),0,"泉麻篓")

func _quay() -> void:
	var b := M.new()
	var accents := M.new()
	for i in [-1,1]:
		var post := RETURN+Vector3(i*2.579,0,0)
		P.post_lamp(b,post,Vector3(i,0,0),1.306,true)
		w.add_solid(post+Vector3.UP*1.61,Vector3(0.595,3.22,0.595),0,"归程灯")
		for j in range(1,5):
			var c := Vector3(i*2.585,3.317+0.063*j,8.0)
			b.spindle(c,c+Vector3.UP*0.025,0.108,M.GOLD,M.COPPER,8)
	b.cord([RETURN+Vector3(-2.577,3.364,0),RETURN+Vector3(-1.448,3.196,0),RETURN+Vector3(0,3.093,0),
		RETURN+Vector3(1.448,3.196,0),RETURN+Vector3(2.577,3.364,0)],0.031,M.TEA,M.ROPE,7)
	for i in 5:
		var p := RETURN+Vector3((i-2)*0.811,3.08+absf(i-2)*0.081,0)
		b.spindle(p,p-Vector3.UP*0.208,0.013,M.GOLD,M.ROPE,6)
		b.turn(p-Vector3.UP*0.238,[[0.109,-0.067],[0.085,0],[0.064,0.065],[0,0.103]],M.GOLD,M.COPPER,9)
		b.spindle(p-Vector3.UP*0.26,p-Vector3.UP*0.474,0.014,M.RED,M.ROPE,7,0.043)
	for circle in [1.163,1.287]:
		accents.rim(RETURN+Vector3.UP*0.012,Vector3.UP,circle,0.031,0.009,M.GOLD,M.COPPER,36)
	for i in 8:
		var dir := Vector3(sin(i*PI/4),0,cos(i*PI/4))
		var side := dir.cross(Vector3.UP)
		var p := RETURN+Vector3.UP*0.018
		accents.quad(p+dir*0.126,p+dir*0.582+side*0.124,p+dir*0.937,p+dir*0.582-side*0.124,M.JADE,M.PORCELAIN,Vector3.UP)
	for i in 16:
		var z := -0.93-i*2.421
		var p := Vector3(-0.819+0.683*sin(i*0.393),0.013,z)
		accents.rim(p,Vector3.UP,0.151,0.027,0.018,M.GOLD,M.COPPER,12)
		accents.rim(p,Vector3.UP,0.076,0.021,0.018,M.JADE,M.PORCELAIN,10)
	for pos in [Vector3(-4.16,0,-5.259),Vector3(-4.031,0,-27.031),Vector3(-3.934,0,-42.273),Vector3(6,0,-47),Vector3(-15,0,6),Vector3(-23.6,0,-40)]:
		P.post_lamp(b,pos,Vector3.RIGHT,1.03)
		w.add_solid(pos+Vector3.UP*1.372,Vector3(0.442,2.746,0.442),0,"沿渠灯")
	for xz in [Vector2(14.85,-49.25),Vector2(21,-31.8),Vector2(-31,12),Vector2(-18.4,14.8),Vector2(20.7,21.34),Vector2(-34,-50.9)]:
		var loc := Vector3(xz.x,0,xz.y)
		var n := int(absf(xz.x*171.5))
		b.crag(loc-Vector3.UP*0.48,Vector3(1.36,1.263,1.074),n,M.SLATE,8,3)
		P.bamboo(accents,loc,n,1.178,xz.x>0)
		w.add_solid(loc+Vector3.UP*0.699,Vector3(2.832,1.417,2.218),0,"竹根叠石")
		for j in 7:
			P.grass(accents,loc+Vector3(1.19*sin(j*TAU/7),0,1.068*cos(j*TAU/7)),j+n)
	b.create(root,"归程门与引灯",d.mat)
	accents.create(grove,"铜钉路引与庭竹",d.mat)
	for p in [Vector3(-4,2.268,-5.25),Vector3(-4.023,2.827,-17),Vector3(0,2.49,8.0)]:
		var lamp := OmniLight3D.new()
		lamp.name = "29_光池_%d"%lights.size()
		lamp.light_color=Color("ffd397")
		lamp.position=p
		lamp.omni_range=6.92
		lamp.light_energy=0.528
		lamp.shadow_enabled=false
		root.add_child(lamp)
		lights.append(lamp)

func _grotto() -> void:
	var b := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed=290047
	var prev := []
	for i in 65:
		var theta := TAU*(i%64)/64.0
		var dir := Vector3(cos(theta),0,sin(theta))
		var range_a := 112.0+14.0*sin(3*theta)+9.63*cos(5*theta)
		var p := dir*range_a
		p.y = -24
		var level := 39+9.86*cos(5*theta)
		var now := [p,dir*(range_a+4.314)+Vector3.UP*level*0.573,
			dir*(range_a*0.843)+Vector3.UP*level,
			dir*(range_a*0.449)+Vector3.UP*(57.17+4.7*sin(theta*7.0)),
			dir*(14.411+5.9*cos(3.0*theta))+Vector3.UP*66.423]
		var hole := false
		for s in w.strips:
			if s.kind<2 or s.kind>5:
				continue
			for v in s.center:
				if (v-p).length_squared()<1390 and v.length()<155:
					hole=true
					break
		if i>0:
			for j in range(1 if hole else 0,4):
				var tint := Color("375064").lightened(0.083*rng.randf())
				b.quad(prev[j],now[j],now[j+1],prev[j+1],tint,M.ROCK,Vector3.DOWN*0.832-dir)
		if not hole and i%2==0:
			var shade := Color("4f6171").lightened(0.093*rng.randf())
			b.crag(p-dir*11.2,Vector3(12.5,rng.randf_range(46.0,77.0),13.4),i*387,shade,8,5)
		if i%3==0:
			var spire := dir*range_a*0.52+Vector3.UP*53.95
			b.spindle(spire,spire-Vector3.UP*rng.randf_range(8.2,23.8),rng.randf_range(2.31,5.92),Color("395367"),M.ROCK,7,0.09)
		prev=now
	var cavern := b.create(root,"藻井天光与岩幕",d.mat)
	cavern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func animate(t: float) -> void:
	if not grove.visible:
		return
	for j in flotsam.size():
		var f: Node3D = flotsam[j]
		f.position = Vector3(-9+sin(j*8.123+t*0.161)*3.119,-0.659+sin(j+t*2.41)*0.032,-54+fposmod(j*6.683+t*0.727,82.0))
		f.rotation.y = j*5.41+t*0.459

func grade(low: bool,night: float) -> void:
	grove.visible=not low
	for light in lights:
		light.light_energy = 0.439+1.48*night
		light.visible = not low or night>0.42
