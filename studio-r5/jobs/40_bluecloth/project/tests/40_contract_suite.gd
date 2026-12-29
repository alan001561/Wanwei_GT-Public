extends RefCounted
## 接收端独立录入冻结值，地坪、绘制网格、碰撞体、业务和存档分别核查。
const Ward=preload("res://districts/glass_deep/40_bluecloth/module.tscn")
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Walker=preload("res://demo/40_walker.gd")
const Saves=preload("res://demo/40_save.gd")
const BASE:=Vector3(8192,-228,-12288)
const ENDS:={
	"D39_40":[Vector3(6144,-312,-11808),Vector3.LEFT,Vector3.BACK],
	"D40_45":[Vector3(7584,-264,-10240),Vector3.BACK,Vector3.RIGHT]
}
const ARC:=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
var tree:SceneTree
var ward
var player
var anchor:Node3D
var errors:=PackedStringArray()
var checked:=0
var geometry:=0
var surfaces:=0
var rays:=0
var by_id:={}

func _check(ok:bool,message:String) -> void:
	checked+=1
	if ok:return
	if errors.size()<32:
		print("契约失效 ",message)
		errors.append(message)
	elif errors.size()==32:errors.append("其余同类失效略")

func _ray(a:Vector3,b:Vector3,mask:int) -> Dictionary:
	rays+=1
	var query:=PhysicsRayQueryParameters3D.create(a,b,mask)
	query.hit_back_faces=true
	return ward.get_world_3d().direct_space_state.intersect_ray(query)

func _identity() -> void:
	_check(ward.transform==Transform3D.IDENTITY and ward.yard.position==BASE,"岛内根与精度锚")
	for name:String in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		_check(ward.has_method(name),"接口 "+name)
	for type:String in ["Camera3D","WorldEnvironment","CanvasLayer","DirectionalLight3D","CharacterBody3D"]:
		_check(ward.find_children("*",type,true,false).is_empty(),"移植模块误带 "+type)
	_check(not ward.is_processing_input() and not ward.is_processing_unhandled_input(),"模块拦截用户输入")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","独立演示渲染配置")
	for row:Dictionary in ward.anchors():
		_check(row.has("id") and row.has("position") and row.has("kind") and not by_id.has(row.id),"锚点字段或重复 "+str(row))
		_check(row.id.begins_with("40_bluecloth/") or ENDS.has(row.id),"ID 未分区 "+row.id)
		by_id[row.id]=row
	for id in ["Spawn","Return"]:
		var marker:Marker3D=ward.get_node(id)
		var p:=BASE if id=="Spawn" else Vector3(8192,-228,-12281)
		_check(marker.position==p and by_id["40_bluecloth/"+id.to_lower()].position==p,id+" 岛内坐标")
	for x in range(-16,17):
		for z in range(-16,29):
			if x*x+z*z>256 and (abs(x)>6 or z<0):continue
			var point:=BASE+Vector3(x*.25,0.,z*.25)
			_check(ward.floor_height(point)==BASE.y and not ward.blocked(point),"安全坪或三米线 "+str(point))
	_check(Paths.contains(Vector3(6144,-680,-14336)),"半开左界")
	var last:=Vector3(10239.99,-96.01,-10240.01)
	_check(Paths.contains(last) and Paths.address(last)==Vector2i(103,23),"最后寻址")
	_check(Paths.address(Vector3(6144,-680,-14336))==Vector2i(88,8),"首地址")
	_check(Paths.address(Vector3(6143.99,-680,-14336.01))==Vector2i(87,7),"负数向下取整")
	for p:Vector3 in [Vector3(6143.999,-312,-11808),Vector3(10240,-312,-11808),Vector3(7584,-264,-10240),Vector3(8192,-680.01,-12288),Vector3(8192,-96,-12288),Vector3(8192,-227,-14336.01),Vector3(NAN,0,0),Vector3(8192,INF,-12288)]:
		_check(not Paths.contains(p) and ward.floor_height(p)==-INF and ward.blocked(p),"半开外点 "+str(p))
	_check(ward.floor_height(BASE+Vector3(422,0,588))==-INF and ward.blocked(BASE+Vector3(422,0,588)),"岩中无面")
	var upper:=BASE+Vector3(0,0,-25)
	var lower:=upper-Vector3.UP*5.4
	for p:Vector3 in [upper,lower]:
		_check(not ward.blocked(p) and absf(ward.floor_height(p+Vector3.UP*.33)-p.y)<.0001,"分层地面 "+str(p))
		var hit:=_ray(p+Vector3.UP,p-Vector3.UP,1)
		_check(not hit.is_empty() and hit.position.distance_to(p)<.001 and hit.normal.y>.999,"分层真实碰撞 "+str(p))
	var soffit:=_ray(lower+Vector3.UP,upper+Vector3.UP,2)
	_check(not soffit.is_empty() and soffit.position.y-lower.y>4.98,"桥底净空")
	_check(ward.blocked(upper+Vector3.RIGHT*5.86) and not ward.blocked(lower+Vector3.RIGHT*5.86),"桥栏不可穿，桥下能行")
	_check(ward.blocked(BASE+Vector3(-6,0,-2)) and not ward.blocked(BASE+Vector3(-6,0,-5)),"隔墙与门洞")
	_check(ward.available(BASE+Vector3(-6,0,-2)).is_empty() and ward.available(Vector3(NAN,1.,1.)).is_empty(),"墙中或非法位置仍能互动")
	_check(not ward.floor_data.can_reach(Vector3(-5,0,-2),Vector3(-7,0,-2)) and ward.floor_data.can_reach(Vector3(-5,0,-5),Vector3(-7,0,-5)),"穿墙取物或合法递物")
	print("40 九接口，根 ",ward.position," 锚点 ",by_id.size(),"，安全坪半径 4 米和 3 米宽返回线按 0.25 米采样。上层 ",ward.floor_height(upper)," 下层 ",ward.floor_height(lower))

