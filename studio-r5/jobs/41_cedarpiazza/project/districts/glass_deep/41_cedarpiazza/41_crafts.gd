extends RefCounted
# 节点都与 41_Stonemasons 共用原点，便于镜头逐三角面检查。器物只在近处绘制。
const Meshwork=preload("41_handwork.gd")
const Q=preload("41_quarters.gd")
const Geo=preload("41_ground.gd")
const ZERO=Vector3.ZERO
const SCOOP_REST=Vector3(0,.9125,2.596)
const SCOOP_FLOAT=Vector3(0,.695,1.136)
var states:={}
var hardware:=[]
var nodes:=[]
var seats:={}
var enabled:={}
var point:=Vector3.ZERO
var light:OmniLight3D
var returning:MeshInstance3D
var elapsed:=0.
var anim:={}
var roots:={}
var zoom_range:=96.
var revision:=0

func _mount(view,m:Meshwork,id:String,p:Vector3,angle:float) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name="41_"+id
	piece.mesh=m.finish(id,view.library.stone)
	piece.position=p
	piece.rotation.y=angle
	view.add_child(piece)
	nodes.append(piece)
	roots[piece]=piece.transform
	return piece

func setup(view) -> void:
	var plan:Dictionary=view.plan
	for row in plan.blocks:
		if not row.indoors:continue
		var id:String=Q.BY_ROOM[row.use]
		var tr:=Transform3D(Basis(Vector3.UP,row.angle),Geo.vec(row.pos))
		tr.origin=tr*Vector3(0,0,-row.dims[2]*.271)
		seats[id]=tr
	for id in Q.VISITS:
		var start:Transform3D=seats.get(id,Transform3D.IDENTITY)
		var coord:Vector3=start.origin
		var yaw:float=start.basis.get_euler().y
		match id:
			"trace_seed":coord=Vector3(-4.007,0,-9.912)
			"trace_rim":coord=Vector3(11,.436,-31.82)
			"trace_seat":coord=Vector3(-65.637,.462,-54.48)
			"trace_pair":coord=Vector3(-103,.931,-46.183)
			"trace_drift":coord=Vector3(-41.687,-.4125,-316)
			"trace_cold":coord=Vector3(348.499,-32.864,57)
		states[id]=[]
		enabled[id]=false
		for changed in [false,true]:
			var body:=Meshwork.new()
			_shape(body,id,changed)
			var node:=_mount(view,body,id+("_after" if changed else "_before"),coord,yaw)
			states[id].append(node)
	_add_return(view)
	_add_bell(view)
	focus(ZERO,false)

