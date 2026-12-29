extends RefCounted

const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Contact=preload("res://districts/glass_deep/28_oldoven/land/28_contact.gd")
const FIXED:={
	"D27_28":[Vector3(-2048,-324,4768),Vector3(-1,0,0)],
	"D28_29":[Vector3(2048,-276,4512),Vector3(1,0,0)],
	"D23_28":[Vector3(160,-276,2048),Vector3(0,0,-1)],
	"D28_33":[Vector3(160,-288,6144),Vector3(0,0,1)]
}
const PORT_SHAPE:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const METHODS:={"set_focus":1,"set_night":1,"set_low_detail":1,"floor_height":1,"blocked":1,"anchors":0,"set_gate_open":2,"snapshot":0,"restore":1}
var zone
var errors:=[]
var checks:=0
var steps:=0
var routes:={}
var edges:={}
var cells:={}
var projected:=0.
var gross:=0.
var max_dy:=0.
var position:=Routes.START
var peak:=0
var passed_ports:=0
var closed_loops:=0
var complete:=false

func _init(district) -> void:
	zone=district

func check(value:bool,label:String) -> bool:
	checks+=1
	if not value:
		if errors.size()<24:printerr("28 核查失败 · ",label)
		errors.append(label)
	return value

func contract() -> void:
	check(zone is Node3D and zone.transform==Transform3D.IDENTITY,"根坐标")
	check(zone.find_children("*","Camera3D",true,false).is_empty() and zone.find_children("*","WorldEnvironment",true,false).is_empty(),"演示层隔离")
	var methods:={}
	for m in zone.get_method_list():
		if METHODS.has(m.name):methods[m.name]=m.args.size()
	for method in METHODS:check(methods.get(method,-1)==METHODS[method],"接口形参 "+method)
	var anchor:={}
	for t in zone.anchors():
		check(t.has_all(["id","kind","position"]) and (FIXED.has(t.id) or t.id.begins_with("28_oldoven_")) and t.position.is_finite(),"登记 "+t.id)
		check(not anchor.has(t.id),"重名挂点 "+t.id)
		anchor[t.id]=t
	for key in ["Spawn","Return"]:
		var node=zone.get_node(key)
		var t=anchor["28_oldoven_"+key.to_lower()]
		check(node is Marker3D and node.position==t.position and t.kind==key.to_lower(),"标记 "+key)
	check(zone.get_node("Spawn").position==Vector3(0,-228,4096),"出生点")
	var distance:float=zone.get_node("Return").position.distance_to(Routes.START)
	check(distance>=4. and distance<=12. and Routes.BACK==zone.get_node("Return").position,"返回点")
	for id in FIXED:
		var marker=zone.get_node(id)
		check(marker is Marker3D and marker.position==FIXED[id][0] and (-marker.basis.z).distance_to(FIXED[id][1])<=.0001,"边口标记 "+id)
		check(anchor[id].position==FIXED[id][0] and anchor[id].normal==FIXED[id][1] and not anchor[id].open and anchor[id].kind=="gate","边口登记 "+id)
		check(zone.blocked(Routes.guide(id)) and zone.ends.has(id),"初始关闭 "+id)
	zone.set_gate_open("28_unused",true)
	check(zone.gates.size()==4,"外部无效编号")
	var addresses:={}
	for ix in range(56,72):
		for iz in range(72,88):
			var p:=Vector3(ix*256-16384,-680,iz*256-16384)
			var q:=p+Vector3(255.997,583.997,255.997)
			check(Contact.inside(p) and Contact.inside(q) and Contact.address(p)==Vector2i(ix,iz) and Contact.address(q)==Vector2i(ix,iz),"半开地址 "+str(p))
			addresses[Contact.address(p)]=true
	check(addresses.size()==256 and Contact.address(Vector3(-.001,-228,4096))==Vector2i(63,80),"寻址范围及负坐标")
	for p in [Vector3(-2048.002,-324,4768),Vector3(2048,-276,4512),Vector3(160,-276,2047.99),Vector3(160,-288,6144),Vector3(0,-680.01,4096),Vector3(0,-96,4096),Vector3.INF]:
		check(not Contact.inside(p) and zone.floor_height(p)==-INF and zone.blocked(p),"范围外 "+str(p))
	for p in [Routes.local(-1972,-1840),Routes.local(1873,1780),Routes.START+Vector3.UP*22,Routes.START-Vector3.UP*2]:
		check(zone.floor_height(p)==-INF and zone.blocked(p),"无可达面 "+str(p))
	for a in 144:
		for j in range(1,17):
			var p:=Routes.START+Vector3.RIGHT.rotated(Vector3.UP,TAU*a/144.)*(j*.25)
			check(absf(zone.floor_height(p)+228.)<.001 and not zone.blocked(p),"出生安全坪 "+str(p))
	for i in 17:
		for j in 31:
			var p:=Routes.START.lerp(Routes.BACK,i/16.)+Vector3.RIGHT*(j*.1-1.5)
			check(not zone.blocked(p),"归门净线 "+str(p))
	var orig:Dictionary=zone.snapshot()
	var live:int=0
	for lite in [true,false,true,false]:
		zone.set_low_detail(lite)
		zone.set_night(2. if lite else -.28)
		check(zone.low_detail==lite and zone.darkness==(1. if lite else 0.) and zone.village.trim.visible!=lite,"昼夜和档位")
		check(zone.bank.material.get_shader_parameter("simple")==lite and not zone.blocked(Routes.START),"轻量着色和落脚")
		var visible:=0
		for piece in zone.land.sectors:
			if piece.node.visible:visible+=1
		if lite:live=visible
		else:check(visible>live,"细景档恢复视距")
	check(zone.snapshot()==orig,"反复切档不丢失业务状态")
	print("28 接口 %d，挂点 %d，地址 %d，半径 4 米采样 2304 点，归门净宽 3 米采样 527 点"%[methods.size(),anchor.size(),addresses.size()])

