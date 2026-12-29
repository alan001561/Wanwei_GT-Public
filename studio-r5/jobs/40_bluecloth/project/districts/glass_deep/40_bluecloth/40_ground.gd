extends RefCounted

const Paths = preload("40_paths.gd")
const Meshwork = preload("40_mesh.gd")
const GRID := 16.
const RADIUS := .32
const HEIGHT := 1.76

var trails := Paths.trails()
var walks := Paths.walks(trails)
var profiles := Paths.mouths()
var opened := {"D39_40":false,"D40_45":false}
var gate_shapes := {}
var surfaces := {}
var solids := {}
var slope_count := 0
var total_faces := 0
var last_error := ""
var closest_limit := 0.0
var root: Node3D
var get_mat: Callable
var _floor_mesh
var _physics := PackedVector3Array()
var _walls := PackedVector3Array()
var wall_faces:=0
var _props: StaticBody3D
var zones := {}

func _cell(x:float,z:float) -> Vector2i:
	return Vector2i(floori(x/GRID),floori(z/GRID))

func _cover(collection:Dictionary,item:Array,low:Vector3,high:Vector3) -> void:
	var start := _cell(low.x-.002,low.z-.002)
	var end := _cell(high.x+.002,high.z+.002)
	for i in range(start.x,end.x+1):
		for j in range(start.y,end.y+1):
			var at := Vector2i(i,j)
			if not collection.has(at): collection[at]=[]
			collection[at].append(item)

func _triangle(a:Vector3,b:Vector3,c:Vector3) -> void:
	var e := Vector2(b.x-a.x,b.z-a.z)
	var f := Vector2(c.x-a.x,c.z-a.z)
	var area := e.cross(f)
	if absf(area)<.00001: return
	var n := (b-a).cross(c-a)
	if n.y>0.:
		_physics.append_array(PackedVector3Array([a,c,b]))
	else:
		_physics.append_array(PackedVector3Array([a,b,c]))
	if absf(n.normalized().y)<.99999: slope_count+=1
	_cover(surfaces,[a,e,f,1./area,b.y-a.y,c.y-a.y],a.min(b).min(c),a.max(b).max(c))
	total_faces+=1

func patch(a:Vector3,b:Vector3,c:Vector3,d:Vector3,key:="deep_slate_01",repeat_size:=2.72,shade:=Color.WHITE) -> void:
	_triangle(a,b,c)
	_triangle(a,c,d)
	_floor_mesh.quad(a,b,c,d,key,Vector3.UP,repeat_size,shade)

func floor_rect(x0:float,x1:float,z0:float,z1:float,y:=0.,key:="deep_slate_01",repeat_size:=2.72) -> void:
	patch(Vector3(x0,y,z0),Vector3(x1,y,z0),Vector3(x1,y,z1),Vector3(x0,y,z1),key,repeat_size)

func floor_at(p:Vector3) -> float:
	var pick := -INF
	var near := INF
	var k := _cell(p.x,p.z)
	if not surfaces.has(k): return pick
	for f: Array in surfaces[k]:
		var a:Vector3=f[0]
		var d := Vector2(p.x-a.x,p.z-a.z)
		var e:Vector2=f[1]
		var h:Vector2=f[2]
		var u:float=d.cross(h)*f[3]
		var v:float=e.cross(d)*f[3]
		if u<-.00009 or v<-.00009 or u+v>1.00009: continue
		var y:float=a.y+u*f[4]+v*f[5]
		var dist := absf(p.y-y)
		if dist<near-0.00001 or (absf(dist-near)<.00001 and y>pick):
			pick=y
			near=dist
	return pick

func has_solid(p:Vector3,foot_radius:=RADIUS,body_height:=HEIGHT) -> bool:
	var k := _cell(p.x,p.z)
	if solids.has(k):
		for r:Array in solids[k]:
			var center:Vector3=r[0]
			var ext:Vector3=r[1]
			if p.y >= center.y+ext.y-.015 or p.y+body_height <= center.y-ext.y+.001: continue
			var q := Vector2(p.x-center.x,p.z-center.z).rotated(r[2])
			var outside := Vector2(maxf(0.,absf(q.x)-ext.x),maxf(0.,absf(q.y)-ext.z))
			if outside.length_squared() < maxf(.000001,foot_radius*foot_radius): return true
	for key in Paths.GATES:
		if opened[key]: continue
		var cfg:Array=Paths.GATES[key]
		var delta:Vector3=p-cfg[0]
		if absf(delta.dot(cfg[2]))<=6.+foot_radius and delta.dot(cfg[1])>=-10.12-foot_radius: return true
	return false

func stops(p:Vector3,radius:=RADIUS) -> bool:
	var y := floor_at(p)
	if y==-INF or absf(y-p.y)>.64: return true
	var on_floor := Vector3(p.x,y,p.z)
	if has_solid(on_floor,radius): return true
	# 在无护栏的悬边检查足底圆盘，防止贴边跌层。宿主开启的交界处除外。
	if radius>.01 and absf(p.x)<2047.55 and absf(p.z)<2047.55:
		for dp:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var support := floor_at(on_floor+dp*radius)
			if not is_finite(support) or absf(y-support)>.44: return true
	return false

