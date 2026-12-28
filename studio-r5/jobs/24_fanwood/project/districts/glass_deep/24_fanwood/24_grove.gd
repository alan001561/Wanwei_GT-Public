extends RefCounted
## 远处用连片的低面数林冠，脚边才实例化地衣、草尖和近树。
const A=preload("24_atlas.gd")
const P=preload("24_places.gd")
const Geo=preload("24_strata.gd")
const Kit=preload("24_craft.gd")
const Surf=preload("24_surface.gd")
const CELL:=84.0
var art:Kit
var land:Geo
var expanse:Node3D
var trail:Node3D
var all_far:Dictionary={}
var seasonal:Dictionary={}
var nearby:Dictionary={}
var far_trees:Dictionary={}
var trunks:Dictionary={}
var solids:Dictionary={}
var random:=RandomNumberGenerator.new()
var low:=false
var last:=Vector3.INF
var n_cells:=0
var n_samples:=0
var grouped:Dictionary={}
var bounds_issues:Array=[]
var wonder:=A.START+Vector3(-18,28,-213)
var drafts:Array=[]
var anchor_dots:Array=[]
var distance_lights:Array=[]
var _clearance:Dictionary={}
var setbacks:=0
var furthest:=0.

func build(kit:Kit,ground:Geo) -> void:
	art=kit
	land=ground
	expanse=art.branch(art.hub,"24_千层溶厅")
	trail=art.branch(art.removable,"24_随风林下")
	random.seed=24001156
	_reserve_walkways()
	_cavern()
	_wonder()
	_bridge()
	_valleys()
	_entry()
	_vents()
	_forest()
	_clearance.clear()
	_batch_far()
	focus(A.START,true)

