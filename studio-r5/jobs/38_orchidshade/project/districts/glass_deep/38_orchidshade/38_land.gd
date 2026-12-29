extends RefCounted

## 仅此文件描述相对于谷口的实走地坪，外部接口统一在模块换算岛内坐标。
const ORIGIN := Vector3(0,-228,-12288)
const GATES := {
	"D37_38": [Vector3(-2048,-36,224), Vector3.LEFT, Vector3.BACK],
	"D38_39": [Vector3(2048,-60,-608), Vector3.RIGHT, Vector3.BACK],
	"D38_43": [Vector3(736,-48,2048), Vector3.BACK, Vector3.RIGHT],
}
const SECTION := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const OFFSET := [-6.,-3.,0.,3.,6.]
const RACK := Vector3(-6,0,-16.5)
const PEACH := Vector3(3.45,0,-6.65)
const PEAR := Vector3(-4.05,0,-15)
const RETURN_BOOK := Vector3(2.51,.841,7.48)
const SHOP := [Vector3(5,0,-11),Vector3(-20,0,-15),Vector3(23,0,15),Vector3(-20,0,16)]
const ROT := [0.,1.5707963268,3.14159265359,-1.5707963268]
const ROUTE_NAMES := ["西 · 砧声岭","东 · 橘井堤","南 · 蜜灯埠","北瀑望廊","梅根曲栈","梨阴引渠"]
const WIDTH := [4.8,5.2,4.9,4.1,3.9,3.95]
const ROUTE_MAT := ["flagstone","gneiss","cedar","gneiss","cedar","flagstone"]
const JUNCTIONS := [Vector3(-518,-9,91), Vector3(517,-18,-78), Vector3(245,-9,407)]

var paths := []
var stations := []
var walkways := []
var skirts := []
var brooks := []
var seams := {}
var bins := {}
var triangles := PackedVector3Array()
var tri_layers := PackedInt32Array()
var barriers := []
var barrier_bins := {}
var surfaces := {}
var bridge_under := Vector3(0,0,-32)
var bridge_over := Vector3(0,4.65,-32)
var _up := Vector3.UP

func _init():
	_center()
	_network()
	for i in GATES.size():
		_threshold(GATES.keys()[i])
	_rack()
	_bridge()
	_interiors()

static func inside(p: Vector3) -> bool:
	return p.x >= -2048 and p.x < 2048 and p.z >= -2048 and p.z < 2048 and p.y >= -452 and p.y < 132

static func address(island: Vector3) -> Vector2i:
	return Vector2i(floori((island.x+16384.)/256.),floori((island.z+16384.)/256.))

static func _bin(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/8.),floori(p.z/8.))

func _register(a: Vector3,b: Vector3,c: Vector3,layer: int):
	var idx := triangles.size()
	triangles.append(a)
	triangles.append(b)
	triangles.append(c)
	tri_layers.append(layer)
	var low := _bin(a.min(b).min(c)-Vector3(.001,0,.001))
	var high := _bin(a.max(b).max(c)+Vector3(.001,0,.001))
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var key := Vector2i(x,z)
			if not bins.has(key):
				bins[key]=[]
			bins[key].append(idx)

func at(p: Vector3, layer: int = -1) -> float:
	if not inside(p):
		return -INF
	var records = bins.get(_bin(p))
	if records == null:
		return -INF
	var found := -INF
	for idx in records:
		if layer >= 0 and tri_layers[idx/3] != layer:
			continue
		var a := triangles[idx]
		var b := triangles[idx+1]-a
		var c := triangles[idx+2]-a
		var d := p-a
		var det := b.x*c.z-b.z*c.x
		if absf(det)<.000001:
			continue
		var u := (d.x*c.z-d.z*c.x)/det
		var v := (b.x*d.z-b.z*d.x)/det
		if u < -.00002 or v < -.00002 or u+v > 1.00002:
			continue
		var y := a.y+b.y*u+c.y*v
		if y>p.y+.34 or y<p.y-3.2:
			continue
		found=maxf(found,y)
	return found