func _ray(a:Vector3,b:Vector3) -> Dictionary:
	var params:=PhysicsRayQueryParameters3D.create(a,b)
	params.hit_back_faces=true
	return zone.get_world_3d().direct_space_state.intersect_ray(params)

func _settle(tree:SceneTree) -> void:
	await tree.physics_frame
	await tree.physics_frame

func _close(id:String) -> void:
	zone.set_gate_open(id,false)
	zone.set_gate_open(id,false)
	check(zone.blocked(Routes.guide(id)) and zone.ends.has(id) and zone.sites.has("28_oldoven_trip_"+id),"重封 "+id)

func sections(tree:SceneTree) -> void:
	for id in FIXED:
		var center:Vector3=FIXED[id][0]
		var n:Vector3=FIXED[id][1]
		var axis:=Vector3.BACK if absf(n.x)>0. else Vector3.RIGHT
		var ring:Dictionary=zone.map.border[id]
		check(zone.map.audit_boundary(id,ring).is_empty(),"冻结截面 "+id)
		check(ring.material=="deep_slate_01" and ring.normal==Vector3.UP,"材质和法线 "+id)
		for i in 7:
			var offset:Vector2=PORT_SHAPE[i]
			check(ring.profile[i].distance_to(center+axis*offset.x+Vector3.UP*offset.y)<.0002,"拱点 "+id+"["+str(i)+"]")
		if id=="D27_28":
			var bad:=ring.duplicate(true)
			bad.floor[2].y+=.001
			var report:Array=zone.map.audit_boundary(id,bad)
			print("28 注错接缝 +1.000 毫米 · ",report)
			check(report.size()==1 and report[0].begins_with(id+".floor[2]"),"毫米定位")
			bad.floor[2]=ring.floor[2]
			check(zone.map.audit_boundary(id,bad).is_empty() and zone.map.audit_boundary(id,ring).is_empty(),"毫米恢复")
		var guide:Vector3=center-n*10.
		zone.set_focus(guide-n*3.)
		await _settle(tree)
		var cut:=_ray(guide-n*1.8+Vector3.UP*.77,guide+n*1.8+Vector3.UP*.77)
		check(not cut.is_empty() and absf((cut.position-guide).dot(n))<.17,"绳栏实碰撞 "+id)
		zone.set_gate_open(id,true)
		zone.set_gate_open(id,true)
		await _settle(tree)
		check(not zone.sites.has("28_oldoven_trip_"+id) and not zone.ends.has(id) and not zone.blocked(guide),"宿主解封 "+id)
		var errors_before:=errors.size()
		for depth in [.008,1.,5.,9.,10.,12.,15.,16.]:
			for off in [-6.,-3.,0.,3.,6.]:
				var p:Vector3=center+axis*off-n*depth
				check(absf(zone.floor_height(p)-center.y)<.00021 and zone.contact.material_at(p)=="deep_slate_01","地坪剖面 "+str(p))
				var inner:Vector3=center+axis*clampf(off,-5.988,5.988)-n*depth
				var down:=_ray(inner+Vector3.UP*.753,inner-Vector3.UP*.3)
				check(not down.is_empty() and absf(down.position.y-center.y)<.0006 and down.normal.y>.99996,"物理地坪 "+str(inner))
				var up:=_ray(inner+Vector3.UP*.497,inner+Vector3.UP*12.)
				check(not up.is_empty() and up.position.y>=center.y+6.999,"七米净空 "+str(inner))
		for off in [-5.5,-3.,0.,3.,5.5]:
			var p:Vector3=center+axis*off-n*16.
			var q:Vector3=zone.walk(p,n*15.46,false)
			check(q.distance_to(center+axis*off-n*.54)<.037 and absf(q.y-center.y)<.00021,"接应全长 "+id+" "+str(off))
		_close(id)
		await _settle(tree)
		print("28 截面 ",id," 轴 ",axis," 中心 ",center,"，地坪与净高各 40 条物理射线，开闭复位，段内错误 ",errors.size()-errors_before)
	zone.set_focus(Routes.START)
	await _settle(tree)
	var base:=Routes.local(62.,0.)
	var over:=base+Vector3.UP*7.22
	for p in [base,over]:
		var hit:=_ray(p+Vector3.UP*.66,p-Vector3.UP*.59)
		check(not hit.is_empty() and absf(hit.position.y-p.y)<.0005 and absf(zone.floor_height(p)-p.y)<.0002 and not zone.blocked(p),"谷桥分层 "+str(p))
	check(zone.floor_height(base+Vector3.UP*3.1)==-INF,"挑空中不吸到别层")
	check(zone.contact.obstacle(base+Vector3.UP*5.925)!="","桥腹碰撞")
	print("28 同一 XZ 的桥上桥下 · ",zone.floor_height(over)," / ",zone.floor_height(base),"，落脚差 ",snappedf(over.y-base.y,.001)," 米")