static func cell(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

static func cell_origin(k:Vector2i) -> Vector3:
	return Vector3((k.x+.5)*CELL,-243,(k.y+.5)*CELL)

func _add(mode:Dictionary,model:String,at:Vector3,b:Basis) -> void:
	var tf:=Transform3D(b,at)
	var box:AABB=tf*(art.models[model] as Mesh).get_aabb()
	if not A.owns(box.position) or not A.owns(box.end):
		return
	var k:=cell(at)
	if not mode.has(k): mode[k]={}
	if not mode[k].has(model): mode[k][model]=[]
	tf.origin-=cell_origin(k)
	mode[k][model].append(tf)
	if not grouped.has(model): grouped[model]=0
	grouped[model]+=1
	n_samples+=1

func _reserve(a:Vector3,b:Vector3,width:float) -> void:
	var low_cell:=cell(a.min(b)-Vector3.ONE*(width+43.))
	var high_cell:=cell(a.max(b)+Vector3.ONE*(width+43.))
	var segment:=[a,b,width]
	for x in range(low_cell.x,high_cell.x+1):
		for y in range(low_cell.y,high_cell.y+1):
			var key:=Vector2i(x,y)
			if not _clearance.has(key): _clearance[key]=[]
			_clearance[key].append(segment)

func _reserve_walkways() -> void:
	# 沿本路侧放置的岩峰有时正落在另一支路上。连同所有路口和临近支路一起退让。
	for key:String in A.NODES:
		_reserve(A.at(key),A.at(key),A.NODES[key][3])
	for road:Dictionary in land.roads:
		for j in road.p.size()-1:
			_reserve(road.p[j],road.p[j+1],maxf(road.w[j],road.w[j+1]))

func _leave_space(p:Vector3,b:Basis) -> Vector3:
	var at:=p
	var size:=b.get_scale()
	var broad:=maxf(size.x,size.z)*1.49+.46
	for pass_id in 10:
		var push:=Vector3.ZERO
		var worst:=0.
		for row:Array in _clearance.get(cell(at),[]):
			var a:Vector3=row[0]
			var line:=Geo.flat(row[1]-a)
			var t:=clampf(Geo.flat(at-a).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
			var nearest:Vector3=a.lerp(row[1],t)
			var delta:=Geo.flat(at-nearest)
			var gap:=delta.length()
			if gap>row[2]+broad or at.y+size.y*1.06<nearest.y or at.y-size.y*1.5>nearest.y+10.: continue
			var outward:=delta/gap if gap>.001 else Vector3.RIGHT
			var radius:float=(b.transposed()*outward).length()*1.49
			var depth:float=row[2]+radius+.45-gap
			if depth>worst:
				push=outward*(depth+.04)
				worst=depth
		if worst<.001: break
		at+=push
	if at!=p:
		setbacks+=1
		furthest=maxf(furthest,p.distance_to(at))
	return at

func _cliff(model:String,p:Vector3,scale:Vector3,yaw:float) -> void:
	var b:=Basis(Vector3.UP,yaw).scaled_local(scale)
	_add(all_far,model,_leave_space(p,b) if model=="crag" else p,b)

func _plant(model:String,at:Vector3,dir:Vector3,scale:float) -> void:
	var b:=Kit.facing(dir).rotated(Vector3.UP,random.randf_range(-.34,.34)).scaled_local(Vector3.ONE*scale)
	_add(seasonal,model,at,b)
	if model in ["crown","bonsai"]:
		_add(all_far,model+"_far",at,b)

func _batch(parent:Node3D,k:Vector2i,model:String,items:Array,far:float,skip:=1) -> MultiMeshInstance3D:
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.mesh=art.models[model]
	m.instance_count=ceili(float(items.size())/skip)
	var j:=0
	for i in range(0,items.size(),skip):
		m.set_instance_transform(j,items[i])
		j+=1
	var node:=MultiMeshInstance3D.new()
	node.multimesh=m
	node.material_override=art.mats.object
	node.name="24_群_"+model
	node.position=cell_origin(k)
	node.extra_cull_margin=1.5
	node.visibility_range_end=far
	node.visibility_range_end_margin=far*.09
	node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if model not in ["crown","bonsai","crag"]:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	art.installed[model]=int(art.installed.get(model,0))+j
	return node

func _batch_far() -> void:
	for k:Vector2i in all_far:
		var cluster:=art.branch(expanse,"24_远群_%d_%d"%[k.x,k.y])
		for model:String in all_far[k]:
			var trees:=model.ends_with("_far")
			var node:=_batch(cluster,k,model,all_far[k][model],408.0 if trees else 618.0)
			if trees:
				node.visibility_range_begin=94
				node.visibility_range_begin_margin=6
				if not far_trees.has(k): far_trees[k]={}
				far_trees[k][model.trim_suffix("_far")]=node
	# 近树只留真实木质部分作碰撞，树叶与叶脉可以穿视。
	for model in ["crown","bonsai"]:
		var arrays:Array=art.models[model].surface_get_arrays(0)
		var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var where:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var kind:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var shape:=PackedVector3Array()
		for i in range(0,ids.size(),3):
			if roundi(kind[ids[i]].x)==1:
				for t in 3: shape.append(where[ids[i+t]])
		trunks[model]=shape
	# 树干不随画质切换，保持玩家身边的物理世界不变。
	for k:Vector2i in seasonal:
		var bodies:=PackedVector3Array()
		for model in ["crown","bonsai"]:
			if not seasonal[k].has(model): continue
			for tf:Transform3D in seasonal[k][model]:
				bodies.append_array(tf*(trunks[model] as PackedVector3Array))
		if not bodies.is_empty():
			var body:=Surf.collide(expanse,"24_枝干_%d_%d"%[k.x,k.y],bodies,2)
			body.position=cell_origin(k)
			solids[k]=body
	n_cells=seasonal.size()

func focus(p:Vector3,force:=false) -> void:
	if not force and last.is_finite() and p.distance_squared_to(last)<11.0*11.0:
		return
	last=p
	var radius:=136.0 if low else 182.0
	for k:Vector2i in nearby.keys():
		if force or Geo.flat(p-cell_origin(k)).length()>radius+18.0:
			var old:Node=nearby[k]
			old.visible=false
			old.queue_free()
			nearby.erase(k)
	for k:Vector2i in seasonal:
		if nearby.has(k) or Geo.flat(p-cell_origin(k)).length()>radius: continue
		var group:=art.branch(trail,"24_近群_%d_%d"%[k.x,k.y])
		nearby[k]=group
		for model:String in seasonal[k]:
			var tree:=model in ["crown","bonsai"]
			if low and model=="leaf_cup": continue
			var end:=119.0 if tree else 95.0
			var node:=_batch(group,k,model,seasonal[k][model],end*(.68 if low else 1.0),3 if low and not tree else 1)
			if tree and far_trees.has(k) and far_trees[k].has(model):
				var far_node:Node=far_trees[k][model]
				node.visibility_parent=node.get_path_to(far_node)

func quality(reduced:bool,p:Vector3) -> void:
	if low==reduced: return
	low=reduced
	for k in far_trees:
		for node in far_trees[k].values():
			node.visibility_range_begin=63.0 if low else 94.0
			node.visibility_range_end=237.0 if low else 408.0
	focus(p,true)

func _tube(draw,pts:PackedVector3Array,r:float,c:Color,n:=6) -> void:
	var old:=PackedVector3Array()
	var side:=Vector3.ZERO
	for j in pts.size():
		var d:Vector3=(pts[mini(j+1,pts.size()-1)]-pts[maxi(j-1,0)]).normalized()
		if j==0:
			side=d.cross(Vector3.UP if absf(d.y)<.94 else Vector3.RIGHT).normalized()
		else: side=side.slide(d).normalized()
		var up:=d.cross(side)
		var ring:=PackedVector3Array()
		for i in n:
			var a:=TAU*i/n
			ring.append(pts[j]+(side*cos(a)+up*sin(a))*r)
		if j>0:
			for i in n:
				var t:=(i+1)%n
				draw.quad(old[i],old[t],ring[t],ring[i],c)
		old=ring

func _cavern() -> void:
	# 一整片带钟乳起伏的穹顶与坑底，不作可达面。留出岛边半开余量。
	var shell:=Surf.new()
	var floor_stone:=Surf.new()
	var rings:=34
	var width:=4095.0/rings
	for i in rings:
		for j in rings:
			var points:=PackedVector3Array()
			var base:=PackedVector3Array()
			for q in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var x:float=-2047.5+q.x*width
				var z:float=-2047.5+q.y*width
				var rise:=.42*sin(.026*x+.013*z)+.58*sin(.011*z-.008*x)
				points.append(A.START+Vector3(x,103.0+17.0*rise,z))
				base.append(A.START+Vector3(x,-218+38*rise,z))
			shell.quad(points[0],points[1],points[2],points[3],Color("#233e43"))
			floor_stone.quad(base[0],base[1],base[2],base[3],Color("#254149"),true)
	shell.mount(expanse,"24_沉积穹窿",art.mats.rock)
	floor_stone.mount(expanse,"24_深槽",art.mats.rock)
	var rim:=Surf.new()
	for g in A.GATES:
		var along:=A.cross_axis(g)
		var inward:Vector3=-A.GATES[g][1]
		var center:=A.at(g)+inward*.5
		var ends:=[2048.5,6143.5] if along==Vector3.RIGHT else [-2047.5,2047.5]
		for j in 2:
			var a:Vector3=center+along*float(-6 if j==0 else 6)
			var b:Vector3=center+along*(float(ends[j])-along.dot(center))
			var low_a:=Vector3(a.x,-487,a.z)
			var low_b:=Vector3(b.x,-487,b.z)
			rim.quad(low_a,low_b,Vector3(b.x,-99,b.z),Vector3(a.x,-99,a.z),Color("#304b4d"))
		for i in range(1,5):
			var a:Vector3=center+along*A.PROFILE[i].x+Vector3.UP*A.PROFILE[i].y
			var b:Vector3=center+along*A.PROFILE[i+1].x+Vector3.UP*A.PROFILE[i+1].y
			rim.quad(a,b,Vector3(b.x,-99,b.z),Vector3(a.x,-99,a.z),Color("#304b4d"))
		rim.quad(center-along*6,center+along*6,center+along*6-Vector3.UP*181,center-along*6-Vector3.UP*181,Color("#213b45"))
	rim.mount(expanse,"24_封岩",art.mats.rock,2)
	var basin:=Surf.new()
	for i in 72:
		var a:=i*TAU/72
		var b:=(i+1)*TAU/72
		var c:=A.START+Vector3(-22,-22,-98)
		basin.tri(c,c+Vector3(185*cos(a),0,174*sin(a)),c+Vector3(185*cos(b),0,174*sin(b)),Color.WHITE,true)
	basin.mount(expanse,"24_照风泓",art.mats.river,0,517.)

func _wonder() -> void:
	# 两层悬泉在九根玉色石骨间结成折扇。由远处两侧崖肩和顶上的石根共同支承。
	var ribs:=Surf.new()
	var pennons:=Surf.new()
	var fall:=Surf.new()
	var bands:=Surf.new()
	var angles:=[-1.24,-.97,-.64,-.303,.012,.325,.654,.948,1.255]
	var tips:=PackedVector3Array()
	for i in angles.size():
		var a:float=angles[i]
		var length:=64.+5.6*sin(3.0*a+1.3)
		var stem:=Vector3(sin(a),cos(a),-.16+absf(a)*.28)*length
		var tip:=wonder+stem
		tips.append(tip)
		var arc:=PackedVector3Array()
		for n in 13:
			var t:=n/12.0
			arc.append(wonder+stem*t+Vector3(0,-3.2,4.7)*sin(PI*t))
		_tube(ribs,arc,1.17,Color("#64856d"),8)
		_tube(bands,PackedVector3Array([tip,tip+Vector3(0,3.5,-1.7)]),.79,Color("#efae64"),7)
		var hold:=Vector3(tip.x,-113,tip.z)
		_tube(ribs,PackedVector3Array([tip,tip+Vector3(1.4,3,0),hold]),.61,Color("#4d7269"))
		_add(all_far,"flowstone",hold,Basis(Vector3.RIGHT,PI).scaled_local(Vector3(4.6,hold.y-tip.y+2,4.6)))
		if i>0:
			for j in 6:
				var u:=j/6.0
				var v:=(j+1)/6.0
				var h:=tips[i-1].lerp(tip,u)+Vector3(0,3.8*sin(u*PI),1.2*sin(u*PI))
				var k:=tips[i-1].lerp(tip,v)+Vector3(0,3.8*sin(v*PI),1.2*sin(v*PI))
				var color:=Color("#539781").lerp(Color("#b4c775"),.17+.5*(i%2))
				pennons.quad(wonder.lerp(h,.24),wonder.lerp(k,.24),k,h,color)
				_tube(bands,PackedVector3Array([h,k]),.53,Color("#dfb470"),6)
			for j in 3:
				var node:=tips[i-1].lerp(tip,(j+1)*.25)+Vector3(0,1.3,-.4)
				var foot:=Vector3(node.x,-250.4,node.z-2.8)
				var w:=(.84+.64*sin(j+1))
				fall.quad(node-Vector3.RIGHT*w,node+Vector3.RIGHT*w,foot+Vector3.RIGHT*w*.48,foot-Vector3.RIGHT*w*.48,Color.WHITE)
	for r:float in [5.0,6.5,18.5]:
		var ring:=PackedVector3Array()
		for i in 49:
			ring.append(wonder+Vector3(r*cos(TAU*i/48),r*sin(TAU*i/48),2.4))
		_tube(bands,ring,.54 if r>10 else .78,Color("#e4a558"),7)
	# 中央漏眼下的岩舌有真实体积，远离北道的步行带。
	_cliff("crag",wonder+Vector3(-19,-39,-7),Vector3(12,37,8),-.49)
	_cliff("crag",wonder+Vector3(-48,-58,-16),Vector3(19,90,18),.02)
	_cliff("crag",wonder+Vector3(76,-68,-13),Vector3(27,112,24),1.6)
	ribs.mount(expanse,"24_九骨玉扇",art.mats.rock,0,807)
	pennons.mount(expanse,"24_嵌玉扇心",art.mats.mantle,0,795)
	bands.mount(expanse,"24_金线漏眼",art.mats.gilt,0,805)
	fall.mount(expanse,"24_扇底悬泉",art.mats.pour,0,706)

func _bridge() -> void:
	var road:Dictionary=land.roads[land.link_id("lift","lee")]
	var ropes:=Surf.new()
	var timber:=Surf.new()
	var start:Vector3=road.p[0]
	var stop:Vector3=road.p[-1]
	var axis:=Geo.side(road.d[0])
	for s in [-1,1]:
		var delta:Vector3=axis*s*3.87
		for j in 13:
			var p:=start.lerp(stop,j/12.)+delta
			art.item(art.interactive,"girdle",p,Basis.IDENTITY,true,138.)
			if j<12:
				for y in [.62,1.05]:
					var q:=start.lerp(stop,(j+1)/12.)+delta
					_tube(ropes,PackedVector3Array([p+Vector3.UP*y,p.lerp(q,.5)+Vector3.UP*(y-.081),q+Vector3.UP*y]),.041,Color("#cb9956"),5)
		var arc:=PackedVector3Array()
		for j in 25:
			var t:=j/24.0
			var p:=start.lerp(stop,t)+delta
			var foot:=p+Vector3.UP*(-.75-5.2*pow(2*t-1,2))
			arc.append(foot)
			if j%2==0:
				_tube(timber,PackedVector3Array([foot,p-Vector3.UP*.26]),.14,Color("#7f482b"))
		_tube(timber,arc,.325,Color("#804427"),7)
	ropes.mount(art.interactive,"24_风桥缆绳",art.mats.wood,2,146)
	timber.mount(art.interactive,"24_桥下弧撑",art.mats.wood,2,246)

func _valleys() -> void:
	var river:=Surf.new()
	for road in land.roads:
		if road.compact: continue
		var sweep:=random.randf_range(0,TAU)
		for i in range(ceili(road.length/26.0)):
			var s:=i*26.0+4.0
			if A.GATES.has(road.b) and road.length-s<59: continue
			var q:=land.sample(road,s)
			for j in [-1.,1.]:
				var d:Vector3=q.s*j
				var c:=sin(.014*s+sweep+j*PI*.5)
				var width:=random.randf_range(7.,16.)
				var h:=random.randf_range(10.,30.)+26.*c
				var dist:float=q.w+width*2.21+9.0+22.0*(1.-c)
				var foot:Vector3=q.p+d*dist-Vector3.UP*random.randf_range(18.,29.)
				_cliff("crag",foot,Vector3(width,48.+h,random.randf_range(11,19)),atan2(-q.s.z,q.s.x))
				if i%2==0:
					var high:=Vector3(foot.x,-117.+3.*sin(s),foot.z)
					_add(all_far,"flowstone",high,Basis(Vector3.RIGHT,PI).scaled_local(Vector3(width*.74,random.randf_range(26.,64.),width*.73)))
				if h>12:
					var outcrop:Vector3=q.p+d*(q.w+random.randf_range(5.2,10.5))
					_cliff("crag",outcrop-Vector3.UP*4.,Vector3(3.3,random.randf_range(4.5,12.4),4.36),sweep)
		if road.style=="rill":
			for j in road.p.size()-1:
				var p:Vector3=road.p[j]-Vector3.UP*2.35
				var q:Vector3=road.p[j+1]-Vector3.UP*2.35
				var sa:=Geo.side(road.d[j]); var sb:=Geo.side(road.d[j+1])
				river.quad(p+sa*(road.w[j]+.24),q+sb*(road.w[j+1]+.24),q+sb*(road.w[j+1]+8.2),p+sa*(road.w[j]+8.2),Color.WHITE,true)
			if not river.v.is_empty():
				river.mount(expanse,"24_随坡支流_"+road.a,art.mats.river,0,675)
				river=Surf.new()

func _entry() -> void:
	# 低层洞口先见扇叶与穗，右侧突石压住视野，向左转才能看清落斗与烟。
	for v in [[-17,0,-6,1.02],[-9.1,0,-13.6,.86],[12,0,-9.3,1.14],[16,0,4.9,.74],
		[-14.8,0,10,.77],[7.6,0,13.7,.88],[6.5,0,-38,.78],[-6.55,0,-33,.65],
		[22.4,10,-81,.71],[-53.1,7,-132.8,.77],[-96,5,-55,.88],[-99.8,5,-108.1,.73]]:
		var p:=A.START+Vector3(v[0],v[1],v[2])
		_plant("crown" if v[3]>.78 else "bonsai",p,Vector3(.34,0,-1).normalized(),v[3])
	for row in [[-24,-9,-4,7,18,9],[24,-5,-5,7,15,8],[16,-8,-28,6,18,6],
		[-17,-15,-45,5,18,5],[35,-18,-48,11,47,7],[63,-15,-55,16,63,10],
		[-76,-28,-15,15,43,10],[-118,-15,-79,11,48,16],[-147,-18,-137,24,71,17],
		[-84,-16,-176,16,57,22],[47,-15,-168,14,56,17],[5,-29,45,11,41,8]]:
		_cliff("crag",A.START+Vector3(row[0],row[1],row[2]),Vector3(row[3],row[4],row[5]),random.randf_range(0,TAU))
	for patch in [[3.77,-11.2],[-6.3,-9.7],[8.1,-5.9],[-13.45,-4.0],[5.19,-16.4],[-8.1,-15.1],[-8.56,6.62],[13,5.33]]:
		var root:=A.START+Vector3(patch[0],0,patch[1])
		for i in 9:
			var p:=root+Vector3(cos(i*2.399),0,sin(i*2.399))*random.randf_range(.23,1.35)
			_plant(["sprout","reed","sprout","curl"][i%4],p,Vector3.FORWARD,random.randf_range(.58,1.01))
		_add(seasonal,"scree",root-Vector3.UP*.12,Basis(Vector3.UP,patch[0]).scaled_local(Vector3(.73,.9,.66)))
	art.flag(A.START+Vector3(4.67,0,-10.85),Vector3(.43,0,-1).normalized())
	art.flag(A.START+Vector3(-4.61,0,-16.1),Vector3(.31,0,-1).normalized())
	for v in [[-6.4,0,4.84],[-11.2,0,1.55],[-10.5,0,-1.1],[-12.4,0,2.5]]:
		var p:=A.START+Vector3(v[0],v[1],v[2])
		art.item(art.interactive,"beacon" if v[2]>1.56 else "pot",p,Basis(Vector3.UP,-.9),true,122)
	art.item(art.interactive,"basket",A.START+Vector3(3.58,0,-8.15),Basis(Vector3.UP,-.18),true,82)

func _vents() -> void:
	for w in land.winds:
		var rock:=Surf.new()
		var band:=Surf.new()
		var num:=maxi(4,ceili((w.t-w.f)/11))
		var locs:=[]
		for j in num+1:
			var f:=float(j)/num
			var q:=land.sample(w.road,lerpf(w.f,w.t,f))
			locs.append(q)
			if j%3==0 or j==num:
				var x:=1.0 if j%2==0 else -1.0
				art.flag(q.p+q.s*x*(q.w-.63),q.d)
			if j in [0,num] or j%2==0:
				for a in [-1.,1.]:
					var point:Vector3=q.p+q.s*a*(q.w-.43)
					# 风缝从岩层中剥开，三道青铜箍在白穗下并排指风。
					for n in 4:
						var o:Vector3=point+q.d*(n-1.5)*.26
						var l:Vector3=o-q.s*a*.37
						var r:Vector3=o+q.s*a*.34
						_tube(band,PackedVector3Array([l+Vector3.UP*.048,r+Vector3.UP*.048]),.041,Color("#dcb057"),5)
					rock.quad(point-q.d*.58-q.s*.42+Vector3.UP*.021,point+q.d*.58-q.s*.42+Vector3.UP*.021,
						point+q.d*.58+q.s*.42+Vector3.UP*.021,point-q.d*.58+q.s*.42+Vector3.UP*.021,Color("#203936"),true)
		rock.mount(art.interactive,"24_风缝_"+str(w.id),art.mats.rock,0,108)
		band.mount(art.interactive,"24_箍口_"+str(w.id),art.mats.gilt,0,115)
		var group:=art.branch(trail,"24_上扬孢絮_"+str(w.id))
		var motes:=[]
		for i in 24:
			var part:=art.item(group,"filament",locs[0].p,Basis.IDENTITY,false,106)
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			motes.append(part)
		drafts.append([group,motes,w])

func update_drafts(p:Vector3,t:float) -> void:
	for item in drafts:
		var w:Dictionary=item[2]
		var on:bool=w.box.grow(88).has_point(p)
		item[0].visible=on
		if not on: continue
		for i in item[1].size():
			var part:MeshInstance3D=item[1][i]
			if low and i%2==1:
				part.visible=false
				continue
			part.visible=true
			var u:=fposmod(t*(w.speed+.64*sin(i))/(w.t-w.f)+.61803399*i,1.0)
			var q:=land.sample(w.road,lerpf(w.f,w.t,u))
			var height:float=w.height*smoothstep(0,.28,u)*(1.0-smoothstep(.64,1,u))
			part.position=q.p+Vector3.UP*(.63+height*(.43+.27*sin(i))+sin(PI*u)*.65)+q.s*sin(i*2.4+t*.54)*(q.w-.68)
			part.basis=Basis(Quaternion(Vector3.UP,q.d)).scaled(Vector3.ONE*(.15+sin(PI*u)*1.04))

func _forest() -> void:
	for bank in land.banks:
		var p:Vector3=bank[1].lerp(bank[2],.52)
		var d:Vector3=bank[3]
		var id:String=bank[0]
		if id=="home": continue
		var n:=random.randf()
		if n<.21 and A.NODES[id][3]>15:
			_plant("crown",p-d*1.55,Vector3(.51,0,-1).normalized(),random.randf_range(.71,1.17))
		elif n<.83:
			_plant("reed" if id in ["mill","low","under"] else "sprout",p-d*.45,Vector3.FORWARD,random.randf_range(.62,1.26))
		if n>.29:
			_cliff("scree",p-Vector3.UP*.33,Vector3(.84,1.41,.86),random.randf()*TAU)
	for road in land.roads:
		if road.style=="span": continue
		var rill:bool=road.style=="rill"
		var last_tree:=[-20.,-28.]
		var spacing:=1.54 if road.compact else 4.04
		for j in range(ceili(road.length/spacing)):
			var at:=spacing*(j+.45)
			if at>road.length-1.5 or at<1.2: continue
			if A.GATES.has(road.b) and road.length-at<54.: continue
			var q:=land.sample(road,at)
			var d:Vector3=q.d
			for signum in [-1.,1.]:
				var s:Vector3=q.s*signum
				var k:=0 if signum<0 else 1
				var p:Vector3=q.p+s*(q.w-.56)
				var wet:bool=rill or sin(p.z*.009+p.x*.015)>.63
				var plant:="reed" if wet else ("curl" if sin(p.z*.032)<0 else "sprout")
				var coin:=random.randf()
				if coin<.7:
					_plant(plant,p-Vector3.UP*.036,d,random.randf_range(.65,1.37))
					if wet and not road.compact and coin<.24:
						_plant("leaf_cup",p-s*.42,d,1.47)
					if coin<.39:
						_plant("sprout" if wet else "curl",p-s*.41+d*.66,d,random.randf_range(.54,.96))
				if coin>.69 and at-last_tree[k]>10.8 and q.w>4.55 and not road.compact:
					var shade:="crown" if (wet and coin>.78) or coin>.93 else "bonsai"
					var scale:=random.randf_range(.65,1.21)
					_plant(shade,p-s*.27-Vector3.UP*.068,d,scale)
					last_tree[k]=at
				elif coin>.62:
					_cliff("scree",p+s*.64-Vector3.UP*.42,Vector3(1.15,1.57,1.28),random.randf()*PI)
			if not road.compact and j%23==7:
				var lamp_at:Vector3=q.p+q.s*(q.w-1.12)
				art.item(art.interactive,"beacon",lamp_at,Kit.facing(-q.s),true,140)
				distance_lights.append(lamp_at)
