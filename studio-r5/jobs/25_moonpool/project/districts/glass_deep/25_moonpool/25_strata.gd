extends RefCounted

const A = preload("25_atlas.gd")
const L = preload("25_loom.gd")
const BINS := 16.0
const UP := Vector3.UP
const ROCK := Color("304955")
const TILE := Color("72868e")
const LEDGE := Color("405565")
const OAK := Color("673d30")
const AMBER := Color("f3b65c")
const SILT := Color("567573")
const BIN_TOL := 0.001
var atlas
var mat: ShaderMaterial
var cells := {}
var traps := {}
var openings := {}
var stations := {}
var measured := {}
var paths: Array = []
var posts: Array = []
var floors: Array = []
var solid: StaticBody3D
var shore: Node3D
var slab: MeshInstance3D
var _paving = L.new()
var _banks = L.new()
var _soffit = L.new()
var _pier = L.new()

func build(parent: Node3D,book,material: ShaderMaterial) -> void:
	atlas=book
	mat=material
	shore=Node3D.new()
	shore.name="25_潮岩层"
	parent.add_child(shore)
	solid=StaticBody3D.new()
	solid.name="25_实物碰撞"
	solid.collision_layer=2
	solid.collision_mask=0
	shore.add_child(solid)
	for r in atlas.roads:
		_road(r)
	for k in atlas.knots:
		if not k in A.GATES:
			_pad(k)
	for g in A.GATES:
		_mouth(g)
	slab=_paving.hang(shore,mat,"25_承重地坪")
	_physical(slab,1,"25_同剖分路面")
	_banks.hang(shore,mat,"25_沉积岩床")
	if not _soffit.ix.is_empty():
		_physical(_soffit.hang(shore,mat,"25_洞口与桥腹"),2,"25_实体拱顶")
	if not _pier.ix.is_empty():
		_pier.hang(shore,mat,"25_支墩")
	_paving=null
	_banks=null
	_soffit=null
	_pier=null

func _physical(node: MeshInstance3D,layer: int,title: String) -> void:
	var body := StaticBody3D.new()
	body.name=title
	body.collision_layer=layer
	body.collision_mask=0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(node.mesh.get_faces())
	var collider := CollisionShape3D.new()
	collider.shape=shape
	body.add_child(collider)
	shore.add_child(body)

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/BINS),floori(p.z/BINS))

