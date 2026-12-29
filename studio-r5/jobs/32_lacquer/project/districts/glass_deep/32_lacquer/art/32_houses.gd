extends RefCounted

const C=preload("../core/32_chart.gd")
const M=preload("32_mesh.gd")
const B=preload("32_boatwright.gd")
const TINTS := [M.TUNG,M.RED,M.CARMINE,M.TEAL,Color("325979"),M.DARK,M.OAK,M.MOSS,Color("875249")]
var details: Array=[]
var lamps: Array=[]
var labels: Array=[]
var rooms: Array=[]
var font: Font
var root: Node3D
var mat: Material
var walk

func build(site: Node3D,material: Material,nav,lettering: Font) -> void:
	root=site
	mat=material
	walk=nav
	font=lettering
	for i in C.HOUSES.size():
		house(i)
	stories()
	signpost()

func plaque(parent: Node3D,title: String,p: Vector3,yaw: float,pixel: float) -> Label3D:
	var l:=Label3D.new()
	l.name="32_题签_"+title
	l.font=font
	l.font_size=68
	l.pixel_size=pixel
	l.double_sided=false
	l.text=title
	l.position=p
	l.rotation.y=yaw
	l.modulate=M.GILT
	l.outline_modulate=M.DARK
	l.outline_size=4
	l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.visibility_range_end=48.
	parent.add_child(l)
	labels.append(l)
	return l

func lamp(m,p: Vector3,shade: Color,drop: float) -> void:
	m.pipe(p+Vector3.UP*.67,p+Vector3.UP*drop,.024,M.DARK,M.ROPE,6)
	m.lathe(p,[[-.02,.112],[.023,.165],[.165,.262],[.36,.283],[.53,.23],[.61,.138]],shade,M.LAMP,10)
	for y in [.043,.56]:
		m.hoop(p+Vector3.UP*y,Vector3.UP,.192,.021,M.CU,M.BRASS,10)
	for i in 5:
		var t:=TAU*i/5.
		var u:=Vector3(cos(t),0,sin(t))
		m.cord(PackedVector3Array([p+u*.158,p+u*.268+Vector3.UP*.17,p+u*.29+Vector3.UP*.36,p+u*.21+Vector3.UP*.56]),.012,M.OAK,M.WOOD,4)
	m.pipe(p,p+Vector3.DOWN*.24,.033,M.RED,M.LINEN,8,.061)