func _walk(path:Array,tag:String,bill:=true) -> bool:
	if not check(position.distance_to(path[0])<.05,tag+" 起点不连续 "+str(position)+" / "+str(path[0])):return false
	var start:=gross
	var net:=projected
	var t:=Time.get_ticks_usec()
	for i in range(1,path.size()):
		var a:Vector3=path[i-1]
		var b:Vector3=path[i]
		var length:=Vector2(b.x-a.x,b.z-a.z).length()
		if length<.0002:continue
		var count:=ceili(length/.17)
		var before:=gross
		for j in count:
			var d:Vector3=(b-position)/(count-j)
			d.y=0.
			var next:Vector3=zone.walk(position,d,false)
			var drift:=Vector2(next.x-position.x-d.x,next.z-position.z-d.z).length()
			if drift>.002 or not next.is_finite() or absf(next.y-position.y)>Contact.STEP+.001:
				return check(false,"%s 段 %d 步 %d 受阻于 %s 目标 %s 接触 %s 高度 %s"%[tag,i,j,position,b,zone.contact.obstacle(position+d),zone.floor_height(position+d)])
			gross+=next.distance_to(position)
			max_dy=maxf(max_dy,absf(next.y-position.y))
			position=next
			steps+=1
			if steps%12==0:
				zone.set_focus(position)
				if zone.blocked(position):return check(false,"行进中受困 "+tag+" "+str(position))
				cells[Contact.address(position)]=true
		if not check(Vector2(position.x-b.x,position.z-b.z).length()<.001,tag+" 未走到 "+str(b)):return false
		# 同一条折线的两个端点按毫米量化后无向登记。只计逐步抵达的边，取水平净长。
		var x:=Vector2i(roundi(a.x*1000.),roundi(a.z*1000.))
		var y:=Vector2i(roundi(b.x*1000.),roundi(b.z*1000.))
		var code:=Vector4i(x.x,x.y,y.x,y.y) if x<y else Vector4i(y.x,y.y,x.x,x.y)
		if bill and not edges.has(code):
			edges[code]=true
			projected+=minf(length,gross-before)
	zone.set_focus(position)
	peak=maxi(peak,OS.get_static_memory_usage())
	print("28 步测 %s　实走 %.3f 米　新计水平 %.3f 米　逻辑计算 %.2f 毫秒"%[tag,gross-start,projected-net,(Time.get_ticks_usec()-t)/1000.])
	return true

