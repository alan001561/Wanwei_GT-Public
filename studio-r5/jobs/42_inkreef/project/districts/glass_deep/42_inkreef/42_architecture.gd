extends RefCounted

const L=preload("42_layout.gd")
const Ground=preload("42_ground.gd")
const Palette=preload("42_palette.gd")
const Stream=preload("42_stream.gd")
const Sheet=preload("42_mesh.gd")
const Tunnels=preload("42_tunnels.gd")
const UP:=Vector3.UP
var site:Ground
var art:Palette
var props:Stream
var root:Node3D
var near:Node3D
var rng:=RandomNumberGenerator.new()
var pale:=Sheet.new()
var dark:=Sheet.new()
var glaze:=Sheet.new()
var metal:=Sheet.new()
var nacre:=Sheet.new()
var paper:=Sheet.new()
var umber:=Sheet.new()
var cord:=Sheet.new()
var grand:=Sheet.new()
var slate:=Sheet.new()
var carvings:=Sheet.new()
var mosaics:=Sheet.new()
var guide:Dictionary={}
var contacts:=[]
var emphasis:=[]
var tunnels:Tunnels
var page_count:=0

func _init(parent:Node3D,ground:Ground,palette:Palette,deco:Stream) -> void:
	site=ground
	art=palette
	props=deco
	root=Node3D.new()
	root.name="42_蚀穴与聚落"
	parent.add_child(root)
	near=Node3D.new()
	near.name="42_近岸磨损与雕饰"
	root.add_child(near)
	rng.seed=421024
	page_count+=site.deck.pages(root,"地坪",art.floor_mat())
	page_count+=site.sides.pages(root,"层岩",art.mat("rock"))
	site.covers.instance(root,"廊顶",art.mat("slate"))
	site.cut.instance(root,"接缝券洞",art.mat("slate"))
	site.ground_body.set_meta("material_id","deep_slate_01")
	for item in site.data.props:
		props.drop(item[0],item[1],item[2],item[3],item[4],UP,item[5] if item.size()>5 else 0.)
	_cradle()
	_monument()
	_pavilions()
	_customs()
	_flagstones()
	_passages()
	_journeys()
	_terminals()
	tunnels=Tunnels.new(root,near,site,art,props)
	page_count+=tunnels.pages
	grand.instance(root,"悬溶穹顶",art.mat("rock"),false)
	pale.instance(root,"潮白岩",art.mat("slate"))
	dark.instance(root,"锥柱与礁脊",art.mat("rock"))
	page_count+=metal.pages(root,"铜箍与导钉",art.mat("brass"))
	glaze.instance(root,"青釉压边",art.mat("glaze"))
	nacre.instance(root,"大螺钿",art.mat("nacre"))
	page_count+=umber.pages(root,"木作",art.mat("wood"))
	paper.instance(root,"灯芯与明珠",art.mat("paper"),false)
	page_count+=cord.pages(root,"护索",art.mat("hemp"),false)
	slate.instance(root,"手凿散铺",art.mat("slate"))
	carvings.instance(near,"石屑与菱纹",art.mat("brass"),false)
	mosaics.instance(near,"缝内珠贝",art.mat("nacre"),false)

func _ceiling(x:float,z:float) -> Vector3:
	var vault:=smoothstep(-42.,-108.,z)*smoothstep(-229.,-152.,z)
	var y:=15.6+vault*29.2+3.1*cos(x*.058)+sin(x*.17+z*.121)*1.52+cos(z*.17)*2.82
	y-=pow(absf(x/74.),2.)*7.2
	return L.p(x,z,y)