func _inspect_mesh(item:MeshInstance3D) -> void:
	var mesh:=item.mesh
	if mesh==null:
		_check(false,"空网格 "+item.name)
		return
	geometry+=1
	for i in mesh.get_surface_count():
		surfaces+=1
		var m:=item.get_active_material(i) as ShaderMaterial
		_check(m!=null and m.shader!=null and m.get_shader_parameter("channels")!=null,"缺少指派 "+str(item.get_path())+"/"+str(i))
	var box:=item.global_transform*mesh.get_aabb()
	# 封岩与两口末点作为闭合三角形可落在半开边本身。所有体积必须向内。
	_check(box.position.x>=6143.999 and box.end.x<=10240.001 and box.position.z>=-14336.001 and box.end.z<=-10239.999 and box.position.y>=-680.001 and box.end.y< -96.,"越界包围 "+item.name+" "+str(box))

func _art() -> void:
	for inst:MeshInstance3D in ward.find_children("*","MeshInstance3D",true,false):_inspect_mesh(inst)
	for inst:MultiMeshInstance3D in ward.find_children("*","MultiMeshInstance3D",true,false):
		for i in inst.multimesh.mesh.get_surface_count():
			var m:=inst.multimesh.mesh.surface_get_material(i) as ShaderMaterial
			_check(m!=null and m.get_shader_parameter("channels")!=null,"批绘材质 "+inst.name)
	_check(ward.works.ensure_assigned().is_empty(),"原件材质")
	var pool=ward.works
	var field_keys:={}
	for m:ShaderMaterial in pool.allocated:
		var field=m.get_shader_parameter("channels")
		for key:String in pool.textures:
			if pool.textures[key]==field:field_keys[key]=true
	_check(pool.count_by_key.size()==38 and field_keys.size()==14,"运行母件或材质场缺席")
	if OS.get_cmdline_user_args().has("--record40"):
		var f:=FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../proof/40_instances.json").simplify_path(),FileAccess.WRITE)
		_check(f!=null,"实例表生成")
		if f!=null:
			f.store_string(JSON.stringify({"原件":pool.count_by_key,"贴图":field_keys.keys(),"基础材质":pool.materials.keys(),"实例变体材质数量":pool.allocated.size()-pool.materials.size(),"灯盏":ward.town.hearts.size(),"伞帘":ward.town.fabrics.size(),"沿道地标":ward.basin.sight.size()}, "\t"))
			f.close()
	print("40 整场原件 ",pool.count_by_key.size(),"，挂载实例 ",pool.mounted.size(),"，实际引用材质场 ",field_keys.size(),"，基础材质 ",pool.materials.size(),"，实例变体 ",pool.allocated.size()-pool.materials.size())
	_check(ward.town.hearts.size()==20 and ward.town.fabrics.size()==8 and ward.town.bodies.size()==8,"市街组件")
	_check(ward.basin.sight.size()>=20 and ward.basin.wall_segments.size()>150,"沿路地物与封边")
	print("40 整场网格 ",geometry," 材质面 ",surfaces," 沿路地标 ",ward.basin.sight.size()," 岩段 ",ward.basin.wall_segments.size()," 分段所在地址 ",ward.basin.pages.size())

