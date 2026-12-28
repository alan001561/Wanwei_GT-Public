extends RefCounted
## 由路心曲线切出相接的连续岩架。分岔只在平台弦上相接，桥下不作高度填充。
const A=preload("24_atlas.gd")
const Patch=preload("24_surface.gd")
const SLATE := Color("#8a9382")
const GLAZE := Color("#9a9d85")
const MOSS := Color("#517567")
const BASALT := Color("#36525a")
const EARTH := Color("#576e69")
const TIMBER := Color("#a66d41")
const BIN := 16.0
const PAGE := 160.0
# 远路最窄的有效半宽约 4.8 米，中心剖分线偏出半径 .32 米的直行足迹。
const INNER_SPLIT := .071
var roads:Array=[]
var routes:Dictionary={}
var exits:Dictionary={}
var pads:Dictionary={}
var terrain:Dictionary={}
var bins:Dictionary={}
var faces:=PackedVector3Array()
var collision_ranges:Array=[]
var banks:Array=[]
var seams:Dictionary={}
var winds:Array=[]
var limits:Array=[]
var trouble:Array=[]
var total:=0.0
var max_grade:=0.0
var built:=false

static func flat(p:Vector3) -> Vector3:
	return Vector3(p.x,0,p.z)

static func side(d:Vector3) -> Vector3:
	return Vector3(-d.z,0,d.x)

static func bin_id(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/BIN),floori(p.z/BIN))

func _tile(p:Vector3) -> Array:
	var tag:=Vector2i(floori(p.x/PAGE),floori(p.z/PAGE))
	if not terrain.has(tag):
		terrain[tag]=[Patch.new(),Patch.new(),Patch.new(),Patch.new()]
	return terrain[tag]

func _face(draw,a:Vector3,b:Vector3,c:Vector3,color:Color) -> void:
	if absf((c-a).cross(b-a).y)<0.000001:
		trouble.append(["退化地面",a,b,c])
		return
	draw.tri(a,b,c,color,true)
	var t:=faces.size()
	faces.append(a)
	faces.append(b)
	faces.append(c)
	var lo:=bin_id(a.min(b).min(c))
	var hi:=bin_id(a.max(b).max(c))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k:=Vector2i(x,z)
			if not bins.has(k):
				bins[k]=[]
			bins[k].append(t)

func levels(p:Vector3) -> Array[float]:
	var out:Array[float]=[]
	var tag:=bin_id(p)
	if not bins.has(tag):
		return out
	for i:int in bins[tag]:
		var a:=faces[i]
		var b:=faces[i+1]-a
		var c:=faces[i+2]-a
		var v:=p-a
		var det:=b.x*c.z-b.z*c.x
		var u:=(v.x*c.z-v.z*c.x)/det
		var w:=(b.x*v.z-b.z*v.x)/det
		if u>=-0.000075 and w>=-0.000075 and u+w<=1.000075:
			var y:=a.y+u*b.y+w*c.y
			if out.is_empty() or absf(y-out.back())>0.0002:
				out.append(y)
	out.sort()
	return out

func height(p:Vector3) -> float:
	if not A.owns(p):
		return -INF
	var h:=-INF
	for y in levels(p):
		if y<=p.y+0.83 and y>h and p.y-y<26:
			h=y
	return h

func link_id(a:String,b:String) -> int:
	return routes.get(a+"|"+b,-1)

func _cut(id:String,towards:Vector3,w:float) -> Vector3:
	var center:=A.at(id)
	var radius:=float(A.NODES[id][3])
	var d:=flat(towards-center).normalized()
	var p:=center+d*sqrt(radius*radius-w*w)
	var half:=asin(w/radius)
	var ang:=fposmod(atan2(d.z,d.x),TAU)
	if not exits.has(id):
		exits[id]=[]
	exits[id].append([ang,half,p-side(d)*w,p+side(d)*w,roads.size()])
	return p