func _face(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
	# 三角形、查询剖分与输出网格共用三个点，不从另一份高度图采样。
	var u:=A.xz(b-a)
	var v:=A.xz(c-a)
	var den:=u.cross(v)
	if absf(den)<0.00001: return
	var lo:=cell(a.min(b).min(c)-Vector3.ONE*BIN_TOL)
	var hi:=cell(a.max(b).max(c)+Vector3.ONE*BIN_TOL)
	var i:=floors.size()
	floors.append([a,u,v,1.0/den,b.y-a.y,c.y-a.y])
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key := Vector2i(x,z)
			if not cells.has(key):
				cells[key]=[]
			cells[key].append(i)
	_paving.tri(a,b,c,col,L.SLATE,UP)

func _deck(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	_face(a,b,c,col)
	_face(a,c,d,col)

func height(p: Vector3) -> float:
	if not A.inside(p): return -INF
	var result := -INF
	var best:=INF
	for i in cells.get(cell(p),[]):
		var f: Array=floors[i]
		var v:=A.xz(p-f[0])
		var t: float=v.cross(f[2])*f[3]
		if t< -0.00028 or t>1.00028: continue
		var r: float=f[1].cross(v)*f[3]
		if r< -0.00028 or r+t>1.00028: continue
		var y: float=f[0].y+t*f[4]+r*f[5]
		var diff:=absf(y-p.y)
		if y<=p.y+1.22 and y>=p.y-7.0 and (diff<best-0.001 or (diff<best+0.001 and y>result)):
			best=diff
			result=y
	return result

func stopped(p: Vector3,radius := 0.30) -> bool:
	if not A.inside(p) or height(p)==-INF: return true
	for id in A.GATES:
		if openings.get(id,false): continue
		var v: Vector3=p-A.GATES[id][0]
		if -v.dot(A.GATES[id][1])<10.0+radius and absf(v.dot(A.GATES[id][2]))<=6.0+radius:
			return true
	for obstacle in traps.get(cell(p),[]):
		var off: Vector3=p-obstacle[0]
		if off.y>obstacle[2] or off.y< -1.73: continue
		if off.x*off.x+off.z*off.z < (radius+obstacle[1])**2:
			return true
	return false

func obstacle(p: Vector3,radius: float,h: float,tag := "器物") -> void:
	var data := [p,radius,h,tag]
	var lo:=cell(p-Vector3.ONE*(radius+1))
	var hi:=cell(p+Vector3.ONE*(radius+1))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k:=Vector2i(x,z)
			if not traps.has(k): traps[k]=[]
			traps[k].append(data)
	var col:=CollisionShape3D.new()
	col.name="25_"+tag+str(solid.get_child_count())
	var s:=CylinderShape3D.new()
	s.radius=radius
	s.height=h
	col.shape=s
	col.position=p+UP*h*.5
	solid.add_child(col)

func _radius(k: String) -> float:
	if k in A.ROOMS: return 5.76
	if k=="quay": return 2.05
	if k=="tea" or k=="reed": return 3.55
	if k=="high" or k=="low": return 0.0
	if k=="home": return 6.1
	if k=="back": return 4.5
	if k=="sight": return 4.4
	return 5.1

func _pad(k: String) -> void:
	var center: Vector3=atlas.knots[k]
	var r:=_radius(k)
	if r<=0.1: return
	var e:=PackedVector3Array()
	var count:=24 if k in A.ROOMS or k=="quay" else 16
	for j in count:
		var a:=TAU*j/count
		e.append(center+Vector3(cos(a),0,sin(a))*r*(1.0+0.025*sin(3*a+center.z)))
	for j in count:
		var l:=e[j]
		var n:=e[(j+1)%count]
		_face(center,l,n,TILE)
		var o:=UP*(2.7 if k=="quay" else 12.0)
		_banks.quad(l,n,n-o,l-o,LEDGE,L.SHALE,l-center)
		if k=="quay":
			_banks.beam(l-UP*.17,n-UP*.17,.13,Color("abbfb2"),L.SALT,6)

func _road(r: Dictionary) -> void:
	var p: PackedVector3Array=r.v.duplicate()
	if r.b in A.GATES: p.remove_at(p.size()-1)
	var spine:=PackedVector3Array()
	var dist:=PackedFloat32Array()
	var running:=0.0
	for j in p.size()-1:
		var a:=p[j]
		var b:=p[j+1]
		var length:=a.distance_to(b)
		var flat_a:=minf(length*.62,8.6 if r.a=="salt" else _radius(r.a)+.1) if j==0 else 0.0
		var flat_b:=minf(length*.62,8.6 if r.b=="salt" else _radius(r.b)+.1) if j==p.size()-2 else 0.0
		if flat_a+flat_b>=length:
			flat_a=0.0
			flat_b=0.0
		var offsets: Array=[0.0]
		if flat_a>.25 and a.y!=b.y: offsets.append(flat_a)
		var steps:=ceili(length/(13.0 if length>42.0 else 6.5))
		for h in range(1,steps):
			var take:=length*h/steps
			if take>flat_a+.4 and take<length-flat_b-.4: offsets.append(take)
		if flat_b>.25 and a.y!=b.y: offsets.append(length-flat_b)
		for f in offsets:
			var v:=a.lerp(b,f/length)
			v.y=lerpf(a.y,b.y,clampf((f-flat_a)/(length-flat_a-flat_b),0,1))
			spine.append(v)
			dist.append(running+f)
		running+=length
	spine.append(p[-1])
	dist.append(running)
	var sides:=PackedVector3Array()
	var widths:=PackedFloat32Array()
	var is_bridge: bool=r.zone=="桥"
	for j in spine.size():
		var pt:=spine[j]
		var d:=(pt-spine[maxi(0,j-1)])*Vector3(1,0,1)
		var e:=(spine[mini(j+1,spine.size()-1)]-pt)*Vector3(1,0,1)
		if j==0: d=e
		if j==spine.size()-1: e=d
		var side:=(d.normalized()+e.normalized()).normalized().cross(UP)
		var rad:float=r.width*.5
		if not is_bridge and r.zone!="台" and j>0 and j<spine.size()-1:
			rad*=1+.06*sin(dist[j]*.083)+.045*cos(pt.x*.12)
		var half:=rad/maxf(.78,side.dot(e.normalized().cross(UP)))
		widths.append(half)
		sides.append(side)
		if j>0:
			var last:=spine[j-1]
			var x:=sides[j-1]*widths[j-1]
			var y:=side*half
			var tint:=TILE if r.zone!="盐" else Color("839893")
			if r.zone=="穴": tint=Color("687f90")
			if is_bridge: tint=Color("958a74")
			_deck(last-x,last+x,pt+y,pt-y,tint)
			_edges(last,pt,x,y,is_bridge,r.zone)
		if is_bridge and j>0 and j<spine.size()-1 and absf(pt.z-38.0)>11 and j%3==1:
			_support(pt,side,half)
	paths.append({"road":r,"spine":spine,"sides":sides,"widths":widths,"dist":dist})

func _edges(a: Vector3,b: Vector3,u: Vector3,v: Vector3,bridge: bool,zone: String) -> void:
	var ha:=.94 if bridge else clampf(a.y+268.,10.,33.)
	var hb:=.94 if bridge else clampf(b.y+268.,10.,33.)
	if zone=="台": ha=3.0; hb=3.0
	for s in [-1.0,1.0]:
		var start: Vector3=a+u*s
		var tail: Vector3=b+v*s
		var lip: Vector3=u.normalized()*.12*s
		var end_lip: Vector3=v.normalized()*.12*s
		_banks.quad(start,tail,tail+end_lip-UP*.36,start+lip-UP*.36,LEDGE,L.SLATE,lip)
		var scale_a:=0.0 if bridge or zone=="台" or start.x<6176 or absf(start.z)>2016 else .82
		var scale_b:=0.0 if bridge or zone=="台" or tail.x<6176 or absf(tail.z)>2016 else .82
		var low_a: Vector3=start-UP*ha+u*s*scale_a
		var low_b: Vector3=tail-UP*hb+v*s*scale_b
		_banks.quad(start+lip-UP*.36,tail+end_lip-UP*.36,low_b,low_a,ROCK,L.SHALE,lip)
		if bridge:
			_banks.beam(start-UP*.28,tail-UP*.28,.15,OAK,L.WOOD,6)
			_banks.beam(start-UP*.46,tail-UP*.46,.038,AMBER,L.BRASS,5)
			if start.distance_to(A.HOME)>8.0 and tail.distance_to(A.HOME)>8.0:
				_banks.beam(start,start+UP*.9,.10,OAK,L.WOOD,8)
				_banks.beam(start+UP*.82,tail+UP*.82,.075,OAK,L.WOOD,7)
				_banks.scroll(start+UP*.68,tail+UP*.68,(start+tail)*.5-UP*.20,.033,Color("b49e78"),L.SILK,5)
	if bridge:
		_soffit.quad(a-u-UP*ha,b-v-UP*hb,b+v-UP*hb,a+u-UP*ha,LEDGE,L.SLATE,-UP)

func _support(p: Vector3,side: Vector3,w: float) -> void:
	for s in [-1.0,1.0]:
		var foot: Vector3=p+side*w*.68*s-UP*.94
		_pier.beam(foot-UP*32,foot,.96,LEDGE,L.SHALE,8,.55)
		_pier.beam(foot-UP*.9,foot,.75,SILT,L.SLATE,8,1.15)
		_pier.beam(foot-UP*4,p-UP*.94,.31,OAK,L.WOOD,7)
		_pier.beam(foot-UP*1.65,foot-UP*1.49,.69,AMBER,L.BRASS,9)

func _mouth(id: String) -> void:
	var g: Array=A.GATES[id]
	var o: Vector3=g[0]
	var along: Vector3=g[2]
	var inward: Vector3=-g[1]
	var p:=PackedVector3Array()
	var apex:=PackedVector3Array()
	for f in A.SOLE:
		p.append(o+along*f)
	for e in A.ARCH:
		apex.append(o+along*e.x+UP*e.y)
	for k in p.size()-1:
		_deck(p[k],p[k+1],p[k+1]+inward*16,p[k]+inward*16,TILE)
	for k in apex.size()-1:
		_soffit.quad(apex[k],apex[k+1],apex[k+1]+inward*16,apex[k]+inward*16,ROCK,L.SHALE,o+UP*3-apex[k])
	measured[id]={"floor":p,"shell":apex,"surface":mat.resource_name}
	var end:=Node3D.new()
	end.name="25_歇脚_"+id
	end.position=A.end_point(id)
	shore.add_child(end)
	var rail:=L.new()
	for sign25 in [-1.0,1.0]:
		var edge: Vector3=along*5.45*sign25
		rail.beam(edge,edge+UP*2.7,.23,OAK,L.WOOD,10,.16)
		rail.pod(edge+UP*2.45,Vector3(.37,.44,.37),AMBER,L.FLAME,12,6)
	for hh in [.51,1.03]:
		rail.scroll(-along*5.6+UP*(hh+.25),along*5.6+UP*(hh+.25),UP*(hh-.51),.057,Color("c09564"),L.SILK,20)
	for i in range(-4,5):
		var a:=along*float(i)+UP*(.92+.014*i*i)
		rail.beam(a,a-UP*.36,.043,AMBER,L.BRASS)
		rail.pod(a-UP*.36,Vector3(.115,.14,.115),AMBER,L.FLAME)
	rail.hang(end,mat,"25_回程灯索")
	var body:=StaticBody3D.new()
	body.name="25_止步"
	body.collision_layer=2
	body.collision_mask=0
	var col:=CollisionShape3D.new()
	var s:=BoxShape3D.new()
	s.size=Vector3(.16,7,12) if id=="D24_25" else Vector3(12,7,.16)
	col.shape=s
	col.position=UP*3.5-inward*.08
	body.add_child(col)
	end.add_child(body)
	stations[id]=[end,body]
	openings[id]=false

func gate(id: String,enabled: bool) -> void:
	if not id in A.GATES or not stations.has(id): return
	openings[id]=enabled
	stations[id][0].visible=not enabled
	stations[id][1].collision_layer=0 if enabled else 2