func _contact() -> void:
	var supports:=[]
	var mounted:=[]
	var feet:=0
	var furniture:=0
	var worst:=0.
	for entry:Dictionary in ward.works.mounted:
		var node:MeshInstance3D=entry.node
		var pose:Transform3D=ward.yard.global_transform.affine_inverse()*node.global_transform
		var box:AABB=node.mesh.get_aabb()
		if entry.key in ["stool","table"] or (entry.key=="jar" and absf(pose.origin.y)<.15):
			feet+=1
			var y:float=ward.floor_data.floor_at(pose.origin)
			var gap:=absf(pose.origin.y+box.position.y-y)
			_check(is_finite(y) and gap<.0015,"墙脚地面接触 "+node.name+" "+str(pose.origin))
			worst=maxf(worst,gap)
			if entry.key!="jar":supports.append([pose,box])
		elif entry.key in ["bowl","caddy","pot","basket","reel"] and (absf(pose.origin.y-.798)<.02 or absf(pose.origin.y-.429)<.02):
			mounted.append([pose.origin,box.position.y,node.name])
	for q:Array in mounted:
		var seated:=false
		for info:Array in supports:
			var local:Vector3=info[0].affine_inverse()*q[0]
			var box:AABB=info[1]
			if local.x<box.position.x or local.x>box.end.x or local.z<box.position.z or local.z>box.end.z:continue
			var gap:=absf(local.y+float(q[1])-box.end.y)
			if gap<.0015:
				seated=true
				worst=maxf(worst,gap)
				break
		_check(seated,"器物承托 "+str(q))
		if seated:furniture+=1
	for item:Dictionary in ward.town.hearts:
		var hook:Marker3D=item.fixture.get_node("40_吊钩")
		var err:float=hook.global_position.distance_to(item.base+BASE)
		_check(err<.0015,"灯钩脱节 "+item.fixture.name)
		worst=maxf(worst,err)
	# 八个铺务台和三案，九件故物凳和两张茶凳，四只接雨瓮和一只故物瓮。
	_check(feet==11+11+5 and furniture==mounted.size() and furniture>=31,"承托样本不足")
	print("40 ",("轻量" if ward.low_detail else "完整")," 着地桌凳与瓮 ",feet," 坐落案凳的器物 ",furniture," 灯钩 20，竖直接触或挂点误差峰 %.6f 米"%worst)

func _vertices(node:Node3D,physics:bool) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	if physics:
		var shape:ConcavePolygonShape3D=node.get_child(0).shape
		pts=shape.get_faces()
	else:
		var mesh:ArrayMesh=node.mesh
		for i in mesh.get_surface_count():pts.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return node.global_transform*pts

func _quays() -> void:
	# 从实际拴绳立柱底盘中心向下查承托。每座只须落在上层，不可借用低五米的沟底。
	var canal:MeshInstance3D=ward.town.root.get_node("40_暗沟与三桥")
	var posts:=PackedVector3Array()
	for i in canal.mesh.get_surface_count():
		if canal.mesh.surface_get_name(i)=="ridge":
			posts=canal.global_transform*canal.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
	var held:=0
	var clear:=0
	var failed:=PackedStringArray()
	for a:float in [-21.,6.]:
		for z:float in [-28.12,-21.88]:
			for i in 7:
				var p:=BASE+Vector3(a+i*2.5,0,z)
				_check(posts.has(p),"实物岸柱底盘 "+str(p))
				var support:=_ray(p+Vector3.UP*.3,p-Vector3.UP*.26,1)
				var stands:bool=ward.floor_height(p)==BASE.y and not support.is_empty() and support.position.distance_to(p)<.0001
				if stands:held+=1
				else:failed.append(str(p-BASE))
				_check(stands,"岸柱悬空 "+str(p))
				_check(ward.blocked(p),"岸绳穿行 "+str(p))
				var lower:=BASE+Vector3(a+i*2.5,-5.4,-25.)
				if not ward.blocked(lower) and _ray(lower+Vector3.UP*.08,lower+Vector3.UP*3.2,3).is_empty():
					clear+=1
					continue
				_check(false,"岸基封住了下层 "+str(lower))
	_check(held==28 and clear==28,"岸基或桥下净空")
	print("40 青石岸台 立柱承托 ",held,"/28，桥下净空 ",clear,"/28，未承托 ",failed)

