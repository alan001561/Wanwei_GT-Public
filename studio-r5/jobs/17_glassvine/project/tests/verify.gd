extends SceneTree

const SCENE=preload("res://districts/glass_deep/17_glassvine/module.tscn")
const SAVE=preload("res://demo/17_save.gd")
const O:=Vector3(-4096,-228,-4096)
const EXPECT:={
	"D16_17":[Vector3(-6144,-264,-4640),Vector3.LEFT],
	"D17_18":[Vector3(-2048,-300,-3424),Vector3.RIGHT],
	"D17_22":[Vector3(-3680,-312,-2048),Vector3.BACK]
}
const PROFILE:=[[-6.,0.],[-6.,7.],[-4.,9.],[0.,10.],[4.,9.],[6.,7.],[6.,0.]]
var d
var space:PhysicsDirectSpaceState3D
var failed:Array=[]
var probes:Dictionary={}
var rays:=0
var max_ray:=0.
var strides:=0
var checks:=0
var unique:=0.
var all_length:=0.
var traced:Dictionary={}
var results:Dictionary={}
var count_mesh:=0
var start_time:=0
var main_sums:=0.
var old_floor:=0.
var physics_ticks:=0
var forward_end:Vector3

func _initialize() -> void:
	run.call_deferred()

func test(yes:bool,tag:String) -> bool:
	checks+=1
	if not yes:
		if failed.size()<75:printerr("未通过 ",tag)
		failed.append(tag)
	return yes

func vec(a:Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func hit(p:Vector3,reach:=.64) -> float:
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*reach,p-Vector3.UP*reach,1)
	query.hit_back_faces=true
	var result:=space.intersect_ray(query)
	rays+=1
	if result.is_empty():return INF
	return result.position.y

func match_ray(p:Vector3,tolerance:=.003) -> bool:
	var h:=hit(p)
	if not is_finite(h):return false
	max_ray=maxf(max_ray,absf(p.y-h))
	return absf(p.y-h)<tolerance

func compare_gate(id:String) -> String:
	var marker:Marker3D=d.get_node(id)
	var expected:Vector3=EXPECT[id][0]
	var normal:Vector3=EXPECT[id][1]
	for axis in 3:
		var mm:=absf(marker.position[axis]-expected[axis])*1000.
		if mm>.1:return "%s.%s 差 %.3f 毫米"%[id,"XYZ"[axis],mm]
	if (-marker.basis.z).distance_to(normal)>.00001:return id+" 朝向错误"
	var definition:Dictionary=d.layout.gates[id]
	if definition.material!="deep_slate_01":return id+" 材质标识"
	if vec(definition.position)!=expected or vec(definition.normal)!=normal:return id+" 元数据错位"
	for i in 7:
		if Vector2(definition.section[i][0],definition.section[i][1])!=Vector2(PROFILE[i][0],PROFILE[i][1]):return id+" 轮廓 %s"%i
	var offset:=Vector3.BACK if normal.x!=0 else Vector3.RIGHT
	var mesh:ArrayMesh=d.meshes.portal
	var portal:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for row in PROFILE:
		var boundary:=expected-O+offset*float(row[0])+Vector3.UP*float(row[1])
		if not portal.has(boundary):return "%s 未接到拱点 %s"%[id,boundary]
	var ground:ArrayMesh=d.meshes.ground
	var surface:Array=ground.surface_get_arrays(0)
	for depth in [0.,4.,8.,12.,16.]:
		for x in [-6.,-3.,0.,3.,6.]:
			var p:Vector3=expected+offset*x-normal*depth
			var h:float=d.floor_height(p)
			if not is_finite(h) or absf(h-expected.y)>.0001:return "%s %s 地坪异常，Y=%s"%[id,p,h]
			var index:int=surface[Mesh.ARRAY_VERTEX].find(p-O)
			if index<0:return "%s 缺地坪顶点 %s"%[id,p]
			if surface[Mesh.ARRAY_NORMAL][index].dot(Vector3.UP)<.99999 or surface[Mesh.ARRAY_TEX_UV2][index].x!=0.:return id+" 边口法线或材质不符"
	return ""