func _plan(path:Array) -> void:
	var a:String=path[0]
	var b:String=path[1]
	var w:float=path[2]
	var points:Array[Vector3]=[A.at(a)]
	for v:Array in path[4]:
		points.append(A.START+Vector3(v[0],v[1],v[2]))
	if A.GATES.has(b):
		# 最后 48 米绝对平直，保证末段剖面与法线。
		for f in [52.0,32.0,16.0,10.0]:
			points.append(A.at(b)-A.GATES[b][1]*f)
	points.append(A.at(b))
	var d0:=flat(points[1]-points[0]).normalized()
	var d1:=flat(points[-1]-points[-2]).normalized()
	points[0]=_cut(a,points[1],w)
	if not A.GATES.has(b):
		points[-1]=_cut(b,points[-2],w)
	var spine:=PackedVector3Array()
	var lengths:=PackedFloat32Array([0.0])
	var tangents:=PackedVector3Array()
	var buffers:=PackedFloat32Array()
	var mouth:=A.GATES.has(b)
	var compact:=points[0].distance_to(points[-1])<180
	for j in points.size()-1:
		var p:=points[j]
		var q:=points[j+1]
		var straight:=mouth and j>=points.size()-5
		var t0:=p if j==0 or straight else points[j-1]
		var t3:=q if j==points.size()-2 or straight else points[j+2]
		var count:=maxi(1,ceili(p.distance_to(q)/(2.8 if compact or straight else 9.5)))
		for k in count:
			var s:=float(k)/count
			var v:=p.lerp(q,s) if straight else p.cubic_interpolate(q,t0,t3,s)
			spine.append(v)
	spine.append(points[-1])
	if compact:
		# 平台切去的部分不摊入爬升。按平面弧长重新配高，首尾短段缓坡。
		var run:=PackedFloat32Array([0.0])
		for j in range(1,spine.size()):
			run.append(run[-1]+flat(spine[j]-spine[j-1]).length())
		for j in range(1,spine.size()-1):
			var u:=run[j]/run[-1]
			var ease:=u-0.05*sin(TAU*u)/TAU
			var v:=spine[j]
			v.y=lerpf(spine[0].y,spine[-1].y,ease)
			spine[j]=v
	var dist:=0.0
	for j in spine.size():
		var tangent:=d0
		if j==spine.size()-1:
			tangent=d1
		elif j>0:
			tangent=flat(spine[j+1]-spine[j-1]).normalized()
		if mouth and spine[j].distance_to(points[-1])<=51.0:
			tangent=d1
		if j:
			var dl:=spine[j]-spine[j-1]
			max_grade=maxf(max_grade,absf(dl.y)/maxf(0.001,flat(dl).length()))
			dist+=dl.length()
			lengths.append(dist)
		tangents.append(tangent)
	for j in spine.size():
		var f:=lengths[j]
		var swell:=sin(f*0.032)*0.66+sin(f*0.079)*0.36+0.72
		var damp:=smoothstep(0,32,f)*smoothstep(0,80 if mouth else 32,dist-f)
		if path[3]=="span" or (mouth and dist-f<52.0):
			damp=0
		buffers.append(w+swell*damp)
	total+=dist
	var road:={"a":a,"b":b,"p":spine,"len":lengths,"d":tangents,"w":buffers,
		"style":path[3],"length":dist,"compact":compact,"id":roads.size()}
	routes[a+"|"+b]=roads.size()
	routes[b+"|"+a]=roads.size()
	roads.append(road)

func sample(road:Dictionary,meters:float) -> Dictionary:
	var s:=clampf(meters,0,road.length)
	var j:=clampi(road.len.bsearch(s)-1,0,road.p.size()-2)
	var f:=inverse_lerp(road.len[j],road.len[j+1],s)
	var p:Vector3=road.p[j].lerp(road.p[j+1],f)
	var d:Vector3=road.d[j].lerp(road.d[j+1],f).normalized()
	return {"p":p,"d":d,"s":side(d),"w":lerpf(road.w[j],road.w[j+1],f),"j":j}

func _rock_skirt(draw,a:Vector3,b:Vector3,da:Vector3,db:Vector3,style:String,shelf:float) -> void:
	# 崖壁层理随水线起伏，桥只保留梁厚，不封下层。
	if style=="span":
		draw.quad(a,b,b-Vector3.UP*0.65,a-Vector3.UP*0.65,TIMBER.darkened(0.33))
		return
	var aa:=a
	var bb:=b
	for cut in [[0.14,0.38,MOSS],[0.42,1.45,EARTH],[0.11,2.12,BASALT],
		[0.44,3.25,EARTH],[0.20,5.70,BASALT],[0.72,15.0,BASALT.darkened(0.13)],
		[1.5,54.0,Color("#243f4b")],[1.55,140.0,Color("#1c3544")]]:
		var x:=float(cut[0])*shelf
		var ay:=1.0+0.16*sin(a.z*0.093+a.x*0.075)
		var by:=1.0+0.16*sin(b.z*0.093+b.x*0.075)
		var na:=a+da*x*ay-Vector3.UP*float(cut[1])*ay
		var nb:=b+db*x*by-Vector3.UP*float(cut[1])*by
		draw.quad(aa,bb,nb,na,cut[2])
		aa=na
		bb=nb

