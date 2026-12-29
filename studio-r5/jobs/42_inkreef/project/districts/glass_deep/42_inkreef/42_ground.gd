extends RefCounted

## 视觉、物理、查高三者复用同一地坪三角形。空间索引允许同一格出现多个高程。
const L=preload("42_layout.gd")
const Sheet=preload("42_mesh.gd")
const BIN:=5.0
const UP:=Vector3.UP
var data:L
var deck:=Sheet.new()
var sides:=Sheet.new()
var covers:=Sheet.new()
var cut:=Sheet.new()
var inside:=Sheet.new()
var grids:Dictionary={}
var solids:=PackedVector3Array()
var tops:=PackedVector3Array()
var closure:Dictionary={}
var mouths:Dictionary={}
var ground_body:StaticBody3D
var obstacle_grid:Dictionary={}
var closures:Dictionary={}
var gate_rails:Dictionary={}
var post_rows:Array=[]
var road_samples:Array=[]
var forks:Dictionary={}
var prefabs:Node3D

func _init(layout) -> void:
	data=layout
	deck.unit=1.56
	sides.unit=3.61
	covers.unit=2.34
	inside.unit=2.
	_courtyards()
	for r in data.roads: _strip(r)
	for key in forks: _cavity(key)
	for key in data.junctions:
		_dais(data.junctions[key],6.51 if key.ends_with("pier") else 8.16)
	for id in L.KEYS: _mouth(id)
	for o in data.obstacles: _obstacle(o)
	for i in range(0,deck.vertices.size(),3):
		_index(i)
	for key in ["shell","leaf"]:
		var pos:Vector3=data.places[key].position
		pos.y=floor_at(pos)
		data.places[key].position=pos

func _courtyards() -> void:
	# 海蚀大厅：浅岸边缘每米一条剖线，向两侧嵌进天然岩脚。
	for z in range(-61,20):
		for x in range(-48,48):
			var a:=Vector3(L.S.x+x,L.beach(x,z),L.S.z+z)
			var b:=Vector3(L.S.x+x+1,L.beach(x+1,z),L.S.z+z)
			var c:=Vector3(L.S.x+x+1,L.beach(x+1,z+1),L.S.z+z+1)
			var d:=Vector3(L.S.x+x,L.beach(x,z+1),L.S.z+z+1)
			var t:=clampf((L.S.y-(a.y+b.y+c.y+d.y)*.25)*.49,0.,1.)
			var color:=Color(.96,.97,.94).lerp(Color(.79,.86,.67),t)
			if (x+z)%2==0: deck.quad(a,b,c,d,color,UP)
			else: deck.quad(b,c,d,a,color,UP)
	for z in range(-218,-193,5):
		deck.quad(L.p(-49,z),L.p(49,z),L.p(49,z+5),L.p(-49,z+5),Color.WHITE,UP)
	# 南旧界不留口。东西两处开向本区外路，北侧为双廊与双脊。
	var borders:=[
		[-48,20,48,20],[-48,-61,-48,-4],[-48,8,-48,20],[48,-61,48,-2],[48,10,48,20],
		[-39,-61,-21.15,-61],[-14.85,-61,14.85,-61],[21.15,-61,39,-61],
		[-49,-193,-49,-218],[49,-193,49,-218],[-49,-218,-6.3,-218],[6.3,-218,49,-218],
		[-39,-193,-21.15,-193],[-14.85,-193,14.85,-193],[21.15,-193,39,-193]
	]
	for r in borders:
		var a:=L.p(r[0],r[1])
		var b:=L.p(r[2],r[3])
		var s:=signf((r[1]+r[3])*.5+126.)
		if r[1] in [-61,-193] and r[3]==r[1]:
			_rail(a,b,Vector3(0,0,-s),.95)
		else:
			var center:=L.p(0,-13 if r[1]>-100 else -207)
			_barrier(a,b,12.)
			_cliff(a,b,center)
	for side in [-1,1]:
		for z in [-61,-193]:
			var center:=L.p(side*18,z)
			for a in [-1,1]:
				var pos:=center+Vector3(a*3.34,0,0)
				data.obstacles.append([pos,Vector2(.46,.574),3.66,0.])

