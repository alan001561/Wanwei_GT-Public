extends RefCounted

const A=preload("25_atlas.gd")
const L=preload("25_loom.gd")
const WATER=preload("25_water.gdshader")
const THREAD=preload("25_threads.gdshader")
const UP:=Vector3.UP
const P:=A.POOL
const DEEP:=Color("193041")
const BASALT:=Color("304751")
const JADE:=Color("77aea9")
const IVORY:=Color("ebdfb7")
const GREEN:=Color("407b6a")
const FROST:=Color("bedaD0")
const SEAMS:=Color("526e79")
const SILT:=Color("476c6e")
const AMBER:=Color("ebaa47")
const SALT_BLUE:=Color("82bfc3")
const STRATA:=[Vector2(.001,-38.6),Vector2(.28,-36.),Vector2(.49,-21.4),Vector2(.65,-16.),Vector2(.78,-9.3),Vector2(.91,-5.2),Vector2(.979,-2.65),Vector2(1.009,-.83),Vector2(1.027,1.04),Vector2(1.066,1.16)]
var surface:=ShaderMaterial.new()
var dew:=ShaderMaterial.new()
var lake: MeshInstance3D
var fine: Node3D
var background: Node3D
var terrain: Node3D
var salt_ridge: MeshInstance3D
var nameplates: Array=[]
var mat: ShaderMaterial
var land
var moon_center:=Vector3(8180,-196.2,-142.6)
var _last_simple:=false
var _tick:=0.0
var _brooks: Array=[]
var _roofs: Array=[]
var local_walls: Array=[]
var proximity:={}

func make(parent: Node3D,paths) -> void:
	land=paths
	mat=paths.mat
	terrain=Node3D.new()
	terrain.name="25_千灶地海"
	parent.add_child(terrain)
	background=Node3D.new()
	background.name="25_盐月潭窝"
	terrain.add_child(background)
	fine=Node3D.new()
	fine.name="25_可拆岸影"
	background.add_child(fine)
	surface.shader=WATER
	surface.resource_name="25_镜潮"
	dew.shader=THREAD
	dew.resource_name="25_落光"
	_catalogue()
	_shell()
	_mirror()
	_moon()
	_shore()
	_trails()

func sync(fish,night: float,simple: bool) -> void:
	lake.position.y=fish.water
	surface.set_shader_parameter("tide",fish.water-P.y)
	surface.set_shader_parameter("night",night)
	surface.set_shader_parameter("glints",float(fish.level==3))
	surface.set_shader_parameter("simple",simple)
	dew.set_shader_parameter("night",night)
	fine.visible=not simple
	_last_simple=simple

func focus(pos: Vector3) -> void:
	var distance:=A.xz(pos-P).length()
	background.visible=distance<560.
	for entry in _roofs:
		var p: Vector3=entry[0]
		var radius: float=entry[1]
		entry[2].visible=p.distance_squared_to(pos)<(radius+(228 if _last_simple else 446))**2

func advance(fish) -> void:
	var pt:=A.xz(fish.ripple_at-P)
	surface.set_shader_parameter("ripple",Vector3(pt.x,pt.y,fish.ripple_age))
	var token:=1
	if fish.ripple in ["bite","home"]: token=2
	if fish.ripple=="break": token=3
	surface.set_shader_parameter("signal_type",token)

