extends SceneTree
## 冻结值独立于生成器。对着实际网格、材质、三角碰撞与柱廊净空逐项核对。
const Scene=preload("res://districts/glass_deep/24_fanwood/module.tscn")
const Zone=preload("res://districts/glass_deep/24_fanwood/24_module.gd")
const A=Zone.A
const GATES:={
	"D23_24":[Vector3(2048,-264,416),Vector3.LEFT,Vector3.BACK],
	"D24_25":[Vector3(6144,-300,160),Vector3.RIGHT,Vector3.BACK],
	"D19_24":[Vector3(3808,-300,-2048),Vector3.FORWARD,Vector3.RIGHT],
	"D24_29":[Vector3(3808,-312,2048),Vector3.BACK,Vector3.RIGHT]
}
const HOOP:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const HOME:=Vector3(4096,-228,0)
const KEYS:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
var z:Zone
var checks:=0
var errors:=0
var start:=0
var edge_mesh:Dictionary={}
var arch_mesh:Dictionary={}
var solid:Dictionary={}
var wall:Dictionary={}
var slabs:Dictionary={}
var sample_count:=0
var packed_up:=Vector3.octahedron_decode(Vector2(32767./65535.,1.))

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if start and Time.get_ticks_msec()-start>45000:
		printerr("失败  接缝验收超时")
		quit(3)
	return false

func _check(ok:bool,msg:String) -> bool:
	checks+=1
	if ok: return true
	errors+=1
	if errors<=15: printerr("失败  ",msg)
	return false

func _ray(a:Vector3,b:Vector3,mask:int) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(a,b,mask)
	q.hit_back_faces=true
	return root.world_3d.direct_space_state.intersect_ray(q)

func _space() -> void:
	_check(z.transform==Transform3D.IDENTITY and z.get_node("Spawn") is Marker3D and z.get_node("Spawn").position==HOME,"入口或模块变换偏移")
	var back:Marker3D=z.get_node("Return")
	_check(back.position==HOME+Vector3.BACK*8. and back.position.distance_to(HOME)>=4. and back.position.distance_to(HOME)<=12.,"归程点")
	for method:String in KEYS: _check(z.has_method(method),method+" 接口")
	for type:String in ["Camera3D","WorldEnvironment","DirectionalLight3D","CharacterBody3D"]:
		_check(z.find_children("*",type,true,false).is_empty(),"可拆场景不能自带 "+type)
	var ids:Dictionary={}
	for record:Dictionary in z.anchors():
		_check((record.id.begins_with("24_fanwood/") or GATES.has(record.id)) and not ids.has(record.id) and record.position.is_finite() and record.kind!="","锚点重复、非法或缺位置 "+record.id)
		ids[record.id]=record
	for id:String in GATES:
		var marker:=z.get_node(id) as Marker3D
		var outside:Vector3=GATES[id][1]
		_check(marker.position==GATES[id][0] and (-marker.basis.z).dot(outside)>.99999,"冻结坐标或朝向 "+id)
		_check(ids[id].position==marker.position and ids[id].normal==outside and ids[id].material=="deep_slate_01" and not ids[id].open,id+" 登记值")
		_check(ids["24_fanwood/end/"+id].position==marker.position-outside*10.,id+" 止步点")
	_check(A.owns(Vector3(2048,-680,-2048)) and A.owns(Vector3(6143.99,-96.1,2047.99)),"半开区间内侧")
	for p:Vector3 in [Vector3(2047.9,-220,0),Vector3(6144,-220,0),Vector3(4096,-680.1,0),Vector3(4096,-96,0),Vector3(3000,-220,-2048.1),Vector3(3000,-220,2048),Vector3.INF,Vector3(5000,-640,-1888)]:
		_check(not is_finite(z.floor_height(p)) and z.floor_height(p)==-INF and z.blocked(p),"不可达面应返回负无穷 "+str(p))
	var tiles:Dictionary={}
	for ix in range(72,88):
		for iz in range(56,72):
			var origin:=Vector3(ix*256-16384,-240,iz*256-16384)
			var key:=Vector2i(ix,iz)
			_check(A.owns(origin) and A.address(origin)==key and A.address(origin+Vector3(255.9,0,255.9))==key,"地址端点 "+str(key))
			tiles[key]=true
	_check(tiles.size()==256 and A.address(Vector3(4096,-228,-.01)).y==63,"负数向下取整及地址数")
	var samples:=0
	for x in range(-16,17):
		for j in range(-16,33):
			if x*x+j*j>256 and (abs(x)>6 or j<0): continue
			var p:=HOME+Vector3(x*.25,0,j*.25)
			var hit:=_ray(p+Vector3.UP*.5,p-Vector3.UP*.5,1)
			_check(not z.blocked(p) and absf(z.floor_height(p)-p.y)<.001 and not hit.is_empty() and absf(hit.position.y-p.y)<.001,"入口净空 "+str(p))
			samples+=1
	print("冻结  九接口 ",KEYS,"  岛内根无平移  业务锚点 ",ids.size(),"  地址 ",tiles.size(),"  索引 [72,56,87,71]  四米圆与三米线采样 ",samples)