func _shape(m:Meshwork,id:String,done:bool) -> void:
	# 台案、池水、挂杆和壶的位置均取自 city.py 的实际装配变换。
	match id:
		"trace_seed":
			m.dish(ZERO,8,.83)
			for i in 25:
				var a:=.47+i*.167
				var r:=.091+.041*sin(i*1.99)
				var p:=Vector3(cos(a)*r,.046,sin(a)*r) if done else Vector3(-.33-.035*(i%5),.002,-.31+.027*i)
				m.turn(p,[[0,0],[.009,.005],[.012,.018],[0,.027]],10,6,.93+.064*(i%2))
		"trace_rim":
			m.turn(ZERO,[[0,0],[.163,0],[.137,.046],[.074,.07],[.068,.418],[.082,.437],[0,.476]],7)
			for h in [.078,.362,.405]:m.hoop(Vector3.UP*h,.074,.014,8)
			m.rod(Vector3(0,.355,0),Vector3(.503,.355,0),.062,7)
			m.rod(Vector3(.503,.355,0),Vector3(.543,.231,0),.065,7,.049)
			m.rod(Vector3(.543,.228,0),Vector3(.543,.245,0),.041,24)
			var lever:=Vector3.RIGHT*.203 if done else Vector3.BACK*.203
			m.rod(Vector3.UP*.492-lever,Vector3.UP*.492+lever,.025,8)
			m.rod(Vector3.UP*.441,Vector3.UP*.522,.039,7)
			if done:
				for i in 9:
					var a:=i/9.
					var b:=(i+1.)/9.
					m.rod(Vector3(.543+.113*a,.25-1.46*a*a,0),Vector3(.543+.113*b,.25-1.46*b*b,0),.038-.015*a,18,.038-.015*b)
				m.hoop(Vector3(.655,-1.168,0),.19,.014,18)
		"trace_bath":
			_scallop(m,SCOOP_FLOAT if done else SCOOP_REST)
		"trace_dye":
			var length:=1.96 if done else .286
			var x:=-.088
			# 试染杆两端落在原晾架的第二、三根横木上。
			m.rod(Vector3(-1.863,3.562,-1.148),Vector3(1.56,3.562,-1.148),.041,6)
			for anchor in [-1.762,1.486]:m.knot(Vector3(anchor,3.562,-1.111),13,.74)
			m.rod(Vector3(x-.576,3.51,-.728),Vector3(x+.576,3.51,-.728),.038,6)
			for k in [-1.,1.]:m.rod(Vector3(x+k*.464,3.57,-1.15),Vector3(x+k*.464,3.51,-.728),.022,13)
			for j in 10:
				var left:=Vector3(x-.45+.09*j,3.503,-.728+.036*cos(j*PI))
				var right:=Vector3(x-.45+.09*(j+1),3.503,-.728+.036*cos((j+1)*PI))
				for band in [[0.,.742,12],[.742,.763,7],[.763,.871,19],[.871,.887,13],[.887,1.,12]]:
					var down:=Vector3(.044,-length,.226)
					m.quad(left+down*band[0],right+down*band[0],right+down*band[1],left+down*band[1],band[2])
				m.rod(left+Vector3(.044,-length,.226),left+Vector3(.041,-length-.131,.243),.006,13)
		"trace_leaf":
			var a:=Vector3(-.586,.912,.46)
			var b:=Vector3(.323,.905,.426)
			if done:m.twig(b,a,9,true)
			else:m.twig(a,b,9,false)
		"trace_clay","trace_cup":
			var p:=Vector3(.069,.899,.389)
			m.turn(p,[[0,0],[.082,0],[.075,.034],[.134,.116],[.153,.253],[.13,.246],[.111,.107],[0,.053]],8)
			var angle:float=PI*.5 if done else -PI*.5
			m.turn(p,[[.151,.236],[.156,.249],[.138,.258]],7,24,1.,TAU-.71,angle+.355)
			m.hoop(p+Vector3.UP*.072,.113,.007,7)
			if id=="trace_cup" and done:m.turn(p,[[0,.192],[.13,.192]],18,24)
			if id=="trace_clay":
				var q:=p+Vector3.RIGHT*(-.138 if done else .138)
				for j in 9:
					var a:=PI*j/9.
					var b:=PI*(j+1)/9.
					var side:float=-1. if done else 1.
					m.rod(q+Vector3(side*(sin(a)*.091-.023),.154+.064*cos(a),0),q+Vector3(side*(sin(b)*.091-.023),.154+.064*cos(b),0),.016,8)
		"trace_script":
			var end:=.405 if done else -.062
			m.rod(Vector3(end,.99,-.482),Vector3(end,.99,.482),.09,13)
			m.quad(Vector3(-.265,.904,-.405),Vector3(-.265,.904,.405),Vector3(end,.904,.405),Vector3(end,.904,-.405),13)
			for i in 5:
				var z:float=-.296+i*.104
				m.rod(Vector3(-.253,.907,z),Vector3(end,.907,z),.005,6,-1,4)
				if done:
					var x:float=-.143+i*.089
					m.turn(Vector3(x,.91,z),[[0,0],[.027,.004],[0,.006]],24,8)
					m.rod(Vector3(x,.912,z),Vector3(x,.912,z+.073),.006,24,-1,4)
			for x in [-.286,end]:m.rod(Vector3(x,.99,.474),Vector3(x,.99,.54),.051,7)
		"trace_honey":
			var p:=Vector3(-.253,.901+.81*.87,.1*cos(1.))
			m.turn(p,[[.074,-.036],[0,-.036]],10)
			var a:=p+Vector3(0,.135 if done else -.062,0)
			# 蜜棒架的叉口等高托住上提后的凹槽，前脚压在台面上。
			var post:=Vector3(-.536,p.y+.172,.378)
			m.rod(Vector3(post.x,.8985,post.z),post,.026,6)
			m.rod(post,p+Vector3(-.042,.171,.021),.017,7)
			m.rod(p+Vector3(-.048,.171,.021),p+Vector3(.095,.171,.036),.012,7)
			m.rod(a,a+Vector3(.21,.567,0),.018,6)
			for j in 4:m.hoop(a+Vector3(.012*j,.032*j,0),.05,.012,7,14)
			if done:
				m.rod(a+Vector3(-.042,0,0),p+Vector3(-.032,-.044,0),.011,10,.004)
		"trace_wheat":
			var p:=Vector3(.598,.899,.295)
			m.turn(p,[[0,0],[.149,0],[.192,.183],[.132,.343],[.068,.421],[.104,.521],[.031,.491],[0,.467]],13,13)
			m.hoop(p+Vector3.UP*.418,.075,.015,6)
			m.knot(p+Vector3(0,.423,.073),13,.86)
			if done:
				m.hoop(p+Vector3.UP*.39,.096,.017,12)
				m.knot(p+Vector3(.02,.387,.094),12,1.14)
		"trace_music":
			var p:=Vector3(.485,1.782,.077) if done else Vector3(.509,.91,.321)
			var rise:=Vector3(0,.143,.024) if done else Vector3(0,0,.161)
			m.face(p-Vector3(.106,0,0),p+Vector3(.108,0,0),p+rise,1)
			m.rod(p-Vector3(.105,0,0),p+Vector3(.109,0,0),.012,7)
			m.rod(p,p+rise,.008,8,.003)
			if done:m.rod(Vector3(.382,1.446,.077),Vector3(.651,2.332,.077),.014,7)
		"trace_guest":
			var p:=Vector3(0,.87*1.33,0) if done else Vector3(.591,0,.037)
			m.turn(p,[[0,0],[.223,0],[.218,.063],[.093,.136],[.057,.145],[.082,.226],[0,.247]],23)
			m.hoop(p+Vector3.UP*.058,.211,.016,8)
			m.hoop(p+Vector3.UP*.176,.069,.012,7)
		"trace_seat":
			var p:=Vector3(.054,.023,.206)
			var opening:=1.827 if done else .181
			for j in 11:
				var a:float=(j/11.-.5)*opening
				var b:float=((j+1.)/11.-.5)*opening
				var u:=Vector3(sin(a),.042*(j%2),-cos(a))
				var v:=Vector3(sin(b),.042*((j+1)%2),-cos(b))
				m.quad(p+u*.126,p+v*.126,p+v*.526,p+u*.526,13 if j%3 else 8)
				m.rod(p,p+u*.537,.009,6,.005,5)
				m.rod(p+u*.488,p+v*.488,.007,12)
			m.turn(p,[[0,-.023],[.042,-.021],[.038,.018],[0,.025]],7)
		"trace_pair":
			for s in [-1.,1.]:
				var p:=Vector3(.955*s,0,0)
				# 客用盏的钴蓝唇线高过碗腹。斟满后仍能辨认空盏时的记号。
				m.turn(p,[[.3,.214],[.296,.227],[.28,.224],[.277,.206]],19,24)
				if done:m.turn(p,[[.274,.178],[0,.178]],18)
		"trace_drift":
			var p:=Vector3(.021,0,-.404) if done else Vector3(-1.172,-.204,-.44)
			m.twig(p,p+Vector3(.042,.008,.746),7,done)
			for j in 3:m.turn(p+Vector3(.038,.011,.196*j),[[0,0],[.018,.013],[0,.036]],18,7)
		"trace_cold":
			var p:=Vector3(0,.84,0) if done else Vector3(-.432,.017,.029)
			for j in 3:m.hoop(p+Vector3.UP*.025*j,.149-.009*j,.016,13,18)
			if done:
				m.knot(p+Vector3(-.145,.022,0),12,1.)
				m.rod(p+Vector3(-.142,.062,0),p+Vector3(-.273,-.17,0),.013,13)