func _cliff(a:Vector3,b:Vector3,center:Vector3) -> void:
	var v:=(b-a).normalized()
	var out:=v.cross(UP)
	if out.dot(center-a)>0: out=-out
	var prev:=PackedVector3Array()
	var count:=ceili(a.distance_to(b)/3.5)
	for i in range(count+1):
		var p:=a.lerp(b,float(i)/count)
		var layer:=PackedVector3Array()
		for h in [-1.,.32,1.57,4.,7.,12.,16.]:
			var d:float=.6+.52*cos(p.x*.51+p.z*.61+h*.72)+.29*sin(p.x*.34+p.z*.44+h*1.7)
			layer.append(p+UP*h+out*(d+h*.27))
		if i>0:
			for j in range(1,layer.size()):
				sides.quad(prev[j-1],layer[j-1],layer[j],prev[j],Color(.63,.74,.81).lerp(Color(.95,.91,.85),j*.11),-out)
		prev=layer

func _dais(a:Vector3,r:float) -> void:
	for j in 22:
		var u:=TAU*j/22.
		var v:=TAU*(j+1)/22.
		var b:=a+Vector3(cos(u),0,sin(u))*r
		var c:=a+Vector3(cos(v),0,sin(v))*r
		deck.tri(a,b,c,Color.WHITE,UP)
		sides.quad(b,c,c-UP*3.,b-UP*3.,Color(.8,.7,.7),b-a)

func _strip(r:Dictionary) -> void:
	var pts:PackedVector3Array=r.pts
	var glass:bool=r.kind=="glass"
	for i in range(1,pts.size()):
		var a:=pts[i-1]
		var b:=pts[i]
		var right:Vector3=r.tangents[i-1].cross(UP)
		var right2:Vector3=r.tangents[i].cross(UP)
		var off_a:Vector3=right*r.width[i-1]
		var off_b:Vector3=right2*r.width[i]
		deck.quad(a-off_a,b-off_b,b+off_b,a+off_a,Color.WHITE,UP)
		var near_start:=data.junctions.has(r.from) and a.distance_to(pts[0])<7.8
		var near_end:=data.junctions.has(r.to) and b.distance_to(pts[-1])<7.8
		if glass:
			_gallery(a,b,off_a,off_b)
		else:
			for j:int in [-1,1]:
				var l:=a+off_a*j
				var h:=b+off_b*j
				var t:=right*j
				var f:=l-UP*(.85 if r.kind=="bridge" else 3.65)
				var e:=h-UP*(.85 if r.kind=="bridge" else 3.65)
				sides.quad(l,h,e,f,Color(.76,.81,.78),t)
				if not (near_start or near_end):
					_rail(l,h,t,1.02)
			if r.kind=="cavern":
				_cavern(r,i,a,b,right,right2)
			elif r.kind=="bridge":
				sides.quad(a-off_a-UP*.85,a+off_a-UP*.85,b+off_b-UP*.85,b-off_b-UP*.85,Color(.54,.62,.7),-UP)
		road_samples.append([a,b,r.id])

func _gallery(a:Vector3,b:Vector3,oa:Vector3,ob:Vector3) -> void:
	var last_a:=Vector3.ZERO
	var last_b:=Vector3.ZERO
	for j in range(13):
		var u:=j*PI/12.
		var offset:=UP*(2.81+2.57*sin(u))
		var x:=a+oa*(1.054*cos(u))+offset
		var y:=b+ob*(1.054*cos(u))+offset
		if j>0:
			covers.quad(last_a,last_b,y,x,Color(.69,.82,.83),a-x)
			_face(tops,last_a,last_b,y,x)
		last_a=x
		last_b=y
	for s:int in [-1,1]:
		var l:=a+s*oa
		var h:=b+s*ob
		_barrier(l,h,3.22)
		sides.quad(l,h,h-UP*2.,l-UP*2.,Color(.85,.75,.67),oa*s)
		var outward:Vector3=oa.normalized()*s
		for hh in [[0.,.49],[2.69,2.866]]:
			var d:Vector3=l+UP*hh[0]
			var e:Vector3=h+UP*hh[0]
			var f:Vector3=h+UP*hh[1]
			var g:Vector3=l+UP*hh[1]
			sides.quad(d,e,f,g,Color(.74,.86,.92),-outward)
			sides.quad(g,f,f+outward*.32,g+outward*.32,Color.WHITE,UP)
		if maxf(a.y,b.y)>L.S.y-8.98:
			# 下沉槽通过砂石坡接到水下，避免从岸上看见漏空的后坡。
			sides.quad(l-UP*1.6,h-UP*1.6,h+outward*5.+UP*2.36,l+outward*5.+UP*2.36,Color(.81,.85,.73),UP)

