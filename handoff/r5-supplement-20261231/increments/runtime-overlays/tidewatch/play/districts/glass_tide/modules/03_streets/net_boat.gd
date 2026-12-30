extends Node3D
## 双缆系泊的小渔篷船。船体跟海面，桩与晒网架落在测得的海床上。
const Kit=preload("joinery.gd")
const Basket=preload("fish_basket.gd")
const BERTH:=Vector3(-130.4,0.,31.1)
const AZIMUTH:=.19
const HALF:=4.2
const HEMP:=Color("#ae8249")
const CANVAS:=Color("#ba965f")
const TEAL:=Color("#205755")
const TAR:=Color("#392c27")
const LINE:=Color("#d0b27e")
const POSTS:=[Vector3(-4.68,1.32,-1.12),Vector3(4.79,1.21,-1.04)]
const HOOKS:=[Vector3(-3.82,1.016,-.12),Vector3(3.82,1.016,-.12)]
var hull:=Node3D.new()
var lines:Array[MeshInstance3D]=[]
var depth:=PackedFloat32Array()
var contacts:=PackedVector3Array()
var lamp:OmniLight3D
var finish:Material


func build(host:Node3D,ground:Node3D)->void:
	finish=host._finish
	position=BERTH;rotation.y=AZIMUTH
	hull.name="竹篷与船体";add_child(hull)
	var art:=Kit.new()
	_planks(art)
	_awning(art)
	_fittings(art)
	var skin:=art.bake(hull,"篾篷乌舷",finish)
	skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var stock:=Basket.new()
	stock.basket(Vector3(1.47,.37,.18),.335,.686,2)
	stock.basket(Vector3(1.39,.37,-.51),.255,.585,1)
	var cargo:=stock.bake(hull,"收网鱼篓",finish)
	cargo.visibility_range_end=102.
	_jetty(ground)
	for contact:Vector3 in [Vector3(2.73,0,0),Vector3(-2.73,0,0),Vector3(0,0,.86),Vector3(0,0,-.86)]:
		var world:=transform*contact
		contacts.append(world)
		depth.append(ground.floor_height(world))
	for i in 2:
		var rope:=Kit.new();var pos:=Vector3.ZERO
		for j in 12:
			var f:=(j+1)/12.
			var q:=Vector3(f,-.20*4.*f*(1.-f),0)
			rope.rod(pos,q,.028,LINE,Kit.LINEN,6);pos=q
		lines.append(rope.bake(self,"头缆" if i else "艄缆",finish))
	lamp=OmniLight3D.new();lamp.name="船头纸灯"
	lamp.light_color=Color("#ffac54");lamp.omni_range=3.6;lamp.position=Vector3(2.96,1.78,.23)
	lamp.shadow_enabled=false;hull.add_child(lamp)
	float_on_sea(null)

func _side(t:float,k:int,s:float)->Vector3:
	var radius:=1.127*pow(maxf(.004,1.-t*t),.69)+.07
	var lift:=pow(absf(t),2.83)
	var lw:Vector2=[Vector2(-.38,.13),Vector2(-.17,.52),Vector2(.074,.77),Vector2(.31,.91),Vector2(.55,1.),Vector2(.67,1.04)][k]
	return Vector3(t*HALF,lw.x+lift*(.413+.081*t),s*radius*lw.y)

func _planks(k:Kit)->void:
	for i in 24:
		var u:=i/12.-1.;var v:=(i+1)/12.-1.
		for s:float in [-1.,1.]:
			for j in 5:
				var a:=_side(u,j,s);var b:=_side(v,j,s)
				var c:=_side(v,j+1,s);var d:=_side(u,j+1,s)
				k.quad(a,b,c,d,[TAR,TAR,Color("#78462c"),TEAL,Color("#9f3922")][j],Kit.WOOD)
				if j in [2,4]:k.rod(a,b,.021,HEMP,Kit.BAMBOO,5)
			var root:=_side(u,5,s);var end:=_side(v,5,s)
			k.rod(root,end,.071,TAR,Kit.WOOD,8)
			k.rod(root+Vector3.UP*.062,end+Vector3.UP*.062,.02,HEMP,Kit.BAMBOO,6)
			if i%3==1:k.bar(_side(u,2,s)*Vector3(1.,1.,.89),root-Vector3.BACK*s*.095,.057,.055,Kit.CEDAR)
		var a0:=_side(u,3,-1.);var a1:=_side(v,3,-1.)
		a0.y=maxf(.37,a0.y);a1.y=maxf(.37,a1.y)
		k.quad(a0,a1,a1*Vector3(1,1,-1),a0*Vector3(1,1,-1),Kit.CEDAR,Kit.WOOD)
	for s:float in [-1.,1.]:
		var tip:=_side(s,5,1.)
		k.rod(Vector3(tip.x,.04,0),Vector3(tip.x,tip.y+.15,0),.073,TAR,Kit.WOOD,8,.101)
		k.rod(Vector3(tip.x,tip.y+.086,0),Vector3(tip.x,tip.y+.148,0),.107,Kit.GOLD,Kit.BRASS,8)
		var ring:Vector3=HOOKS[0 if s<0 else 1]
		k.rod(ring-Vector3.UP*.46,ring+Vector3.UP*.131,.076,TAR,Kit.WOOD,8)
		k.rod(ring-Vector3.UP*.072,ring+Vector3.UP*.071,.092,LINE,Kit.LINEN,8)
	for t:float in [-.74,.56,.72]:
		var q:=_side(t,4,1.)
		k.bar(q,q*Vector3(1.,1.,-1.),.38,.09,Kit.CEDAR)