func _ribbon(road:Dictionary) -> void:
	var is_span:bool=road.style=="span"
	var end:bool=A.GATES.has(road.b)
	var pts:PackedVector3Array=road.p
	for j in pts.size()-1:
		var p:=pts[j]
		var q:=pts[j+1]
		var sa:=side(road.d[j])
		var sb:=side(road.d[j+1])
		var wa:float=road.w[j]
		var wb:float=road.w[j+1]
		var chunks:=_tile(p)
		var deck=chunks[2] if is_span else chunks[0]
		var tunnel:bool=end and road.length-road.len[j+1]<32.01
		var color:=TIMBER if is_span else SLATE
		# 远路下方的纵向三角边原本数百米贴着路心，单精度竖射线容易落在
		# 两张斜面公共边的舍入缝。将内侧一条剖分线放到足迹外，路心、
		# 崖缘、平台弦和边口五点不变。可见、取高与碰撞共用新剖分。
		var seam_a:=0. if road.compact or j==0 or (end and road.length-road.len[j]<=52.01) else INNER_SPLIT
		var seam_b:=0. if road.compact or j==pts.size()-2 or (end and road.length-road.len[j+1]<=52.01) else INNER_SPLIT
		for k in 4:
			var u:float=-1.0+0.5*k
			var a:=p+sa*(seam_a if k==2 else u)*wa
			var b:=q+sb*(seam_b if k==2 else u)*wb
			var c:=q+sb*(seam_b if k==1 else u+0.5)*wb
			var d:=p+sa*(seam_a if k==1 else u+0.5)*wa
			var tint:=color
			if not is_span and not tunnel:
				tint=GLAZE if k==1 or k==2 else SLATE.lerp(MOSS,0.31)
			_face(deck,a,b,c,tint)
			_face(deck,a,c,d,tint)
		var scale:=0.0 if tunnel else (0.73 if road.compact else 4.1)
		if is_span:
			chunks[1].quad(p-sa*wa-Vector3.UP*0.65,p+sa*wa-Vector3.UP*0.65,
				q+sb*wb-Vector3.UP*0.65,q-sb*wb-Vector3.UP*0.65,BASALT)
		for signum in [-1.0,1.0]:
			var va:Vector3=sa*signum
			var vb:Vector3=sb*signum
			_rock_skirt(chunks[1],p+va*wa,q+vb*wb,va,vb,road.style,scale)
		if end and j==pts.size()-2:
			seams[road.b]=[]
			var along:=A.cross_axis(road.b)
			for off in A.EDGE_SAMPLES:
				seams[road.b].append(q+along*off)

func _pad_sector(a:Vector3,b:Vector3,center:Vector3,hubs:Array[Vector3]) -> Vector3:
	var d:=a.lerp(b,.5)-center
	var selected:=hubs[0]
	for hub:Vector3 in hubs:
		if d.dot(hub-selected)>0.: selected=hub
	return selected