func _scallop(m:Meshwork,p:Vector3) -> void:
	# 内凹的贝勺有封闭的底和口沿。搁在石岸时底心落在半径 2.596 米处。
	var mid:=p+Vector3.UP*.022
	var prev:=PackedVector3Array()
	for i in 27:
		var a:=TAU*(i%26)/26.
		var wave:=.011 if i%2==0 else -.005
		var edge:=Vector3(.284*sin(a),0,-.275*cos(a)+.064*cos(a*2.)-.065)
		var rim:=p+edge*(1.+wave*3.)+Vector3.UP*(.134+.038*cos(a)+wave)
		var line:=PackedVector3Array([
			mid,mid+edge*.52+Vector3.UP*(.027+wave*.5),rim,
			rim-Vector3.UP*.018,p+edge*.58+Vector3.UP*.019,p+edge*.26,p
		])
		if i>0:
			for j in 6:
				var mat:=7 if j==2 else (1 if j<2 else 8)
				m.quad(prev[j],prev[j+1],line[j+1],line[j],mat,.928 if i%2 else 1.)
			if i%2==0:
				m.rod(line[1],rim,.006,7,.003,5)
		prev=line
	m.rod(p+Vector3(0,.067,.214),p+Vector3(0,.163,.521),.026,6,.043)
	m.rod(p+Vector3(0,.153,.48),p+Vector3(0,.181,.55),.044,8)
	m.rod(p+Vector3(0,.168,.501),p+Vector3(0,.173,.512),.048,7)