func _mirror() -> void:
	# 在椭圆坐标中独立剖分水面和水下陆架，岸坡不覆盖上层道路。
	var w=L.new()
	var bed=L.new()
	var n:=144
	for ring in 34:
		for j in n:
			var angle:=TAU*j/n
			var f:=.0002+1.032*float(ring)/33.
			var q:=Vector3(cos(angle)*92*f,0,sin(angle)*68*f)
			w.vertex(q,UP,Color.WHITE,L.FOAM,Vector2(q.x,q.z))
			if ring>0:
				var i: int=(ring-1)*n
				var next: int=(j+1)%n
				w.stitch(i+j,i+next,i+n+next,i+n+j)
	lake=w.hang(background,surface,"25_镜潭水面")
	lake.position=P
	lake.extra_cull_margin=.6
	lake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lake.sorting_offset=4.0
	var last:=PackedVector3Array()
	for row in STRATA.size():
		var band:=PackedVector3Array()
		var radius: float=STRATA[row].x
		var h: float=STRATA[row].y
		for j in n:
			var a:=TAU*j/n
			var variation:=.022*sin(a*6.+row*.25)+.013*cos(a*17+row*.49)
			var off:=radius+variation*(1.-smoothstep(.74,1.,radius))
			var wet:=h+minf(.59,absf(h)*.12)*(.61*sin(a*12+row)+.51*cos(a*7+row*.45))
			band.append(P+Vector3(cos(a)*92*off,wet,sin(a)*68*off))
		if row>0:
			var col:=DEEP.lerp(SILT,radius)
			if row>=7: col=Color("748886")
			for j in n:
				var k:=(j+1)%n
				bed.quad(last[j],last[k],band[k],band[j],col,L.LICHEN if row>=7 else L.SHALE,UP)
		last=band
	for j in n:
		var k:=(j+1)%n
		bed.quad(last[j],last[k],last[k]-UP*14.,last[j]-UP*14.,BASALT,L.SHALE,last[j]-P)
	bed.hang(background,mat,"25_四叠陆架")

func _shell() -> void:
	var cliff=L.new()
	var columns=L.new()
	var s:=128
	var prev:=PackedVector3Array()
	# 潭顶有一条向纵深偏出的裂光带，所有岩顶仍处于地下层内。
	for k in 9:
		var ring:=PackedVector3Array()
		for j in s:
			var a:=TAU*j/s
			var r: float=[.004,.15,.45,.73,1.,1.42,2.,3.0,5.5][k]
			var cont:=1.+.048*sin(a*4.+.42*k)+.07*sin(a*7.7)+.018*cos(a*19.+k)
			var y:float=[-122.,-126.,-130.,-145.,-151.,-157.,-163.,-153.,-147.][k]
			y+=(sin(5*a+.27*k)*5.+4.*cos(a*11.-.74*k)+2.*sin(j*29.+k))*minf(1,r+.1)
			ring.append(Vector3(P.x+109.*r*cos(a)*cont-17,y,P.z+114.*r*sin(a)*cont-11))
		if k>0:
			for j in s:
				var j2: int=(j+1)%s
				var col:=DEEP.lerp(BASALT,.6+.24*sin(k+j*.31))
				cliff.quad(prev[j],prev[j2],ring[j2],ring[j],col,L.SHALE,-UP)
				if k<6 and (j*7+k*41)%9==0:
					var d:=6.+14.*(.5+.5*sin(.47*j+2.*k))
					var head:=ring[j]+UP*2
					columns.beam(head,head-UP*d,2.2+d*.14,col,L.SHALE,7,.27)
					columns.beam(head-UP*d*.77,head-UP*(d+.41),.68,JADE,L.SALT,5,.048)
		prev=ring
	# 外廊低于桥面，中央潭底更低；路面绝不从此壳取高。
	var shore:=PackedVector3Array()
	for k in range(1,8):
		var next:=PackedVector3Array()
		for j in s:
			var a:=TAU*j/s
			var rad: float=[0.,.234,.79,1.07,1.3,1.84,2.61,4.4][k]
			var y: float=[0.,-288.,-282.,-250.,-246.,-247.,-254.,-277.][k]+2.7*sin(8*a+k)*sin(4.7*a-.8*k)
			next.append(Vector3(P.x+92.*rad*cos(a),y,P.z+68.*rad*sin(a)))
		if k>1:
			for j in s:
				var jj:=(j+1)%s
				cliff.quad(shore[j],shore[jj],next[jj],next[j],BASALT,L.LICHEN,UP)
		shore=next
	for j in 80:
		var a:=TAU*j/80.
		var r:=1.07+.078*sin(a*5+.7)+.028*sin(j*19.)
		var dir:=Vector3(cos(a),0,sin(a))
		var x:=P.x+153*r*dir.x
		var z:=P.z+170*r*dir.z
		var h:=12.+35.*pow(.5+.5*sin(a*4.2+.3),.8)+15.*cos(a*6.61)
		var base:=Vector3(x,-245.,z)
		if not _far_from_road(base,19.): continue
		cliff.crag(base,Vector3(13.6,maxf(10.,h),16.),a*14+1.,BASALT,L.SHALE,10)
		if j%3==1:
			var foot:=base-dir*10.
			columns.crag(foot,Vector3(7.,maxf(8.,h*.78),7.),a*2.91,SILT,L.LICHEN,8)
	cliff.hang(background,mat,"25_回声洞顶与旧河床")
	columns.hang(background,mat,"25_倒悬石笋")