func _cradle() -> void:
	# 南洞口较低，向北逐段挑空。在穹顶下留层层垂落的溶蚀肋。
	grand.unit=6.7
	for i in range(-10,10):
		for j in range(-32,4):
			var x:=i*8.
			var z:=j*7.5
			var a:=_ceiling(x,z)
			var b:=_ceiling(x+8.,z)
			var c:=_ceiling(x+8.,z+7.5)
			var d:=_ceiling(x,z+7.5)
			if absf(x)>37. and z> -19. and z<17. and i%3==0: continue
			var tint:=Color(.51,.68,.76).lerp(Color(.22,.36,.53),rng.randf()*.76)
			grand.quad(a,b,c,d,tint,-UP)
			if (i*17+j*3)%5==0:
				_pillar(a+UP*1.,rng.randf_range(-7.2,-2.),rng.randf_range(1.05,3.),j*.431,6)
	for s:int in [-1,1]:
		for j in range(17):
			var z:=-61.-j*8.24
			var x:=s*(64.+3.71*sin(3.3*j))
			var a:=L.p(x,z,-12.)
			var b:=L.p(s*(64.+3.71*sin(3.3*(j+1))),z-8.24,-12.)
			var c:=_ceiling(b.x-L.S.x,z-8.24)
			var d:=_ceiling(x,z)
			grand.quad(a,b,c,d,Color(.67,.74,.84),Vector3.LEFT*s)
			_pillar(a,rng.randf_range(11.,26.),rng.randf_range(3.73,8.),j*.55,9)
	for i in range(79):
		var x:=rng.randf_range(-48.,48.)
		var z:=rng.randf_range(-61.,20.)
		if i%2==0:
			x=signf(x)*47.56
			if absf(z-2.)<8.: continue
		else:
			z=19.63
		var a:=L.p(x,z,-.092)
		var key:="stone"+str(i%8)
		props.drop(key,a,rng.randf()*TAU,rng.randf_range(.34,1.44))
		if i%3==0: props.drop("kelp",a,i*1.7,.66)
	# 隐于池下的连续深层沉积。避免从无地坪的岩隙透见背景。
	dark.quad(L.p(-75,-226,-15.),L.p(75,-226,-15.),L.p(75,23,-15.),L.p(-75,23,-15.),Color(.23,.44,.49),UP)

func _pillar(p:Vector3,h:float,r:float,phi:float,n:int) -> void:
	var ring:=PackedVector3Array()
	for i in 6:
		var t:float=[0.,.123,.453,.601,.88,1.][i]
		var size:float=[1.,.93,.711,.695,.412,.105][i]
		var next:=PackedVector3Array()
		var a:=p+Vector3(cos(phi)*t*r*.45,h*t,sin(phi)*t*r*.31)
		for j in n:
			var u:=j*TAU/n+phi+t*.31
			var v:=Vector3(cos(u),0,sin(u))*r*size*(.93+.193*cos(j*11+i*.6))
			next.append(a+v+UP*sin(u*3.)*r*.108)
		if i>0:
			for j in n:
				var k:=(j+1)%n
				dark.quad(ring[j],ring[k],next[k],next[j],Color(.62,.69,.75).lerp(Color(.83,.97,.93),t),ring[j]-a)
		ring=next

func _monument() -> void:
	# 奇观是从双池间的断岩上架起的一道贝肋。大螺的外唇在桥上仍有实体厚度。
	var a0:=L.p(0,-104,22.6)
	for side:int in [-1,1]:
		var foot:=L.p(38.7*side,-105,-12.)
		_pillar(foot,29.,5.31,side,12)
		for i in range(5):
			_pillar(foot+Vector3(side*(i+1)*.66,0,i*2.-4.),17.4+sin(i)*5.,2.74,side*i,8)
		for j in range(6):
			var pos:=L.p(side*(35.+cos(j*4.)*5.),-105.+sin(j*2.8)*6.,j*.86)
			props.drop("fan"+str([0,2,4,7,3,5][j]),pos,j*.6,3.52+j*.37)
	for j in range(51):
		var u:=j*PI/51.
		var v:=(j+1)*PI/51.
		var b:=L.p(cos(u)*39.,-105.+2.1*sin(3.*u),5.6+32.*sin(u))
		var c:=L.p(cos(v)*39.,-105.+2.1*sin(3.*v),5.6+32.*sin(v))
		var w:=1.29+.361*cos(j*2.39)
		pale.beam(b,c,w,w*.947,Color(.92,.96,.84),9)
		glaze.beam(b+Vector3.BACK*1.27,c+Vector3.BACK*1.27,.293,.293,Color(.83,.94,1.),7)
		if j%3==0:
			var f:=b-UP*(2.91+1.2*sin(u*7.))
			metal.beam(b,f,.059,.044)
			paper.beam(f+UP*.412,f-UP*.771,.29,.054,Color(1.,.89,.67),7)
	# 对数壳层沿螺旋扩张，八条生长脉越过外侧。
	var previous:=PackedVector3Array()
	for i in range(132):
		var t:=i/131.
		var a:=t*TAU*2.38+.69
		var r:=13.36*exp(3.14*(t-1.))
		var outer:=Vector3(cos(a),sin(a),0)
		var p:=a0+outer*r+Vector3.BACK*(sin(a*.287)*1.38)
		var next:=PackedVector3Array()
		for j in 17:
			var u:=j*TAU/17.
			var w:=r*(.316+.048*sin(a*16.)+.015*sin(u*7.+a))
			next.append(p+outer*cos(u)*w+Vector3.BACK*sin(u)*w*1.43)
		if i>0:
			for j in 17:
				var k:=(j+1)%17
				var ink:=Color(.35,.81,.92).lerp(Color(.98,.88,.679),.47+.46*sin(t*23.+j*.17))
				nacre.quad(previous[j],previous[k],next[k],next[j],ink,next[j]-p)
				if (i>118 and i%5==0) or i==131: metal.beam(next[j],next[k],.114,.114)
			if i>36:
				glaze.beam(previous[4],next[4],.073,.092)
		previous=next
	# 悬珠与穹顶的传力铜索。
	metal.beam(a0+UP*14.8,a0,.189,.129)
	for j in 24:
		for i in 13:
			var t:=TAU*j/24.
			var u:=TAU*(j+1)/24.
			var c:=a0+Vector3.BACK*2.3
			var p:=_pearl(c,t,i)
			var q:=_pearl(c,u,i)
			paper.quad(p,q,_pearl(c,u,i+1),_pearl(c,t,i+1),Color(1.,.88,.634),p-c)
	for j in range(5):
		var x:=float(j-2)*5.2
		dark.beam(L.p(x,-126,-13.),L.p(x,-126,-.23),2.17,1.62,Color(.82,.91,.86),8)