func _add_return(view) -> void:
	var m:=Meshwork.new()
	var p:=Vector3(2.971,.818,7.26)
	# 归饼盘托在原东侧灯座上，铜箍、短托与斜撑不伸入中央三米通道。
	m.hoop(ZERO,.089,.022,7)
	m.rod(Vector3(-.061,0,0),Vector3(-.563,0,0),.036,6)
	m.rod(Vector3(-.058,-.284,0),Vector3(-.479,0,0),.031,7)
	m.hoop(Vector3(0,-.28,0),.093,.023,7)
	m.dish(Vector3(-.527,.036,0),8,1.12)
	hardware.append(_mount(view,m,"return_tray",p,0.))
	returning=view.library.single("bread",view,p+Vector3(-.527,.09648,0),-PI*.62)
	returning.visible=false
	nodes.append(returning)
	light=OmniLight3D.new()
	light.name="41_Breadlight"
	light.position=p+Vector3(-.35,.76,0)
	light.light_color=Color("ffc670")
	light.omni_range=3.43
	light.light_energy=.78
	light.visible=false
	view.add_child(light)

func _add_bell(view) -> void:
	var m:=Meshwork.new()
	m.turn(ZERO,[[0,.524],[.13,.492],[.177,.416],[.211,.163],[.269,.064],[.287,0],[.252,.005],[.182,.182],[.131,.382],[0,.409]],7)
	m.hoop(Vector3.UP*.074,.265,.016,8)
	m.rod(Vector3.UP*.46,Vector3.DOWN*.079,.013,6)
	m.turn(Vector3.DOWN*.102,[[0,0],[.052,.051],[0,.099]],7,12)
	m.rod(Vector3.DOWN*.076,Vector3.DOWN*.927,.012,13)
	m.knot(Vector3.DOWN*.93,12,.83)
	m.rod(Vector3.UP*.48,Vector3.UP*.93,.029,7)
	var mount:=Vector3(-54.514,1.392,-41.968)
	var truss:=Meshwork.new()
	truss.rod(Vector3(0,.903,0),Vector3(-.682,.903,0),.053,6)
	truss.rod(Vector3(0,.46,0),Vector3(-.513,.902,0),.036,7)
	hardware.append(_mount(view,truss,"chime_bracket",mount,0.))
	hardware.append(_mount(view,m,"chime",mount-Vector3(.627,0,0),0.))

