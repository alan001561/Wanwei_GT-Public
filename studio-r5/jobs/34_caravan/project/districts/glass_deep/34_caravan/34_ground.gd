extends RefCounted

const R=preload("34_roads.gd")
const Loom=preload("34_loom.gd")
const TILE := 8.0
const SIDES := 72
var net
var strips := {}
var table := {}
var slabs := {}
var pages := {}
var seams := {}
var road_area := 0.0
var triangles := 0
var min_bend_depth := 0.0
var max_bend_depth := 0.0

func _init(n) -> void:
	net=n
	for id in R.HUB_RADIUS:
		var hub: Vector3=R.SITE[id]
		var poly := PackedVector3Array()
		for j in SIDES:
			var a := TAU*j/SIDES
			poly.append(hub+Vector3(cos(a),0,-sin(a))*R.HUB_RADIUS[id])
		slabs[id]=poly
	for id in net.edges:
		_prepare(net.edges[id])
	for gate in R.SEAMS:
		seams[gate]=net.seam(gate)

func _prepare(e: Dictionary) -> void:
	var rows := []
	var path: PackedVector3Array=e.path
	var first := 0
	var last := path.size()-1
	while e.arc[first+1]<R.HUB_RADIUS[e.a]-1: first+=1
	if not e.gate:
		while e.length-e.arc[last-1]<R.HUB_RADIUS[e.b]-1: last-=1
	var page_start := first
	for i in path.size():
		var ring := PackedVector3Array()
		var p := path[i]
		var v: Vector3=e.dir[i].cross(Vector3.UP)
		var s: float=e.arc[i]
		var tail: float=e.length-s
		var w: float=e.w
		var fade := smoothstep(R.HUB_RADIUS[e.a]+1,R.HUB_RADIUS[e.a]+13,s)
		var end_r := float(R.HUB_RADIUS.get(e.b,32))
		fade*=smoothstep(end_r+1,end_r+13,tail)
		if i==first or (i==last and not e.gate): p.y-=.085
		var bend: float=e.dir[maxi(0,i-2)].angle_to(e.dir[mini(path.size()-1,i+2)])
		var depth := (.024+.074*smoothstep(.015,.19,bend))*fade
		var bank := .023*fade if e.kind!=2 else .079*fade
		if fade>.99:
			min_bend_depth=depth if min_bend_depth==0 else minf(depth,min_bend_depth)
			max_bend_depth=maxf(depth,max_bend_depth)
		for dx in [-w,-w*.5,-1.74,-1.32,-.97,0.,.97,1.32,1.74,w*.5,w]:
			var dh: float=0.
			if absf(dx)>w*.78: dh=-bank
			if absf(absf(dx)-1.32)<.01: dh=-depth
			ring.append(p+v*dx+Vector3.UP*dh)
		rows.append(ring)
		if i<=first or i>last: continue
		var prev: PackedVector3Array=rows[i-1]
		var low:=ring[0].min(ring[-1]).min(prev[0]).min(prev[-1])
		var high:=ring[0].max(ring[-1]).max(prev[0]).max(prev[-1])
		var ref := [e.id,i-1]
		for x in range(floori(low.x/TILE),floori(high.x/TILE)+1):
			for z in range(floori(low.z/TILE),floori(high.z/TILE)+1):
				var bucket:=Vector2i(x,z)
				if not table.has(bucket): table[bucket]=[]
				table[bucket].append(ref)
		triangles+=20
		if i==last or e.arc[i]-e.arc[page_start]>=96:
			var center := path[(i+page_start)/2]
			var tag := "%s_%03d"%[e.id,page_start]
			pages[tag]={"edge":e.id,"first":page_start,"last":i,"center":center,"address":R.address(center)}
			page_start=i
	strips[e.id]=rows