func _pearl(a:Vector3,t:float,i:int) -> Vector3:
	var u:=PI*(float(i)/13.-.5)
	return a+Vector3(cos(t)*cos(u),sin(u),sin(t)*cos(u))*1.37

func _pavilions() -> void:
	# 灶亭、听汐亭等原母件已有柱与屋架。沿后檐添悬帘、晾绳，正反门线均保留。
	for item in site.data.props:
		if item[0]!="canopy": continue
		var p:Vector3=item[1]
		var rot:=Basis(UP,item[2])
		var e:=rot.x
		var front:=rot.z
		var beam:=p+UP*3.06-front*2.38
		cord.beam(beam-e*3.12,beam+e*3.12,.032,.032)
		for s:int in [-1,1]:
			var a:=beam+e*s*2.36
			var b:=a-e*s*.88
			var d:=a-UP*.67+front*.09
			var c:=b-UP*.82+front*.061
			glaze.quad(a,b,c,d,Color(.66,.94,.91),front)
			metal.beam(c,d,.019,.019)
			var foot:=p+e*s*3.13+front*2.376
			contacts.append([foot,site.floor_at(foot)])
			for j in 4:
				var start:=foot+e*s*(.14+j*.185)+front*(.31+.091*cos(j*1.7))
				var y:=site.floor_at(start)
				if is_finite(y):
					start.y=y-.011
					props.drop("stone3",start,.63*j,.09+.023*j)
		# 侧窗只占柱间半边，保留转身和另一侧退出的空间。
		var sill:=p+e*3.135+UP*1.26-front*.97
		umber.beam(sill-front*1.21,sill+front*1.16,.074,.074)
		for j in range(5):
			var a:=sill+front*(j*.51-1.02)
			umber.beam(a,a+UP*1.63,.031,.031)
		metal.beam(sill+UP*1.63-front*1.21,sill+UP*1.63+front*1.16,.045,.045)
	# 锅边照明独立于宿主环境。盛好粥后共食案才点亮。
	for k in ["cook","return","shell","leaf"]:
		var a:Vector3=site.data.places[k].position
		var lamp:=OmniLight3D.new()
		lamp.name="42_引光_"+k
		lamp.position=a+UP*(1.57 if k=="cook" else 1.16)
		lamp.light_color=Color("ffba73") if k in ["cook","return"] else Color("9deee1")
		lamp.omni_range=4.71 if k in ["cook","return"] else 2.86
		lamp.light_energy=1.03 if k=="cook" else .61
		lamp.shadow_enabled=false
		root.add_child(lamp)
		guide[k]=lamp