func _ends() -> void:
	var data=ward.floor_data
	_check(data.validate_ports().is_empty(),"接缝原始表")
	var sealed:=0
	var count:=0
	for normal:Vector3 in [Vector3.LEFT,Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD]:
		var axis:=Vector3.BACK if absf(normal.x)>.5 else Vector3.RIGHT
		for tick in range(-2032,2048,32):
			for y:float in [-678.,-227.,-98.]:
				var p:=BASE+normal*2048.+axis*float(tick)
				p.y=y
				var hit:=_ray(p-normal*.41,p+normal*.41,2)
				count+=1
				if not hit.is_empty() and hit.position.distance_to(p)<.002:sealed+=1
	_check(sealed==count,"外围封岩截面 "+str([sealed,count]))
	print("40 四向封岩，三层边界射线 ",sealed,"/",count)
	for id:String in ENDS:
		var marker:Marker3D=ward.get_node(id)
		var center:Vector3=ENDS[id][0]
		var normal:Vector3=ENDS[id][1]
		var tangent:Vector3=ENDS[id][2]
		var guard:CollisionShape3D=data.gate_shapes[id]
		var station:=center-normal*11.5
		var barrier:=center-normal*10.
		_check(marker.position==center and (-marker.basis.z).distance_to(normal)<.00001,id+" 中心朝向")
		_check(by_id[id].position==center and by_id[id].kind=="gate" and by_id[id].normal==normal and not by_id[id].open,id+" 登记")
		_check(not data.opened[id] and not guard.disabled and guard.global_position==barrier+Vector3.UP*3.5,id+" 默认闭口")
		for d:float in [16.3,21.7,27.,32.,39.]:
			var inner:=center-normal*d+tangent*.11
			var rock:=_ray(inner+Vector3.UP*1.95,inner+Vector3.UP*43.,2)
			_check(not rock.is_empty() and rock.position.y-inner.y>7.,id+" 洞内过渡断顶 "+str(d))
		_check(ward.blocked(barrier) and not ward.blocked(station) and ward.available(station).size()==1,id+" 末端位置")
		var from:=station+Vector3.UP
		var to:=center-normal*.1+Vector3.UP
		var hit:=_ray(from,to,2)
		_check(not hit.is_empty() and hit.collider==guard.get_parent(),id+" 止行实体")
		var floor_mesh:MeshInstance3D=data.root.get_node("40_"+id+"_平段")
		var surf:=_vertices(floor_mesh,false)
		var deck:=_vertices(data.root.get_node("40_面_"+id+"_平段"),true)
		var ceiling:=_vertices(data.root.get_node("40_"+id+"_封岩"),false)
		var arch:=_vertices(data.root.get_node("40_"+id+"_拱"),true)
		_check(floor_mesh.mesh.surface_get_name(0)=="deep_slate_01" and floor_mesh.get_active_material(0).resource_name=="40_deep_slate_01",id+" 实际材质")
		# ArrayMesh 法线通道的八面体量化有微小读回误差。剖面原值仍逐点精确比对。
		var worst:=0.
		for n:Vector3 in floor_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:worst=maxf(worst,n.distance_to(Vector3.UP))
		print("40 ",id," 网格单位法线与正上方最大向量差 %.9f"%worst)
		_check(worst<.00005,id+" 网格法线")
		for depth:float in [0.,8.,16.]:
			var c:=center-normal*depth
			for shift:float in [-6.,-3.,0.,3.,6.]:
				var p:=c+shift*tangent
				_check(surf.has(p) and deck.has(p),id+" 实际地坪 "+str(p))
			for segment in ARC:
				var p:Vector3=c+tangent*segment[0]+Vector3.UP*segment[1]
				_check(ceiling.has(p) and arch.has(p),id+" 实际拱顶 "+str(p))
		ward.set_gate_open(id,true)
		await tree.physics_frame
		await tree.physics_frame
		_check(data.opened[id] and guard.disabled and not ward.blocked(barrier) and ward.available(station).is_empty(),id+" 宿主激活清理事件")
		_check(not ward.basin.portal_covers[id].visible and _ray(from,to,2).is_empty(),id+" 清理远幕和止行实体")
		for shift:float in [-6.25,-5.75,-3.,.0,3.,5.75,6.25]:
			for h:float in [-2.,.3,6.85,10.21]:
				var port:=center+tangent*shift+Vector3.UP*h
				var stone:=_ray(port-normal*.32,port+normal*.32,2)
				var opening:=absf(shift)<6. and h>0. and h<7.
				_check(stone.is_empty()==opening,id+" 封边剖面 "+str([shift,h]))
		for part in ward.town.seam_rope[id]:_check(not part.visible,id+" 撤止步装饰")
		for depth:float in [.012,1.,8.,10.,15.99]:
			for off:float in [-5.61,-3.,0.,3.,5.61]:
				var foot:=center-normal*depth+tangent*off
				_check(not ward.blocked(foot) and absf(ward.floor_height(foot)-center.y)<.0001,id+" 内侧平段 "+str(foot))
				var level:=_ray(foot+Vector3.UP*.85,foot-Vector3.UP*.1,1)
				var roof:=_ray(foot+Vector3.UP*.22,foot+Vector3.UP*11.,2)
				_check(not level.is_empty() and level.normal.y>.999 and absf(level.position.y-center.y)<.0001,id+" 平段物理 "+str(foot))
				_check(not roof.is_empty() and roof.position.y-center.y>=6.9999,id+" 拱下实测 "+str(foot))
		ward.set_gate_open(id,false)
		await tree.physics_frame
		await tree.physics_frame
		_check(not guard.disabled and ward.blocked(barrier) and not _ray(from,to,2).is_empty() and ward.available(station).size()==1,id+" 关口复原")
		print("40 ",id," 位置 ",center," 法向 ",normal," 平段 3×5，穹拱 3×7，实物开闭闭环，检查累计异常 ",errors.size())
	var point:Dictionary=data.profiles["D39_40"][0].floor[2]
	var initial:Vector3=point.p
	point.p=initial+Vector3.UP*.001
	var faults:PackedStringArray=data.validate_ports()
	_check(faults.size()==1 and faults[0].begins_with("D39_40/深度0/地坪[2]"),"未能定位毫米反例")
	point.p=initial
	var fixed:PackedStringArray=data.validate_ports()
	_check(fixed.is_empty(),"接缝恢复失败")
	print("40 接缝故障注入（仅内存剖面 Y 加 1 mm） ",faults," 恢复 ",fixed)

