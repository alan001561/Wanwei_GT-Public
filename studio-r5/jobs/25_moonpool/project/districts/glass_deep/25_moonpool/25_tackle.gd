extends RefCounted

const A=preload("25_atlas.gd")
const L=preload("25_loom.gd")
const F=preload("25_fishery.gd")
const UP:=Vector3.UP
const SEAT:=F.SEAT
const LINE:=Color("ecf5cf")
const LACQUER:=Color("76422c")
const WRAP:=Color("b73f2a")
const REED:=Color("dea956")
const SILVER:=Color("accfcb")
const COPPER:=Color("ba773a")
const LIGHT:=Color("ffd272")
const JADE:=Color("549c90")
const NET:=Color("9fbeac")
var cache
var mat: ShaderMaterial
var base: Node3D
var rod: MeshInstance3D
var catch_mesh: MeshInstance3D
var float25: MeshInstance3D
var net: Node3D
var glimmer: Node3D
var rings: Array=[]
var mist: Array=[]
var splash: Array=[]
var active_hook:=false
var last_draw:=0.
var previous:=""
var simple:=false
var timer:=0.0
var beam_lines:=PackedVector3Array()

func make(parent: Node3D,works,material: ShaderMaterial,house) -> void:
	mat=material
	base=Node3D.new()
	base.name="25_提竿起网"
	parent.add_child(base)
	rod=MeshInstance3D.new()
	rod.name="25_弯弧竹竿"
	rod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rod.position=SEAT
	base.add_child(rod)
	catch_mesh=works.make(base,"fish0",F.SEAT,0,.81,118.)
	catch_mesh.name="25_随线成鱼"
	var buoy=L.new()
	buoy.turn(Vector3.ZERO,[Vector2(.005,-.099),Vector2(.036,-.068),Vector2(.048,.014),Vector2(.033,.056),Vector2(.008,.106)],LINE,L.GLAZE,12)
	buoy.beam(UP*.024,UP*.196,.018,WRAP,L.SILK,7,.012)
	buoy.beam(UP*.177,UP*.234,.021,LIGHT,L.FLAME,7,.009)
	buoy.hoop(UP*.038,.042,.042,.007,COPPER,L.BRASS)
	float25=buoy.hang(base,mat,"25_赤玉漂",83.)
	_net()
	glimmer=Node3D.new()
	glimmer.name="25_涨落水纹"
	base.add_child(glimmer)
	var water=L.new()
	water.hoop(Vector3.ZERO,1,1,.014,Color("d5eee1"),L.FOAM,42)
	var mold=water.make(mat)
	for i in 3:
		var item:=MeshInstance3D.new()
		item.mesh=mold
		item.name="25_涟"+str(i)
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glimmer.add_child(item)
		rings.append(item)
	var pearl=L.new()
	pearl.pod(Vector3.ZERO,Vector3(.023,.043,.023),Color("bbece3"),L.PEARL,7,4)
	var bead=pearl.make(mat)
	for i in 18:
		var drop:=MeshInstance3D.new()
		drop.name="25_跳水"+str(i)
		drop.mesh=bead
		drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glimmer.add_child(drop)
		splash.append(drop)
	# 蒸汽在锅口和分羹的桌面各有一条独立的上升轨迹。
	var plume=L.new()
	for j in 8:
		var t:=j/7.
		var drift:=Vector3(.13*sin(t*6.),.86*t,.04*cos(t*7.))
		var width:=(.046+.12*t)*(.67+.19*sin(t*7.))
		for s in [-1.,1.]:
			plume.vertex(drift+Vector3.RIGHT*width*s,Vector3.BACK,Color("ffeacc"),0,Vector2(.5+.5*s,t))
		if j>0: plume.stitch(2*j-2,2*j-1,2*j+1,2*j)
	var steam_mat:=ShaderMaterial.new()
	steam_mat.shader=preload("25_threads.gdshader")
	steam_mat.resource_name="25_米汤汽"
	var plume_mesh=plume.make(steam_mat)
	for i in 9:
		var wisp:=MeshInstance3D.new()
		wisp.name="25_起汽"+str(i)
		wisp.mesh=plume_mesh
		wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		house.houses.fire.add_child(wisp)
		mist.append(wisp)
	base.visible=false