func can_reach(a:Vector3,b:Vector3) -> bool:
	# 沿手臂高度排除隔墙与高柜。低案、柜台和瓮口允许隔案递物。
	if a.distance_squared_to(b)>.000001:
		var span:=maxi(1,ceili(a.distance_to(b)/.105))
		for i in range(1,span):
			var point:=a.lerp(b,float(i)/span)+Vector3.UP*1.04
			var k:=_cell(point.x,point.z)
			if not solids.has(k):continue
			for r:Array in solids[k]:
				if r[3] not in ["隔墙","门柱","檐柱","储架","坊柱"]:continue
				var c:Vector3=r[0]
				var extent:Vector3=r[1]
				if absf(c.y-point.y)>extent.y:continue
				var flat:=Vector2(point.x-c.x,point.z-c.z).rotated(r[2]).abs()
				if flat.x<extent.x+.024 and flat.y<extent.z+.024:return false
	return true

func obstacle(center:Vector3,size:Vector3,yaw:=0.,title:="木石") -> void:
	var ext := size*.5
	var box := Vector3(absf(cos(yaw))*ext.x+absf(sin(yaw))*ext.z+.55,ext.y,absf(sin(yaw))*ext.x+absf(cos(yaw))*ext.z+.55)
	_cover(solids,[center,ext,yaw,title],center-box,center+box)
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size=size
	shape.shape=form
	shape.name="40_"+title+"_"+str(_props.get_child_count())
	shape.position=center
	shape.rotation.y=yaw
	_props.add_child(shape)

func _body(title:String,faces:PackedVector3Array,layer:int) -> void:
	if faces.is_empty(): return
	var node := StaticBody3D.new()
	node.name="40_"+title
	node.collision_layer=layer
	node.collision_mask=0
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	collider.shape=shape
	node.add_child(collider)
	root.add_child(node)

