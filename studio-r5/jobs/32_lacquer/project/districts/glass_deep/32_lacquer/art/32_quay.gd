extends RefCounted

const C=preload("../core/32_chart.gd")
const M=preload("32_mesh.gd")
var root: Node3D
var mat: Material
var walk
var lamps := []
var details := []
var canal: MeshInstance3D
var stone: Color=Color("607278")

func build(site: Node3D,material: Material,water: Material,nav) -> void:
	root=site
	mat=material
	walk=nav
	banks()
	waterway(water)
	bridge()
	cavern()

func banks() -> void:
	var m=M.new()
	var trim=M.new()
	var slab=M.new()
	for shore in [C.SOUTH,C.NORTH]:
		var inland:=1. if shore==C.SOUTH else -1.
		var rear:=34. if shore==C.SOUTH else -178.
		var lip: float=C.half_width(shore)
		var row: Array=[-56.,-36.,-lip,-5.,5.,lip,36.,56.]
		for i in row.size()-1:
			var x0: float=row[i]
			var x1: float=row[i+1]
			for j in 3:
				var z1:=lerpf(shore,rear,j/3.)
				var z2:=lerpf(shore,rear,(j+1)/3.)
				walk.patch(slab,Vector3(x0,0,z1),Vector3(x1,0,z1),Vector3(x1,0,z2),Vector3(x0,0,z2),stone.darkened(.026*((i+j)%4)))
		face(m,trim,Vector3(-lip,0,shore),Vector3(lip,0,shore),Vector3(0,0,-inland))
		for side in [-1.,1.]:
			var point:=Vector3(3.68*side,0,shore+inland*.84)
			bollard(m,trim,point)
			m.lathe(point+Vector3.UP*.94,[[0.,.108],[.16,.18],[.33,.14],[.38,.075]],M.HONEY,M.LAMP)
			lamps.append([point+Vector3.UP*1.18,M.HONEY,6.8])
			walk.box(point+Vector3.UP*.68,Vector3(.66,1.36,.66))
			var x: float=side*5.
			var u:=Vector3(x,0,shore+inland*2.5)
			m.beam(u,u+Vector3.UP*6.1,.42,.44,M.OAK)
			m.beam(u+Vector3.UP*4.2,u+Vector3.UP*5.81-Vector3.BACK*inland*3.04,.26,.32,M.DARK)
			m.beam(u+Vector3.UP*5.88+Vector3.BACK*inland*.45,u+Vector3.UP*5.88-Vector3.BACK*inland*6.63,.28,.34,M.RED,M.LACQUER)
			m.line_sag(u+Vector3.UP*5.98-Vector3.BACK*inland*6.3,u+Vector3.UP*6.08,.39,.045,M.GILT)
			m.line_sag(u+Vector3.UP*5.99-Vector3.BACK*inland*6.55,u+Vector3.UP*.9-Vector3.BACK*inland*6.47,.02,.042,M.TUNG)
			m.hoop(u+Vector3.UP*.85-Vector3.BACK*inland*6.47,Vector3.RIGHT,.23,.051,M.CU,M.BRASS)
			for y in [.47,4.34,5.43]:
				trim.hoop(u+Vector3.UP*y,Vector3.UP,.267,.035,M.CU,M.BRASS,8)
			walk.box(u+Vector3.UP*3.05,Vector3(.46,6.1,.46))
		m.beam(Vector3(-5.5,6.14,shore+inland*2.5),Vector3(5.5,6.14,shore+inland*2.5),.44,.32,M.DARK)
		for j in 31:
			var x:=(j-15)*.229
			var a:=Vector3(x,.006,shore)
			m.quad(a,a+Vector3.RIGHT*.22,a+Vector3.RIGHT*.22+Vector3.BACK*inland*3.88,a+Vector3.BACK*inland*3.88,M.OAK.lightened(.033*(j%4)),M.WOOD)
	# 海床与栈岸共享分段，接应石没有水下重复面。
	for side in [-1.,1.]:
		for i in range(1,C.WIDTHS.size()):
			var a: Vector2=C.WIDTHS[i-1]
			var b: Vector2=C.WIDTHS[i]
			var p:=Vector3(side*a.y,0,a.x)
			var q:=Vector3(side*b.y,0,b.x)
			var dir:=Vector3(-side,0,0)
			face(m,trim,p,q,dir)
			for j in 3:
				var left:=j/3.
				var right:=(j+1)/3.
				var r:=Vector3(side*56.,0,p.z)
				var s:=Vector3(side*56.,0,q.z)
				walk.patch(slab,p.lerp(r,left),q.lerp(s,left),q.lerp(s,right),p.lerp(r,right),stone.darkened(.041*((i+j)%4)))
			if i not in [5,6,7,10]:
				var u:=p.lerp(q,.26)-dir*.65
				bollard(m,trim,u)
				walk.box(u+Vector3.UP*.45,Vector3(.65,.9,.65))
				var v:=p.lerp(q,.77)-dir*.65
				bollard(m,trim,v)
				walk.box(v+Vector3.UP*.45,Vector3(.65,.9,.65))
				m.line_sag(u+Vector3.UP*.71,v+Vector3.UP*.71,.23,.044,M.TUNG)
				walk.box(u.lerp(v,.5)+Vector3.UP*.54,Vector3(.102,.55,u.distance_to(v)),atan2(v.x-u.x,v.z-u.z))
	slab.place(root,"沉积台地",mat,false)
	m.place(root,"系缆岸与绞车",mat)
	details.append(trim.place(root,"水尺与铜箍",mat,false))