func _platform(id:String) -> void:
	var center:=A.at(id)
	var r:=float(A.NODES[id][3])
	var row:Array=exits[id]
	row.sort_custom(func(x,y):return x[0]<y[0])
	var chunk:=_tile(center)
	var outer:=PackedVector3Array()
	var banks_only:Array=[]
	# 原来每处几十张扇面在玩家停步的房心共顶点。靠近该点的单精度
	# 射线会穿过 Jolt 的三角边界。房心改用完整内三角，外圈按弧分区。
	var hubs:Array[Vector3]=[]
	var wedges:=PackedVector3Array()
	# 尽量把分区缝放到崖岸，避开四条车辙交会的路心。
	var heading:=0.
	var widest:=-INF
	for k in 72:
		var theta:=k*TAU/216.
		var gutter:=PI
		for exit:Array in row:
			gutter=minf(gutter,PI/3.-absf(wrapf(exit[0]-theta,-PI/3.,PI/3.))-exit[1])
		if gutter>widest:
			heading=theta
			widest=gutter
	for j in 3:
		var angle:=TAU*j/3.+heading
		hubs.append(center+Vector3(cos(angle),0,sin(angle))*r*.37)
	for j in row.size():
		var here:Array=row[j]
		var nxt:Array=row[(j+1)%row.size()]
		var ang:float=here[0]+here[1]
		var fin:float=nxt[0]-nxt[1]+(TAU if j==row.size()-1 else 0.0)
		var gap:=fin-ang
		if gap<0:
			trouble.append(["分岔弦相交",id,rad_to_deg(gap)])
		# 路面四条纵带的端点也逐一写入平台，避免 T 形接缝。
		var mouth:=faces.size()
		# 直接复用路床端部的原点、方向和乘加次序。整公里坐标上从弦两端
		# 反算中点会丢一个单精度步长，导致两组碰撞图在共边处漏射线。
		var adjoining:Dictionary=roads[here[4]]
		var at_start:bool=adjoining.a==id
		var last:int=0 if at_start else adjoining.p.size()-1
		var tip:Vector3=adjoining.p[last]
		var axis:=side(adjoining.d[last])*(1. if at_start else -1.)
		var width:float=adjoining.w[last]
		for k in 4:
			var a:=tip+axis*(k*.5-1.)*width
			var b:=tip+axis*(k*.5-.5)*width
			var anchor:=_pad_sector(a,b,center,hubs)
			_face(chunk[0],anchor,a,b,GLAZE)
			wedges.append(anchor)
			outer.append(a)
		# 入口扇面和对应路床共用同一个物理形状。各三角形只归入一个范围。
		collision_ranges[here[4]].ranges.append(Vector2i(mouth,faces.size()))
		var bank:=faces.size()
		var count:=maxi(1,ceili(gap*r/2.2))
		var q:Vector3=here[3]
		for k in count:
			var t:=ang+gap*(k+1)/count
			var p:=center+Vector3(cos(t),0,sin(t))*r
			if k==count-1:
				p=nxt[2]
			var anchor:=_pad_sector(q,p,center,hubs)
			_face(chunk[0],anchor,q,p,GLAZE)
			wedges.append(anchor)
			var n1:=(q-center).normalized()
			var n2:=(p-center).normalized()
			_rock_skirt(chunk[1],q,p,n1,n2,"pad",1.0)
			outer.append(q)
			banks.append([id,q,p,n1,n2])
			q=p
		banks_only.append(Vector2i(bank,faces.size()))
	var middle:=faces.size()
	_face(chunk[0],hubs[0],hubs[1],hubs[2],GLAZE)
	for j in wedges.size():
		if wedges[j-1]!=wedges[j]:
			_face(chunk[0],wedges[j-1],outer[j],wedges[j],GLAZE)
	if faces.size()-middle!=12: trouble.append(["平台分区数异常",id])
	banks_only.append(Vector2i(middle,faces.size()))
	var inner:=row.any(func(exit:Array):return roads[exit[4]].compact)
	collision_ranges.append({"ranges":banks_only,"name":id,"deck":false,"inner":inner})
	pads[id]=outer

func _join_inner_roads() -> void:
	# 入口附近的短路与各自岔口共用一份石面，远路保持独立，风桥保留单独的上层。
	var inner:Dictionary={"ranges":[],"name":"炊烟埠内环","deck":false}
	var parts:Array=[inner]
	for part:Dictionary in collision_ranges:
		if part.inner and not part.deck:
			inner.ranges.append_array(part.ranges)
		else:
			parts.append(part)
	collision_ranges=parts

func _throat(g:String) -> void:
	var mid:=A.at(g)
	var along:=A.cross_axis(g)
	var inward:Vector3=-A.GATES[g][1]
	var draw=_tile(mid+inward*8.0)[3]
	for pair in [[0.0,16.0],[16.0,28.0],[28.0,42.0],[42.0,62.0]]:
		var points:Array=[]
		for along_depth:float in pair:
			var v:=PackedVector3Array()
			for mark:Vector2 in A.PROFILE:
				var growth:=smoothstep(16.0,62.0,along_depth)
				var place:=mid+inward*along_depth+along*mark.x*(1+growth*0.85)+Vector3.UP*mark.y*(1+growth*0.80)
				v.append(place)
			points.append(v)
		for k in A.PROFILE.size()-1:
			draw.quad(points[0][k],points[0][k+1],points[1][k+1],points[1][k],EARTH.lerp(BASALT,0.25*k if k<3 else 0.6))