func _arch(f:float,t:float)->Vector3:
	var a:=PI*t
	return Vector3(-2.57+3.32*f,.69+1.49*sin(a)+.064*sin(PI*f),cos(a)*(.965+.226*f))

func _awning(k:Kit)->void:
	for i in 8:
		var f:=i/8.;var f2:=(i+1)/8.
		for j in 16:
			var t:=j/16.;var t2:=(j+1)/16.
			var a:=_arch(f,t);var b:=_arch(f,t2);var c:=_arch(f2,t2);var d:=_arch(f2,t)
			k.quad(a,d,c,b,CANVAS.darkened(.069*((i*3+j*5)%3)),Kit.BAMBOO)
			if i%2==0:k.rod(a,b,.042,TAR,Kit.WOOD,6)
			if i==7:k.rod(c,d,.054,TAR,Kit.WOOD,6)
			if j%4==0:k.rod(a,d,.029,HEMP,Kit.BAMBOO,5)
			if j==15:k.rod(b,c,.043,TAR,Kit.WOOD,6)
		# Half-rolled indigo cloth with a stitched binding at the door.
		var a:=_arch(.992,.18+i*.08);var b:=_arch(.992,.26+i*.08)
		var l:=Vector3(a.x+.021,1.64+.043*cos(i*.7854),a.z)
		var r:=Vector3(b.x+.021,1.64+.043*cos((i+1)*.7854),b.z)
		k.quad(a,b,r,l,TEAL,Kit.SAILCLOTH)
		k.rod(l,r,.027,LINE,Kit.LINEN,6)
	for s:float in [-1.,1.]:
		for f:float in [0.,.5,1.]:
			var base:=_arch(f,0. if s>0 else 1.)
			var cleat:=_side(base.x/HALF,4,s)
			k.rod(cleat,base+Vector3.UP*.15,.047,TAR,Kit.WOOD,6)
			k.rod(base-Vector3.UP*.016,base+Vector3.UP*.048,.054,LINE,Kit.LINEN,7)

func _fittings(k:Kit)->void:
	var post:=Vector3(2.96,.43,-.34)
	k.rod(post,post+Vector3.UP*2.32,.049,Kit.CEDAR,Kit.WOOD,8)
	k.rod(post+Vector3.UP*2.06+Vector3.FORWARD*.18,post+Vector3.UP*2.06+Vector3.BACK*.69,.037,Kit.CEDAR,Kit.WOOD,8)
	k.rod(post+Vector3.UP*1.74,post+Vector3.UP*2.06+Vector3.BACK*.36,.028,HEMP,Kit.BAMBOO,6)
	k.hang(Vector3(2.96,1.87,.23),.76)
	for y:float in [1.15,2.48,2.58]:k.rod(Vector3(2.96,y,-.34),Vector3(2.96,y+.067,-.34),.06,LINE,Kit.LINEN,8)
	# Ash scull with a flat, tapered blade lashed under the stern.
	var pivot:=Vector3(-2.78,1.02,.95)
	var end:=Vector3(-4.75,.36,1.64);var grip:=pivot+(pivot-end)*.36
	var d:=(end-pivot).normalized();var wing:=d.cross(Vector3.UP).normalized()
	k.rod(grip,end,.049,Kit.CEDAR,Kit.WOOD,8)
	var socket:=_side(-2.78/HALF,5,1.)
	k.rod(socket,pivot+Vector3.UP*.055,.061,TAR,Kit.WOOD,7)
	k.rod(pivot-d*.078,pivot+d*.078,.069,LINE,Kit.LINEN,8)
	k.quad(end-wing*.073,end+d*.80-wing*.133,end+d*.80+wing*.14,end+wing*.063,HEMP,Kit.WOOD)
	for j in 6:
		var q:=Vector3(1.4+.293*j,.76,.99-.069*j)
		k.rod(q-Vector3.UP*.16,q+Vector3.UP*.124,.101,LINE if j%2 else Kit.RED,Kit.LINEN,10,.074)
		k.rod(q-Vector3.UP*.032,q+Vector3.UP*.022,.102,TAR,Kit.LINEN,10)
		if j<5:k.rod(q,q+Vector3(.293,0,-.069),.019,LINE,Kit.LINEN,5)