func face(m,trim,a: Vector3,b: Vector3,toward: Vector3) -> void:
	var down:=Vector3.DOWN*5.1
	m.quad(a,b,b+down,a+down,Color("53656a"),M.ROCK)
	walk.wall(a,b,b+down,a+down)
	var n:=ceili(a.distance_to(b)/1.86)
	for i in n:
		var p:=a.lerp(b,(i+.007)/n)
		var q:=a.lerp(b,(i+.993)/n)
		var h:=Vector3.DOWN*.47
		m.beam(p+h*.47,q+h*.47,.22,.47,stone.lightened(.025*(i%5)),M.SLATE,.074)
		var stain:=Vector3.DOWN*(.63+.033*sin(i*2.8103))
		var x:=toward*.015
		trim.quad(p+stain+x,q+stain+x,q+stain+x+Vector3.DOWN*.15,p+stain+x+Vector3.DOWN*.15,M.MOSS.darkened(.45),M.ROCK)
		if i%4==1:
			var c:=p+toward*.111
			trim.beam(c+Vector3.DOWN*.12,c+Vector3.DOWN*1.2,.101,.079,M.DARK)
			for j in 8:
				var u:=c+toward*.057+Vector3.DOWN*(.25+.092*j)
				trim.pipe(u,u+(q-p).normalized()*(.092 if j%2==0 else .062),.009,M.GILT,M.BRASS,5)

func bollard(m,trim,p: Vector3) -> void:
	m.lathe(p,[[0.,.33],[.19,.31],[.23,.21],[.61,.185],[.72,.23],[.78,.27],[.87,.27],[.91,.19]],M.DARK,M.WOOD,9)
	for y in [.26,.57,.82]:
		trim.hoop(p+Vector3.UP*y,Vector3.UP,.208 if y<.8 else .274,.032,M.CU,M.BRASS,10)
	var rope:=PackedVector3Array()
	for j in 34:
		var a:=j*.52
		rope.append(p+Vector3(.22*cos(a),.31+.0061*j,.22*sin(a)))
	trim.cord(rope,.027,M.TUNG,M.ROPE,5)

func surface_point(v: Vector3) -> Vector2:
	return Vector2(C.depth(Vector2(v.x,v.z)),minf(C.half_width(v.z)-absf(v.x),minf(C.SOUTH-v.z,v.z-C.NORTH)))