func _obstacle(p:Vector3,half:Vector2,h:float,tag:String,round_shape:bool=false,rot:float=0.):
	var index:=barriers.size()
	barriers.append([p,half,h,tag,round_shape,rot])
	var d:=Vector3.ONE*(half.length()+.52)
	var lo:=_bin(p-d)
	var hi:=_bin(p+d)
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var k:=Vector2i(x,z)
			if not barrier_bins.has(k):
				barrier_bins[k]=[]
			barrier_bins[k].append(index)

func solid(p:Vector3,radius:float=.305,person_height:float=1.72) -> bool:
	for i in barrier_bins.get(_bin(p),[]):
		var b=barriers[i]
		var d:Vector3=p-b[0]
		if d.y>=b[2]-.015 or d.y+person_height<=.0:
			continue
		var q:=Vector2(d.x,d.z).rotated(b[5])
		if b[4]:
			if q.length_squared() < (b[1].x+radius)*(b[1].x+radius):
				return true
		else:
			var e:Vector2=q.abs()-b[1]
			if e.max(Vector2.ZERO).length_squared()<=radius*radius:
				return true
	return false

func obstructed(p:Vector3,enabled:Dictionary,radius:float=.305) -> bool:
	var y:=at(p)
	if not is_finite(y):
		return true
	p.y=y
	for id in GATES:
		if enabled.get(id,false):
			continue
		var g=GATES[id]
		var d:Vector3=p-g[0]
		if d.dot(g[1])>=-10.0-radius and absf(d.dot(g[2]))<6.+radius:
			return true
	if p.z < -30.22 and p.z > -33.78 and absf(p.x)<16. and p.y<3.5 and p.y+1.72>4.21:
		return true
	if p.y<1.9 and p.z < RACK.z-1.12 and absf(p.x-RACK.x)<1.24 and p.z>RACK.z-1.69:
		return true
	return solid(p,radius)

func lens_solid(p:Vector3) -> bool:
	if solid(p,.15,.19):
		return true
	# 镜头碰撞还要检验屋面、廊梁、桥面和架底，不把这些体积投影成整层禁行。
	for k in 4:
		var q:Vector3=(p-SHOP[k]).rotated(_up,-ROT[k])
		if absf(q.x)>5.04 or absf(q.z)>4.36:
			continue
		var w:=absf(q.z)/4.26
		var eave:=4.91-1.99*pow(w,.74)+.31*pow(w,4.)+.48*pow(absf(q.x)/4.94,5.)*(.4+.6*w)
		if q.y>=eave-.29 and q.y<=eave+.24:
			return true
		if (absf(q.z)<.29 or absf(absf(q.z)-3.42)<.29) and q.y>2.93 and q.y<3.55:
			return true
		if absf(q.x)<2.72 and absf(q.z-3.75)<.29 and q.y>2.23 and q.y<3.29:
			return true
	if absf(p.x)<36.1 and absf(p.z+32.)<1.98:
		var deck:=4.65*smoothstep(0.,24.,36.-absf(p.x))
		if p.y>=deck-.56 and p.y<=deck+.18:
			return true
	var q:=p-RACK
	if absf(q.x)<1.39 and q.z>=-1.77 and q.z<6.81:
		var height:=2.55*clampf((6.69-q.z)/5.04,0.,1.)
		if q.y>height-.31 and q.y<height+.16:
			return true
	return false

func _draw_tri(mat:String,a:Vector3,b:Vector3,c:Vector3,col:Color,uv_a:Vector2,uv_b:Vector2,uv_c:Vector2,correct:bool=true):
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.length_squared()<.5:
		return
	if correct and n.y<0:
		var t:=b
		b=c
		c=t
		var uv:=uv_b
		uv_b=uv_c
		uv_c=uv
		n=-n
	var key:=mat
	var mid:=(a+b+c)/3.
	if mat!="deep_slate_01" and mid.length_squared()>15376. and maxf(a.distance_squared_to(b),b.distance_squared_to(c))<16384.:
		var cell:=address(mid+ORIGIN)
		key="%s__%d_%d"%[mat,cell.x,cell.y]
	if not surfaces.has(key):
		surfaces[key]=[PackedVector3Array(),PackedVector3Array(),PackedVector2Array(),PackedColorArray()]
	var s=surfaces[key]
	s[0].append(a)
	s[0].append(b)
	s[0].append(c)
	s[2].append(uv_a)
	s[2].append(uv_b)
	s[2].append(uv_c)
	for j in 3:
		s[1].append(n)
		s[3].append(col)