func _cavern(r:Dictionary,i:int,a:Vector3,b:Vector3,ra:Vector3,rb:Vector3) -> void:
	# 路外留出水沟和负空间，岩层在大弯处向外退让。
	var pts:PackedVector3Array=r.pts
	var own_gate:bool=r.to in L.KEYS
	var ua:=_section(r,a,ra,i-1,own_gate,pts[-1])
	var ub:=_section(r,b,rb,i,own_gate,pts[-1])
	# 在每支洞的末截收口，将有序断面交给同一座汇水厅。避免相交洞的侧墙切断视线。
	if data.junctions.has(r.from) and r.arc[i-1]<21.:
		if r.arc[i]>=21.: _branch(r.from,ub)
		return
	if data.junctions.has(r.to) and r.length-r.arc[i]<21.:
		if r.length-r.arc[i-1]>=21.:
			ua.reverse()
			_branch(r.to,ua)
		return
	for j in range(ua.size()-1):
		var col:=Color(.52,.64,.75) if j>2 and j<9 else Color(.69,.77,.85)
		if j==0 or j==ua.size()-2: col=Color(.47,.68,.7)
		sides.quad(ua[j],ua[j+1],ub[j+1],ub[j],col,a-ua[j])

func _branch(key:String,ring:PackedVector3Array) -> void:
	var v:Vector3=ring[5]-data.junctions[key]
	if not forks.has(key): forks[key]=[]
	forks[key].append([atan2(v.z,v.x),ring])

func _cavity(key:String) -> void:
	var order:Array=forks[key]
	order.sort_custom(func(a,b): return a[0]<b[0])
	var center:Vector3=data.junctions[key]
	var apex:=center+UP*(27.31 if key=="n_hub" else 22.64)
	var sink:=center-UP*3.1
	for i in order.size():
		var a:PackedVector3Array=order[i][1]
		var b:PackedVector3Array=order[(i+1)%order.size()][1]
		var previous:=PackedVector3Array()
		var count:=15
		for j in count+1:
			var t:=j/float(count)
			var row:=PackedVector3Array()
			for h in 6:
				var l:=a[10-h]-center
				var r:=b[h]-center
				var start:=atan2(l.z,l.x)
				var angle:=start+fposmod(atan2(r.z,r.x)-start,TAU)*t
				var radius:=lerpf(Vector2(l.x,l.z).length(),Vector2(r.x,r.z).length(),t)
				radius+=sin(t*PI)*(1.5+.72*cos(angle*9.4+h*.58))
				var y:=lerpf(l.y,r.y,t)+sin(PI*t)*(.37*h+.61*sin(angle*4.8))
				row.append(center+Vector3(cos(angle)*radius,y,sin(angle)*radius))
			if j>0:
				for h in 5:
					var color:=Color(.53,.68,.71).lerp(Color(.81,.76,.62),.17*h)
					sides.quad(previous[h],row[h],row[h+1],previous[h+1],color,center+UP*3.-row[h])
				sides.tri(apex,previous[5],row[5],Color(.55,.62,.67),-UP)
				sides.tri(sink,row[0],previous[0],Color(.27,.47,.51),UP)
			previous=row
		sides.tri(sink,a[0],a[10],Color(.36,.48,.53),UP)