func _collect() -> void:
	for id:String in GATES:
		edge_mesh[id]={}
		arch_mesh[id]={}
		solid[id]={}
		wall[id]={}
	var deck:=z.get_node("24_分层足下")
	for obj:MeshInstance3D in deck.find_children("*","MeshInstance3D",true,false):
		if obj.name not in ["deep_slate_01","24_throat"]: continue
		var arrays:=obj.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var material:=obj.get_active_material(0)
		for i in verts.size():
			var v:=obj.to_global(verts[i])
			if v.x>2048. and v.x<6144. and v.z> -2048. and v.z<2048.: continue
			var found:=false
			for id:String in GATES:
				var g:Array=GATES[id]
				var from:Vector3=v-g[0]
				if absf(from.dot(g[1]))>.0001: continue
				if from.length()>12.1: continue
				if obj.name=="deep_slate_01":
					# 4.8 将法线的八面体编码写成两只 uint16。几何法线从原三角面独立重建。
					var j:=i-i%3
					var raw:=(verts[j+2]-verts[j]).cross(verts[j+1]-verts[j])
					var rec:={"x":float(v.x),"y":float(v.y),"z":float(v.z),"normal":raw.normalized(),"material":material.resource_name}
					var off:=from.dot(g[2])
					edge_mesh[id][off]=rec
					_check(raw.x==0. and raw.y>0. and raw.z==0. and normals[i].distance_to(packed_up)<.0000002 and material.resource_name=="deep_slate_01","原面、编码法线或材质 "+id)
				else:
					arch_mesh[id][Vector2(from.dot(g[2]),from.y)]=true
				found=true
			_check(found,"可见网格出现额外边口 "+str(v))
	for collision:CollisionShape3D in deck.find_children("*","CollisionShape3D",true,false):
		var current:StaticBody3D=collision.get_parent()
		if not collision.shape is ConcavePolygonShape3D: continue
		var verts:PackedVector3Array=collision.shape.get_faces()
		for v:Vector3 in verts:
			var p:=collision.to_global(v)
			if p.x>2048. and p.x<6144. and p.z> -2048. and p.z<2048.: continue
			for id:String in GATES:
				var g:Array=GATES[id]
				var d:Vector3=p-g[0]
				if d.dot(g[1])!=0. or d.length()>12.1: continue
				if current.collision_layer==1: solid[id][p]=true
				elif current.collision_layer==2: wall[id][Vector2(d.dot(g[2]),d.y)]=true
	for id:String in GATES:
		_check(edge_mesh[id].size()==5 and solid[id].size()==5,id+" 实体与可见五个沿边点")
		_check(arch_mesh[id].size()==7 and wall[id].size()==7,id+" 拱端点数")
		for uv:Vector2 in HOOP:
			_check(arch_mesh[id].has(uv) and wall[id].has(uv),id+" 两套拱面 "+str(uv))
		var row:Array=[]
		for k in 5:
			var off:=float(k*3-6)
			var v:Vector3=GATES[id][0]+GATES[id][2]*off
			_check(solid[id].has(v) and z.land.seams[id][k]==v,id+" 碰撞面与沿边样点 "+str(k))
			if _check(edge_mesh[id].has(off),id+" 地坪自然偏移 "+str(off)): row.append(edge_mesh[id][off])
		slabs[id]=row
		print("实物缝  ",id,"  中心 ",GATES[id][0],"  自然正轴 ",GATES[id][2],"  地面与碰撞 ",edge_mesh[id].size(),"/",solid[id].size(),"  拱与碰撞 ",arch_mesh[id].size(),"/",wall[id].size(),"  deep_slate_01")