func address_and_ports() -> void:
	test(d.position==Vector3.ZERO,"模块根原点")
	test(d.get_node("Spawn").position==O,"出生冻结坐标")
	test(d.find_children("*","Camera3D",true,false).is_empty() and d.find_children("*","WorldEnvironment",true,false).is_empty(),"宿主独占相机和环境")
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		test(d.has_method(method),"九接口 "+method)
	var ids:Dictionary={}
	for e in d.anchors():
		test(not ids.has(e.id) and (e.id.begins_with("17_glassvine/") or EXPECT.has(e.id)) and e.position is Vector3 and e.has("kind"),"锚点 "+e.id)
		ids[e.id]=e
	var ret:Vector3=d.get_node("Return").position
	test(O.distance_to(ret)>=4. and O.distance_to(ret)<=12.,"返回半径")
	for a in 64:
		for r in [0.,1.,2.,3.,4.]:
			var p:Vector3=O+Vector3(cos(a*TAU/64),0,sin(a*TAU/64))*r
			test(not d.blocked(p) and d.floor_height(p)==O.y and match_ray(p),"出生地坪 "+str(p))
	for i in 15:
		for x in [-1.5,0.,1.5]:
			var p:=O+Vector3(x,0,i*.5)
			test(not d.blocked(p),"归途三米通道")
	for ix in range(40,56):
		for iz in range(40,56):
			var center:=Vector3(ix*256-16384+128,-228,iz*256-16384+128)
			test(d.walk.address(center-O)==Vector2i(ix,iz),"寻址 %d,%d"%[ix,iz])
	test(d.walk.address(Vector3(-.01,0,-.01))==Vector2i(47,47),"负坐标下取整")
	test(d.blocked(O+Vector3(2048,0,0)) and d.floor_height(O+Vector3(2048,0,0))==-INF,"东界半开")
	test(d.blocked(O+Vector3(0,0,-1400)) and d.floor_height(O+Vector3(0,0,-1400))==-INF,"无可达面")
	for id in EXPECT:
		var err:=compare_gate(id)
		test(err=="",id+" 冻结口 "+err)
		test(ids.has(id) and ids[id].position==EXPECT[id][0] and ids[id].kind=="gate","口登记 "+id)
		var wall:Vector3=EXPECT[id][0]-EXPECT[id][1]*10.
		test(d.blocked(wall) and not d.blocked(wall-EXPECT[id][1]),"缺省关闭 "+id)
		test(d.nearest(wall-EXPECT[id][1]).get("kind")=="endpoint","终点提示 "+id)
		var detected:Dictionary={}
		var cb:=func(stop_id:String):detected["id"]=stop_id
		d.trip_endpoint.connect(cb,CONNECT_ONE_SHOT)
		test(d.interact(wall-EXPECT[id][1]) and detected.get("id")==id,"返程指引触发 "+id)
		d.set_gate_open(id,true)
		await physics_frame
		test(not d.blocked(wall) and d.end_boards[id][1].disabled and not d.end_boards[id][2].visible,"宿主启用 "+id)
		for t in [15.,10.,6.,2.,.5]:
			var p:Vector3=EXPECT[id][0]-EXPECT[id][1]*t
			test(match_ray(p),"接应段物理 "+id+" "+str(t))
		d.set_gate_open(id,false)
		await physics_frame
		test(d.blocked(wall) and not d.end_boards[id][1].disabled,"再关闭 "+id)
	var bad=d.get_node("D16_17")
	var original:Vector3=bad.position
	bad.position.y+=.001
	var diagnostic:=compare_gate("D16_17")
	print("接缝故障注入 ",diagnostic)
	test(diagnostic.contains("D16_17.Y") and diagnostic.contains("毫米"),"毫米错位被发现")
	bad.position=original
	test(compare_gate("D16_17")=="","恢复真实接缝")
	results["fault_gate"]=diagnostic