func quad(mat:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color=Color.WHITE,layer:int=-1,start:float=0.,scale_uv:float=.42):
	var w:=a.distance_to(b)*scale_uv
	var h:=.5*(a.distance_to(d)+b.distance_to(c))*scale_uv
	var p:=Vector2(0,start*scale_uv)
	var q:=p+Vector2(w,0)
	var r:=q+Vector2(0,h)
	var s:=p+Vector2(0,h)
	_draw_tri(mat,a,b,c,col,p,q,r)
	_draw_tri(mat,a,c,d,col,p,r,s)
	if layer>=0:
		_register(a,b,c,layer)
		_register(a,c,d,layer)

func _center():
	# 中心是一片不规则的冲积扇，铺装和薄薄的肩石另作细层。首四米完整无障碍。
	var old:=Vector3.ZERO
	var center:=Vector3(0,0,-5)
	var rim:=PackedVector3Array()
	for j in range(65):
		var t:=j*TAU/64.
		var r:=1.+.057*sin(t*3.)+.028*cos(t*8.)
		# 两端桥头有独立回转余地，倒走出桥后能绕到桥下。
		r+=.112*smoothstep(.48,.69,absf(cos(t)))*smoothstep(.37,.58,-sin(t))
		var p:=center+Vector3(50.8*r*cos(t),0,49.*r*sin(t))
		# 浅潭向北接树台，平地到第一道起坡为止。
		p.z=maxf(p.z,-47.49+.38*cos(p.x*.33))
		if j>0:
			_draw_tri("loam",center,old,p,Color(.91,.94,.89),Vector2(0,-2.5),Vector2(old.x,old.z)*.5,Vector2(p.x,p.z)*.5)
			_register(center,old,p,0)
			quad("moss",old,p,p*1.19-Vector3.UP*.86,old*1.19-Vector3.UP*.86,Color(.78,.88,.79))
		if j<64:rim.append(p*1.19-_up*.86)
		old=p
	skirts.append([Vector3.ZERO,rim])
	# 脚下主街，避免一块图平铺整个广场。
	for chain in [
		[Vector3(0,0,16),Vector3(0,0,7),Vector3(0,0,0),Vector3(1,0,-5),Vector3(4,0,-9),Vector3(5,0,-12)],
		[Vector3(0,0,0),Vector3(-4,0,-5),Vector3(-6,0,-9.81)],
		[Vector3(-5,0,-6),Vector3(-12,0,-10),Vector3(-17,0,-15)],
		[Vector3(-10,0,0),Vector3(-13,0,9),Vector3(-16,0,16)],
		[Vector3(11,0,1),Vector3(19,0,7),Vector3(23,0,12)],
		[Vector3(-38,0,-32),Vector3(-22,0,-24),Vector3(-9,0,-23),Vector3(0,0,-25),Vector3(13,0,-24),Vector3(29,0,-30),Vector3(36,0,-32)],
		[Vector3(0,0,-10),Vector3(-1,0,-19),Vector3(0,0,-28),Vector3(0,0,-44)],
		[Vector3(-40,0,-32),Vector3(-37,0,-11),Vector3(-33,0,2),Vector3(-30,0,21),Vector3(-14,0,32),Vector3(3,0,31),Vector3(22,0,31),Vector3(36,0,14),Vector3(35,0,1),Vector3(39,0,-15),Vector3(37,0,-32)]
	]:
		pave(chain,1.47 if chain.size()<6 else 1.85)

func pave(chain:Array,half:float):
	walkways.append([chain,half])
	var prev:Vector3=Vector3.ZERO
	var dist:=0.
	for i in chain.size():
		var dir:Vector3=(chain[mini(i+1,chain.size()-1)]-chain[maxi(i-1,0)]).normalized()
		var side:=dir.cross(_up).normalized()
		var offset:=_up*(.014+walkways.size()*.001)
		if i>0:
			var a:Vector3=chain[i-1]+offset
			var b:Vector3=chain[i]+offset
			quad("flagstone",a-prev*half,a+prev*half,b+side*half,b-side*half,Color(.95,.96,.91),-1,dist,.47)
			for sign_x in [-1.,1.]:
				var s:float=sign_x
				quad("gneiss",a+prev*(s*half),a+prev*(s*(half+.21))-_up*.011,b+side*(s*(half+.21))-_up*.011,b+side*(s*half),Color(.81,.79,.69),-1,dist)
			dist+=a.distance_to(b)
		prev=side