func _catalogue() -> void:
	for s in land.paths:
		var v: PackedVector3Array=s.spine
		for j in v.size()-1:
			var a:=A.xz(v[j])
			var b:=A.xz(v[j+1])
			var lo:=Vector2i(((a.min(b)-Vector2.ONE*28.)/48.).floor())
			var hi:=Vector2i(((a.max(b)+Vector2.ONE*28.)/48.).floor())
			var record:=[a,b,s.road.width*.55]
			for i in range(lo.x,hi.x+1):
				for k in range(lo.y,hi.y+1):
					var key:=Vector2i(i,k)
					if not proximity.has(key): proximity[key]=[]
					proximity[key].append(record)

func _far_from_road(p: Vector3,gap: float) -> bool:
	var q:=A.xz(p)
	for edge in proximity.get(Vector2i((q/48.).floor()),[]):
		if Geometry2D.get_closest_point_to_segment(q,edge[0],edge[1]).distance_to(q)<gap+edge[2]:
			return false
	return true

func _ray(m,a: Vector3,b: Vector3,wa: float,wb: float,tone: Color,type: int,sections:=8) -> void:
	var begin: int=m.pos.size()
	var axis:=(b-a).cross(Vector3(0,0,1)).normalized()
	if axis.length()<.1: axis=Vector3.RIGHT
	for i in sections+1:
		var f:=float(i)/sections
		var mid:=a.lerp(b,f)
		if type>1: mid+=Vector3(.23*sin(PI*f)*sin(3.9*f),0,.21*sin(f*PI))
		var side:=axis*lerpf(wa,wb,f)*.5
		m.vertex(mid-side,Vector3.BACK,tone,type,Vector2(0,f))
		m.vertex(mid+side,Vector3.BACK,tone,type,Vector2(1,f))
		if i>0:
			var j:=begin+(i-1)*2
			m.stitch(j,j+1,j+3,j+2)