func trace(points:Array,tag:String,include:=false,back:=false) -> bool:
	var list:=points.duplicate()
	if back:list.reverse()
	var pos:Vector3=list[0]
	pos.y=d.floor_height(pos)
	var part:=0.
	var did:=0
	if not is_finite(pos.y) or d.blocked(pos):return test(false,tag+" 起点无效 "+str(pos))
	for i in range(1,list.size()):
		var target:Vector3=list[i]
		var diff:=target-pos
		diff.y=0.
		var divisions:=maxi(1,ceili(diff.length()/.43))
		var start:=pos
		for n in range(1,divisions+1):
			var to:=start+diff*(float(n)/divisions)
			var step:=to-pos
			step.y=0.
			var p:Vector3=d.walk_to(pos,step)
			strides+=1
			did+=1
			if Vector2(p.x-to.x,p.z-to.z).length()>.005 or absf(p.y-pos.y)>.42:
				return test(false,"%s 段 %d 步 %d 从 %s 目标 %s 实到 %s 触及 %s"%[tag,i,n,pos,to,p,d.walk.last_hit])
			part+=p.distance_to(pos)
			pos=p
			if did%3==1 or n==divisions:
				if not match_ray(pos):return test(false,"%s 行走物理失配 %s 命中 %s"%[tag,pos,hit(pos)])
	all_length+=part
	if include and not back and not traced.has(tag):
		traced[tag]=part
		unique+=part
		if EXPECT.has(tag):main_sums+=part
	print("步行 ",tag,"　",("返" if back else "去")," %.2f 米　%d 步"%[part,did])
	test(true,tag)
	forward_end=pos
	return true

func travel() -> void:
	for key in ["D16_17","D17_18","D17_22","west_sill","east_sill","bridge","undercroft","left_root","right_root","loft_-1","loft_1"]:
		var list:Array=[]
		if EXPECT.has(key):list.append(O)
		for raw in d.layout.routes[key]:
			var p:=O+vec(raw)
			if EXPECT.has(key) and p.distance_to(EXPECT[key][0])<11.:continue
			list.append(p)
		if EXPECT.has(key):list.append(EXPECT[key][0]-EXPECT[key][1]*11.)
		var count:bool=EXPECT.has(key) or key in ["west_sill","east_sill"]
		var good:=trace(list,key,count)
		if good and EXPECT.has(key):
			test(forward_end.distance_to(EXPECT[key][0])<11.01,key+" 闭口接近")
			var wall:Vector3=d.walk_to(forward_end,EXPECT[key][1]*3.)
			test(wall.distance_to(EXPECT[key][0])>=10.47,key+" 不落空")
		if good:trace(list,key,false,true)
		await physics_frame
	test(main_sums>=6000.,"去重主路六公里")
	test(unique>=6000.,"主支路去重六公里")
	results["walk"]={"primary":main_sums,"routes":traced,"unique_m":unique,"all_m":all_length,"input_steps":strides}

func rooms_and_stories() -> void:
	test(d.layout.rooms.size()==6 and d.layout.stories.size()==12,"六房十二事")
	for room in d.layout.rooms:
		var center:=O+vec(room[1])
		var z:float=room[3]*.5
		var entrance:=center+Vector3.BACK*(z+1.7)
		var egress:=center+Vector3.FORWARD*(z+1.7)
		var offset:=Vector3(signf((center-O).x)*.89,0,0) if room[6] else Vector3.ZERO
		var route:=[entrance,entrance+offset,egress+offset,egress]
		if trace(route,"房门 "+room[0]):trace(route,"房门 "+room[0],false,true)
	for e in d.entries:
		var found:=false
		if e.kind=="endpoint":continue
		for i in 24:
			var p:Vector3=e.pos+O+Vector3(sin(TAU*i/24),0,cos(TAU*i/24))*1.92
			var y:float=d.floor_height(p)
			if not is_finite(y):continue
			p.y=y
			if not d.blocked(p) and d.nearest(p).get("id")==e.id:
				found=true
				if e.kind=="story":test(d.interact(p),"近读 "+e.title)
				break
		test(found,"交互可接近 "+e.id)
	test(d.brew.s.viewed.size()==12,"十二处已读")