static func triangle_y(p: Vector3,a: Vector3,b: Vector3,c: Vector3) -> float:
	var x1:=b.x-a.x
	var x2:=c.x-a.x
	var z1:=b.z-a.z
	var z2:=c.z-a.z
	var xx:=p.x-a.x
	var zz:=p.z-a.z
	var det:=x1*z2-x2*z1
	if absf(det)<.0000001: return -INF
	var u:=(xx*z2-x2*zz)/det
	if u<-.00002 or u>1.00002: return -INF
	var v:=(x1*zz-xx*z1)/det
	if v<-.00002 or u+v>1.00002: return -INF
	return a.y+(b.y-a.y)*u+(c.y-a.y)*v

func floor_at(p: Vector3) -> float:
	if not R.in_region(p): return -INF
	var y := -INF
	for id in R.HUB_RADIUS:
		var hub: Vector3=R.SITE[id]
		var radius: float=R.HUB_RADIUS[id]
		if absf(p.y-hub.y)>5 or absf(p.x-hub.x)>radius or absf(p.z-hub.z)>radius: continue
		var v := p-hub
		var sector := TAU/SIDES
		var off := fposmod(atan2(-v.z,v.x),sector)-sector*.5
		if Vector2(v.x,v.z).length()*cos(off)<=radius*cos(sector*.5)+.0002:
			return hub.y
	for item in table.get(Vector2i(floori(p.x/TILE),floori(p.z/TILE)),[]):
		var rows: Array=strips[item[0]]
		var a: PackedVector3Array=rows[item[1]]
		if absf(a[5].y-p.y)>6: continue
		var b: PackedVector3Array=rows[item[1]+1]
		var side := (a[10]-a[0]).normalized()
		var mid := (p-a[5]).dot(side)
		var ans := -INF
		var left := 0 if mid<.8 else 5
		var right := 10 if mid>-.8 else 5
		for j in range(left,right):
			ans=triangle_y(p,a[j],a[j+1],b[j+1])
			if not is_finite(ans): ans=triangle_y(p,a[j],b[j+1],b[j])
			if is_finite(ans): break
		if is_finite(ans) and absf(ans-p.y)<5 and (not is_finite(y) or absf(ans-p.y)<absf(y-p.y)): y=ans
	return y

func page_build(holder: Node3D,data: Dictionary,mat: Material,low: bool) -> void:
	var e: Dictionary=net.edges[data.edge]
	var rows: Array=strips[e.id]
	var top := Loom.new()
	var flank := Loom.new()
	var sid := 22 if e.kind==2 else 21
	var tint := Color("958279") if e.kind==2 else Color("747985")
	if e.id=="orchard" or e.id=="village": tint=Color("9c8270")
	for i in range(data.first,data.last+1):
		var ring: PackedVector3Array=rows[i]
		var before: PackedVector3Array=rows[maxi(0,i-1)]
		var after: PackedVector3Array=rows[mini(rows.size()-1,i+1)]
		var s: float=e.arc[i]
		var tail: float=e.length-s
		var flank_side: Vector3=e.dir[i].cross(Vector3.UP)
		var start:=top.pos.size()
		for j in 11:
			var normal := flank_side.cross(after[j]-before[j]).normalized()
			var u := (ring[j]-ring[5]).dot(flank_side)
			var paint:=tint
			var family:=sid
			if e.gate and tail<27:
				paint=Color("576478")
				family=0
				normal=Vector3.UP
			elif j in [0,10]: paint=paint.darkened(.23)
			elif j in [3,7] and ring[j].y<ring[5].y-.022: paint=paint.darkened(.20)
			top.vertex(ring[j],normal,paint,family,Vector2(u,s),ring[5].y-ring[j].y)
			if j==0 or i==data.first: continue
			top.triplet(start+j-12,start+j-11,start+j,true)
			top.triplet(start+j-12,start+j,start+j-1,true)
		if i==data.first: continue
		if e.id=="lamp" and s>53 and s<162:
			# 仅在上桥面下做承压层，下面的旧盐路保持真空隙。
			for j in [0,10]:
				var a:=before[j]
				var b:=ring[j]
				flank.quad(a,b,b-Vector3.UP*.83,a-Vector3.UP*.83,Color("596478"),0)
			flank.quad(before[0]-Vector3.UP*.83,ring[0]-Vector3.UP*.83,ring[10]-Vector3.UP*.83,before[10]-Vector3.UP*.83,Color("423b49"),0)
		elif not e.gate or tail>28:
			for j in [0,10]:
				_scarp(flank,before[j],ring[j],(before[j]-before[5]).normalized(),(ring[j]-ring[5]).normalized(),low)
	var street:=top.realize(holder,"road",mat,1,false)
	if e.gate and data.last==e.path.size()-1: street.set_meta("material_id","deep_slate_01")
	flank.realize(holder,"ridge",mat,2,false)