func _flagstones() -> void:
	# 近岸磨圆的手凿板。以实际三角面为基准，只做薄层浮雕，坡地交回池床。
	for row in range(-16,7):
		var z:=row*1.04
		for j in range(-2,2):
			var x:=(j+.5)*1.14+.18*sin(z*.59)
			var p:=L.p(x,z)
			var poly:=PackedVector3Array()
			var level:=true
			for offset:Vector2 in [Vector2(-.55,-.406),Vector2(-.468,-.51),Vector2(.483,-.51),Vector2(.553,-.44),Vector2(.553,.46),Vector2(.422,.508),Vector2(-.41,.508),Vector2(-.55,.412)]:
				var a:=p+Vector3(offset.x,.0018,offset.y)
				if absf(site.floor_at(a)-L.S.y)>.006: level=false
				poly.append(a)
			if level:
				var tint:=Color(.69,.77,.81).lerp(Color(.98,.91,.75),rng.randf()*.76)
				slate.slab(poly,.054,tint,.019)
		if row%3==0:
			# 向北指的花瓣嵌钉。
			for s:int in [-1,1]:
				var center:=L.p(.19*s,z,.0145)
				carvings.tri(center,center+Vector3(-s*.166,0,-.184),center+Vector3(-s*.089,0,-.017),Color(.92,.81,.64),UP)
	for chain in [[L.p(-.8,-5.4),L.p(-2.6,-8.16)],[L.p(.81,-11.),L.p(2.97,-19.)],[L.p(2.46,-1.),L.p(11.29,-2.64)]]:
		for j in 14:
			var pos:Vector3=chain[0].lerp(chain[1],j/14.)
			pos.y=site.floor_at(pos)+.018
			var east:=Vector3.RIGHT*.043
			var tip:=Vector3.FORWARD*.111
			mosaics.quad(pos+east,pos+tip,pos-east,pos-tip,Color(.8,.91,.85),UP)

func _customs() -> void:
	var grain:=Sheet.new()
	var seam:=Sheet.new()
	var cordon:=Sheet.new()
	for j in 96:
		var a:=j*2.4
		var r:=sqrt((j+.25)/96.)*.241
		var pos:=L.p(-28.+cos(a)*r,-206.23+sin(a)*r,.266+.056*(1.-r/.241))
		var dir:=Vector3(cos(a*2.3),.027,sin(a*2.3))*.021
		grain.beam(pos-dir,pos+dir,.011,.008,Color(1.,.91+j%3*.033,.83),5)
	for j in range(12):
		var theta:=j*.16-1.58
		var a:=L.p(28.+.184*cos(theta),-205.+.184*sin(theta),.895+.004*sin(j*4.))
		var b:=L.p(28.+.184*cos(theta+.16),-205.+.184*sin(theta+.16),.895+.004*sin((j+1)*4.))
		seam.beam(a,b,.008,.007,Color(1.,.82,.51))
		if j%3==0:
			var foot:=Vector3(cos(theta)*.135,.075,sin(theta)*.135)
			seam.beam(a,L.p(28.,-205.,.744)+foot,.011,.008)
	var pos_bell:=L.p(-14.,-29.,2.335)
	var brace:=pos_bell+UP*1.21
	var axis:=Vector3.RIGHT.rotated(UP,.25)
	umber.beam(brace-axis*3.16,brace+axis*3.16,.091,.091)
	cord.beam(brace,pos_bell+art.socket("bell","hang"),.044,.044)
	for i in 5:
		var start:=pos_bell+Vector3(.042*sin(i),-.175*i,.045*cos(i))
		var finish:=pos_bell+Vector3(.042*sin(i+1),-.175*(i+1),.045*cos(i+1))
		cordon.beam(start,finish,.017,.011)
	guide.share=grain.instance(root,"渡篓添米",art.mat("rice"),false)
	guide.join=seam.instance(root,"鱼尾铜扣",art.mat("brass"),false)
	guide.chime=cordon.instance(root,"归潮铃穗",art.mat("hemp"),false)
	for pair in [["inlay",L.p(-31.,-9.35,1.08)],["hang",L.p(32.,-14.3,1.44)]]:
		var lamp:=OmniLight3D.new()
		lamp.position=pair[1]
		lamp.name="42_手艺_"+pair[0]
		lamp.light_color=Color("ffbb75") if pair[0]=="inlay" else Color("92e7b8")
		lamp.omni_range=3.72
		lamp.light_energy=.83
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=24.
		root.add_child(lamp)
		guide[pair[0]]=lamp