func weight_test() -> void:
	var p:=O+Vector3(0,-.685,-20)
	var under:=O+Vector3(0,-13.5,-20)
	var unloaded:float=d.floor_height(p)
	d.set_focus(p)
	for n in 72:d.step_simulation(1./60.)
	await physics_frame
	var loaded:float=d.floor_height(p)
	test(loaded<unloaded-.105,"真实承重下沉")
	p.y=loaded
	test(match_ray(p),"静立压板后脚底随板下移")
	test(d.floor_height(under)==under.y and match_ray(under),"桥下不吸桥面")
	print("承重测试 空载 %.4f　受力 %.4f　下层 %.4f"%[unloaded,loaded,d.floor_height(under)])
	var max_gap:=0.
	for i in 72:
		var dir:float=1. if i<36 else -1.
		var old:Vector3=p
		p=d.walk_to(p,Vector3(.014*dir,0,.102*dir))
		d.set_focus(p)
		d.step_simulation(1./60.)
		p.y=d.floor_height(p)
		max_gap=maxf(max_gap,absf(p.y-old.y))
		if i%6==0:
			await physics_frame
			test(match_ray(p,.003),"转向板面 "+str(i))
	test(max_gap<.051 and absf(p.z-O.z+20.)<.01,"桥上掉头连续")
	results["bridge"]={"empty":unloaded,"loaded":loaded,"below":d.floor_height(under),"turn_max_gap":max_gap}
	d.set_focus(O+Vector3(0,0,235))
	d.step_simulation(.016)
	d.set_focus(O)
	await physics_frame

func saves() -> void:
	var storage=SAVE.new(true)
	test(storage.load_newest(d.assess).is_empty(),"隔离新档")
	d.brew.apply(d.brew.initial())
	var fruit:=O+Vector3(-1.2,-.41,-12)
	d.set_focus(fruit)
	test(d.interact(fruit,1) and d.brew.s.grade==1,"半熟首摘")
	test(not d.interact(fruit,1) and d.brew.s.batch==1,"重复摘取去重")
	var fresh:Dictionary=d.snapshot()
	test(storage.save_state(fresh,d.assess),"隔离双份首档 "+storage.info)
	var press:=O+Vector3(-16.25,0,-79.55)
	d.set_focus(press)
	test(d.interact(press,2),"进入木榨")
	for i in 32:d.step_simulation(.025)
	test(d.brew.s.stage=="pressing" and d.craft.presses[0].grapes.visible,"木榨中段")
	test(storage.save_state(d.snapshot(),d.assess),"压榨中离场")
	var saved:Dictionary=storage.load_newest(d.assess)
	d.restore(saved)
	test(d.committed and d.brew.s.stage=="pressing" and is_equal_approx(d.brew.s.elapsed,.8),"存退重载压盘")
	test(storage.corrupt_probe("age"),"删除测试字段")
	var recovered:Dictionary=storage.load_newest(d.assess)
	print("存档故障注入 ",storage.info)
	results["fault_save"]=storage.info
	test(storage.recovered and storage.info.contains("cellar.age") and not recovered.is_empty(),"字段定位及回退")
	d.restore(recovered)
	test(d.brew.s.grade==1 and d.brew.s.stage=="fruit","半熟果恢复")
	d.restore(saved)
	test(storage.save_state(d.snapshot(),d.assess),"修复下一份")
	for i in 127:d.step_simulation(1./60.)
	test(d.brew.s.stage=="juice" and d.craft.presses[0].juice.visible,"新汁入碗")
	var new_juice:Dictionary=d.snapshot()
	test(d.interact(press,3) and d.brew.s.stage=="fresh","取新鲜饮")
	var feast:=O+Vector3(-6.2,0,-2.058)
	test(d.interact(feast,4) and not d.interact(feast,4),"分杯去重")
	for i in 91:d.step_simulation(1./60.)
	test(d.brew.s.served==1 and d.craft.banners.visible and d.craft.cups[0].visible and not d.span.fruit[0].visible,"桥头变化")
	var after:Dictionary=d.snapshot()
	d.restore(new_juice)
	var vat:=O+Vector3(-21.83,0,-87.9)
	d.set_focus(vat)
	test(d.interact(vat,3),"坛口交互")
	for i in 39:d.step_simulation(.05)
	var halfway:Dictionary=d.snapshot()
	d.restore(halfway)
	test(d.brew.s.stage=="sealing" and d.craft.jars[0].lid.visible,"封坛中离开")
	for i in 20:d.step_simulation(.05)
	var young:Dictionary=d.snapshot()
	for i in 12:
		d.restore(young)
		d.step_simulation(-400.)
	test(d.brew.s.stage=="rest" and d.brew.s.age==young.cellar.age,"时钟倒退及重载没有催熟")
	test(not d.interact(vat,4),"未熟不可开")
	d.set_focus(O+Vector3(0,0,263))
	for i in 905:d.step_simulation(.05)
	test(d.brew.s.stage=="ready","本区离窖步行可陈酿")
	d.set_focus(vat)
	test(d.interact(vat,5) and d.brew.s.stage=="vinegar","开醋")
	d.season()
	test(d.interact(feast,7),"醋回桥头")
	for i in 34:d.step_simulation(.05)
	test(d.brew.s.served==1 and d.brew.s.cups[0]%2==1,"食醋配方保留")
	d.restore(after)
	test(d.craft.cups[0].visible and d.brew.s.served==1 and d.brew.s.cups[0]%2==0,"分杯重载")
	var fin:Dictionary={}
	d.local_finish.connect(func():fin["ok"]=true,CONNECT_ONE_SHOT)
	test(d.interact(d.get_node("Return").position) and fin.get("ok",false),"返回点可以结束")