func _interrupted_save(slot:String) -> void:
	var first=Saves.new(true)
	first.directory=slot.path_join("interrupted40")
	var base:Dictionary=ward.snapshot()
	if not first.save(ward,player):
		_check(false,"中断保存前写档失败 "+first.last_error)
		return
	var original:String=first.directory.path_join(first.last_good)
	var left:String=first.directory.path_join("40_trip_0000000002.json.writing")
	var copy:String=first.directory.path_join("40_trip_副本.json")
	var digest:=FileAccess.get_sha256(original)
	var contents:="未完成，保留原文"
	for path in [left,copy]:
		var f:=FileAccess.open(path,FileAccess.WRITE)
		if f==null:
			_check(false,"未写成中断反例")
			return
		f.store_string(contents)
		f.close()
	var restart=Saves.new(true)
	restart.directory=first.directory
	_check(restart.files()==PackedStringArray([first.last_good]),"只接受十位正序号")
	var altered:=base.duplicate(true)
	altered.lamps[0]=not altered.lamps[0]
	ward.restore(altered)
	var saved:bool=restart.save(ward,player)
	var intact:=not digest.is_empty() and FileAccess.get_sha256(original)==digest
	var untouched:=FileAccess.file_exists(left) and FileAccess.get_file_as_string(left)==contents
	_check(saved and restart.last_good=="40_trip_0000000003.json" and restart.files().size()==2,"重启后跳过未提交序号")
	_check(intact and untouched and FileAccess.get_file_as_string(copy)==contents,"旧档、未落盘完成的临时档和同名前缀副本必须原样保留")
	print("40 隔离重启，存在同名前缀副本和未提交第二本。提交成功 ",saved," 新档 ",restart.last_good," 第一本原样 ",intact," 未提交第二本原样 ",untouched," 正式档 ",restart.files())
	ward.restore(base)
	_check(restart.resume(ward,player) and restart.history.is_empty() and ward.snapshot()==altered,"隔离重启后读到第三本")
	restart.revision=Saves.LAST_SEQUENCE
	_check(not restart.save(ward,player) and restart.last_error.contains("序号已用尽") and restart.files().size()==2,"编号上限不能回绕覆盖")
	ward.restore(base)