func waterway(water: Material) -> void:
	var m=M.new()
	var bed=M.new()
	var last:=PackedVector3Array()
	for i in 127:
		var z:=C.NORTH+i
		var w:=C.half_width(z)
		var row:=PackedVector3Array()
		for j in 33:
			var f:=(j-16.)/16.
			var x:=w*signf(f)*(1.-pow(1.-absf(f),1.42))
			row.append(Vector3(x,C.WATER,z))
		if i>0:
			for j in range(32):
				var a:=last[j]
				var b:=last[j+1]
				var c:=row[j+1]
				var d:=row[j]
				var ua:=surface_point(a)
				var ub:=surface_point(b)
				var uc:=surface_point(c)
				var ud:=surface_point(d)
				m.tri(a,b,c,M.TEAL,M.FOAM,ua,ub,uc)
				m.tri(a,c,d,M.TEAL,M.FOAM,ua,uc,ud)
				bed.quad(a-Vector3.UP*ua.x,b-Vector3.UP*ub.x,c-Vector3.UP*uc.x,d-Vector3.UP*ud.x,Color("867c5a"),M.SLATE)
		last=row
	canal=m.place(root,"清漆倒影渠",water,false)
	canal.layers=1<<16
	# 水面后可取真实床深。水下碰撞独立，步道查询不把渠底当路。
	M.solid(root,"沉砂床",bed.vertices,8)
	bed.place(root,"浅舌与渠底",mat,false)
	var bank=M.new()
	for i in 7:
		var p:=Vector3(13.8+1.2*sin(i*1.3),C.WATER-.82,-102.-i*2.23)
		bank.pipe(p,p+Vector3.UP*1.32,.049,M.OAK,M.WOOD,8)
		bank.lathe(p,[[.87,.15],[1.03,.21],[1.11,.14],[1.18,.08]],M.RED,M.LACQUER,9)
		bank.hoop(p+Vector3.UP*1.08,Vector3.UP,.173,.021,M.GILT,M.BRASS,10)
	bank.place(root,"东浅滩浮签",mat)