func _network():
	var routes:=[
		[Vector3.ZERO,Vector3(-23,0,0),Vector3(-52,0,3),Vector3(-91,0,11),Vector3(-216,-3,69),Vector3(-365,-6,113),Vector3(-518,-9,91),Vector3(-721,-16,47),Vector3(-918,-18,78),Vector3(-1100,-21,196),Vector3(-1332,-27,236),Vector3(-1493,-29,174),Vector3(-1688,-31,157),Vector3(-1872,-34,218),Vector3(-2000,-36,224),Vector3(-2032,-36,224)],
		[Vector3.ZERO,Vector3(23,0,2),Vector3(52,0,1),Vector3(88,0,-9),Vector3(245,-5,-24),Vector3(395,-11,-72),Vector3(517,-18,-78),Vector3(750,-22,-92),Vector3(901,-29,-177),Vector3(1097,-33,-344),Vector3(1282,-39,-363),Vector3(1468,-43,-405),Vector3(1675,-50,-514),Vector3(1890,-57,-616),Vector3(2000,-60,-608),Vector3(2032,-60,-608)],
		[Vector3.ZERO,Vector3(0,0,27),Vector3(11,0,61),Vector3(36,0,95),Vector3(153,-3,223),Vector3(245,-9,407),Vector3(298,-12,550),Vector3(312,-16,736),Vector3(353,-21,889),Vector3(461,-26,1041),Vector3(645,-29,1200),Vector3(704,-33,1371),Vector3(700,-37,1573),Vector3(645,-44,1731),Vector3(714,-47,1911),Vector3(736,-48,2000),Vector3(736,-48,2032)],
		[Vector3(-518,-9,91),Vector3(-535,-7,-40),Vector3(-448,-4,-182),Vector3(-308,4,-286),Vector3(-154,13,-368),Vector3(0,16,-342),Vector3(174,8,-350),Vector3(328,-2,-296),Vector3(491,-13,-172),Vector3(517,-18,-78)],
		[Vector3(-518,-9,91),Vector3(-432,-10,237),Vector3(-301,-11,367),Vector3(-76,-15,472),Vector3(111,-12,490),Vector3(245,-9,407)],
		[Vector3(245,-9,407),Vector3(373,-9,338),Vector3(512,-13,211),Vector3(546,-15,87),Vector3(517,-18,-78)]
	]
	_junctions()
	for k in routes.size():
		var ctl:Array=routes[k]
		var p:=PackedVector3Array()
		for i in range(ctl.size()-1):
			var a:Vector3=ctl[i]
			var b:Vector3=ctl[i+1]
			var prev:Vector3=ctl[maxi(0,i-1)]
			var next:Vector3=ctl[mini(ctl.size()-1,i+2)]
			var count:=maxi(1,ceili(a.distance_to(b)/9.))
			for j in count:
				var f:=j/float(count)
				var v:=a.cubic_interpolate(b,prev,next,f)
				if k<3 and (i<3 or i>=ctl.size()-2):
					v=a.lerp(b,f)
				if k<3 and i==3:
					v.y=lerpf(a.y,b.y,f*f)
				# 进同一个岔口的三条支臂在各自的前两段共用一个标高。
				for center:Vector3 in JUNCTIONS:
					var radius:=Vector2(v.x-center.x,v.z-center.z).length()
					if radius<49.:
						v.y=lerpf(center.y,v.y,smoothstep(20.,49.,radius))
				p.push_back(v)
		p.append(ctl[-1])
		if k<3:
			var g=GATES.values()[k]
			p.append(g[0]-g[1]*12.)
		paths.append(p)
		_strip(k,p)

func junction_distance(p:Vector3) -> float:
	var dist_sq:=INF
	for center:Vector3 in JUNCTIONS:
		dist_sq=minf(dist_sq,p.distance_squared_to(center))
	return sqrt(dist_sq)