func _moon() -> void:
	var sculpt=L.new()
	var scales=L.new()
	var stream=L.new()
	var last:=PackedVector3Array()
	var interior:=PackedVector3Array()
	var seam:=PackedVector3Array()
	# 新月背脊并非一张面，前后两层晶层围住苍青岩芯。
	for j in 87:
		var f:=float(j)/86.
		var a:=-1.05-4.15*f
		var arc:=Vector3(cos(a),sin(a),.16*sin(2.9*a)+.073)
		var radius:=44.5+sin(a*7.)*.63
		var w:=.35+8.76*pow(maxf(0.,sin(f*PI)),.83)
		var dir:=Vector3(cos(a),sin(a),.12*cos(a*3.))
		var center:=moon_center+arc*radius
		var row:=PackedVector3Array()
		for m in 12:
			var u:=TAU*m/12.
			var q:=center+dir*cos(u)*w*(1.+.06*cos(11*j+m))+Vector3.BACK*(sin(u)*w*.68)
			row.append(q)
		if j>0:
			for m in 12:
				var k:=(m+1)%12
				var c:=FROST.lerp(Color("81bdbd"),.4+.32*cos(m*.84))
				if m in [4,5,6]: c=IVORY
				sculpt.quad(last[m],last[k],row[k],row[m],c,L.SALT if m<7 else L.SHALE,row[m]-center)
		interior.append(row[5]+Vector3.BACK*.09)
		seam.append(row[2]+Vector3.BACK*.07)
		if j>3 and j<83 and j%2==0:
			var origin:=row[1]-dir*.73
			var height:=w*(.17+.49*(.5+.5*sin(j*34.)))
			scales.beam(origin,origin+dir*height+UP*1.4,.65+w*.096,SALT_BLUE,L.SALT,5,.086)
			scales.beam(row[4],row[4]+Vector3.BACK*.49+UP*.65,.23,IVORY,L.PEARL,6,.04)
		last=row
	sculpt.cable(interior,.205,Color("ffedbf"),L.PEARL,8)
	sculpt.cable(seam,.11,Color("c1f7da"),L.PEARL,6)
	for i in 23:
		var a:=-.35+i*.16
		var p:=P+Vector3(72.*cos(a),-1.5,-55.*sin(a)-7.)
		if p.z> -112. or p.x>P.x+62.: continue
		var h:=3.3+6.2*(1.+sin(a*2.5-.3))+.92*sin(i*117.)
		sculpt.crag(p,Vector3(10.,h,7.),i*.39,SEAMS,L.SHALE,8)
		scales.crag(p+Vector3(0,h*.68,1.),Vector3(8.,h*.42,4.4),i*.56,JADE,L.SALT,7)
	for i in 8:
		var start:=interior[48+i*3]+Vector3.BACK*2.7
		var foot:=Vector3(start.x+2.15,P.y-.28,start.z+3.9)
		_ray(stream,start,foot,1.49+.6*sin(i),.43+.65*absf(cos(i)),Color("8bdbec"),3,24)
		scales.hoop(foot+UP*.37,1.21,.74,.049,CYAN25(),L.FOAM,22)
	for j in 6:
		var head:=Vector3(P.x-59.+j*16.,-139.+j*.77,P.z-56.+j*8.)
		_ray(stream,head,head+Vector3(38.,-101.,35.),5.7+j*.66,13.+j*1.8,Color("82cfd9"),0)
	# 岩背延续到水下，留出映月孔，岸上南望可分辨同一轮弧。
	sculpt.crag(moon_center+Vector3(-28.,-40.,2.),Vector3(15.,13.,13.),.68,SEAMS,L.SHALE,9)
	salt_ridge=sculpt.hang(background,mat,"25_盐月脊")
	scales.hang(fine,mat,"25_结霜棱")
	var falls:=stream.hang(background,dew,"25_落泉与斜光")
	falls.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	falls.extra_cull_margin=1.0

static func CYAN25() -> Color:
	return Color("b1e3e0")

func _shore() -> void:
	var rocks=L.new()
	var foliage=L.new()
	var wreath=L.new()
	for i in 145:
		var a:=i*TAU/145.
		var dir:=Vector3(cos(a),0,sin(a))
		var q:=P+Vector3(dir.x*92,0,dir.z*68)*(1.015+.011*sin(i*2.35))
		if q.z> -44 and absf(q.x-8184)<6.8: continue
		var s:=.63+1.7*(.5+.5*cos(i*3.38))
		if _far_from_road(q,s+.32):
			rocks.crag(q-UP*.62,Vector3(s*1.5,s*.86,s),i*2.791,SILT,L.LICHEN,7)
			if i%5==0:
				var spit:=q-UP*.39
				for j in 6:
					var a2:=j*2.4
					var tail:=spit+Vector3(.52*cos(a2),0,.52*sin(a2))
					rocks.beam(tail,tail+Vector3(.38*cos(a2),.96+.68*cos(4.39*j),.32*sin(a2)),.184,JADE,L.SALT,5,.042)
		if i%3==0 and q.z> -112:
			var wet:=q-dir*1.21
			for j in 10:
				var u:=j*2.4
				var base:=wet+Vector3(.48*cos(u),-1.95,.46*sin(u))
				var tip:=wet+Vector3(.84*cos(u),.51+.45*sin(2.29*j),.95*sin(u))
				var elbow:=base.lerp(tip,.72)+UP*.2
				foliage.cable(PackedVector3Array([base,elbow,tip]),.028,GREEN,L.LEAF,5,.012)
				foliage.tri(elbow-Vector3(.08,.023,.024),elbow+Vector3(.08,.026,.029),tip+UP*.15,Color("87b47f"),L.LEAF)
				if j%3==1:
					foliage.beam(tip-UP*.08,tip+UP*.16,.048,IVORY,L.PEARL,6,.023)
		if i%6==0:
			var start:=q-dir*1.71
			wreath.scroll(start,start+Vector3(-dir.z,0,dir.x)*1.88,start-dir*.34+Vector3(-dir.z,0,dir.x)*.9,.023,Color("c6eee3"),L.FOAM,5)
	for i in 46:
		var a:=i*2.39996
		var q:=P+Vector3(66*cos(a),-15.-6.*sin(4.37*a),45*sin(a))
		rocks.crag(q,Vector3(2.38,6.,2.16),.77*i,DEEP,L.SHALE,6)
	rocks.hang(background,mat,"25_潮孔与礁石")
	foliage.hang(fine,mat,"25_香蒲",123.)
	wreath.hang(fine,mat,"25_岸沫").position.y=.05

