extends RefCounted

## 只使用 43_paths 的三角形，不在运行时叠加主机坐标。
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const Galleries := preload("res://districts/glass_deep/43_hearthwheel/43_galleries.gd")
const Foundation := preload("res://districts/glass_deep/43_hearthwheel/43_foundation.gd")
const O := Road.ORIGIN
const UP := Vector3.UP
var floor_faces := PackedVector3Array()
var wall_faces := PackedVector3Array()
var gates := {}
var slabs: MeshInstance3D
var gallery := Galleries.new()
var foundation := Foundation.new()
var rail_rows := []

func _faces(dst: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if (b-a).cross(c-a).y >= 0:
		dst.append_array(PackedVector3Array([a,c,b,a,d,c]))
	else:
		dst.append_array(PackedVector3Array([a,b,c,a,c,d]))

func _shape(parent: Node3D,title: String,faces: PackedVector3Array,layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	var triangles := ConcavePolygonShape3D.new()
	triangles.backface_collision = true
	# 碰撞面与铺装共用中庭局部原点，降低远处 Z 值对射线窄相判定的影响。
	body.position = O
	var local := faces.duplicate()
	for i in local.size():
		local[i] -= O
	triangles.set_faces(local)
	var node := CollisionShape3D.new()
	node.shape = triangles
	body.add_child(node)
	parent.add_child(body)

func architecture(parent: Node3D,road: Road,art: Art) -> void:
	var path := Batch.new(O)
	var trim := Batch.new(O)
	var edges := Batch.new(O)
	var banks := Batch.new(O)
	for row in road.patches:
		var v: PackedVector3Array = row.p
		if row.kind=="ridge":
			# 分区路面在 gallery 中绘制，物理仍用同一份顶点和索引。顺时针朝上。
			for i in Road.STRIP:
				floor_faces.append(row.strip[i])
			continue
		_faces(floor_faces,v[0],v[1],v[2],v[3])
		var end: bool = row.kind == Road.EDGE_ID
		var deck: bool = row.kind in ["bridge","deck","shop"]
		var mat := 1 if deck else 0
		if end:
			edges.top(v[0],v[1],v[2],v[3],0,1.0,2.25)
		elif row.kind in ["court","shop"]:
			var gap := UP*.014
			path.top(v[0]-gap,v[1]-gap,v[2]-gap,v[3]-gap,mat,0.46,1.25)
			_pave(trim,v[0],v[2],deck)
		else:
			path.top(v[0],v[1],v[2],v[3],mat,0.96 if deck else .93,1.61)
		if row.kind in ["bridge","deck","under"]:
			for side in [0,1]:
				var a := v[0] if side==0 else v[3]
				var b := v[1] if side==0 else v[2]
				if not deck:
					var inset := a.direction_to(v[3] if side==0 else v[0])*.73
					path.top(a+UP*.008,b+UP*.008,b+inset+UP*.008,a+inset+UP*.008,12,.86,1.53)
				else:
					_bridge(path,road,a,b,row.tag,row.index,side)
			if deck:
				var drop := UP*.29
				path.quad(v[0]-drop,v[3]-drop,v[2]-drop,v[1]-drop,1,.76)
				_faces(wall_faces,v[0]-drop,v[3]-drop,v[2]-drop,v[1]-drop)
	gallery.build(parent,art,road,self)
	foundation.make_footing(parent,road,art,self)
	for id in Road.PORTS:
		var arc: PackedVector3Array = road.profile[id].arch
		var delta: Vector3 = Road.PORTS[id][1]*Road.CATCH
		for j in arc.size()-1:
			var p := arc[j]
			var q := arc[j+1]
			edges.quad(p,q,q-delta,p-delta,0,.86,2.1)
			_faces(wall_faces,p,q,q-delta,p-delta)
	_cave(banks)
	parent.add_child(path.finish(art.surface,"43_去程与回路"))
	slabs = trim.finish(art.surface,"43_错缝铺装")
	parent.add_child(slabs)
	parent.add_child(edges.finish(art.slate,"43_边口与接应段"))
	parent.add_child(banks.finish(art.surface,"43_封岩与引水廊"))
	_shape(parent,"43_踏面",floor_faces,1)
	_shape(parent,"43_拱壁",wall_faces,2)

func _pave(batch: Batch, a: Vector3, c: Vector3, indoor: bool) -> void:
	var nx := maxi(1,roundi((c.x-a.x)/(2.55 if indoor else 1.32)))
	var nz := maxi(1,roundi((c.z-a.z)/(.38 if indoor else .86)))
	var w := (c.x-a.x)/nx
	var h := (c.z-a.z)/nz
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a)
	for j in nz:
		var shift := .5 if j%2 else 0.0
		for i in nx+int(shift>0):
			var x := maxf(a.x,a.x+(i-shift)*w)+.009
			var x2 := minf(c.x,a.x+(i-shift+1)*w)-.009
			var z := a.z+j*h+.009
			var z2 := a.z+(j+1)*h-.009
			var tone := rng.randf_range(.84,1.085)
			var stone := (2 if j%4!=0 else 1) if indoor else (12 if rng.randf()<.085 and absf(x)>6 else 0)
			var l := Vector3(x,a.y,z)
			var r := Vector3(x2,a.y,z)
			var ll := Vector3(x,a.y,z2)
			var rr := Vector3(x2,a.y,z2)
			batch.top(l,ll,rr,r,stone,tone,1.34,Vector2(rng.randf(),rng.randf()))
			var lip := Vector3(0,.014,.009)
			batch.quad(l,r,r-lip,l-lip,stone,tone*1.16)
			lip = Vector3(.009,.014,0)
			batch.quad(ll,l,l-lip,ll-lip,stone,tone*.81)

func _bridge(batch: Batch,road: Road,a: Vector3,b: Vector3,tag: String,index: int,side: int) -> void:
	var half := a.lerp(b,.5)
	var length := a.distance_to(b)
	var dir := a.direction_to(b)
	var n := ceili(length/2.5)
	batch.prism(a-UP*.14,b-UP*.14,.27,.29,1)
	batch.prism(a+UP,b+UP,.117,.134,2)
	batch.prism(a+UP*.39,b+UP*.39,.083,.09,1)
	for i in n:
		var p := a.lerp(b,float(i)/n)
		batch.prism(p-UP*.22,p+UP*1.14,.18,.18,1)
		batch.prism(p+UP*.91,p+UP*1.02,.21,.205,4)
		if i==0 and ((tag!="bridge" and index%2==1) or (tag=="bridge" and absf(p.z-O.z+86)>4.3)):
			batch.prism(p-UP*(p.y-O.y+4.2),p-UP*.245,.41,.41,1)
			batch.prism(p-UP*1.32,p+dir*1.17-UP*.27,.16,.16,1)
	road.add_obstacle(half+UP*.54,Vector3(.24,1.18,length),atan2(dir.x,dir.z),tag+" 护栏"+str(side))

func _cave(b: Batch) -> void:
	# 层理沿岩厅转折，西、东、北三段开口与相应岩廊相接。
	var wall := [
		Vector2(-66,-29),Vector2(-74,-9),Vector2(-69,15),Vector2(-47,23),Vector2(-20,19),
		Vector2(9,22),Vector2(40,18),Vector2(65,23),Vector2(74,-8),Vector2(66,-29),
		Vector2(66,-41),Vector2(73,-62),Vector2(72,-104),Vector2(61,-129),Vector2(39,-136),
		Vector2(25,-130),Vector2(19.5,-116),Vector2(7.5,-116),Vector2(7.5,-128),Vector2(-27,-139),
		Vector2(-56,-128),Vector2(-71,-115),Vector2(-79,-84),Vector2(-67,-58),Vector2(-66,-41)
	]
	var previous := PackedVector3Array()
	for i in wall.size()+1:
		var xz: Vector2 = wall[i%wall.size()]
		var p := O+Vector3(xz.x,0,xz.y)
		var center := O+Vector3(-4,0,-53)
		var norm := p.direction_to(center)
		var layer := PackedVector3Array()
		var levels := [-7.0,-1.3,3.4,8.0,16.5,22.0,32.0]
		for j in levels.size():
			var k := float(i%wall.size())
			var height := float(levels[j])+sin(k*7.18+j*1.37)*minf(2.2,.5*j)
			var push := (sin(k*1.6+j)+cos(k*3.0-j))*.88
			if j>=5:
				push += (j-4)*4.5
			if i%wall.size() in [0,9,10,16,17,18,24]:
				push = 0.0
			layer.append(p+norm*push+UP*height)
		if i>0:
			for j in layer.size()-1:
				if i in [10,17,wall.size()] and j<5:
					continue
				b.quad(previous[j],previous[j+1],layer[j+1],layer[j],12 if j==0 or j==3 else 0,.56+.11*sin(i+j),5.2)
			var tip := center+UP*37
			var lip0 := tip.lerp(previous[-1],.214)
			var lip1 := tip.lerp(layer[-1],.214)
			b.quad(previous[-1],layer[-1],lip1,lip0,12,.55,5.66)
			b.quad(lip0,lip1,lip1+UP*6.73,lip0+UP*6.73,0,.744,3.37)
			b.prism(lip0,lip1,.643,.722,12)
		previous = layer

func barriers(parent: Node3D,road: Road) -> void:
	var fixed := StaticBody3D.new()
	fixed.name = "43_构筑与设备"
	fixed.collision_layer = 2
	fixed.collision_mask = 0
	parent.add_child(fixed)
	for o in road.obstructions:
		var box := BoxShape3D.new()
		box.size = o.s
		var node := CollisionShape3D.new()
		node.shape = box
		node.position = o.c
		node.rotation.y = o.a
		node.set_meta("tag43",o.tag)
		fixed.add_child(node)
		if o.port != "":
			gates[o.port] = node

func set_open(id: String,enabled: bool) -> void:
	if gates.has(id):
		gates[id].set_deferred("disabled",enabled)