func _junctions():
	# 一处落脚坪只铺一次。最外一圈为湿苔漫边，内部水磨石顺圆弧收口。
	for index in JUNCTIONS.size():
		var center:Vector3=JUNCTIONS[index]
		var rim:=PackedVector3Array()
		for j in 48:
			var a:=j*TAU/48.
			var b:=(j+1)*TAU/48.
			var dir_a:=Vector3(cos(a),0,sin(a))
			var dir_b:=Vector3(cos(b),0,sin(b))
			var ra:=14.24+.43*sin(3.*a+index)+.19*cos(7.*a)
			var rb:=14.24+.43*sin(3.*b+index)+.19*cos(7.*b)
			var side_a:=center+dir_a*ra
			var side_b:=center+dir_b*rb
			_register(center,side_a,side_b,1)
			var q:=center+dir_a*2.75
			var r:=center+dir_b*2.75
			_draw_tri("gneiss",center,q,r,Color(.83,.76,.63),Vector2.ZERO,Vector2(dir_a.x,dir_a.z),Vector2(dir_b.x,dir_b.z))
			quad("step",q,r,center+dir_b*3.06,center+dir_a*3.06,Color(.64,.61,.49))
			quad("flagstone",center+dir_a*3.06,center+dir_b*3.06,side_b,side_a,Color(.89,.9,.81))
			quad("moss",side_a,side_b,side_b+dir_b*1.34-_up*.41,side_a+dir_a*1.34-_up*.41,Color(.81,.86,.72))
			rim.append(side_a+dir_a*1.34-_up*.41)
		skirts.append([center,rim])

func _strip(k:int,path:PackedVector3Array):
	var count:=path.size()-(1 if k<3 else 0)
	var old:=[]
	var dist:=0.
	var half:float=WIDTH[k]
	for j in count:
		var p:=path[j]
		var beds:=[]
		var junction:=junction_distance(p)
		var ahead:=(path[mini(j+1,count-1)]-path[maxi(j-1,0)]).normalized()
		var side:=ahead.cross(Vector3.UP).normalized()
		var pinch:=1.
		if k<3:
			pinch=clampf((p.distance_to(GATES.values()[k][0])-16.)/35.,0.,1.)
			if j==count-1:
				side=GATES.values()[k][1].cross(_up)
		var width:=lerpf(6.,half+.31*sin(dist*.039+k),pinch)
		var channel:=width*.5
		var row:=[]
		for s in [-1.,1.]:
			var l:float=s
			var v:=side*l
			var main:=p+v*(channel-.22)
			var stone:=p+v*channel
			var brink:=p+v*(channel+.34)
			var edge:=p+v*(width-.86)
			var last:=p+v*width
			row.append([p,main,stone,brink,edge,last])
		if j>0:
			var step:=p.distance_to(path[j-1])
			var center_zone:=k<3 and p.length()<44.
			var prev_junction:=junction_distance(path[j-1])
			var in_plaza:=maxf(junction,prev_junction)<12.
			var near_plaza:=minf(junction,prev_junction)<16.
			for i in 2:
				var a:Array=old[i]
				var b:Array=row[i]
				for u in 5:
					var mat:String=[ROUTE_MAT[k],"gneiss","loam","moss","loam"][u]
					var col:=Color.WHITE
					if k==2 and u==0:
						col=Color(.81,.86,.8)
					if in_plaza:
						continue
					if center_zone:
						if u<=1:
							var lift:=Vector3.UP*(.008+.001*k)
							quad(mat,a[u]+lift,a[u+1]+lift,b[u+1]+lift,b[u]+lift,col,-1,dist,.42)
					else:
						var lift:=Vector3.UP*(.0031+.001*k) if (k<3 and p.length()<64.) or near_plaza else Vector3.ZERO
						if lift!=Vector3.ZERO:
							quad(mat,a[u]+lift,a[u+1]+lift,b[u+1]+lift,b[u]+lift,col,-1,dist,.42 if mat!="cedar" else .87)
							_register(a[u],a[u+1],b[u+1],1)
							_register(a[u],b[u+1],b[u],1)
						else:
							quad(mat,a[u],a[u+1],b[u+1],b[u],col,1,dist,.42 if mat!="cedar" else .87)
				if not center_zone and pinch>.04 and minf(junction,prev_junction)>20.:
					var v0:Vector3=(a[5]-a[0]).normalized()
					var v1:Vector3=(b[5]-b[0]).normalized()
					var bank:=.9 if i==0 else 1.9
					var x:Vector3=a[5]+v0*bank-_up*.13
					var y:Vector3=b[5]+v1*bank-_up*.13
					quad("gneiss",a[5],a[5]-_up*.49,b[5]-_up*.49,b[5],Color(.68,.79,.8),-1,dist)
					quad("brook",a[5]-_up*.13,x,y,b[5]-_up*.13,Color(.79,.94,.97),-1,dist)
					var h0:=1.2+.75*sin(dist*.044+float(i))
					var h1:=1.2+.75*sin((dist+step)*.044+float(i))
					var l:=x+v0*4.2+_up*h0
					var r:=y+v1*4.2+_up*h1
					quad("moss",x,l,r,y,Color(.86,.9,.68),-1,dist)
					# 用已生成的坡面边和路肩三角形落脚，保留可独立查验的顶点。
					beds.append([y,r,a[4],a[5],b[5]])
					var e0:=l+v0*13.+_up*(10.+6.*cos(dist*.018))
					var e1:=r+v1*13.+_up*(10.+6.*cos((dist+step)*.018))
					if inside(e0) and inside(e1):
						quad("gneiss",l,e0,e1,r,Color(.48,.62,.66),-1,dist,.15)
			dist+=step
		if j%2==0 and (k>=3 or p.length()>55.) and pinch>.97 and junction>24. and beds.size()==2:
			var lamp:=p-side*(width-.38)
			var roots:=[]
			for i in 2:
				var bed:Array=beds[i]
				var y:Vector3=bed[0]
				var root:=y.lerp(bed[1],.51+.15*sin(j*2.39+i*3.1))
				roots.append(root)
			stations.append([p,side,width,k,j,beds,roots,lamp])
			if j%6==0:
				_obstacle(lamp,Vector2(.26,.26),2.53,"园路风灯",true)
		old=row

