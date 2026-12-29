extends RefCounted

const M=preload("32_mesh.gd")
const K=preload("../core/32_keel.gd")
const C=preload("../core/32_chart.gd")
const COATS := [Color("982322"),Color("174b4c"),Color("a95026")]
const TIMBERS := [Color("df9e59"),Color("af623c"),Color("c58955")]
const SECTION := [
	Vector2(.045,.00),Vector2(.38,.06),Vector2(.74,.26),Vector2(.90,.49),
	Vector2(.96,.69),Vector2(1.,.92),Vector2(.98,1.)
]

static func rise(t: float,i: int) -> float:
	return .62+pow(absf(t),3.)*(.57 if t<0 else .37)+(.14 if i==2 else 0.)

static func section(t: float,layer: int,side: float,i: int) -> Vector3:
	var spec: Array=K.TYPES[i]
	var p: Vector2=SECTION[layer]
	var y0 := -float(spec[3])+.045+pow(absf(t),3.)*.28
	return Vector3(side*K.outline(t,i)*p.x,lerpf(y0,rise(t,i),p.y),float(spec[1])*.5*t)

static func brass_drop(m,p: Vector3,normal: Vector3,r: float) -> void:
	m.pipe(p,p+normal*.018,r,M.CU,M.BRASS,7,r*.84)
	m.pipe(p+normal*.018,p+normal*.026,r*.84,M.GILT,M.BRASS,7,.4*r)