func house(i: int) -> void:
	var r: Array=C.HOUSES[i]
	var id: String=r[2]
	var tint: Color=TINTS[i]
	var pose:=Transform3D(Basis(Vector3.UP,r[1]),r[0])
	var m=M.new()
	var tile=M.new()
	var prop=M.new()
	m.pose=pose
	tile.pose=pose
	prop.pose=pose
	var h:=4.24+.13*(i%3)
	var t:=Vector3(0,.45,-2.56)
	# 左右拼板围护、借光花窗、上部透气格和收分柱脚。
	for s in [-1.,1.]:
		for z in [-3.89,3.89]:
			var p:=Vector3(s*4.54,0,z)
			m.lathe(p,[[0.,.382],[.21,.349],[.29,.26],[.45,.237]],M.SHALE,M.SLATE,8)
			m.beam(p+Vector3.UP*.34,p+Vector3.UP*h,.377,.377,M.RED if i%2==0 else M.DARK,M.LACQUER)
			for y in [.44,3.58]:
				tile.hoop(p+Vector3.UP*y,Vector3.UP,.244,.04,M.CU,M.BRASS,8)
			m.beam(p+Vector3.UP*(h-1.),p+Vector3(-s, h-.08,0),.196,.226,M.TUNG)
			walk.box(pose*(p+Vector3.UP*h*.5),Vector3(.55,h,.55),r[1])
		for j in 13:
			var z0:=-3.88+j*.60
			var x: float=s*4.5
			var a:=Vector3(x,.07,z0)
			var b:=Vector3(x,.07,z0+.586)
			var top:=Vector3.UP*(1.23 if j in range(4,9) else h-.38)
			m.quad(a,b,b+top,a+top,M.OAK.darkened(.10*(j%3)),M.WOOD)
		for y in [.17,1.38,3.58,h-.17]:
			var u:=Vector3(s*4.5,y,0)
			m.beam(u-Vector3.BACK*4.,u+Vector3.BACK*4.,.174,.156,M.DARK)
		for j in 9:
			var u:=Vector3(s*4.5,1.38,-1.44+.36*j)
			tile.beam(u,u+Vector3.UP*2.22,.054,.07,M.TUNG)
			if j<8:
				tile.beam(u+Vector3.UP*1.89,u+Vector3(0,1.52,.36),.035,.042,M.TUNG)
			if j>0:
				tile.beam(u+Vector3.UP*1.89,u+Vector3(0,1.52,-.36),.035,.042,M.TUNG)
		walk.box(pose*Vector3(s*4.5,h*.5,0),Vector3(.213,h,7.86),r[1])
		var front:=Vector3(3.56*s,h*.5,3.85)
		for j in 5:
			var x: float=s*(2.71+.39*j)
			m.beam(Vector3(x,0,3.85),Vector3(x,h,3.85),.378,.137,tint.darkened(.135+.04*(j%2)),M.WOOD,.041,Vector3.BACK)
		walk.box(pose*front,Vector3(2.05,h,.24),r[1])
		var jamb:=Vector3(s*2.47,0,3.88)
		m.beam(jamb,jamb+Vector3.UP*h,.237,.24,M.DARK)
		walk.box(pose*(jamb+Vector3.UP*h*.5),Vector3(.25,h,.25),r[1])
		var u:=Vector3(s*2.25,3.04,4.26)
		lamp(m,u,M.JADE if id in ["load","gear","sail"] else M.HONEY,h-2.88)
		lamps.append([pose*(u+Vector3.UP*.22),M.HONEY if i%3!=1 else M.JADE,6.8])
		# 门侧短幡有独立色带、包边和流苏。
		var a:=Vector3(s*3.55,h-.48,4.055)
		var b:=a+Vector3(s*.357,0,0)
		var c:=a-Vector3(s*.357,0,0)
		m.quad(b,c,c-Vector3.UP*2.46,b-Vector3.UP*2.46,tint,M.LINEN)
		m.tri(c-Vector3.UP*2.46,b-Vector3.UP*2.46,a-Vector3.UP*2.84,tint,M.LINEN)
		tile.hoop(a+Vector3(0,-.61,.024),Vector3.BACK,.241,.019,M.GILT,M.LINEN,16)
		for j in range(1,i%3+2):
			tile.beam(a+Vector3(-.237,-1.09-j*.18,.022),a+Vector3(.237,-1.09-j*.18,.022),.026,.055,M.GILT,M.LINEN,.02)
	for j in 15:
		var x:=-4.28+.611*j
		m.batch=j*.34
		m.beam(Vector3(x,.02,-3.89),Vector3(x,h,-3.89),.602,.155,M.OAK.darkened(.18+.057*(j%3)),M.WOOD,.036,Vector3.BACK)
	walk.box(pose*Vector3(0,h*.5,-3.89),Vector3(9.13,h,.2),r[1])
	m.beam(Vector3(-4.82,h-.28,3.88),Vector3(4.82,h-.28,3.88),.33,.42,M.DARK)
	m.plank(Vector3(0,h-.38,4.09),Vector3(3.48,.898,.165),M.DARK,M.LACQUER,.18)
	for y in [-.77,.007]:
		tile.beam(Vector3(-1.53,h+y,4.195),Vector3(1.53,h+y,4.195),.035,.048,M.CU,M.BRASS)
	plaque(root,r[3],pose*Vector3(0,h-.38,4.21),r[1],.008)
	walk.box(pose*Vector3(0,h-.38,4.),Vector3(3.48,.898,.44),r[1])
	roof(m,tile,h,pose,i)
	# 桌腿从脚下石面起，到桌板下沿止。
	m.plank(t+Vector3.UP*.41,Vector3(5.04,.14,1.32),M.TUNG,M.WOOD,.086)
	for x in [-2.23,2.23]:
		for z in [-.48,.48]:
			var foot:=Vector3(x,0,t.z+z)
			m.beam(foot,foot+Vector3.UP*.80,.145,.16,M.DARK)
			tile.pipe(foot,foot+Vector3.UP*.13,.105,M.CU,M.BRASS)
		m.beam(Vector3(x,.28,t.z-.48),Vector3(x,.28,t.z+.48),.11,.108,M.OAK)
	walk.box(pose*Vector3(0,.512,-2.56),Vector3(5.04,1.024,1.32),r[1])
	service(prop,m,id)
	var n=m.place(root,id+"_铺",mat)
	rooms.append(n)
	details.append([r[0],tile.place(root,id+"_瓦当",mat,false)])
	details.append([r[0],prop.place(root,id+"_手艺",mat)])
	lamps.append([pose*Vector3(0,2.57,-1.),M.HONEY,6.1])