func bridge() -> void:
	var m=M.new()
	var trim=M.new()
	var z:=C.BRIDGE
	var line: Array=[-46.,-35.,-24.,-11.,0.,11.,24.,35.,46.]
	for i in range(1,line.size()):
		var x1: float=line[i-1]
		var x2: float=line[i]
		var a:=Vector3(x1,C.bridge_y(x1),z-2.92)
		var b:=Vector3(x2,C.bridge_y(x2),z-2.92)
		var d:=a+Vector3.BACK*5.84
		var c:=b+Vector3.BACK*5.84
		walk.patch(m,a,b,c,d,M.OAK.darkened(.24),M.WOOD)
		var drop:=Vector3.DOWN*(C.PIER_Y-C.SOFFIT)
		m.quad(a+drop,d+drop,c+drop,b+drop,M.DARK,M.WOOD)
		walk.wall(a+drop,d+drop,c+drop,b+drop)
		for side in [-1.,1.]:
			var p:=a if side<0 else d
			var q:=b if side<0 else c
			m.quad(p,q,q+drop,p+drop,M.RED,M.LACQUER)
			m.beam(p+drop*.66,q+drop*.66,.17,.11,M.CU,M.BRASS)
			for t in [.0,.25,.5,.75,1.]:
				if t==1. and i<line.size()-1:
					continue
				var u:=p.lerp(q,t)
				m.beam(u,u+Vector3.UP*1.12,.18,.18,M.RED,M.LACQUER)
				trim.lathe(u+Vector3.UP*1.07,[[0.,.15],[.09,.13],[.16,.064],[.18,.046]],M.CU,M.BRASS,8)
			for y in [.45,.98]:
				m.beam(p+Vector3.UP*y,q+Vector3.UP*y,.145,.14,M.RED,M.LACQUER)
			walk.wall(p+drop,q+drop,q+Vector3.UP*1.15,p+Vector3.UP*1.15)
			for k in 11:
				var u:=p.lerp(q,(k+.5)/11.)
				walk.box(u+Vector3.UP*.37,Vector3(absf(x2-x1)/11.+.005,1.58,.18),0.,false)
		var count:=ceili((x2-x1)/.38)
		for j in count:
			var p:=a.lerp(b,(j+.02)/count)+Vector3.UP*.009
			var q:=a.lerp(b,(j+.98)/count)+Vector3.UP*.009
			trim.quad(p,p+Vector3.BACK*5.84,q+Vector3.BACK*5.84,q,M.TUNG.darkened(.22+.054*(j%3)),M.WOOD)
	for side in [-1.,1.]:
		var center:=Vector3(side*10.9,0,z)
		var ring:=PackedVector3Array()
		var foot:=PackedVector3Array()
		var coords: Array=[[.55,3.5],[-.55,3.5],[-.95,3.1],[-.95,-3.1],[-.55,-3.5],[.55,-3.5],[.95,-3.1],[.95,3.1]]
		for pair in coords:
			var p:=center+Vector3(pair[0],0,pair[1])
			foot.append(p-Vector3.UP*5.)
			ring.append(p+Vector3.UP*C.SOFFIT)
		m.strip(foot,ring,Color("657074"),M.ROCK)
		m.cap(center+Vector3.UP*C.SOFFIT,ring,M.SHALE,M.ROCK)
		for j in 8:
			walk.wall(foot[j],foot[(j+1)%8],ring[(j+1)%8],ring[j])
		for end in [-1.,1.]:
			var lamp:=center+Vector3(0,.47,end*3.56)
			m.beam(lamp+Vector3.DOWN*.62,lamp+Vector3.UP*.77,.2,.25,M.RED,M.LACQUER)
			m.lathe(lamp,[[0.,.14],[.17,.25],[.36,.25],[.54,.126]],M.HONEY,M.LAMP,10)
			lamps.append([lamp+Vector3(0,.33,end*.32),M.HONEY,7.])
			var u:=Vector3(8.6*side,C.PIER_Y,z+end*2.88)
			m.lathe(u,[[1.11,.092],[1.26,.24],[1.66,.21],[1.83,.096]],M.HONEY,M.LAMP)
			m.pipe(u,u+Vector3.UP*1.14,.092,M.DARK,M.WOOD)
			lamps.append([u+Vector3.UP*1.53,M.HONEY,8.])
	m.place(root,"收帆桥",mat)
	details.append(trim.place(root,"桥板与望柱",mat))