func _net() -> void:
	net=Node3D.new()
	net.name="25_旋入抄网"
	base.add_child(net)
	var m=L.new()
	m.hoop(Vector3.ZERO,.456,.397,.018,COPPER,L.BRASS,28)
	m.hoop(UP*.029,.457,.398,.008,REED,L.SILK,28)
	m.beam(Vector3(.01,0,.377),Vector3(.431,.087,1.69),.03,LACQUER,L.WOOD,9,.044)
	for j in 7:
		var p:=Vector3(.38-.013*j,.074,1.54-.04*j)
		m.beam(p,p+Vector3(.007,0,.022),.047,WRAP,L.SILK,8)
	for j in 14:
		var t:=TAU*j/14
		var x:=Vector3(.45*cos(t),0,.388*sin(t))
		var q:=Vector3(.45*cos(t+PI+.44),0,.388*sin(t+PI+.44))
		m.scroll(x,q,Vector3(.049,-.674,.044),.005,NET,L.SILK,9)
	for j in 4:
		var r:=sqrt(1.-j*.22)
		m.hoop(-UP*(.052+.071*j),.441*r,.391*r,.005,NET,L.SILK,14)
	m.hang(net,mat,"25_苎网",74.)

func _rod(f) -> void:
	var m=L.new()
	var p: PackedVector3Array=f.bend_points()
	for i in p.size(): p[i]-=SEAT
	m.beam(Vector3(.788,.44,-.43),p[0],.036,COPPER,L.BRASS,8)
	m.beam(p[0]+Vector3(-.091,-.08,.44),p[0],.049,LACQUER,L.WOOD,10,.036)
	m.cable(p,.032,REED,L.WOOD,8,.006)
	for j in [0,2,4,7,10,13,16]:
		var r: float=.034-.00145*j
		m.beam(p[j],p[j].lerp(p[j+1],.4),r,WRAP,L.SILK,8)
		m.beam(p[j].lerp(p[j+1],.32),p[j].lerp(p[j+1],.46),r+.003,COPPER,L.BRASS,8)
	var pivot:=p[1]+Vector3(.0,-.12,-.042)
	m.beam(p[1],pivot,.022,COPPER,L.BRASS,6)
	m.beam(pivot-Vector3.RIGHT*.078,pivot+Vector3.RIGHT*.074,.085,LACQUER,L.WOOD,14)
	m.beam(pivot+Vector3.RIGHT*.076,pivot+Vector3.RIGHT*.092,.079,COPPER,L.BRASS,14)
	m.beam(pivot-Vector3.RIGHT*.049,pivot+Vector3.RIGHT*.049,.091,LINE,L.SILK,14)
	var a: float=timer*(9.7 if f.phase==F.REEL else .48)
	var tangent:=Vector3(0,.098*cos(a),.098*sin(a))
	m.beam(pivot+Vector3.RIGHT*.099,pivot+Vector3.RIGHT*.105+tangent,.009,SILVER,L.BRASS,6)
	m.beam(pivot+Vector3.RIGHT*.105+tangent,pivot+Vector3.RIGHT*.164+tangent,.015,LACQUER,L.WOOD)
	var line: PackedVector3Array=f.line_points()
	beam_lines=line.duplicate()
	for i in line.size(): line[i]-=SEAT
	if not line.is_empty():
		var tone:=LINE if f.pull<.735 else Color("ff9d56")
		m.cable(line,.0056,tone,L.PEARL,5,.0038)
	elif f.ripple=="break" and f.ripple_age<.53:
		var q:=p[-1]+Vector3(.302*sin(f.ripple_age*14.),-.81,.11)
		m.scroll(p[-1],q,p[-1]+Vector3(-.34,-.4,.09),.005,LINE,L.SILK,7)
	rod.mesh=m.make(mat)