func _diagnose(copy:Dictionary) -> PackedStringArray:
	var bad:=PackedStringArray()
	for id:String in GATES:
		if copy[id].size()!=5:
			bad.append(id+" 样点数")
			continue
		for i in 5:
			var p:Dictionary=copy[id][i]
			var origin:Vector3=GATES[id][0]+GATES[id][2]*(3*i-6)
			for key:String in ["x","y","z"]:
				var mm:=1000.*(float(p[key])-float(origin[key]))
				if absf(mm)>.1: bad.append("%s 地坪[%d] %s 偏差 %+.6f 毫米"%[id,i,key.to_upper(),mm])
			if p.normal!=Vector3.UP or p.material!="deep_slate_01": bad.append(id+" 法线或材质 "+str([i,p.normal,p.material]))
	return bad

func _perturb() -> void:
	print("法线  原面正上  4.8 八面体编码回读 ",packed_up,"  长度差 %.9f"%packed_up.distance_to(Vector3.UP))
	var baseline:=_diagnose(slabs)
	if not _check(baseline.is_empty(),"原始接缝异常 "+str(baseline.slice(0,2))): return
	# 从实物顶点取出的双精度读数副本。注入量是一毫米，避免在 -300 米附近被 Vector3 量化。
	var copy:=slabs.duplicate(true)
	copy.D19_24[3].y+=.001
	var found:=_diagnose(copy)
	_check(found==PackedStringArray(["D19_24 地坪[3] Y 偏差 +1.000000 毫米"]),"未准确定位到北口第 4 个点 "+str(found))
	copy.D19_24[3]=slabs.D19_24[3].duplicate(true)
	_check(_diagnose(copy).is_empty() and _diagnose(slabs).is_empty(),"恢复后仍有错缝")
	print("错缝注入  可见顶点读数的独立副本  ",found,"  恢复后异常 ",_diagnose(copy).size(),"  实物异常 ",_diagnose(slabs).size())

func _receiving(id:String) -> void:
	var g:Array=GATES[id]
	z.set_gate_open(id,true)
	await physics_frame
	await physics_frame
	var first:=sample_count
	var worst:=0.
	for j in range(1,33):
		for i in range(-12,13):
			var p:Vector3=g[0]-g[1]*(j*.5)+g[2]*(i*.496)
			var hit:=_ray(p+Vector3.UP,p-Vector3.UP,1)
			if not _check(not hit.is_empty(),"接应段地面落空 "+str(p)): continue
			worst=maxf(worst,absf(hit.position.y-p.y))
			_check(absf(z.floor_height(p)-p.y)<.0002 and hit.normal.dot(Vector3.UP)>.9999,id+" 缓接段坡度")
			_check(_ray(p+Vector3.UP*.01,p+Vector3.UP*6.999,2|4).is_empty(),id+" 七米净高受阻 "+str(p))
			if abs(i)<=11: _check(not z.blocked(p),id+" 开口后身位仍阻塞 "+str(p))
			sample_count+=1
	_check(worst<.0001 and z.gate_state.values().count(true)==1,id+" 平缓接应段高度或开启范围异常")
	z.set_gate_open(id,false)
	await physics_frame
	await physics_frame
	_check(z.blocked(g[0]-g[1]*9.8) and not z.blocked(g[0]-g[1]*11.) and z.gate_state.values().count(true)==0,id+" 本侧重新关停")
	print("接应段  ",id,"  16 米纵深  12 米剖面  七米净高  实测竖线 ",sample_count-first,"  最大地坪偏差 %.6f 米  已重新闭合"%worst)

func _exercise() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	start=Time.get_ticks_msec()
	z=Scene.instantiate()
	root.add_child(z)
	await physics_frame
	await physics_frame
	_space()
	_collect()
	_perturb()
	for id:String in GATES: await _receiving(id)
	z.queue_free()
	await process_frame
	await process_frame
	print("接缝汇总  断言 ",checks,"  失败 ",errors,"  净高竖线 ",sample_count,"  不涉及跨区")
	if errors==0: print("24_fanwood 接缝通过")
	quit(0 if errors==0 else 1)