func run() -> void:
	start_time=Time.get_ticks_msec()
	d=SCENE.instantiate()
	root.add_child(d)
	if not d.get("prepared"):
		printerr("模块准备失败")
		quit(1)
		return
	d.set_physics_process(false)
	await physics_frame
	await physics_frame
	space=d.get_world_3d().direct_space_state
	await address_and_ports()
	await travel()
	rooms_and_stories()
	results.walk.all_m=all_length
	results.walk.input_steps=strides
	await weight_test()
	saves()
	for value in [true,false,true,false]:
		d.set_low_detail(value)
		d.set_night(1. if value else 0.)
		test(not d.blocked(O) and d.floor_height(O)==O.y and d.span.fruit.size()==12 and d.low==value,"切档交互不变")
		d.step_simulation(1./60.)
		await physics_frame
	var version:String=Engine.get_version_info().string
	results.merge({"engine":version,"mode":"headless","assertions":checks,"failures":failed,"rays":rays,
		"max_ray_error_m":max_ray,"peak_static_bytes":OS.get_static_memory_peak_usage(),"ms":Time.get_ticks_msec()-start_time})
	print("本轮正式无窗口断言 ",checks,"　失败 ",failed.size(),"　物理射线 ",rays,"　最大偏差 %.6f 米"%max_ray)
	print("主路 %.2f　主支去重 %.2f　往返及短路 %.2f 米"%[main_sums,unique,all_length])
	print("进程静态内存峰值 ",OS.get_static_memory_peak_usage()," 字节　总耗时 ",results.ms," 毫秒")
	var report:=FileAccess.open("res://isolated_17/17_verify.json",FileAccess.WRITE)
	if report!=null:
		report.store_string(JSON.stringify(results,"\t",true,true)+"\n")
		report.close()
	else:failed.append("隔离报告无法写入")
	d.queue_free()
	await process_frame
	if failed.is_empty():print("17_VERIFY_OK")
	quit(0 if failed.is_empty() else 1)