func _passages() -> void:
	# 窗洞留空，避免在水面上叠第二个透明层。窗沿铜饰和暗柱给出窗框深度。
	for side:int in [-1,1]:
		var road:Dictionary=site.data.routes["wglass" if side<0 else "eglass"]
		var x:=float(side)*18.
		for z in [-61.,-193.]:
			props.drop("arch",L.p(x,z),PI if z==-193. else 0.)
		for i in range(1,road.pts.size()):
			var a:Vector3=road.pts[i-1]
			var b:Vector3=road.pts[i]
			for s:int in [-1,1]:
				for h:float in [.493,2.69]:
					var q:=Vector3(s*3.12,h,0)
					metal.beam(a+q,b+q,.047,.047)
		for j in range(2,131,6):
			var a:=L.p(x,-61.-j)
			a.y=site.floor_at(a-Vector3.UP*clampf(minf(j-3.,127.-j)*.31,0.,9.12))
			if not a.is_finite(): continue
			for s:int in [-1,1]:
				var foot:=a+Vector3.RIGHT*s*3.155
				pale.beam(foot,foot+UP*2.835,.181,.124)
				glaze.beam(foot+UP*.435,foot+UP*.567,.214,.202)
				if j%12==2:
					metal.beam(foot+UP*2.54,foot+UP*2.84,.171,.181)
					paper.beam(foot+UP*2.26,foot+UP*2.531,.13,.125)
			for i in 12:
				var t:=PI*i/12.
				var u:=PI*(i+1)/12.
				var p:=a+Vector3(3.14*cos(t),2.807+2.41*sin(t),0)
				var q:=a+Vector3(3.14*cos(u),2.807+2.41*sin(u),0)
				glaze.beam(p,q,.115,.12,Color(.82,.95,.88),5)
			if j%24==2:
				var glow:=OmniLight3D.new()
				glow.position=a+UP*2.54
				glow.name="42_沉窗灯_%d_%d"%[side,j]
				glow.omni_range=9.
				glow.light_color=Color("7dedd8")
				glow.light_energy=.81
				glow.distance_fade_enabled=true
				glow.distance_fade_begin=27.
				root.add_child(glow)

func _journeys() -> void:
	# 每段都有真实扶索。保留接驳平台开口，节省长路远景的小构件。
	for row in site.post_rows:
		var a:Vector3=row[0]
		var b:Vector3=row[1]
		var down:=UP*.125
		var h:=UP*float(row[2])
		umber.beam(a,a+h,.076,.056,Color(.85,.76,.69),5)
		var m:=(a+b)*.5+h-down
		cord.beam(a+h,m,.032,.028,Color.WHITE,4)
		cord.beam(m,b+h,.028,.032,Color.WHITE,4)
	for r in site.data.roads:
		if r.kind=="glass": continue
		var last:=-26.
		for j in range(1,r.pts.size()-1):
			var arc:float=r.arc[j]
			if arc-last<29. or arc<10. or r.length-arc<14.: continue
			last=arc
			var a:Vector3=r.pts[j]
			var tangent:Vector3=r.tangents[j]
			var side:=tangent.cross(UP)
			var offset:=side*(float(r.width[j])-.51)
			var station:=a+offset*(1. if j%2==0 else -1.)
			props.drop("lamp",station,atan2(tangent.x,tangent.z),.86)
			var tip:=a+UP*.037
			for s:int in [-1,1]:
				metal.beam(tip+side*s*.41-tangent*.27,tip+tangent*.32,.032,.015,Color.WHITE,4)
			if r.kind=="cavern":
				var p:=a-offset*1.36-UP*1.46
				props.drop("stone"+str((j+r.num)%8),p,j*.73,1.92)
				if j%3==1: props.drop("fan3",p,arc*.28,1.41)

func _terminals() -> void:
	for id in L.KEYS:
		var g:Array=L.GATES[id]
		var a:Vector3=g[0]-g[1]*10.
		var u:Vector3=g[2]
		var panel:=Node3D.new()
		panel.name="42_返程索_"+id
		root.add_child(panel)
		var rope:=Sheet.new()
		var posts:=Sheet.new()
		for s:int in [-1,1]:
			var p:=a+u*s*5.41
			posts.beam(p,p+UP*1.68,.2,.13)
			posts.beam(p+UP*1.68,p+UP*1.83,.21,.14)
			for h:float in [.66,1.41]:
				rope.beam(p+UP*h,a+UP*(h-.19),.059,.056)
		rope.instance(panel,"界索",art.mat("hemp"))
		posts.instance(panel,"束铜界柱",art.mat("brass"))
		site.gate_rails[id]=panel

func state_changed(flags:Dictionary,lite:bool) -> void:
	near.visible=not lite
	guide.shell.visible=flags.shell
	guide.leaf.visible=flags.leaf
	guide["return"].visible=flags.served
	guide.cook.light_energy=1.59 if flags.cooked else 1.03
	for key in ["inlay","hang","share","join","chime"]:
		guide[key].visible=flags[key]