func focus(p:Vector3,low:bool) -> void:
	point=p
	zoom_range=45. if low else 96.
	for id in states:
		_select(id)
	for piece in hardware:
		piece.visible=point.distance_to(piece.position)<zoom_range
	light.visible=returning.visible and point.distance_to(returning.position)<17.

func _select(id:String) -> void:
	for j in 2:
		var piece:MeshInstance3D=states[id][j]
		piece.visible=bool(j)==enabled[id] and point.distance_to(piece.position)<zoom_range

func aim(id:String) -> Vector3:
	var node:MeshInstance3D=states[id][int(enabled[id])]
	var center:=node.mesh.get_aabb().get_center()
	match id:
		"trace_rim":center=Vector3(.214,.309,0)
		"trace_pair":center.x=-.955
		"trace_cold":center=Vector3(-.179,.746,0) if enabled[id] else center
	return node.transform*center

func restore(seen:Array,stage:int) -> void:
	anim.clear()
	for piece in roots:piece.transform=roots[piece]
	for id in states:
		enabled[id]=id in seen
		_select(id)
	mark_meal(stage,false)
	revision+=1

func visit(id:String) -> void:
	if not states.has(id) or enabled[id]:return
	enabled[id]=true
	_select(id)
	anim[id]=.32
	if id=="trace_bath":
		var ladle:MeshInstance3D=states[id][1]
		ladle.position=roots[ladle].origin+SCOOP_REST-SCOOP_FLOAT
	revision+=1

func mark_meal(stage:int,active:bool) -> void:
	returning.visible=stage>=7
	light.visible=returning.visible and point.distance_to(returning.position)<17.
	if active and stage==5:anim.bell=1.33
	revision+=1

func run(delta:float) -> void:
	elapsed+=delta
	for id in anim.keys():
		anim[id]=maxf(0.,anim[id]-delta)
		if id=="bell":
			var bell:MeshInstance3D=hardware[-1]
			var pivot:=Vector3.UP*.903
			var angle:float=.317*anim[id]*sin((1.33-anim[id])*16.3)
			bell.transform=roots[bell]*Transform3D(Basis(Vector3.BACK,angle),pivot-pivot.rotated(Vector3.BACK,angle))
		else:
			var piece:MeshInstance3D=states[id][1]
			var amount:=sin(anim[id]*PI/.32)
			var offset:=Vector3.UP*.033*amount
			if id in ["trace_rim","trace_pair","trace_music","trace_dye","trace_cold","trace_honey"]:offset=ZERO
			if id=="trace_guest":offset.y*=5.
			piece.position=roots[piece].origin+offset
		if anim[id]<=0.:anim.erase(id)
	if enabled.trace_bath and states.trace_bath[1].visible:
		var ladle:MeshInstance3D=states.trace_bath[1]
		# 先把勺底抬过池沿，再沿缓弧入水。落水后勺底始终低于最低波面。
		var k:=smoothstep(0.,1.,1.-float(anim.get("trace_bath",0.))/.32)
		var lift:=.24*sin(PI*k)+.009*k*sin(elapsed*1.61)
		ladle.position=roots[ladle].origin+(SCOOP_REST-SCOOP_FLOAT)*(1.-k)+Vector3.UP*lift
	if light.visible:light.light_energy=.79+.064*sin(elapsed*4.8)