func cavern() -> void:
	var m=M.new()
	var ore=M.new()
	# 原岩四壁按剖面掏出口，向内 7 米保持最近一线净空。
	for wall in [
		[Vector3(-56,0,0),Vector3.BACK,Vector3.LEFT,-178.,34.,[14.]],
		[Vector3(56,0,0),Vector3.BACK,Vector3.RIGHT,-178.,34.,[-23.]],
		[Vector3(0,0,-178),Vector3.RIGHT,Vector3.FORWARD,-56.,56.,[0.]],
		[Vector3(0,0,34),Vector3.RIGHT,Vector3.BACK,-56.,56.,[-33.,33.]]
	]:
		var base: Vector3=wall[0]
		var axis: Vector3=wall[1]
		var out: Vector3=wall[2]
		var lo: float=wall[3]
		var top: float=wall[4]
		for door: float in wall[5]:
			wall_strip(m,ore,base,axis,out,lo,door-6.)
			var rim:=PackedVector3Array()
			var hood:=PackedVector3Array()
			for v: Vector2 in C.RIM:
				var p:=base+axis*(door+v.x)+Vector3.UP*v.y
				rim.append(p)
				hood.append(p-out*.28)
			for i in range(1,5):
				var a:=rim[i]
				var b:=rim[i+1]
				var c: Vector3=base+axis*(door+C.RIM[i+1].x)+Vector3.UP*47.
				var d: Vector3=base+axis*(door+C.RIM[i].x)+Vector3.UP*47.
				m.quad(a,b,c,d,M.SHALE.darkened(.21),M.ROCK)
				walk.wall(a,b,c,d)
			m.cord(hood,.38,M.DARK,M.WOOD,8)
			ore.cord(hood,.408,M.CU,M.BRASS,7)
			for s in [-1.,1.]:
				var p: Vector3=base+axis*(door+s*5.54)-out*.56
				m.lathe(p,[[0.,.46],[.4,.51],[.67,.33],[6.64,.29],[7.,.48]],M.RED,M.LACQUER,9)
				var lit:=p-out*.41+Vector3.UP*3.4
				m.lathe(lit,[[0.,.135],[.23,.29],[.82,.26],[1.1,.14]],M.HONEY,M.LAMP,8)
				m.line_sag(lit+Vector3.UP*1.1,p+Vector3.UP*6.22,.1,.036,M.TUNG)
				lamps.append([lit,M.HONEY,10.])
				walk.box(p+Vector3.UP*3.45,Vector3(.93,6.9,.93))
			lo=door+6.
		wall_strip(m,ore,base,axis,out,lo,top)
	var prev:=PackedVector3Array()
	for j in 24:
		var row:=PackedVector3Array()
		for i in 14:
			var x:=lerpf(-56.,56.,i/13.)
			var z:=lerpf(-178.,34.,j/23.)
			var h:=47.+(7.2*cos(z*.07)+5.*sin(x*.31+z*.027)+4.8*sin(z*.48+x*.35))*sin(PI*i/13.)*sin(PI*j/23.)
			var p:=Vector3(x,h,z)
			row.append(p)
			if j>0 and i>0:
				m.quad(prev[i-1],prev[i],p,row[i-1],M.SHALE.darkened(.28+.034*((i+j)%4)),M.ROCK)
				if (j*13+i*3)%17==2:
					var d:=prev[i]+Vector3.DOWN*.25
					var e:=p+Vector3.DOWN*.37
					ore.quad(d,e,e+Vector3.RIGHT*.53,d+Vector3.RIGHT*.17,M.JADE.darkened(.35),M.LAMP)
				if (i*17+j*13)%7==0:
					var tip:=p+Vector3(1.,-6.-4.5*sin(i*4.+j),-1.8)
					m.pipe(p+Vector3.UP*.76,tip,2.23,M.SHALE.darkened(.17),M.ROCK,7,.085)
		prev=row
	m.place(root,"玄武岩拱窟",mat,false)
	details.append(ore.place(root,"孔雀石裂隙",mat,false))

func wall_strip(m,ore,base: Vector3,axis: Vector3,out: Vector3,lo: float,hi: float) -> void:
	var n:=maxi(2,ceili((hi-lo)/6.7))
	var prev:=PackedVector3Array()
	var bands:=[0.,2.8,5.6,9.4,14.7,19.,23.6,28.4,36.,41.,47.]
	for i in n+1:
		var t:=float(i)/n
		var a:=lerpf(lo,hi,t)
		var p:=base+axis*a
		var row:=PackedVector3Array()
		var k:=sin(t*PI)
		for j in bands.size():
			var y: float=bands[j]
			var e:=sin(PI*j/(bands.size()-1.))*k
			var dy:=e*(sin(a*.14+y*.27)*2.2+cos(a*.37-y*.45))
			var x:=e*(sin(a*.27+y*.44)*3.1-2.1)
			var v:=p+Vector3.UP*(y+dy)+out*x
			row.append(v)
			if i>0 and j>0:
				var tint:=M.SHALE.lightened(.037*(j%3)).darkened(.048*((i+j)%4))
				m.quad(prev[j-1],prev[j],v,row[j-1],tint,M.ROCK)
				walk.wall(prev[j-1],prev[j],v,row[j-1])
				if j in [1,3,6,8]:
					var u:=prev[j]-out*.19
					var w:=v-out*.19
					ore.quad(u,w,w-Vector3.UP*.22,u-Vector3.UP*.08,M.MOSS.lightened(.08*j),M.ROCK)
					if j==6 and i%5==3:
						ore.line_sag(u,w,.22,.058,M.JADE,M.LAMP)
		prev=row