func _scarp(m,a: Vector3,b: Vector3,u: Vector3,v: Vector3,low: bool) -> void:
	var prev_a:=a
	var prev_b:=b
	var profile: Array=[Vector2(1.8,-.52),Vector2(6.4,-8.4),Vector2(4.7,-20),Vector2(11,-34),Vector2(9,-60),Vector2(24,-149)]
	if low: profile=[Vector2(1.8,-.52),Vector2(6.4,-8.4),Vector2(24,-149)]
	for step in profile:
		var next_a := strata(a,u,step)
		var next_b := strata(b,v,step)
		var tint:=Color("697177") if step.y> -2 else Color("525d6b")
		if step.y< -30: tint=Color("414e60")
		m.quad(prev_a,prev_b,next_b,next_a,tint,23,false,Vector2.ZERO,Vector2(1,2),(u+v).normalized())
		prev_a=next_a
		prev_b=next_b

static func strata(p: Vector3,u: Vector3,s: Vector2) -> Vector3:
	var t:=sin(p.x*.103+p.z*.023+s.y*.72)+sin(p.z*.158-.04*p.x-s.y*.13)*.5
	var q:=p+u*s.x*(1.12+.35*t)+Vector3.UP*s.y*(1.1+.16*t)
	q.x=clampf(q.x,2048.01,6143.99)
	q.z=clampf(q.z,6144.01,10239.99)
	return q

func pad_build(holder: Node3D,id: String,mat: Material,low: bool) -> void:
	var top:=Loom.new()
	var stone:=Loom.new()
	var poly: PackedVector3Array=slabs[id]
	var p: Vector3=R.SITE[id]
	for j in SIDES:
		var a:=poly[j]
		var b:=poly[(j+1)%SIDES]
		top.triangle(p,a,b,Color("85838a") if id!="fair" else Color("ac8c73"),15,true)
		_scarp(stone,a,b,(a-p).normalized(),(b-p).normalized(),low)
	top.realize(holder,"pad",mat,1,false)
	stone.realize(holder,"basalt",mat,2,false)

func portal_build(holder: Node3D,id: String,mat: Material) -> void:
	var cut: Dictionary=seams[id]
	var u: Vector3=R.SEAMS[id][2]
	var cave := Loom.new()
	var ring: Array=cut.arch
	for dist in [8.0,16.0,22.0,28.0,35.0,43.0,52.0]:
		var next := []
		var t:=smoothstep(16,52,dist)
		for i in R.ARCH.size():
			var h: Vector2=R.ARCH[i]
			var y:=h.y*(1+sin(i*1.9+dist*.52)*t*.2)+t*maxf(0,h.y*.7)
			next.append(cut.position-cut.out*dist+u*h.x*(1+t*.65)+Vector3.UP*y)
			if i==0: continue
			cave.quad(ring[i-1],ring[i],next[i],next[i-1],Color("576478"),0,true)
		ring=next
	var tunnel := cave.realize(holder,"gallery",mat,2)
	tunnel.set_meta("material_id","deep_slate_01")