func _section(r:Dictionary,a:Vector3,axis:Vector3,i:int,own:bool,tail:Vector3) -> PackedVector3Array:
	var d:float=r.arc[i]
	var w:float=r.width[i]
	var wave:=sin(d*.04+r.num)*.5+.5
	var flare:=15.*(1.-smoothstep(0.,32.,minf(d,r.length-d)))
	var room:=10.+12.*wave+flare
	var ht:=11.+7.*sin(d*.037)*sin(d*.037)+wave*5.+flare*.27
	var approach:=minf(d if data.junctions.has(r.from) else INF,r.length-d if data.junctions.has(r.to) else INF)
	if approach<57.:
		var blend:=smoothstep(27.,57.,approach)
		room=lerpf(11.29+wave*1.73,room,blend)
		ht=lerpf(14.39+wave*2.47,ht,blend)
	var cut_blend:=smoothstep(0.,35.,a.distance_to(tail)) if own else 1.
	var ring:=PackedVector3Array()
	for s:int in [-1,1]:
		var k:=s*(room+.68*sin(d*.102+s*2.7))
		var blend:=PackedVector2Array([Vector2(w*s,-.6),Vector2(s*6,0),Vector2(s*6,0),Vector2(s*6,7),Vector2(s*4,9),Vector2(0,10)])
		var section:=PackedVector2Array([Vector2(w*s,-1.3),Vector2(s*(w+2.),-2.14),Vector2(k,-.2+sin(d*.08)),Vector2(k*.94,ht*.54),Vector2(k*.62,ht*.88),Vector2(0.,ht)])
		for j in 6:
			if s==1 and j==5: continue
			var n:=j if s<0 else 4-j
			var pt:=blend[n].lerp(section[n],cut_blend)
			ring.append(a+axis*pt.x+UP*pt.y)
	return ring

func _rail(a:Vector3,b:Vector3,side:Vector3,h:float) -> void:
	_barrier(a,b,h)
	var it:=ceili(a.distance_to(b)/4.95)
	for j in it:
		var x:=a.lerp(b,j/float(it))-side*.083
		var y:=a.lerp(b,(j+1.)/it)-side*.083
		post_rows.append([x,y,h])
		sides.quad(x,y,y+UP*.187,x+UP*.187,Color(.88,.89,.72),-side)
		sides.quad(x+UP*.187,y+UP*.187,y+side*.211+UP*.187,x+side*.211+UP*.187,Color.WHITE,UP)