func build() -> void:
	if built:
		return
	for path in A.PATHS:
		_plan(path)
	for r in roads:
		var begin:=faces.size()
		_ribbon(r)
		collision_ranges.append({"ranges":[Vector2i(begin,faces.size())],"name":r.a+"_"+r.b,
			"deck":r.style=="span","inner":r.compact})
	for id in A.NODES:
		_platform(id)
	_join_inner_roads()
	for g in A.GATES:
		_throat(g)
	for wind in A.DRAFTS:
		var road:Dictionary=roads[link_id(wind[0],wind[1])]
		var f:float=road.length*wind[2]
		var t:float=road.length*wind[3]
		var box:=AABB(sample(road,f).p,Vector3.ZERO)
		for j in road.p.size():
			if road.len[j]>=f and road.len[j]<=t:
				box=box.expand(road.p[j])
		winds.append({"id":winds.size(),"road":road,"f":f,"t":t,"height":wind[4],"speed":wind[5],
			"name":wind[6],"box":box.expand(sample(road,t).p).grow(15)})
	built=true

func mount(host:Node3D,materials:Dictionary) -> void:
	# 物理面按连续道路接合，不在可见页边拆开。沿用原三角形和岛内坐标。
	for part:Dictionary in collision_ranges:
		var local:=PackedVector3Array()
		for span:Vector2i in part.ranges:
			local.append_array(faces.slice(span.x,span.y))
		var anchor:=Node3D.new()
		anchor.name="24_路床_"+part.name
		host.add_child(anchor)
		Patch.collide(anchor,"24_deck_solid" if part.deck else "deep_slate_01_solid",local,1)
	# 可见网格保留原有分页与距离裁剪。
	for tag in terrain:
		var lot:=Node3D.new()
		lot.name="24_shelf_%d_%d"%[tag.x,tag.y]
		host.add_child(lot)
		var parts:Array=terrain[tag]
		parts[0].mount(lot,"deep_slate_01",materials.slate,0,560.0)
		parts[1].mount(lot,"24_strata",materials.rock,0,595.0)
		parts[2].mount(lot,"24_deck",materials.wood,0,495.0)
		parts[3].mount(lot,"24_throat",materials.rock,2,500.0)
	terrain.clear()

func wind_at(p:Vector3) -> Dictionary:
	for w:Dictionary in winds:
		if not w.box.has_point(p):
			continue
		var road:Dictionary=w.road
		var best:=INF
		var out:Dictionary={}
		for j in range(maxi(0,road.len.bsearch(w.f)-1),mini(road.p.size()-1,road.len.bsearch(w.t))):
			var a:Vector3=road.p[j]
			var b:Vector3=road.p[j+1]
			var u:=clampf(flat(p-a).dot(flat(b-a))/flat(b-a).length_squared(),0.0,1.0)
			var s:=lerpf(road.len[j],road.len[j+1],u)
			var v:Vector3=a.lerp(b,u)
			var lateral:=flat(p-v).length()
			if s<w.f or s>w.t or lateral>=best or lateral>road.w[j]-0.24 or p.y-v.y < -0.95 or p.y-v.y>12.0:
				continue
			var progress:=inverse_lerp(w.f,w.t,s)
			var rise:=smoothstep(0.0,0.3,progress)*(1.0-smoothstep(0.62,1.0,progress))
			var dir:Vector3=road.d[j].lerp(road.d[j+1],u).normalized()
			best=lateral
			out={"id":w.id,"at":v,"d":dir,"s":s,"q":progress,"h":w.height*rise,
				"speed":w.speed,"name":w.name,"width":float(road.w[j]),"left":w.t-s}
		if not out.is_empty():
			return out
	return {}

func polyline(a:String,b:String,include_centers:=true) -> PackedVector3Array:
	var road:Dictionary=roads[link_id(a,b)]
	var pts:PackedVector3Array=road.p.duplicate()
	if include_centers:
		pts.insert(0,A.at(road.a))
		if not A.GATES.has(road.b):
			pts.append(A.at(road.b))
	if a!=road.a:
		pts.reverse()
	return pts

func shortest(a:String,b:String) -> Array:
	var costs:={a:0.0}
	var via:={}
	var open:Array=[a]
	while not open.is_empty():
		open.sort_custom(func(x,y):return costs[x]<costs[y])
		var curr:String=open.pop_front()
		if curr==b:
			var nodes:=[b]
			while curr!=a:
				curr=via[curr]
				nodes.push_front(curr)
			return nodes
		for road:Dictionary in roads:
			if road.a!=curr and road.b!=curr:
				continue
			var nxt:String=road.b if road.a==curr else road.a
			var d:float=costs[curr]+road.length+A.at(road.a).distance_to(road.p[0])+A.at(road.b).distance_to(road.p[-1])
			if d<costs.get(nxt,INF):
				costs[nxt]=d
				via[nxt]=curr
				if not open.has(nxt):
					open.append(nxt)
	return []