func roof(m,tile,h: float,pose: Transform3D,i: int) -> void:
	var col: Color=[Color("293d44"),Color("4b3435"),Color("233b38")][i%3]
	var ridge:=h+1.82
	for side in [-1.,1.]:
		var last:=PackedVector3Array()
		for j in 23:
			var x:=(j-11)*.495
			var row:=PackedVector3Array()
			var edge:=pow(absf(x)/5.45,4.)
			for k in 6:
				var u:=k/5.
				var y:=ridge-2.06*u+.56*u*u+.61*edge*u*u
				var p:=Vector3(x,y,side*(5.25*u+.17*edge))
				row.append(p)
				if j>0 and k>0:
					m.quad(last[k-1],last[k],p,row[k-1],col.lightened(.02*((j+k)%3)),M.CLAY)
					walk.wall(pose*last[k-1],pose*last[k],pose*p,pose*row[k-1])
			tile.cord(row,.073,col.lightened(.071),M.CLAY,6)
			var tip:=row[-1]
			tile.pipe(tip,tip+Vector3.BACK*side*.109,.092,M.CU if j%4==3 else col,M.BRASS if j%4==3 else M.CLAY,8)
			if j%3==1:
				m.beam(Vector3(x,h-.22,side*3.29),tip-Vector3.UP*.087,.153,.155,M.RED,M.LACQUER)
			last=row
	m.beam(Vector3(-5.52,ridge,0),Vector3(5.52,ridge,0),.44,.33,M.DARK,M.LACQUER)
	for side in [-1.,1.]:
		var a:=Vector3(side*5.34,ridge,0)
		var p:=PackedVector3Array([a,a+Vector3(side*.23,.213,0),a+Vector3(side*.316,.412,0),a+Vector3(side*.253,.66,0)])
		m.cord(p,.129,M.CU,M.BRASS,8)
		m.tri(Vector3(side*4.52,h,3.96),Vector3(side*4.52,h,-3.96),Vector3(side*4.52,ridge,0),M.OAK,M.WOOD)

func bowl(m,p: Vector3,col: Color,r: float,full: bool) -> void:
	m.lathe(p,[[0.,r*.52],[r*.14,r*.52],[r*.34,r*.82],[r*.79,r],[r*.81,r*.913],[r*.22,r*.56],[r*.18,.006]],col,M.CLAY,14,false)
	m.hoop(p+Vector3.UP*r*.77,Vector3.UP,r,.011,M.CU,M.BRASS,14)
	if full:
		m.lathe(p,[[r*.53,r*.67],[r*.68,r*.87],[r*.77,r*.38],[r*.78,.038]],M.SILK,M.CLAY,14)

func tea(m,p: Vector3) -> void:
	bowl(m,p,M.TEAL,.15,false)
	m.lathe(p,[[.083,.111],[.092,.118]],M.OAK,M.LACQUER,12)
	m.plank(p+Vector3(.076,.01,.21),Vector3(.445,.018,.046),M.CU,M.BRASS)

func brush(m,p: Vector3,i: int) -> void:
	var b:=p+Vector3(.106*i+.35,.03,-.16)
	m.pipe(p,b,.028,M.TUNG,M.WOOD,8)
	m.pipe(b,b+Vector3(.062,0,-.032),.046,M.CU,M.BRASS,8)
	m.pipe(b+Vector3(.062,0,-.032),b+Vector3(.18,0,-.061),.046,M.RED,M.LINEN,7,.012)

func spinning(m,p: Vector3,r: float) -> void:
	for k in [-1.,1.]:
		m.hoop(p+Vector3.BACK*.089*k,Vector3.BACK,r,.037,M.TUNG,M.WOOD,16)
		for j in 5:
			var d:=Vector3(cos(j*TAU/5.),sin(j*TAU/5.),0)
			m.beam(p+Vector3.BACK*.089*k,p+Vector3.BACK*.089*k+d*r,.042,.052,M.OAK)
	m.pipe(p-Vector3.BACK*.19,p+Vector3.BACK*.19,.091,M.CU,M.BRASS,9)
	m.line_sag(p-Vector3.UP*r-Vector3.RIGHT*r,p+Vector3.UP*r,.158,.028,M.TUNG)