func _threshold(id:String):
	var g:Array=GATES[id]
	var c:Vector3=g[0]
	var dir:Vector3=g[1]
	var side:Vector3=g[2]
	var edge:=[]
	var arch:=[]
	for f in OFFSET:
		var p:Vector3=c+side*f
		edge.append({"p":p,"n":Vector3.UP,"m":"deep_slate_01"})
	for f in SECTION:
		arch.append(c+side*f.x+_up*f.y)
	var start:=triangles.size()
	for j in 4:
		var a:Vector3=edge[j].p
		var b:Vector3=edge[j+1].p
		quad("deep_slate_01",a,b,b-dir*16.,a-dir*16.,Color.WHITE,2,0.,.41)
	for j in 6:
		var a:Vector3=arch[j]
		var b:Vector3=arch[j+1]
		quad("gneiss",a,b,b-dir*16.,a-dir*16.,Color(.66,.77,.77),-1,0.,.35)
		var u:Vector3=(a-c)*1.27
		var v:Vector3=(b-c)*1.27
		quad("gneiss",a-dir*16.,b-dir*16.,c+v-dir*25.,c+u-dir*25.,Color(.56,.68,.73))
	seams[id]={"edge":edge,"arch":arch,"center":c,"out":dir,"from":start}

func _rack():
	var a:=RACK+Vector3(0,2.55,-1.65)
	var b:=RACK+Vector3(0,2.55,1.65)
	var c:=RACK+Vector3(0,0,6.69)
	# 台面与踏步逐块登记；底层保持可达的踏板下通道，梯底低处封挡。
	_walk_only(a,b,1.27,3)
	for i in 15:
		var p:=b.lerp(c,i/15.)
		var q:=b.lerp(c,(i+1.)/15.)
		p.y=2.55*(1.-(i+.5)/15.)
		q.y=p.y
		_walk_only(p,q,1.018,3)
	for v in [-1.,1.]:
		var sign_x:float=v
		for z in [-1.46,1.49]:
			_obstacle(RACK+Vector3(sign_x*1.14,0,z),Vector2(.16,.16),3.5,"采架立柱",true)
		_obstacle(RACK+Vector3(sign_x*1.14,0,0),Vector2(.062,1.49),3.45,"台侧斜撑")
		_obstacle(RACK+Vector3(sign_x*.95,0,4.1),Vector2(.067,2.54),3.54,"扶手")
	_obstacle(RACK+Vector3(0,2.55,-1.45),Vector2(1.17,.06),.99,"台后护栏")
	_obstacle(RACK+Vector3(0,0,3.08),Vector2(.87,.51),1.39,"梯底净空")