func walk_network() -> void:
	position=Routes.START
	for id in FIXED:
		var path:Array=zone.map.to_port(id)
		if not _walk(path,id+" 去"):return
		for code in Routes.LINKS[id]:routes[code]=true
		var out:Vector3=FIXED[id][1]
		var end:Vector3=zone.walk(position,out*4.,false)
		check(end.distance_to(FIXED[id][0])>=10.3 and end.distance_to(FIXED[id][0])<10.7,"终点绳栏 "+id)
		var item:Dictionary=zone.candidate(end,out)
		if not check(item.get("id","")=="28_oldoven_trip_"+id,"终点交互 "+id):return
		var event:Dictionary=zone.use(item.id,end)
		check(event.ok and event.event=="turn_back","返程提示 "+id)
		var back:Vector3=zone.walk(end,position-end,false)
		if not check(back.distance_to(position)<.009,"临界掉头 "+id):return
		position=back
		path.reverse()
		var old:=projected
		if not _walk(path,id+" 回"):return
		check(projected==old and position.distance_to(Routes.START)<.001,"返程重复里程 "+id)
		passed_ports+=1
	for i in Routes.CHAINS.size():
		var route:Array=Routes.CHAINS[i].duplicate()
		if i>=4:route=["N0"]+route+["-N0"]
		var path:Array=zone.map.trace(route,true)
		path.append(Routes.START)
		if not _walk(path,"环 %d "%(i+1)+str(route)):return
		for name in route:routes[name.trim_prefix("-")]=true
		check(position.distance_to(Routes.START)<.001,"环线未闭合")
		closed_loops+=1
	check(routes.size()==17 and projected>=6000. and passed_ports==4 and closed_loops==6,"四口及长短线覆盖")
	print("28 路网统计 · 去重水平 %.3f 米，含往返 %.3f 米，%d 条折线边，%d 段，%d 口，%d 环，%d 步，经过 %d 地址，最大步高 %.4f 米"%[projected,gross,edges.size(),routes.size(),passed_ports,closed_loops,steps,cells.size(),max_dy])
	var bridge:Array=zone.land.bridge_line.duplicate()
	var lead:=[Routes.START,Routes.local(43,0),Routes.local(43,-59),Routes.local(62,-59),bridge[0]]
	if not _walk(lead,"引桥进",false):return
	if not _walk(bridge,"桥面北往南",false):return
	bridge.reverse()
	if not _walk(bridge,"桥面南往北",false):return
	lead.reverse()
	lead.insert(4,Routes.local(76,0))
	if not _walk(lead,"桥下穿行并归坪",false):return
	complete=true