func service(prop,m,id: String) -> void:
	var p:=Vector3(0,.93,-2.56)
	match id:
		"wood":
			for j in 3:
				var u:=p+Vector3((j-1)*1.46,.0,.0)
				var tint: Color=B.TIMBERS[j]
				prop.lathe(u,[[0.,.388],[.18,.37],[.387,.334]],tint,M.WOOD,13)
				for n in range(1,5):
					prop.hoop(u+Vector3(.015*n,.391,.01),Vector3.UP,n*.059,.006,tint.darkened(.32),M.WOOD,13)
				m.beam(Vector3((j-1)*1.42,1.43,-3.64),Vector3((j-1)*1.42+.21,3.46,-3.64),.42,.153,tint)
		"joint":
			for j in 3:
				var u:=p+Vector3((j-1)*1.43,.095,0)
				prop.beam(u-Vector3.RIGHT*.56,u-Vector3.RIGHT*.099,.25,.18,M.OAK)
				prop.beam(u+Vector3.RIGHT*.2,u+Vector3.RIGHT*.56,.25,.18,M.TUNG)
				for k in range(j+1):
					var v:=u+Vector3(0.,0.,(k-j*.5)*.08)
					prop.beam(v-Vector3.RIGHT*.128,v+Vector3.RIGHT*.146,.064,.11,M.OAK)
					prop.beam(v+Vector3.RIGHT*.1+Vector3.UP*.078,v+Vector3.RIGHT*.27+Vector3.UP*.078,.074,.045,M.TUNG)
				prop.pipe(u+Vector3(-.25,.02,.37),u+Vector3(.26,-.015,.33),.036,M.DARK,M.WOOD)
				prop.beam(u+Vector3(.22,.055,.23),u+Vector3(.22,.04,.424),.172,.15,M.OAK)
			spinning(m,Vector3(0,2.52,-3.61),.71)
		"coat":
			for j in 3:
				var u:=p+Vector3((j-1)*1.4,0.,0)
				var col: Color=B.COATS[j]
				prop.lathe(u,[[0.,.221],[.109,.34],[.45,.32],[.55,.236],[.55,.213],[.37,.213]],col,M.LACQUER,15)
				prop.hoop(u+Vector3.UP*.46,Vector3.UP,.308,.023,M.CU,M.BRASS,16)
				prop.lathe(u,[[.44,.212],[.481,.21]],col.lightened(.085),M.LACQUER,15)
				brush(prop,u+Vector3(-.22,.042,.453),j)
				m.plank(Vector3((j-1)*1.4,2.51,-3.69),Vector3(.78,1.86,.12),col,M.LACQUER)
		"gear":
			for j in 6:
				var u:=p+Vector3((j-2.5)*.786,.065,-.02)
				prop.lathe(u,[[0.,.31],[.061,.32],[.081,.28]],M.RED,M.LACQUER,8)
				match j:
					0: prop.beam(u+Vector3(-.19,.16,.17),u+Vector3(.17,.32,-.21),.16,.062,M.TUNG)
					1: spinning(prop,u+Vector3.UP*.38,.233)
					2: prop.pipe(u+Vector3(-.17,.185,0),u+Vector3(.18,.185,0),.095,M.SILK,M.LINEN,11)
					3: lamp(prop,u+Vector3.UP*.09,M.JADE,1.65)
					4: prop.hoop(u+Vector3.UP*.16,Vector3.UP,.17,.067,M.OAK,M.ROPE,13)
					5:
						for k in [-1.,1.]:
							prop.plank(u+Vector3(.148*k,.16,0),Vector3(.073,.11,.43),M.TUNG)
						prop.plank(u+Vector3.UP*.26,Vector3(.48,.094,.08),M.OAK)
		"sail":
			for j in 5:
				var u:=p+Vector3((j-2)*.832,0.,0.)
				var col: Color=[M.SILK,M.RED,M.TEAL,M.TUNG,M.CARMINE][j]
				var a:=u+Vector3(-.296,2.57,-.96)
				var b:=a+Vector3.RIGHT*.65
				var fall:=Vector3.DOWN*(1.39+.15*sin(j))
				m.quad(a,b,b+fall,a+fall,col,M.LINEN)
				prop.pipe(u+Vector3(-.33,.184,0),u+Vector3(.33,.184,0),.166,col,M.LINEN,12)
				for k in [-1.,1.]:
					prop.hoop(u+Vector3(.186*k,.189,0),Vector3.RIGHT,.17,.014,M.CU,M.BRASS,12)
				prop.hoop(a+Vector3(0.329,-.54,.005),Vector3.BACK,.201,.019,M.GILT,M.LINEN,12)
		"store":
			for j in range(-1,2):
				var u:=p+Vector3(j*1.33,0.,0.)
				spinning(prop,u+Vector3.UP*.44,.385)
				prop.plank(u+Vector3.UP*.037,Vector3(1.02,.074,.58),M.OAK)
				m.line_sag(u+Vector3(-.42,2.82,-.74),u+Vector3(.39,2.82,-.74),1.32,.042,M.GILT)
		"load":
			for x in [-1.41,0.,1.41]:
				var o:=p+Vector3(x,.01,0.)
				for k in range(5):
					var a:=o+Vector3((k%3-1)*.23+(k/3)*.099,.109+(k/3)*.19,-.496)
					prop.pipe(a,a+Vector3.BACK*.969,.105,M.OAK.lightened(.06*k),M.WOOD,11)
				for z in [-.29,.29]:
					prop.hoop(o+Vector3(0,.226,z),Vector3.BACK,.344,.029,M.SILK,M.ROPE,12)
		"meal":
			for k in [-2.,-1.,1.,2.]:
				var u:=p+Vector3(.994*k,0.,0.)
				bowl(prop,u,M.TEAL if k>0 else M.SILK,.227,false)
				for n in range(2):
					prop.pipe(u+Vector3(-.247,.017,.337+.044*n),u+Vector3(.245,.017,.365+.042*n),.012,M.TUNG,M.WOOD,7)
			m.lathe(p,[[0.,.43],[.068,.50],[.132,.46],[.055,.29]],M.DARK,M.CLAY,18)
			m.lathe(Vector3(3.44,0,-2.7),[[0.,.64],[.88,.64],[.94,.51]],M.SHALE,M.ROCK,12)
			m.lathe(Vector3(3.44,.91,-2.7),[[0.,.43],[.15,.36],[.29,.088]],M.HONEY,M.LAMP,9)
			walk.box(m.pose*Vector3(3.44,.55,-2.7),Vector3(1.28,1.1,1.28))
		"repair":
			for k in 5:
				var u:=p+Vector3((k-2)*.82,0.,0.)
				prop.lathe(u,[[0.,.21],[.045,.236],[.08,.165],[.36,.165],[.394,.24],[.438,.214]],M.OAK,M.WOOD)
				for j in 6:
					prop.hoop(u+Vector3.UP*(.12+.038*j),Vector3.UP,.188,.018,M.SILK if k%2 else M.TUNG,M.ROPE,12)
				brush(prop,u+Vector3(-.27,.027,.435),k)