static func shell(model: int,paint: int,raw: bool,lod: bool,join: int) -> RefCounted:
	var m=M.new()
	var timber: Color=TIMBERS[model]
	var red: Color=timber.darkened(.18) if raw else COATS[paint]
	var n := 12 if lod else 28
	var keel := PackedVector3Array()
	for i in n+1:
		var t := 2.*i/n-1.
		var foot := section(t,0,0.,model)
		keel.append(foot)
		if i!=0:
			var s := 2.*(i-1)/n-1.
			m.quad(section(s,0,-1.,model),section(t,0,-1.,model),section(t,0,1.,model),section(s,0,1.,model),M.DARK,M.WOOD)
			if absf(t)<.87:
				var y := .36+.06*pow(absf(t),3.)
				var s0 := s+.0025
				var t0 := t-.0025
				var x1 := K.outline(s0,model)*.94
				var x2 := K.outline(t0,model)*.94
				var l: float=K.TYPES[model][1]*.5
				m.batch=i*.17
				m.quad(Vector3(-x1,y,s0*l),Vector3(x1,y,s0*l),Vector3(x2,y,t0*l),Vector3(-x2,y,t0*l),timber.darkened(.13+.045*(i%3)),M.WOOD)
	for side in [-1.,1.]:
		var rim := PackedVector3Array()
		var trim := PackedVector3Array()
		var waist := PackedVector3Array()
		var last := PackedVector3Array()
		for i in n+1:
			var t := 2.*i/n-1.
			var current := PackedVector3Array()
			for layer in SECTION.size():
				current.append(section(t,layer,side,model))
			rim.append(current[-1])
			trim.append(current[5]+Vector3(side*.012,0,0))
			waist.append(current[3]+Vector3(side*.008,0,0))
			if i>0:
				for l in SECTION.size()-1:
					m.batch=l*.41
					var color: Color=[M.DARK,red.darkened(.40),red.darkened(.20),red,red.lightened(.045),timber][l]
					m.quad(last[l],current[l],current[l+1],last[l+1],color,M.WOOD if raw or l==5 else M.LACQUER,Vector2(i*.18,l*.22))
				var inside := Vector3(-side*.07,-.015,0)
				var below := Vector3(-side*.13,-.34,0)
				m.quad(last[-1]+inside,current[-1]+inside,current[-1]+below,last[-1]+below,timber.darkened(.25),M.WOOD)
			if not lod and i%2==0 and i>0 and i<n:
				var stud: Vector3=current[4].lerp(current[5],.55)
				brass_drop(m,stud,Vector3.RIGHT*side,.024)
				m.beam(current[4]+Vector3(-side*.095,-.05,0),current[-1]+Vector3(-side*.07,0,0),.067,.075,timber.darkened(.32))
			last=current
		m.cord(rim,.061,M.DARK if not raw else timber,M.LACQUER if not raw else M.WOOD,7)
		m.cord(trim,.017,M.CU,M.BRASS,5)
		m.cord(waist,.019,timber.darkened(.2),M.WOOD,5)
	m.cord(keel,.045,M.DARK,M.WOOD,8)
	for end in [-1.,1.]:
		var edge := PackedVector3Array()
		for j in SECTION.size():
			edge.append(section(end,j,-1.,model))
		for j in range(SECTION.size()-1,-1,-1):
			edge.append(section(end,j,1.,model))
		var bow := section(end,6,0,model)
		m.cap(section(end,3,0,model),edge,red,M.LACQUER)
		var tip := bow+Vector3(0,.09,end*.125)
		m.cord(PackedVector3Array([section(end,0,0,model),section(end,4,0,model)+Vector3(0,0,end*.08),tip]),.067,M.CU,M.BRASS,7)
		var deck := PackedVector3Array()
		for j in range(5):
			var t: float=end*lerpf(.77,1.,j/4.)
			var a := section(t,6,1.,model)
			var b := section(t,6,-1.,model)
			if j>0:
				m.quad(deck[0],a,b,deck[1],timber,M.WOOD)
			deck=PackedVector3Array([a,b])
		if not lod:
			var beam := section(end*.72,6,1.,model)
			m.beam(Vector3(-beam.x,.52,beam.z),Vector3(beam.x,.52,beam.z),.23,.08,timber)
			m.hoop(tip+Vector3(0,.085,0),Vector3.RIGHT,.089,.015,M.CU,M.BRASS,12)
	if not lod:
		for z in [-.36, .43]:
			var w := K.outline(z*.32,model)*.83
			for side in [-1.,1.]:
				var p := Vector3(w*side,.428,z)
				m.plank(p,Vector3(.21,.11,.20),timber.darkened(.17))
				if join==0:
					m.quad(p+Vector3(-.083,.058,-.09),p+Vector3(.083,.058,-.09),p+Vector3(.042,.058,.09),p+Vector3(-.042,.058,.09),red,M.LACQUER)
				elif join==1:
					m.plank(p+Vector3.UP*.06,Vector3(.073,.018,.23),M.CU,M.BRASS)
				else:
					m.pipe(p-Vector3.RIGHT*.12,p+Vector3.RIGHT*.12,.038,M.CU,M.BRASS)
		if model==1:
			for s in [-1.,1.]:
				m.beam(Vector3(.94*s,.63,-1.74),Vector3(.94*s,.63,1.74),.084,.085,M.OAK)
		elif model==2:
			for z in [1.16,1.9]:
				var fan := PackedVector3Array()
				for j in 15:
					var t := PI*j/14.
					fan.append(Vector3(cos(t)*.88,.71+sin(t)*1.10,z))
				m.cord(fan,.039,timber,M.WOOD)
			for i in 10:
				var t := PI*(i+2)/14.
				var u := PI*(i+3)/14.
				var a := Vector3(cos(t)*.88,.71+sin(t)*1.10,1.12)
				var b := Vector3(cos(u)*.88,.71+sin(u)*1.10,1.12)
				m.quad(a,b,b+Vector3.BACK*.82,a+Vector3.BACK*.82,M.TEAL if i%3 else M.SILK,M.LINEN)
	return m