func advance(f,cheap: bool,focus: Vector3) -> void:
	timer=f.clock
	simple=cheap
	var sitting: bool=f.in_seat()
	base.visible=(sitting or f.ripple_age<1.68) and focus.distance_squared_to(SEAT)<130.*130.
	rod.visible=sitting
	if sitting and (previous!=f.phase or absf(timer-last_draw)>=(.049 if cheap else .021)):
		_rod(f)
		last_draw=timer
	previous=f.phase
	float25.visible=f.on_line()
	if float25.visible: float25.position=f.lure()
	catch_mesh.visible=f.phase in [F.REEL,F.NEAR,F.LIFT,F.BITE]
	if catch_mesh.visible:
		var pop: float=.068*cos(11*timer) if f.phase==F.REEL else .0
		catch_mesh.position=f.lure()+Vector3(-.16,-.09+pop,0)
		catch_mesh.rotation=Vector3(.35*sin(8*timer),-.14+.59*sin(timer*2.7),pop*2.32)
	net.visible=f.phase==F.LIFT or f.phase==F.NEAR
	if net.visible:
		var t: float=f.landing if f.phase==F.LIFT else 0.
		var at: Vector3=f.lure()
		var swing:=1.-smoothstep(.0,.315,t)
		net.position=at+Vector3(-.16+.82*swing,.012+.22*swing,-.12*swing)
		net.rotation=Vector3(.66*swing,-.36*swing,.77*swing)
		if f.phase==F.LIFT:
			catch_mesh.rotation.z=sin(15.*timer)*.16*(1.-t)
	glimmer.position=f.ripple_at+UP*.077
	glimmer.visible=f.ripple_age<1.62
	if glimmer.visible:
		for i in rings.size():
			var t: float=f.ripple_age-.139*i
			var ring: MeshInstance3D=rings[i]
			ring.visible=t>=.0 and t<1.16 and (i==0 or f.ripple!="empty")
			if not ring.visible: continue
			var rad:=.11+t*(1.77-.165*i)
			ring.scale=Vector3(rad,.73,rad*(.87+.042*i))
			ring.position.y=.011*i
		for i in splash.size():
			var f1: float=f.ripple_age/.344
			var drop: MeshInstance3D=splash[i]
			drop.visible=f1<1. and (i<4 or (f.ripple!="empty" and not cheap))
			if not drop.visible: continue
			var span:=.14+.61*f1*(1.+.42*sin(i*.61))
			var amp:=.38 if f.ripple=="empty" else .77
			drop.position=Vector3(span*cos(i*2.4),sin(PI*f1)*amp*(.77+.32*cos(i)),span*sin(i*2.4))
			drop.scale=Vector3.ONE*(1.-f1*.86)
	for i in mist.size():
		var w: MeshInstance3D=mist[i]
		w.visible=focus.distance_squared_to(Vector3(8154,-236,-29))<63.*63. and ((f.level>=2 and i>=4) or (i<4 and (f.phase==F.COOK or f.level>=1))) and (not cheap or i%3==0)
		if not w.visible: continue
		var phase:=fmod(timer*.72+i*.271,1.)
		var home:=Vector3(0,1.19,-1.72) if i<4 else Vector3(-1.98+(.308 if i%2 else -.308),.944,-2.286)
		var r:=1. if i<4 else .49
		w.position=home+Vector3(.128*sin(timer*.55+i*1.21),phase*.66,.131*cos(i))*r
		w.rotation.y=.28*sin(timer*1.5+i*.83)+i*.71
		w.scale=Vector3.ONE*(.042+.69*sin(PI*phase))*r
