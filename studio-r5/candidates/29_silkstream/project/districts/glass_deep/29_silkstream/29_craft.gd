extends RefCounted
## 织坊共用细部，所有尺寸以米计。
const M = preload("29_mesh.gd")

static func lamp(b: M, top: Vector3, scale: float=1.0, red: bool=true) -> void:
	var p := top-Vector3.UP*0.74*scale
	var prev := b.frame
	b.frame = prev*Transform3D(Basis.IDENTITY,p)
	var s := scale
	b.spindle(Vector3.UP*0.49*s,Vector3.UP*0.74*s,0.012*s,M.GOLD,M.ROPE,5)
	var h := [[0,0.02],[0.116,0.02],[0.194,0.11],[0.218,0.25],[0.194,0.4],[0.12,0.49],[0.0,0.49]]
	for a in h:
		a[0]*=s
		a[1]*=s
	b.turn(Vector3.ZERO,h,Color("ef6337") if red else Color("ffca76"),M.LAMP,10)
	for y in [0.023,0.482]:
		b.spindle(Vector3.UP*(y-0.025)*s,Vector3.UP*(y+0.025)*s,0.134*s,M.DARK,M.WOOD,10)
		b.rim(Vector3.UP*y*s,Vector3.UP,0.139*s,0.009*s,0.012*s,M.GOLD,M.COPPER,10)
	for i in 5:
		var dir := Vector3(sin(TAU*i/5),0,cos(TAU*i/5))*s
		b.cord([dir*0.118+Vector3.UP*0.045*s,dir*0.224+Vector3.UP*0.245*s,dir*0.12+Vector3.UP*0.47*s],0.006*s,M.RED,M.ROPE,4)
	b.spindle(Vector3.ZERO,Vector3.DOWN*0.08*s,0.024*s,M.GOLD,M.COPPER,6)
	b.spindle(Vector3.DOWN*0.07*s,Vector3.DOWN*0.23*s,0.018*s,M.RED,M.ROPE,7,0.042*s)
	b.frame = prev

static func post_lamp(b: M, at: Vector3, normal: Vector3, scale: float=1.0,red: bool=false) -> void:
	var summit := at+Vector3.UP*2.72*scale
	b.beam(at,summit,0.134*scale,0.134*scale,M.CEDAR)
	b.spindle(at-Vector3.UP*0.13,at+Vector3.UP*0.32*scale,0.215*scale,M.SLATE,M.STONE,7,0.144*scale)
	b.beam(summit-normal*0.18*scale,summit+normal*0.83*scale+Vector3.UP*0.07,0.12*scale,0.105*scale,M.RED)
	b.beam(summit-Vector3.UP*0.48*scale,summit+normal*0.46*scale,0.074,0.074,M.TEA)
	lamp(b,summit+normal*0.706*scale,scale,red)