static func rigging(model: int,gear: Array,damaged: bool) -> RefCounted:
	var m=M.new()
	var r := K.outline(0,model)
	var stern: float=K.TYPES[model][1]*.5
	for side in [-1.,1.]:
		for u in [-.42,.17,.5]:
			var p := section(u,5,side,model)
			if gear[4]==1:
				m.hoop(p+Vector3(side*.072,-.085,0),Vector3.RIGHT,.13,.046,M.OAK,M.ROPE,11)
				m.line_sag(p+Vector3(-side*.08,.11,0),p+Vector3(side*.129,-.03,0),.018,.016,M.SILK)
			else:
				m.cord(PackedVector3Array([section(u-.06,4,side,model),p+Vector3(.012*side,-.11,0),section(u+.07,4,side,model)]),.062,M.TUNG,M.ROPE,7)
		var shaft := Vector3(side*(r-.09),.72,.12)
		m.hoop(shaft,Vector3.BACK,.074,.018,M.CU,M.BRASS,12)
		m.pipe(shaft-Vector3.BACK*1.12,shaft+Vector3.BACK*1.41,.026,M.TUNG,M.WOOD)
		for j in 1+int(gear[0]):
			var a:=shaft+Vector3(side*(j*.06-.04),0,1.19)
			m.beam(a,a+Vector3(side*(j*.042),-.052,.64),.092,.048,M.RED if gear[0] else M.OAK,M.LACQUER)
		if damaged:
			for j in 4:
				var a:=Vector3(side*(r*.999),.43,float(j)*.032)
				m.pipe(a,a+Vector3(side*.01,.08,.07),.007,M.TUNG,M.WOOD,4)
	var rudder := Vector3(0,.18,stern+.22)
	m.pipe(rudder-Vector3.UP*.4,rudder+Vector3.UP*.8,.047,M.DARK,M.WOOD)
	m.beam(rudder,rudder+Vector3(0,-.39,.19),.11,.26,M.CU if gear[1] else M.RED,M.BRASS if gear[1] else M.LACQUER)
	m.beam(rudder+Vector3.UP*.73,rudder+Vector3(0,.58,-.91),.07,.07,M.OAK)
	if gear[1]:
		m.beam(rudder,rudder+Vector3(0,-.08,.25),.086,.10,M.CU,M.BRASS)
	for x in [-.43,.43]:
		m.beam(Vector3(x,.43,.54),Vector3(x,.43,2.07),.073,.11,M.DARK)
	for i in (5 if gear[5] else 3):
		var z := .55+i*(.34 if gear[5] else .68)
		m.beam(Vector3(-.54,.48,z),Vector3(.54,.48,z),.09,.075,M.TUNG)
	var lamp := Vector3(0,rise(-.84,model)+.14,-stern*.86)
	m.pipe(lamp-Vector3.UP*.18,lamp,.034,M.DARK,M.WOOD)
	m.lathe(lamp,[[0.,.062],[.05,.123],[.17,.151],[.25,.073]],M.JADE if gear[3] else M.HONEY,M.LAMP,10)
	m.lathe(lamp,[[.24,.18],[.285,.092],[.34,.031]],M.CU,M.BRASS,10)
	m.hoop(lamp+Vector3.UP*.365,Vector3.BACK,.042,.012,M.CU,M.BRASS,10)
	return m

static func cargo(p: Vector3,count: int) -> RefCounted:
	var m=M.new()
	for i in count:
		var offset := p+Vector3(((i%3)-1)*.286+(i/3)*.125,(i/3)*.243,0)
		for j in 3:
			var a := offset+Vector3(-.065+.13*(j%2)+.065*(j/2),.09+.11*(j/2),-.52+.034*((j+i)%3))
			var b := a+Vector3.BACK*(1.05-.03*(i%2))
			m.pipe(a,b,.062,Color("815438").lightened(.04*(j+i)),M.WOOD,10,.069)
			m.pipe(a-Vector3.BACK*.003,a,.051,M.TUNG,M.WOOD,9)
			m.pipe(b,b+Vector3.BACK*.003,.054,M.TUNG,M.WOOD,9)
		for z in [-.31,.32]:
			m.hoop(offset+Vector3(0,.124,z),Vector3.BACK,.144,.019,M.SILK,M.ROPE,10)
	return m

static func silk_at(a: float,b: float,cut: int) -> Vector3:
	var half := lerpf(.985,.84 if cut==0 else .47,b)
	return Vector3(a*half+.14*b*cut,.37+2.41*b+.15*a*b*cut,-.11-.29*(1.-a*a)*sin(PI*b)-.1*a)