func _walk_only(a:Vector3,b:Vector3,w:float,layer:int):
	var side:=(b-a).cross(_up).normalized()*w
	_register(a-side,a+side,b+side,layer)
	_register(a-side,b+side,b-side,layer)

func _bridge():
	var old:=[]
	for j in range(73):
		var x:=-36.+j
		var y:=4.65*smoothstep(0.,24.,36.-absf(x))
		var p:=Vector3(x,y,-32)
		var row:=[p-Vector3.BACK*1.86,p+Vector3.BACK*1.86]
		if j>0:
			quad("flagstone",old[0],old[1],row[1],row[0],Color(.81,.87,.83),4,j,.52)
			quad("gneiss",old[0]-_up*.41,old[1]-_up*.41,row[1]-_up*.41,row[0]-_up*.41,Color(.54,.58,.58))
			for s in 2:
				quad("gneiss",old[s],old[s]-_up*.41,row[s]-_up*.41,row[s],Color(.78,.84,.81))
				var inwards:=Vector3.BACK*(.146 if s==0 else -.146)
				quad("cedar",old[s]+_up*.81,old[s]+inwards+_up*.81,row[s]+inwards+_up*.81,row[s]+_up*.81)
				quad("cedar",old[s]+_up*.71,old[s]+_up*.81,row[s]+_up*.81,row[s]+_up*.71)
				_obstacle((old[s]+row[s])*.5,Vector2(.501,.105),.83,"望桥栏杆")
				if j%3==0:
					_post(row[s],.91,.095,"cedar")
		if j in [11,20,29,43,52,61]:
			for sign_z in [-1,1]:
				var support:=Vector3(x,0,-32+sign_z*1.26)
				_post(support,y,.31,"gneiss")
				_obstacle(support,Vector2(.31,.31),y,"望桥墩")
		old=row
	# 两端低净空从桥侧拦住，桥腹中央保留通道。
	for i in range(0,24):
		var y:=4.65*smoothstep(0.,24.,i+.5)
		if y<2.19:
			for s in [-1.,1.]:
				_obstacle(Vector3((35.5-i)*s,-.49,-32.),Vector2(.501,1.86),y+.08,"望桥低拱")

func _post(p:Vector3,h:float,w:float,mat:String):
	for i in 8:
		var a:=p+Vector3(cos(TAU*i/8.),0,sin(TAU*i/8.))*w
		var b:=p+Vector3(cos(TAU*(i+1)/8.),0,sin(TAU*(i+1)/8.))*w
		quad(mat,a,b,b+_up*h,a+_up*h)

func _interiors():
	for k in 4:
		var c:Vector3=SHOP[k]
		var angle:float=ROT[k]
		_obstacle(c+Vector3(0,0,-3.46).rotated(_up,angle),Vector2(4.28,.195),3.22,"屋背",false,angle)
		for v in [-1,1]:
			_obstacle(c+Vector3(v*4.26,0,0).rotated(_up,angle),Vector2(.195,3.5),3.23,"窗墙",false,angle)
			for z in [-3.43,0.,3.42]:
				_obstacle(c+Vector3(v*4.26,0,z).rotated(_up,angle),Vector2(.30,.30),3.23,"础石",true)
		var spread:=Vector3(4.23,0,3.46)
		var sh:=c+_up*.023
		quad("flagstone",sh+Vector3(-spread.x,0,spread.z).rotated(_up,angle),sh+spread.rotated(_up,angle),sh+Vector3(spread.x,0,-spread.z).rotated(_up,angle),sh-spread.rotated(_up,angle),Color(.84,.79,.72),-1,0.,.53)
		for x in ([-2.48,0.,2.48] if k==0 else [-1.62,1.62]):
			_obstacle(c+Vector3(x,0,-1.77).rotated(_up,angle),Vector2(1.05,.62),1.46,"案台",false,angle)
	_obstacle(PEACH,Vector2(.36,.36),3.2,"绯桃",true)
	_obstacle(PEAR,Vector2(.61,.61),4.9,"秋梨",true)