func stories() -> void:
	for i in C.STORY.size():
		var p: Vector3=C.STORY[i][0]
		var m=M.new()
		var detail=M.new()
		var h:=.75 if i not in [4,6,7] else 1.22
		m.lathe(p,[[0.,.438],[.104,.389],[.17,.295],[h-.146,.26],[h-.076,.42],[h,.447]],M.DARK,M.WOOD,8)
		m.hoop(p+Vector3.UP*(h-.092),Vector3.UP,.411,.032,M.CU,M.BRASS,9)
		var a:=p+Vector3.UP*h
		m.pipe(a+Vector3(.294,.01,.196),a+Vector3(.294,.064,.196),.044,M.JADE,M.LAMP)
		match i:
			0:
				for j in 4:
					var u:=a+Vector3(0,.025*j+.025,.074*j-.11)
					detail.plank(u,Vector3(.682,.049,.099),M.TUNG)
					for k in 6:
						detail.plank(u+Vector3(k*.1-.25,.027,0),Vector3(.009,.004,.063),M.DARK)
			1:
				lamp(detail,a+Vector3.UP*.05,M.HONEY,.73)
				lamps.append([a+Vector3.UP*.4,M.HONEY,5.1])
			2:
				detail.lathe(a,[[0.,.29],[.19,.39],[.35,.24],[.416,.131]],M.SHALE,M.ROCK,10)
				for j in 3:
					detail.hoop(a+Vector3.UP*(.21+j*.04),Vector3.UP,.37-.03*j,.025,M.OAK,M.ROPE,14)
			3:
				bowl(detail,a,M.SILK,.354,false)
				detail.lathe(a,[[.184,.26],[.211,.27],[.236,.116]],Color("432e2a"),M.CLAY)
			4: spinning(detail,a+Vector3.UP*.47,.412)
			5:
				detail.pipe(a+Vector3.LEFT*.344+Vector3.UP*.16,a+Vector3.RIGHT*.344+Vector3.UP*.16,.154,M.TEAL,M.LINEN)
				detail.pipe(a+Vector3(.137,.117,0),a+Vector3(-.12,.589,0),.013,M.GILT,M.BRASS,6)
				detail.hoop(a+Vector3(-.13,.597,0),Vector3.BACK,.028,.008,M.CU,M.BRASS,9)
				detail.line_sag(a+Vector3(-.13,.597,0),a+Vector3(.26,.19,0),.24,.012,M.TEAL)
			6:
				detail.lathe(a,[[0.,.334],[.074,.29],[.166,.24],[.403,.21],[.487,.103]],M.CU,M.BRASS,14)
				detail.hoop(a+Vector3.UP*.55,Vector3.BACK,.091,.021,M.GILT,M.BRASS,12)
			7:
				for j in 4:
					var u:=a+Vector3(.158*j-.236,0.,0.)
					detail.beam(u,u+Vector3.UP*(.41+.17*j),.107,.069,M.TUNG)
					detail.plank(u+Vector3.UP*(.32+.17*j),Vector3(.121,.082,.141),M.RED,M.LACQUER)
			8:
				for j in 7:
					detail.hoop(a+Vector3.UP*(.031+j*.04),Vector3.UP,.263+j*.015,.032,M.TUNG,M.ROPE,13)
				detail.lathe(a,[[.212,.324],[.282,.271],[.38,.073]],M.SILK,M.ROCK,14)
			9:
				detail.pipe(a+Vector3(-.594,.16,0),a+Vector3(.55,.036,0),.039,M.TUNG,M.WOOD)
				detail.beam(a+Vector3(-.416,.15,0),a+Vector3(-.789,.18,0),.211,.053,M.RED,M.LACQUER)
			10:
				for j in 7:
					var u:=a+Vector3(.096*(j-3),0.,.059*cos(j))
					detail.pipe(u,u+Vector3.UP*(.54+.111*sin(j)),.049,M.TUNG,M.WOOD)
				detail.hoop(a+Vector3.UP*.26,Vector3.UP,.349,.024,M.SILK,M.ROPE,11)
			11:
				tea(detail,a)
				bowl(detail,a+Vector3(-.249,0,-.084),M.RED,.114,true)
		walk.box(p+Vector3.UP*(h+.394)*.5,Vector3(.87,h+.394,.87))
		m.place(root,"物证_%02d"%i,mat)
		details.append([p,detail.place(root,"近物_"+C.STORY[i][1],mat)])

func signpost() -> void:
	var m=M.new()
	for v in [[Vector3(-3.06,0,8),0.],[Vector3(3.06,0,8),PI]]:
		var p: Vector3=v[0]
		m.lathe(p,[[0.,.438],[.126,.46],[.35,.27],[2.12,.174],[2.23,.275]],M.RED,M.LACQUER,8)
		lamp(m,p+Vector3.UP*2.25,M.HONEY,.76)
		m.lathe(p,[[2.95,.54],[3.02,.37],[3.28,.08]],M.CU,M.BRASS,8)
		lamps.append([p+Vector3.UP*2.48,M.HONEY,7.4])
		walk.box(p+Vector3.UP*1.6,Vector3(.79,3.2,.79))
		plaque(root,"归 灯",p+Vector3(0,1.58,.267),0.,.0032)
		plaque(root,"归 灯",p+Vector3(0,1.58,-.267),PI,.0032)
	m.place(root,"归程双灯",mat)

func focus(p: Vector3,low: bool) -> void:
	for obj: Array in details:
		obj[1].visible=p.distance_to(obj[0]) < (23. if low else 59.)