static func pennant(cut: int,motif: int) -> RefCounted:
	var m=M.new()
	var bg := M.SILK if cut==0 else Color("205258")
	var accent := M.RED if cut==0 else M.GILT
	for i in 14:
		for j in 12:
			var a := i/7.-1.
			var b := j/12.
			var c := (i+1)/7.-1.
			var d := (j+1)/12.
			var col := bg.lightened(.04*(i%2))
			if j==0 or i in [0,13]:
				col=accent if j==0 else M.TUNG
			m.quad(silk_at(a,b,cut),silk_at(c,b,cut),silk_at(c,d,cut),silk_at(a,d,cut),col,M.LINEN)
	for j in [0,4,8,12]:
		var a := silk_at(-1,j/12.,cut)
		var b := silk_at(1,j/12.,cut)
		m.pipe(a,b,.023,M.TUNG,M.WOOD,6)
		m.pipe(a,a+(a-b)*.052,.027,M.CU,M.BRASS,6)
		m.pipe(b,b+(b-a)*.052,.027,M.CU,M.BRASS,6)
	for side in [-1.,1.]:
		var line := PackedVector3Array()
		for j in 21:
			line.append(silk_at(side,j/20.,cut))
		m.cord(line,.013,M.SILK,M.ROPE,4)
		var ring := PackedVector3Array()
		for i in 48:
			var t := TAU*i/48.
			var x := cos(t)*.61
			var y := .52+sin(t)*.21
			ring.append(silk_at(x,y,cut)+Vector3.BACK*.018*side)
		m.cord(ring,.015,accent,M.LINEN,4,true)
		for j in 3:
			var thread := PackedVector3Array()
			for i in 28:
				var t := i/27.
				var x := -.43+.86*t
				var y := .45+.055*j+.027*sin(TAU*t-.73*j)
				if motif==1:
					x=cos(t*TAU*1.35+j*TAU/3.)*t*.52
					y=.52+sin(t*TAU*1.35+j*TAU/3.)*t*.178
				elif motif==2:
					x=cos(t*TAU)*(.14+.041*j)+.245*(j-1.)+sin(t*TAU)*.058
					y=.51+sin(t*TAU)*(.134 if j==1 else .092)
				thread.append(silk_at(x,y,cut)+Vector3.BACK*.022*side)
			m.cord(thread,.021,accent,M.LINEN,5)
	return m

static func outfit(root: Node3D,mat: Material,e: Dictionary,k,low: bool) -> void:
	var hull=shell(k.kind,e.lacquer,e.stage<4,low,e.joint)
	hull.place(root,"舷壳",mat)
	if e.stage<4:
		return
	rigging(k.kind,k.fittings,k.health<100).place(root,"舵桨灯架",mat)
	var foot := Vector3(0,.81,-.94)
	var base=M.new()
	base.lathe(foot,[[-.47,.096],[-.395,.139],[-.34,.10],[-.035,.076],[0.,.084]],M.OAK,M.WOOD)
	base.hoop(foot-Vector3.UP*.02,Vector3.UP,.081,.018,M.CU,M.BRASS,12)
	base.place(root,"桅座",mat)
	var top := Node3D.new()
	top.name="32_升降桅"
	root.add_child(top)
	top.position=foot
	var mast=M.new()
	mast.lathe(Vector3.ZERO,[[0.,.062],[1.2,.06],[1.23,.052],[2.11,.052],[2.14,.038],[3.08,.032]],M.TUNG,M.WOOD,9)
	for y in [1.19,2.1,3.04]:
		mast.hoop(Vector3.UP*y,Vector3.UP,.052,.015,M.CU,M.BRASS,9)
	mast.place(top,"桅杆",mat)
	pennant(int(k.fittings[2]),e.pattern).place(top,"纹帆",mat,false)
	if k.cargo>0:
		cargo(Vector3(0,.525,1.19),k.cargo).place(root,"香木货",mat)