func _saves() -> void:
	var book=Saves.new(true)
	_check(not book.resume(ward,player) and book.last_error=="本组尚无归程记录","无档")
	var before:Dictionary=ward.snapshot()
	var sample:Dictionary=ward.snapshot()
	sample.lamps[0]=not sample.lamps[0]
	_check(ward.snapshot()==before,"快照深拷贝")
	ward.restore(sample)
	sample.lamps[0]=not sample.lamps[0]
	_check(ward.snapshot().lamps[0]!=sample.lamps[0],"恢复深拷贝")
	var good:Dictionary=ward.snapshot()
	_check(book.save(ward,player),"原子写和回读 "+book.last_error)
	var packet:Dictionary=book.pack(ward,player)
	packet.state.erase("lamps")
	var file:=FileAccess.open(book.directory+"/40_trip_0000000002.json",FileAccess.WRITE)
	if file==null:
		_check(false,"无法写入本轮反例")
		return
	file.store_string(JSON.stringify(packet))
	file.close()
	ward.restore(before)
	ward.restore(packet.state)
	_check(ward.last_error=="40_bluecloth/lamps 缺字段" and ward.snapshot()==before,"不完整快照应原样拒收")
	_check(book.resume(ward,player) and book.history.size()==1 and book.history[0].ends_with("40_bluecloth/lamps 缺字段") and book.last_good=="40_trip_0000000001.json","坏档回退")
	_check(ward.snapshot()==good and book.files().size()==2,"恢复到最近完整记录并保留旧档")
	print("40 测试目录内实写缺字段反例 ",book.history," 回读 ",book.last_good," 记录保留 ",book.files().size())
	_check(book.save(ward,player) and book.last_good=="40_trip_0000000003.json","回退恢复后版本继续递增")
	for defect in [["lamps",[]],["stage","六"],["owner",12],["night",INF],["gifts",1],["notes",[0]],["raining",0],["schema",-1],["干扰",true]]:
		var invalid:=good.duplicate(true)
		invalid[defect[0]]=defect[1]
		ward.restore(invalid)
		_check(not ward.last_error.is_empty() and ward.snapshot()==good,"非法状态污染 "+str(defect[0]))
	for defect in [["position",[8192,-233,-12288]],["view",4],["pitch",3.4],["yaw",-5.],["position",[6143,-312,-11808]],["owner",false],["state",2]]:
		var invalid:Dictionary=book.pack(ward,player)
		invalid[defect[0]]=defect[1]
		_check(not book.check(invalid,ward).is_empty(),"未拒绝 "+str(defect))
	_check(book.inspect("{",ward).is_empty() and book.last_error.contains("第 1 行"),"截断档")
	print("40 截断 JSON 首行 ",book.last_error)
	_check(book.inspect("{\n\"owner\":\n?",ward).is_empty() and book.last_error.contains("第 3 行"),"多行坏档")
	print("40 多行坏档 ",book.last_error)
	ward.restore(before)
	_interrupted_save(book.directory)

func run(host:SceneTree) -> bool:
	tree=host
	ward=Ward.instantiate()
	tree.root.add_child(ward)
	ward.set_process(false)
	anchor=Node3D.new()
	anchor.position=BASE
	tree.root.add_child(anchor)
	player=Walker.new()
	anchor.add_child(player)
	player.prepare(ward)
	await tree.physics_frame
	await tree.physics_frame
	_identity()
	_art()
	_quays()
	_contact()
	ward.set_low_detail(true)
	_contact()
	ward.set_low_detail(false)
	await _ends()
	_saves()
	print("40 契约检查 ",checked," 次，物理射线 ",rays," 次，缺陷 ",errors)
	anchor.queue_free()
	ward.queue_free()
	await tree.process_frame
	return errors.is_empty()