func _face(arr:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	arr.append_array(PackedVector3Array([a,c,b,a,d,c]))

func _barrier(a:Vector3,b:Vector3,h:float) -> void:
	_face(solids,a-UP*.04,b-UP*.04,b+UP*h,a+UP*h)

func _mouth(id:String) -> void:
	var g:Array=L.GATES[id]
	var end:Vector3=g[0]
	var start:Vector3=end-g[1]*16.
	var natural:Vector3=g[2]
	var at_edge:=PackedVector3Array()
	var line:=PackedVector3Array()
	for v in L.CUT:
		at_edge.append(end+natural*v.x+UP*v.y)
	for j in range(-6,7,3):
		var pt:=end+natural*j
		line.append(pt)
		if j<6: deck.quad(pt,pt+natural*3.,pt+natural*3.-g[1]*16.,pt-g[1]*16.,Color.WHITE,UP)
	for i in range(1,at_edge.size()):
		var a:=at_edge[i-1]
		var b:=at_edge[i]
		cut.quad(a,b,b-g[1]*16.,a-g[1]*16.,Color.WHITE,end+UP*3.-(a+b)*.5)
		_face(solids,a,b,b-g[1]*16.,a-g[1]*16.)
	mouths[id]={"profile":at_edge,"line":line,"normal":UP,"material":"deep_slate_01","start":start,"end":end}
	closure[id]=false

func _obstacle(o:Array) -> void:
	var a:Vector3=o[0]
	var half:Vector2=o[1]
	var ext:=half.length()+.45
	var up:Vector3=UP*o[2]
	var rect:=PackedVector3Array()
	for c in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
		rect.append(a+Vector3(c.x*half.x,-.014,c.y*half.y).rotated(UP,o[3]))
	for j in 4: _face(solids,rect[j],rect[(j+1)%4],rect[(j+1)%4]+up,rect[j]+up)
	_face(solids,rect[0]+up,rect[1]+up,rect[2]+up,rect[3]+up)
	for x in range(floori((a.x-ext)/BIN),floori((a.x+ext)/BIN)+1):
		for z in range(floori((a.z-ext)/BIN),floori((a.z+ext)/BIN)+1):
			var k:=Vector2i(x,z)
			if not obstacle_grid.has(k): obstacle_grid[k]=[]
			obstacle_grid[k].append(o)

func _index(i:int) -> void:
	var a:=deck.vertices[i]
	var b:=deck.vertices[i+1]
	var c:=deck.vertices[i+2]
	var lo:=a.min(b).min(c)-Vector3.ONE*.001
	var hi:=a.max(b).max(c)+Vector3.ONE*.001
	for x in range(floori(lo.x/BIN),floori(hi.x/BIN)+1):
		for z in range(floori(lo.z/BIN),floori(hi.z/BIN)+1):
			var k:=Vector2i(x,z)
			if not grids.has(k): grids[k]=[]
			grids[k].append(i)

func floor_at(a:Vector3) -> float:
	if not L.in_bounds(a): return -INF
	var key:=Vector2i(floori(a.x/BIN),floori(a.z/BIN))
	if not grids.has(key): return -INF
	var diff:=5.45
	var height:=-INF
	for i:int in grids[key]:
		var zero:=deck.vertices[i]
		var u:=deck.vertices[i+1]-zero
		var v:=deck.vertices[i+2]-zero
		var d:=a-zero
		var den:=u.x*v.z-u.z*v.x
		if absf(den)<.000001: continue
		var s:=(d.x*v.z-d.z*v.x)/den
		if s<-.00004 or s>1.00004: continue
		var t:=(u.x*d.z-u.z*d.x)/den
		if t<-.00004 or s+t>1.00004: continue
		var y:=zero.y+s*u.y+t*v.y
		var e:=absf(y-a.y)
		if e<diff:
			height=y
			diff=e
			if e<.002: break
	return height

func normal_at(p:Vector3) -> Vector3:
	var dx:=floor_at(p+Vector3.RIGHT*.051)-floor_at(p+Vector3.LEFT*.051)
	var dz:=floor_at(p+Vector3.BACK*.051)-floor_at(p+Vector3.FORWARD*.051)
	if not is_finite(dx+dz): return UP
	return Vector3(-dx,.102,-dz).normalized()

func blocked(a:Vector3,margin:=.0) -> bool:
	var y:=floor_at(a)
	if y==-INF: return true
	a.y=y
	if L.deep(a): return true
	for id in L.KEYS:
		if closure[id]: continue
		var g:Array=L.GATES[id]
		var d:Vector3=a-g[0]
		if d.dot(g[1])>=-10.085-margin and absf(d.dot(g[2]))<6.01: return true
	var k:=Vector2i(floori(a.x/BIN),floori(a.z/BIN))
	for o:Array in obstacle_grid.get(k,[]):
		var d:Vector3=(a-o[0]).rotated(UP,-o[3])
		if d.y<=o[2]+.02 and d.y> -1.72 and absf(d.x)<=o[1].x+margin and absf(d.z)<=o[1].y+margin: return true
	return false

func _wall(root:Node3D,key:String,faces:PackedVector3Array,layer:int) -> StaticBody3D:
	var body:=StaticBody3D.new()
	body.name="42_"+key
	body.collision_layer=layer
	body.collision_mask=0
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	var proxy:=CollisionShape3D.new()
	proxy.shape=shape
	body.add_child(proxy)
	root.add_child(body)
	return body

func mount(root:Node3D) -> void:
	ground_body=_wall(root,"脚下",deck.vertices,L.SURFACE)
	_wall(root,"岩壁与器物",solids,L.SOLID)
	_wall(root,"沉廊顶",tops,L.LOW_ROOF)
	for id in L.KEYS:
		var g:Array=L.GATES[id]
		var a:Vector3=g[0]-g[1]*10.-g[2]*6.
		var b:Vector3=a+g[2]*12.
		var walls:=PackedVector3Array()
		_face(walls,a,b,b+UP*7.,a+UP*7.)
		closures[id]=_wall(root,"止步_"+id,walls,L.SHUT)

func set_gate(id:String,opened:bool) -> void:
	if not closure.has(id): return
	closure[id]=opened
	closures[id].collision_layer=0 if opened else L.SHUT
	if gate_rails.has(id): gate_rails[id].visible=not opened