func _jetty(ground:Node3D)->void:
	var k:=Kit.new()
	for q:Vector3 in POSTS+[Vector3(-2.65,3.17,-2.38),Vector3(2.31,3.07,-2.38)]:
		var base:=Vector3(q.x,ground.floor_height(transform*q)-.5,q.z)
		k.rod(base,q+Vector3.UP*.24,.128,TAR,Kit.WOOD,10,.104)
		k.rod(Vector3(q.x,.03,q.z),Vector3(q.x,.35,q.z),.136,Color("#395645"),Kit.WOOD,10,.132)
		for i in 3:
			var twist:=q+Vector3.UP*(i*.053-.067)
			k.rod(twist,twist+Vector3.UP*.046,.137,LINE,Kit.LINEN,10)
		k.rod(q+Vector3.UP*.174,q+Vector3.UP*.252,.117,Kit.RED,Kit.WOOD,10)
	var net:=Kit.new()
	var bamboo:=Vector3(-2.65,3.17,-2.38)
	var other:=Vector3(2.31,3.07,-2.38)
	k.rod(bamboo-Vector3.RIGHT*.32,other+Vector3.RIGHT*.32,.061,HEMP,Kit.BAMBOO,8)
	for j in 22:
		var a:=_knot(j,0);var b:=_knot(j+1,0)
		k.rod(a,b,.024,HEMP,Kit.LINEN,6)
		if j%3==0:
			var hook:=bamboo.lerp(other,j/22.)
			k.rod(hook,a,.019,HEMP,Kit.LINEN,6)
			k.rod(a-Vector3.UP*.062,a+Vector3.UP*.063,.068,Kit.RED if j%2 else LINE,Kit.LINEN,8)
		for n in 7:
			var c:=_knot(j,n);var d:=_knot(j+1,n+1);var e:=_knot(j+1,n);var f:=_knot(j,n+1)
			var u:=Vector3.UP*.014
			net.quad(c-u,c+u,d+u,d-u,TEAL,Kit.LINEN)
			net.quad(e-u,e+u,f+u,f-u,TEAL,Kit.LINEN)
		k.rod(_knot(j,7),_knot(j+1,7),.013,TAR,Kit.LINEN,5)
	k.bake(self,"晒网桩与浮子",finish)
	var curtain:=net.bake(self,"补网架",finish);curtain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.visibility_range_end=78.;curtain.visibility_range_end_margin=4.

func _knot(j:int,n:int)->Vector3:
	var f:=float(j)/22.;var down:=float(n)/7.
	return Vector3(-2.65+4.96*f+.09*sin(down*4.5),3.04-f*.1-.21*sin(f*PI)-down*(1.42+.33*sin(f*PI*4.)), -2.38+down*(.065+.13*sin(f*13.)))

func float_on_sea(ocean:Node3D)->void:
	if ocean:
		var a:float=ocean.height_over(contacts[0],depth[0]);var b:float=ocean.height_over(contacts[1],depth[1])
		var c:float=ocean.height_over(contacts[2],depth[2]);var d:float=ocean.height_over(contacts[3],depth[3])
		hull.position.y=(a+b+c+d)*.25
		hull.rotation=Vector3(-atan2(c-d,1.72),0,atan2(a-b,5.46))
	for i in 2:
		var move:Vector3=hull.transform*HOOKS[i]-POSTS[i]
		lines[i].transform=Transform3D(Basis(move,Vector3.UP,move.cross(Vector3.UP).normalized()),POSTS[i])

func contains(q:Vector3)->bool:
	if q.y>3.55 or q.distance_squared_to(BERTH)>8.*8.:return false
	var local:=transform.affine_inverse()*q
	if absf(local.x)<=5.06 and local.z>=-2.59 and local.z<=1.52:return true
	return local.x>=-5.62 and local.x<=-3.1 and local.z>=.84 and local.z<=2.12