static func grass(b: M,at: Vector3,seed_value: int,scale: float=1.0,reeds: bool=false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value*313+218
	for j in 8:
		var a := rng.randf_range(0,TAU)
		var dir := Vector3(cos(a),0,sin(a))
		var base := at+dir*rng.randf_range(0.04,0.16)*scale
		var point := base+dir*rng.randf_range(0.18,0.47)*scale
		var tint := M.MOSS.lerp(Color("bacc70"),rng.randf_range(0.03,0.72))
		b.leaf(base,point+Vector3.UP*rng.randf_range(0.19,0.62)*scale,0.043*scale,Vector3.UP*rng.randf_range(0.135,0.31)*scale,tint)
		if reeds and j%3==0:
			var top := base + (dir*0.2+Vector3.UP*rng.randf_range(0.92,1.35))*scale
			b.spindle(base,top,0.009*scale,M.BAMBOO,M.LEAF,4,0.006,false)
			b.spindle(top,top+(Vector3.UP*0.18+dir*0.045)*scale,0.024*scale,M.MILK,M.LEAF,5,0.009)

static func bamboo(b: M,at: Vector3,seed_value: int,scale: float=1.0,gold: bool=false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 170824 + seed_value*197
	for j in 3:
		var a := rng.randf_range(0,TAU)
		var dir := Vector3(cos(a),0,sin(a))
		var h := rng.randf_range(3.8,6.2)*scale
		var base := at + dir*rng.randf_range(0.2,0.48)*scale
		var tip := base+(dir*rng.randf_range(0.02,0.23)+Vector3.UP)*h
		var col := Color("bd8b3e") if gold else Color("607c48")
		b.spindle(base,tip,0.071*scale,col,M.WOOD,7,0.028*scale)
		for i in range(1,9):
			var t := i/9.0
			var node := base.lerp(tip,t)
			b.spindle(node,node+Vector3.UP*0.034*scale,(0.08-0.04*t)*scale,col.lightened(0.23),M.WOOD,6,-1.0,false)
			if i<4:
				continue
			var side := Vector3(sin(a+i*2.31),0,cos(a+i*2.31))
			var branch := node+(side*(1.3-0.58*t)+Vector3.UP*rng.randf_range(0.44,1.28))*scale
			b.spindle(node,branch,0.02*scale,col,M.WOOD,5,0.006,false)
			for k in 6:
				var twig := node.lerp(branch,0.27+0.14*k)
				var leaf_dir := (side+side.cross(Vector3.UP)*rng.randf_range(-1.8,1.8)).normalized()
				var color := Color("eab452") if gold else M.MOSS
				b.leaf(twig,twig+(leaf_dir*rng.randf_range(0.32,0.56)+Vector3.DOWN*0.22)*scale,0.059*scale,Vector3.UP*0.134*scale,color.lightened(rng.randf()*0.16))

static func vase(b: M,at: Vector3,s: float,tint: Color,twine: bool=true) -> void:
	var profile := [[0,0],[0.165,0],[0.186,0.042],[0.248,0.26],[0.234,0.369],[0.159,0.445],[0.122,0.453],[0.123,0.491],[0.146,0.504],[0.144,0.528],[0.1,0.527],[0.094,0.397],[0.0,0.368]]
	for row in profile:
		row[0] *= s
		row[1] *= s
	b.turn(at,profile,tint,M.PORCELAIN,14)
	if twine:
		for j in 3:
			b.rim(at+Vector3.UP*(0.447+j*0.014)*s,Vector3.UP,(0.163-j*0.012)*s,0.017*s,0.012*s,M.TEA,M.ROPE,14)

static func spool(b: M,center: Vector3,axis: Vector3,length: float,radius: float,tint: Color) -> void:
	var v := axis.normalized()
	var a := center-v*length*0.5
	var z := center+v*length*0.5
	b.spindle(a-v*0.046,z+v*0.046,radius*0.35,M.TEA,M.WOOD,10)
	b.spindle(a,z,radius*0.81,tint,M.ROPE,14)
	for k in 7:
		b.rim(a.lerp(z,(k+0.5)/7),v,radius*0.835,0.01,0.008,tint.lightened(0.16),M.ROPE,10)
	for p in [a,z]:
		b.spindle(p-v*length*0.071,p+v*length*0.071,radius,M.CEDAR,M.WOOD,12)

static func bench(b: M,base: Vector3,length: float,height: float,depth: float,red: bool=false) -> void:
	var h := height-0.085
	var t := M.RED if red else M.CEDAR
	for x in [-1,1]:
		for z in [-1,1]:
			var leg := Vector3(x*(length*0.5-0.105),0,z*(depth*0.5-0.096))
			b.beam(base+leg,base+leg*0.92+Vector3.UP*h,0.079,0.089,t)
		b.timber(base+Vector3(x*(length*0.5-0.146),h*0.67,0),Vector3(0.098,0.076,depth-0.086),M.DARK)
	b.timber(base+Vector3.UP*(h-0.069),Vector3(length-0.17,0.111,depth-0.132),t)
	for i in 4:
		b.timber(base+Vector3(0,height-0.0425,depth*(i-1.5)*0.25),Vector3(length,0.085,depth*0.25-0.005),M.TEA.darkened(0.042*i))

static func bowl(b: M,base: Vector3,tint: Color,s: float=1.0,food: bool=true) -> void:
	var prof := [[0.046,0],[0.059,0],[0.062,0.014],[0.117,0.055],[0.13,0.095],[0.123,0.102],[0.116,0.098],[0.097,0.059],[0.046,0.023],[0,0.023]]
	for pt in prof:
		pt[0]*=s
		pt[1]*=s
	b.turn(base,prof,tint,M.PORCELAIN,16)
	b.rim(base+Vector3.UP*0.094*s,Vector3.UP,0.132*s,0.008*s,0.009*s,M.GOLD,M.COPPER,16)
	if food:
		b.spindle(base+Vector3.UP*0.05*s,base+Vector3.UP*0.085*s,0.109*s,Color("ebae58"),M.PORCELAIN,12)
		for i in 5:
			var a := 1.25*i
			var p := base+Vector3(cos(a)*0.059,0.086,sin(a)*0.06)*s
			b.spindle(p,p+Vector3.UP*0.034*s,0.034*s,M.MILK,M.PORCELAIN,7,0.021*s)
			b.leaf(p+Vector3.UP*0.025*s,p+Vector3(0.02,0.045,0.032)*s,0.012*s,Vector3.UP*0.011*s,M.MOSS)

static func meal_box(b: M,c: Vector3,s: float,tint: Color=M.RED) -> void:
	for k in 3:
		var h := k*0.094*s
		b.timber(c+Vector3.UP*(h+0.046*s),Vector3(0.47,0.091,0.348)*s,tint,M.LACQUER,Basis.IDENTITY,0.05*s)
		b.timber(c+Vector3.UP*(h+0.084*s),Vector3(0.478,0.012,0.36)*s,M.GOLD,M.COPPER,Basis.IDENTITY,0.058*s)
	b.timber(c+Vector3.UP*0.295*s,Vector3(0.484,0.032,0.366)*s,M.DARK,M.LACQUER)
	b.rim(c+Vector3.UP*0.307*s,Vector3.BACK,0.092*s,0.015*s,0.025*s,M.GOLD,M.COPPER,10,0.0,PI)