func _trails() -> void:
	# 随沉积方向开廊。只有接缝末段采用冻结断面，桥下及汇流点保留挑空。
	var index:=0
	for path in land.paths:
		index+=1
		var r: Dictionary=path.road
		var spine: PackedVector3Array=path.spine
		var sides: PackedVector3Array=path.sides
		var shadow=L.new()
		var details=L.new()
		var crystals=L.new()
		var previous:=PackedVector3Array()
		var next_light:=9. if r.length<100. else 15.
		var gate: bool=r.b in A.GATES
		var junction: bool=r.zone=="岸" or r.zone=="台"
		var bridge: bool=r.zone=="桥"
		var color:=SILT if r.zone=="盐" else BASALT
		var low:=spine[0]
		var high:=spine[0]
		var last_outer:=false
		for i in spine.size():
			var p:=spine[i]
			low=low.min(p)
			high=high.max(p)
			var u:=sides[i]
			var t:=u.cross(UP)
			var width: float=path.widths[i]
			var dist: float=path.dist[i]
			var end_dist: float=r.length-dist
			var phase:=index*132.17+dist*.028
			var side_val:=sin(phase)
			var deep:=p.distance_to(P)>273.
			var outer:=deep or (not junction and not bridge and p.distance_to(P)>186.)
			var port:=gate and i==spine.size()-1
			if (outer or last_outer) and not port:
				var left: float=width+7.+4.8*sin(phase*.62)+4.*side_val
				var right: float=width+12.+4.*cos(phase*.817)-3.9*side_val
				var roof_height:=21.+5.28*cos(phase*.43)+8.*absf(side_val)
				if r.zone=="峡" or bridge:
					roof_height+=15.
					left+=9.5
					right+=6.3
				left=maxf(left,width+3.9)
				right=maxf(right,width+4.3)
				var delta:=minf(dist,end_dist)
				var open:=1.-smoothstep(8.,62.,delta)
				if gate: open=1.-smoothstep(8.,62.,dist)
				left+=open*22.
				right+=open*23.
				roof_height+=open*18.
				var sink:=-24. if bridge else -6.6+sin(phase*.7)*1.64
				var offset:=side_val*3.55
				var loop:=PackedVector3Array([
					p-u*left+UP*sink,p-u*(left+2.)+UP*(2.3+side_val*1.74),
					p-u*(left+1.9)+UP*roof_height*.38,p-u*(left*.81)+UP*(roof_height*.75+side_val*2.1),
					p-u*(left*.53)+UP*roof_height*.93,p+u*offset+UP*roof_height,
					p+u*right*.62+UP*roof_height*.88,p+u*right*.98+UP*(roof_height*.69+offset),
					p+u*(right+.64)+UP*roof_height*.29,p+u*right+UP*(2.-side_val*1.5),
					p+u*right*.9+UP*sink])
				if not previous.is_empty():
					for j in 11:
						var k: int=(j+1)%11
						var c:=color.lightened(.027*(j%3)+.016*sin(phase*8.+j))
						if j==10: c=DEEP
						shadow.quad(previous[j],previous[k],loop[k],loop[j],c,L.LICHEN if j in [0,8,9] else L.SHALE,p+UP*3.-loop[j])
					if i%3==0 and delta>27.:
						var shift: int=1 if side_val>0 else 9
						var clump:=loop[shift]
						var h:=5.+2.9*cos(phase*3.4)
						var w:=minf(2.8,(clump.distance_to(p)-width)*.38)
						if w>.3:
							shadow.crag(clump,Vector3(w,h,w*1.25),phase,color,L.SHALE,7)
							crystals.crag(clump+UP*.64*h,Vector3(.53*w,.61*h,.59*w),phase+3.1,JADE if r.zone=="盐" else SEAMS,L.SALT if i%2==0 else L.LICHEN,6)
					if i%5==0:
						var top:=loop[4].lerp(loop[5],.62)
						details.beam(top+UP*1.2,top-UP*(roof_height*.26),1.62,SEAMS,L.SHALE,7,.22)
						details.beam(top-UP*(roof_height*.25),top-UP*(roof_height*.32),.34,FROST,L.SALT,6,.042)
				previous=loop
			elif port and not previous.is_empty():
				var v: Array=[Vector2(-6,-7),Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(-2,9.5),Vector2(0,10),Vector2(2,9.5),Vector2(4,9),Vector2(6,7),Vector2(6,0),Vector2(6,-7)]
				for j in 11:
					var k: int=(j+1)%11
					var a: Vector3=p+u*v[j].x+UP*v[j].y
					var b: Vector3=p+u*v[k].x+UP*v[k].y
					shadow.quad(previous[j],previous[k],b,a,BASALT,L.SHALE,p+UP*4.-a)
			else:
				previous.clear()
			last_outer=outer
			if i>0 and i<spine.size()-1 and dist>7.3 and end_dist>8.5:
				if not bridge and r.zone!="台":
					for s in [-1.,1.]:
						var rim: Vector3=p+u*width*s
						if rim.distance_to(P)<99. and rim.z>P.z: continue
						var rad:=1.9+.8*sin(phase*5.+s)
						if _far_from_road(rim+u*s*rad*1.37,rad):
							var y:=2.98+1.4*sin(phase*2.38)
							var bed: Vector3=rim+u*s*rad*1.37-UP*(y-.39)
							shadow.crag(bed,Vector3(rad,y,rad*.87),phase+s,color,L.LICHEN,6)
				if dist>=next_light and r.zone!="台":
					var s:=1. if (i+index)%3==0 else -1.
					var at: Vector3=p+u*(width-.31)*s
					if deep or _far_from_road(at+u*s*2.,.01):
						_waylight(details,at,t,u,s,phase,bridge)
						next_light=dist+lerpf(19.,33.,.5+.5*side_val) if deep else dist+13.
		var chunk:=Node3D.new()
		chunk.name="25_岩廊_"+r.name
		terrain.add_child(chunk)
		if not shadow.ix.is_empty(): shadow.hang(chunk,mat,"25_层岩")
		if not details.ix.is_empty(): details.hang(chunk,mat,"25_行灯",316.)
		if not crystals.ix.is_empty(): crystals.hang(chunk,mat,"25_盐鳞",226.)
		_roofs.append([(low+high)*.5,(high-low).length()*.5,chunk])

func _waylight(m,p: Vector3,t: Vector3,u: Vector3,s: float,phase: float,bridge: bool) -> void:
	var h:=.68+.18*sin(phase*.87)
	if bridge: h+=.49
	var top:=p+UP*h
	m.beam(p-UP*.11,top,.167,SEAMS,L.SLATE,7,.114)
	m.beam(top-UP*.077,top,.163,Color("945539"),L.WOOD,8)
	m.beam(top,top+UP*.216,.102,Color("ffbe68"),L.FLAME,8,.092)
	m.beam(top+UP*.214,top+UP*.32,.161,Color("794d38"),L.BRASS,8,.027)
	if not bridge:
		var a:=p+u*.51*s-UP*1.72
		for j in 3:
			var limb:=a+t*(j-1)*.22
			var b:=limb+UP*(2.+.42*sin(j+phase))+u*s*.15*j
			m.beam(limb,b,.117,FROST,L.SALT,5,.04)