func flank(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	# 岩道与拦杆采用绘制所用的同一组四角，供行走体、视线和机臂共同查询。
	if (b-a).cross(c-a).length_squared()>.0000001:_walls.append_array(PackedVector3Array([a,b,c]))
	if (d-a).cross(c-a).length_squared()>.0000001:_walls.append_array(PackedVector3Array([a,d,c]))

func close_flanks(tag:String) -> void:
	if _walls.is_empty():return
	wall_faces+=_walls.size()/3
	_body("岩壁_"+tag,_walls,2)
	_walls=PackedVector3Array()

func _begin(o:Vector3) -> void:
	_floor_mesh=Meshwork.new(get_mat,o)
	_physics=PackedVector3Array()

func _end(label:String,visibility:=0.) -> void:
	var inst:MeshInstance3D=_floor_mesh.emit(root,label,visibility,7.)
	if inst!=null: inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body("面_"+label,_physics,1)
	_floor_mesh=null
	_physics=PackedVector3Array()

func _town() -> void:
	_begin(Vector3.ZERO)
	for lane in Paths.LANES:
		for span in [[-65.,-28.],[-28.,-22.],[-22.,12.]]:
			var bridge:bool=span[0]==-28.
			floor_rect(lane[0],lane[1],span[0],span[1],0.,"board" if bridge else "deep_slate_01",2.52 if bridge else 2.72)
		for sign_x:float in [-1.,1.]:
			var x:float=lane[0] if sign_x<0 else lane[1]
			obstacle(Vector3(x-sign_x*.105,.55,-25),Vector3(.21,1.1,6.),0.,"桥栏")
	for span in Paths.CROSS:
		floor_rect(-21.,-6.,span[0],span[1])
		floor_rect(6.,21.,span[0],span[1])
	for apron:Rect2 in Paths.quays():
		floor_rect(apron.position.x,apron.end.x,apron.position.y,apron.end.y)
	floor_rect(-21.,-6.,-53.,-44.)
	floor_rect(6.,21.,-53.,-44.)
	for r in Paths.ROOMS:
		var x2:float=r[0]+r[2]*r[6]
		var half:float=r[3]*.5
		floor_rect(minf(x2,r[0]),maxf(x2,r[0]),r[1]-half,r[1]+half,0.,"floorwood",2.15)
		zones[r[5]]=Vector3(r[0]+r[2]*2.1,0,r[1])
	for sign_x:float in [-1.,1.]:
		floor_rect(34.*sign_x,66.*sign_x,-19.,-11.)
		floor_rect(59.*sign_x,66.*sign_x,-22.,-19.)
	for i in range(1,Paths.CHANNEL_X.size()):
		var a:float=Paths.CHANNEL_X[i-1]
		var b:float=Paths.CHANNEL_X[i]
		var ya := channel_height(a)
		var yb := channel_height(b)
		patch(Vector3(a,ya,-26.55),Vector3(b,yb,-26.55),Vector3(b,yb,-22.),Vector3(a,ya,-22.),"bed",1.82)
	_end("三街与桥下")

func channel_height(x:float) -> float:
	return -5.4*clampf((59.-absf(x))/25.,0.,1.)

func _ribbons() -> void:
	for d:Dictionary in trails:
		var p:PackedVector3Array=d.p
		var edge_a := PackedVector3Array()
		var edge_b := PackedVector3Array()
		for i in p.size():
			var w:float=d.width*.5
			if (d.id=="s1" or d.id=="w2") and i>=p.size()-3:
				w=lerpf(w,6.,(i-p.size()+3.)*.5)
			var side := Paths.offset_line(p,i)*w
			edge_a.append(p[i]-side)
			edge_b.append(p[i]+side)
		d["left"]=edge_a
		d["right"]=edge_b
		for i in range(1,p.size()):
			if (i-1)%9==0: _begin(p[i-1])
			var a := edge_a[i-1]
			var b := edge_b[i-1]
			var c := edge_b[i]
			var e := edge_a[i]
			var k := "deep_slate_01"
			if d.theme==4 or (d.theme==1 and sin(p[i].x*.0093+p[i].z*.007)>.44): k="board"
			if d.theme==5: k="oldstone"
			patch(a,b,c,e,k,2.72)
			if (i%9)==0 or i==p.size()-1: _end(d.id+"_"+str(i),375.)

func _arches() -> void:
	for id in profiles:
		var g: Array=Paths.GATES[id]
		var sections: Array=profiles[id]
		_begin(g[0])
		var stone := Meshwork.new(get_mat,g[0])
		var tunnel := PackedVector3Array()
		for depth in range(1,sections.size()):
			var a: Dictionary=sections[depth-1]
			var b: Dictionary=sections[depth]
			for i in 4:
				patch(a.floor[i].p,a.floor[i+1].p,b.floor[i+1].p,b.floor[i].p,a.floor[i].mat)
			for i in 6:
				var u:Vector3=a.arch[i]
				var v:Vector3=a.arch[i+1]
				var w:Vector3=b.arch[i+1]
				var t:Vector3=b.arch[i]
				var normal:Vector3=g[0]+Vector3.UP*3.5-(u+v)*.5
				stone.quad(u,v,w,t,"oldstone",normal,2.85)
				tunnel.append_array(PackedVector3Array([u,v,w,u,w,t]))
		_end(id+"_平段",255.)
		_body(id+"_拱",tunnel,2)
		stone.emit(root,id+"_封岩",255.)
		var hand := StaticBody3D.new()
		hand.name="40_止行_"+id
		hand.collision_layer=2
		hand.collision_mask=0
		var guard := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size=Vector3(.24,7,12) if id=="D39_40" else Vector3(12,7,.24)
		guard.shape=box
		hand.position=g[0]-g[1]*10.+Vector3.UP*3.5
		hand.add_child(guard)
		root.add_child(hand)
		gate_shapes[id]=guard

func set_gate(id:String,enabled:bool) -> void:
	if not opened.has(id): return
	opened[id]=enabled
	if gate_shapes.has(id):
		gate_shapes[id].set_deferred("disabled",enabled)

func build(parent:Node3D,resolver:Callable) -> void:
	get_mat=resolver
	root=Node3D.new()
	root.name="40_石床"
	parent.add_child(root)
	_props=StaticBody3D.new()
	_props.name="40_屋脚与家具"
	_props.collision_layer=2
	_props.collision_mask=0
	root.add_child(_props)
	_town()
	_ribbons()
	_arches()

func validate_ports() -> PackedStringArray:
	var faults := PackedStringArray()
	# 独立的接收侧数值，逐顶点报告，误差容许 0.1 毫米，计算采用坪心局部坐标。
	for k in ["D39_40","D40_45"]:
		var west:bool=k=="D39_40"
		var expected:=Vector3(-2048,-84,480) if west else Vector3(-608,-36,2048)
		var inward:=Vector3.RIGHT if west else Vector3.FORWARD
		var tangent:=Vector3.BACK if west else Vector3.RIGHT
		for d in 3:
			var sec:Dictionary=profiles[k][d]
			for i in 5:
				var point:Dictionary=sec.floor[i]
				var base:=expected+inward*(d*8.)+tangent*(i*3.-6.)
				var e:=base.distance_to(point.p)
				if e>.0001 or point.n!=Vector3.UP or point.mat!="deep_slate_01":
					faults.append("%s/深度%d/地坪[%d] 偏差 %.4f mm，%s，%s"%[k,d*8,i,e*1000.,str(point.n),str(point.mat)])
			var contour:=[[ -6.,0.],[-6.,7.],[-4.,9.],[0.,10.],[4.,9.],[6.,7.],[6.,0.]]
			for i in 7:
				var base:Vector3=expected+inward*(d*8.)+tangent*contour[i][0]+Vector3.UP*contour[i][1]
				if base.distance_to(sec.arch[i])>.0001: faults.append("%s/深度%d/拱顶[%d]"%[k,d*8,i])
	return faults
