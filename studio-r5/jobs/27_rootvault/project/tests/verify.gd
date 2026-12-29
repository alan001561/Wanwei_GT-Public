extends SceneTree
## 不依赖导入缓存或邻区。故障只注入到测试副本和独立测试槽。
const ZONE := preload("res://districts/glass_deep/27_rootvault/module.tscn")
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Slot := preload("res://demo/27_slot.gd")
const Garden := preload("res://districts/glass_deep/27_rootvault/logic/27_garden.gd")
const PROFILE := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
const GATES := {
	"D26_27":[Vector3(-6144,-288,3552),Vector3.LEFT,"W"],
	"D27_28":[Vector3(-2048,-324,4768),Vector3.RIGHT,"E"],
	"D22_27":[Vector3(-3680,-324,2048),Vector3.FORWARD,"N"],
	"D27_32":[Vector3(-3680,-252,6144),Vector3.BACK,"S"]}
var zone
var garden
var checks := 0
var errors := 0
var groups := []
var last := 0
var sequence := 0
var first_node := 0
var pair_yields:=[]

func _initialize() -> void:
	run.call_deferred()

func ok(value: bool,what: String) -> void:
	checks+=1
	if not value:
		errors+=1
		if errors<=50:print("失败　",what)

func group(label: String) -> void:
	print("〔%s〕累计检查 %d，本段失败 %d"%[label,checks,errors-last])
	groups.append([label,checks,errors-last])
	last=errors

func at(kind: String,index: int=0) -> Dictionary:
	return zone.lookup["27_rootvault.%s.%02d"%[kind,index]]

func access(site: Dictionary) -> Vector3:
	return G.ORIGIN+G.vec(site.access)

func act(kind: String,index: int,action: String,ticket: String="") -> Dictionary:
	var site:=at(kind,index)
	sequence+=1
	return zone.interact_27(site.id,action,access(site),ticket if ticket else "verify-%d"%sequence)

func enter() -> void:
	zone=ZONE.instantiate()
	root.add_child(zone)
	zone.suspended=true
	garden=zone.garden

func base_contract() -> void:
	for fn in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		ok(zone.has_method(fn),"缺接口 "+fn)
	ok(zone is Node3D and zone.transform==Transform3D.IDENTITY,"模块根")
	ok(zone.find_children("*","Camera3D").is_empty() and zone.find_children("*","WorldEnvironment").is_empty(),"演示层未泄入模块")
	ok(zone.get_node("Spawn") is Marker3D and zone.get_node("Spawn").position==G.ORIGIN,"出生点")
	var gap:=G.ORIGIN.distance_to(zone.get_node("Return").position)
	ok(gap>=4. and gap<=12. and zone.get_node("Return") is Marker3D,"归程间距")
	for i in 64:
		for r in [0.,2.,3.98,4.]:
			var p:=G.ORIGIN+Vector3.FORWARD.rotated(Vector3.UP,i*TAU/64)*float(r)
			ok(not zone.blocked(p) and absf(zone.floor_height(p)+228.)<.001,"安全坪 "+str(p))
	for i in 17:
		for x in [-1.5,0.,1.5]:ok(not zone.blocked(G.ORIGIN+Vector3(x,0,i*.5)),"归程线")
	var seen:={}
	for a in zone.anchors():
		ok(not seen.has(a.id) and a.position is Vector3 and a.has("kind") and (GATES.has(a.id) or a.id.begins_with("27_rootvault.")),"锚点 "+a.id)
		seen[a.id]=a
	for id in GATES:ok(seen.has(id) and seen[id].position==GATES[id][0] and seen[id].kind=="gate","通口登记 "+id)
	ok(G.address(Vector3(-6144,-680,2048))==Vector2i(40,72),"最小地址")
	ok(G.address(Vector3(-2048.01,-96.01,6143.99))==Vector2i(55,87),"最大地址")
	ok(G.address(Vector3(-4096.01,-228,4095.99))==Vector2i(47,79),"负向取整")
	for p in [Vector3(-2048,-324,4768),Vector3(-3680,-252,6144),Vector3(-4096,-96,4096),Vector3(-3077,-234,3081),Vector3.ZERO,Vector3.INF]:
		ok(zone.floor_height(p)==-INF and zone.blocked(p),"无路与半开边界 "+str(p))
	ok(zone.geometry.rooms.size()>=6 and zone.geometry.stories.size()==12 and zone.geometry.paths.size()>=3,"功能空间与回路")
	group("坐标契约与安全坪")

func inspect_edge(id: String,sample: PackedVector3Array) -> PackedStringArray:
	var findings:=PackedStringArray()
	var axis:=Vector3.BACK if GATES[id][2] in ["W","E"] else Vector3.RIGHT
	for row in 4:
		for i in 7:
			var expected: Vector3=axis*PROFILE[i][0]+Vector3.UP*PROFILE[i][1]-GATES[id][1]*[0,5,10,16][row]
			var diff:=expected.distance_to(sample[row*7+i])
			if diff>.00031:findings.append("%s 剖面[%d] 顶点[%d] 偏差 %.3f 毫米"%[id,row,i,diff*1000.])
	return findings

func gate_contract() -> void:
	var geom: Array=zone.art.asset("walkable").surface_get_arrays(0)
	var positions: PackedVector3Array=geom[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=geom[Mesh.ARRAY_NORMAL]
	var lane_points:=0
	for id in GATES:
		var c: Vector3=GATES[id][0]
		var outward: Vector3=GATES[id][1]
		var side: String=GATES[id][2]
		var marker: Marker3D=zone.get_node(NodePath(id))
		ok(marker.position==c and (-marker.basis.z).distance_to(outward)<.00001,id+" 标记朝向")
		var axis:=Vector3.BACK if side in ["W","E"] else Vector3.RIGHT
		zone.set_focus(c-outward*12.)
		var mesh: ArrayMesh=zone.art.asset("arch_"+side)
		var pts: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		ok(inspect_edge(id,pts).is_empty(),id+" 拱形")
		ok(zone.art.materials.slate.resource_name=="deep_slate_01" and zone.art.materials.path.resource_name=="deep_slate_01",id+" 片岩")
		for depth in [0.,5.,10.,16.]:
			for x in [-6.,-3.,0.,3.,6.]:
				var v:=c-G.ORIGIN-outward*float(depth)+axis*float(x)
				var k:=positions.find(v)
				var match_lane:=k>=0 and normals[k].dot(Vector3.UP)>.99999 and absf(geom[Mesh.ARRAY_TEX_UV2][k].x-14.)<.01
				ok(match_lane,"%s 实顶点 深度 %s 偏移 %s"%( [id,depth,x] ))
				if match_lane:lane_points+=1
		if id=="D26_27":
			var fault:=pts.duplicate()
			fault[3]+=Vector3.UP*.001
			var findings:=inspect_edge(id,fault)
			print("故障注入　",findings)
			ok(findings.size()==1 and "顶点[3]" in findings[0] and inspect_edge(id,pts).is_empty(),"毫米定位与无损回读")
		for depth in [.01,5.,10.,16.]:
			for x in [-6.,-3.,0.,3.,6.]:
				var p:=c-outward*float(depth)+axis*float(x)
				ok(absf(zone.floor_height(p)-c.y)<.0003,id+" 地面 "+str(p))
				if absf(x)<6.:
					var hit: Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*6.99,p-Vector3.UP*.1,1))
					ok(not hit.is_empty() and absf(hit.position.y-c.y)<.00033 and hit.normal.dot(Vector3.UP)>.9999,id+" 物理净高及法线")
		ok(zone.blocked(c-outward*9.95) and not zone.blocked(c-outward*10.3) and zone.art.gates[id][0].visible,id+" 本侧终点")
		zone.set_gate_open(id,true)
		await physics_frame
		ok(not zone.blocked(c-outward*.07) and not zone.art.gates[id][0].visible and zone.art.gates[id][1].disabled,id+" 开口")
		zone.set_gate_open(id,false)
		await physics_frame
		ok(zone.blocked(c-outward*2.) and not zone.art.gates[id][1].disabled,id+" 复闭")
		var line: PackedVector3Array=zone.land.gate_line(id)
		var p:=G.ORIGIN
		for way in 2:
			for target in line:
				while Vector2(p.x-target.x,p.z-target.z).length()>.002:
					var dir:=target-p
					dir.y=0.
					var moved: Vector3=zone.land.move(p,dir.limit_length(.91))
					if moved.distance_to(p)<.001:break
					p=moved
				ok(p.distance_to(target)<.03,id+" 连续实走")
				if p.distance_to(target)>.03:break
			line.reverse()
		ok(p.distance_to(G.ORIGIN)<.003,id+" 返回")
	zone.set_focus(G.ORIGIN)
	print("接缝地坪　",lane_points," / 80 个实顶点　含最外沿、5 米、10 米和 16 米")
	group("四向物理剖面、故障注入与连续往返")

func walk_line(p: Vector3,target: Vector3) -> Vector3:
	for n in 250:
		var v:=target-p
		v.y=0.
		if v.length()<.002:break
		var result: Vector3=zone.land.move(p,v.limit_length(.19))
		if result==p:break
		p=result
	return p

func space_contract() -> void:
	for site in zone.geometry.sites:
		var p:=access(site)
		ok(not zone.blocked(p),site.id+" 靠近")
		var closest: Dictionary=zone.site_at(p,(G.ORIGIN+G.vec(site.p)-p).normalized())
		ok(closest.get("id","")==site.id,site.id+" 焦点给了 "+closest.get("id","无"))
	for room in zone.geometry.rooms:
		var start:=G.vec(room.approach)+G.ORIGIN
		var pos:=start
		for station in [room.door,room.center,room.station,room.center,room.door,room.approach]:
			var target:=G.vec(station)+G.ORIGIN
			pos=walk_line(pos,target)
			ok(pos.distance_to(target)<.003,room.name+" 门内外 "+str(pos)+" 目标 "+str(target))
	var low:=G.ORIGIN+Vector3(0,0,-43.)
	var high:=low+Vector3.UP*8.8
	ok(absf(zone.floor_height(low)+228.)<.001 and absf(zone.floor_height(high)+219.2)<.001,"双层接口")
	for p in [low,high]:
		var hit: Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.61,p-Vector3.UP*.44,1))
		ok(not hit.is_empty() and hit.position.distance_to(p)<.001,"双层物理")
	var low_edges:=0
	for path in zone.geometry.paths:
		if path.a!="UW":continue
		for v in path.line:
			if v[1]>.82 and v[1]<2.14:
				var floor_point:=G.ORIGIN+Vector3(v[0],0.,v[2])
				var ramp:=G.ORIGIN+G.vec(v)
				ok(zone.blocked(floor_point) and zone.floor_height(floor_point)==-INF,"展坡下净高不足，禁止钻梁")
				ok(not zone.blocked(ramp) and absf(zone.floor_height(ramp)-ramp.y)<.001,"展坡上通行")
				low_edges+=1
	ok(low_edges>=6,"两侧低梁已抽查")
	ok(zone.blocked(G.ORIGIN+Vector3(3.41,0,-6.4)),"畦箱边界")
	var visible: int=zone.art.active_ids.size()
	var before: Dictionary=zone.snapshot()
	zone.set_night(1.4)
	zone.set_low_detail(true)
	ok(zone.night==1. and zone.art.active_ids.size()<visible and zone.art.materials.solid.get_shader_parameter("spare"),"低配裁下近件")
	zone.set_night(-.25)
	zone.set_low_detail(false)
	ok(zone.night==0. and zone.art.active_ids.size()==visible and zone.snapshot()==before,"切回高配不动存档")
	for mesh in zone.art.find_children("*","MeshInstance3D",true,false):
		ok(mesh.material_override is ShaderMaterial and mesh.mesh is ArrayMesh,"材质 "+mesh.name)
	group("工位、楼层、碰撞、材质与低高档")

func flora_contract() -> void:
	var unique:={}
	var heights:=[]
	for i in 12:
		var spec: Dictionary=zone.flowers[i]
		ok(not unique.has(spec.shape),"叶形 "+spec.name)
		unique[spec.shape]=true
		var last_h:=0.
		for stage in 5:
			var m: ArrayMesh=zone.art.asset("herb_%02d_%d"%[i,stage])
			var bb:=m.get_aabb()
			ok(absf(bb.position.y)<.00012 and bb.size.y>.08,"根颈 "+spec.name)
			var arr:=m.surface_get_arrays(0)
			ok(arr[Mesh.ARRAY_VERTEX].size()==spec.meshes[stage].v and arr[Mesh.ARRAY_TEX_UV].size()==spec.meshes[stage].v and arr[Mesh.ARRAY_NORMAL].size()==spec.meshes[stage].v,"叶面 "+spec.name)
			if stage<=2:
				ok(bb.size.y>last_h,"生长期高度 "+spec.name)
				last_h=bb.size.y
			if stage==2:heights.append(snappedf(bb.size.y,.0001))
		for pos in [at("stock",i),at("wild",i)]:
			zone.set_focus(access(pos))
			var plant: MeshInstance3D=zone.art.garden_nodes[pos.id]
			var anchor: float=zone.floor_height(G.ORIGIN+G.vec(pos.p))
			ok(absf(plant.global_position.y-anchor-pos.base)<.0001 and plant.visible,"贴面 "+pos.id)
	zone.set_focus(G.ORIGIN)
	print("成株米高　",heights)
	for i in 8:
		ok(act("stock",i,"pick").ok and act("plot",i,"plant").ok,"八畦种下 "+str(i))
		var node: MeshInstance3D=zone.art.garden_nodes[at("plot",i).id]
		ok(absf(node.position.y-.37)<.0001,"畦土根颈")
	garden.advance(45.)
	zone.refresh()
	for i in 8:ok(garden.state.plots[i].age==1. and garden.state.plots[i].cross,"交叉种植 "+str(i))
	group("十二种五形态、八畦、叶面与贴地")

func paired_plants() -> void:
	# 同段时间、同一土壤和初始水分，逐个替换邻畦。以实际采入背篓的叶数对照同种基线。
	var controls:=0
	var mixed:=0
	for a in 12:
		var row:=[]
		for b in 12:
			var f:=Garden.new(zone.flowers)
			var started:=bool(f.perform(at("stock",a),"pick").ok)
			f.advance(3.1)
			started=started and f.perform(at("stock",b),"pick").ok
			f.state.selected=a
			started=started and f.perform(at("plot",0),"plant").ok
			f.state.selected=b
			started=started and f.perform(at("plot",1),"plant").ok
			f.advance(41.)
			var p: Dictionary=f.state.plots[0]
			var q: Dictionary=f.state.plots[1]
			var lab:=f.label(a)+" / "+f.label(b)
			ok(started and p.herb==a and q.herb==b and p.age==1. and q.age==1.,"邻畦成熟 "+lab)
			ok(p.cross==(a!=b) and q.cross==(a!=b),"双向花粉 "+lab)
			var first:=f.estimate(p)
			var second:=f.estimate(q)
			var left:=bool(f.perform(at("plot",0),"reap").ok)
			var leaves:=f.sum_of("leaf")
			var right:=bool(f.perform(at("plot",1),"reap").ok)
			ok(left and right and leaves==first and f.sum_of("leaf")==first+second and not p.cross and not q.cross,"实际叶数与下一次生长 "+lab)
			row.append([leaves,f.sum_of("leaf")-leaves])
		pair_yields.append(row)
	for a in 12:
		for b in 12:
			if a==b:
				controls+=1
				continue
			mixed+=1
			ok(pair_yields[a][b][0]==pair_yields[a][a][0]+1 and pair_yields[a][b][1]==pair_yields[b][b][1]+1,"两畦与各自同种对照各多一枚 "+str([a,b]))
	print("第一、二畦同种对照 ",controls," 对，异种双向组合 ",mixed," 对，实际入篓数据见 pair_yields")
	group("十二味双畦对照与实际入篓")

func garden_contract() -> void:
	zone.restore(garden.initial())
	var first:=act("stock",0,"divide","分株一次")
	var repeated:=act("stock",0,"divide","分株一次")
	ok(first.ok and not repeated.ok and repeated.repeated and garden.total()==1,"重传不重发")
	ok(not act("stock",0,"pick").ok,"母株恢复期")
	ok(act("plot",0,"soil").ok and act("plot",0,"plant").ok,"配土分苗")
	ok(act("stock",1,"pick").ok and act("plot",1,"plant").ok,"异种相邻")
	ok(not act("plot",1,"plant").ok,"不覆种")
	garden.advance(6.)
	var saved: Dictionary=garden.state.plots[0].duplicate()
	ok(saved.age>.33 and act("plot",0,"lift").ok,"托根")
	ok(not act("plot",1,"plant").ok and garden.state.held.herb==0,"移栽冲突不丢根团")
	ok(act("plot",2,"plant").ok,"移入空畦")
	var p: Dictionary=garden.state.plots[2]
	ok(p.age==saved.age and p.soil==2 and garden.state.held.is_empty() and garden.state.plots[0].herb==-1,"保长势换基质")
	var old_time: float=garden.state.clock
	garden.tick_ms(100000)
	garden.tick_ms(90000)
	garden.tick_ms(100000)
	garden.advance(-3.)
	ok(garden.state.clock==old_time and p.age==saved.age,"倒退与回放时钟")
	garden.tick_ms(100200)
	ok(absf(garden.state.clock-old_time-.2)<.00001,"恢复单调")
	var yields:=[]
	for shade in [0,2]:
		for wet in [.08,.75]:
			var trial: Dictionary=garden.empty_bed(0)
			trial.herb=1
			trial.moist=wet
			trial.shade=shade
			trial.soil=2
			yields.append(garden.estimate(trial))
	print("同一种雪齿苏，明干／明湿／荫干／荫湿　",yields)
	ok(yields[0]<yields[2] and yields[2]<yields[3] and yields[1]<yields[3],"光水共同作用")
	ok(act("plot",2,"shade").ok and act("plot",2,"water").ok,"调帘引泉")
	ok(act("mist",0,"use").ok and act("soil",0,"mix").ok,"温室与配土坊")
	zone.set_focus(GATES.D22_27[0]+Vector3.BACK*12.)
	garden.advance(35.)
	zone.refresh()
	ok(p.age==1. and not zone.art.garden_nodes[at("plot",2).id].visible,"异块生长与卸下")
	zone.set_focus(G.ORIGIN)
	zone.refresh()
	ok(zone.art.garden_nodes[at("plot",2).id].mesh==zone.art.asset("herb_00_2"),"归来可见成熟株")
	for i in 18:
		garden.advance(4.)
		ok(act("stock",i%12,"pick").ok,"实际填满背篓")
	var copy:=p.duplicate(true)
	ok(garden.total()==18 and not act("plot",2,"reap").ok and copy==p and garden.sum_of("harvests")==0,"满包整株保留")
	ok(act("store",0,"put").ok and garden.total()==0 and garden.total(garden.state.chest)==18,"寄存")
	var harvest:=act("plot",2,"reap","第一收")
	ok(harvest.ok and not act("plot",2,"reap","第一收").ok and garden.sum_of("harvests")==1,"重复采收")
	for i in 2:
		garden.advance(45.)
		ok(act("plot",2,"reap").ok,"留根复采")
	ok(p.dry and garden.sum_of("harvests")==3 and act("plot",2,"reap").ok and garden.state.plots[2].herb==-1,"三收干叶回填")
	ok(act("brew",1,"use").ok and garden.sum_of("tea")==1,"带茶")
	ok(act("share",1,"use").ok and garden.sum_of("shared")==1 and zone.art.shared_lamp.visible,"留茶点灯")
	ok(act("store",0,"fetch").ok and garden.total()<=18,"取回不过量")
	for i in 12:ok(act("story",i,"look").ok,"手札 "+str(i))
	ok(garden.sum_of("stories")==12,"十二则手札")
	group("移栽冲突、时钟、跨块、满包、复采与回席")

func save_contract() -> void:
	var slot:=Slot.new(str(Time.get_ticks_usec())+"_"+str(int(Time.get_unix_time_from_system())))
	ok(not slot.load_to(zone).exists,"缺档开局")
	ok(act("return",0,"finish").ok,"归程记账")
	var before: Dictionary=zone.snapshot()
	var result:=slot.store(zone,zone.get_node("Return").position,.4,.72,true,false)
	ok(result,"首槽写入")
	var old=zone
	root.remove_child(old)
	old.free()
	enter()
	var loaded:=slot.load_to(zone)
	ok(loaded.exists and loaded.p==G.ORIGIN+Vector3.BACK*8. and not slot.repaired,"卸下场景后重进")
	ok(zone.snapshot()==before and zone.art.shared_lamp.visible,"手札与席灯完整恢复")
	ok(not act("plot",2,"reap","第一收").ok,"重进后票号仍有效")
	var bad:=slot.read_latest()
	bad.garden.plots[3].erase("moist")
	var file:=FileAccess.open(slot.path(1),FileAccess.WRITE)
	file.store_string(slot.envelope(bad,2))
	file.close()
	var recovered:=slot.load_to(zone)
	print("故障注入　",slot.report)
	ok(recovered.exists and slot.repaired and "plots[3].moist" in str(slot.report),"缺字段定位")
	ok(is_equal_approx(garden.state.plots[3].moist,garden.empty_bed(3).moist) and garden.sum_of("shared")==1,"缺水分字段就地恢复")
	file=FileAccess.open(slot.path(1),FileAccess.WRITE)
	file.store_string("{\"serial\":3,")
	file.close()
	var backup:=slot.load_to(zone)
	print("故障注入　",slot.report)
	ok(backup.exists and slot.valid_slot==0 and slot.repaired and zone.snapshot()==before,"半写回退")
	ok(slot.store(zone,G.ORIGIN,.1,0.,false,false) and slot.valid_slot==1,"重写损坏槽")
	var foreign:=before.duplicate(true)
	foreign.owner="无归属"
	zone.restore(foreign)
	ok(zone.snapshot()==before,"拒读异区存档")
	group("独立双槽、重进、缺字段与截断恢复")

func replay_contract() -> void:
	zone.restore(garden.initial())
	var place:=at("stock",0)
	var fresh: Dictionary=zone.snapshot()
	ok(not zone.interact_27(place.id,"pick",G.ORIGIN,"远取").ok and zone.snapshot()==fresh,"远距离拒绝采种")
	ok(not zone.interact_27(place.id,"pick",G.ORIGIN+G.vec(place.p),"站在母株里").ok and zone.snapshot()==fresh,"碰撞内拒绝采种")
	ok(not act("mist",0,"错放","不应分水").ok and zone.snapshot()==fresh,"无效操作不改变田水")
	ok(act("stock",0,"pick","旧票").ok,"早期取种")
	ok(act("plot",0,"plant","@27_visit/1").ok,"早期播种")
	for k in 245:
		var a: Dictionary=garden.perform(at("plot",k%8),"border","散票-%03d"%(244-k))
		var b: Dictionary=garden.perform(at("plot",k%8),"soil","@27_visit/"+str(k+2))
		ok(a.ok and b.ok,"乱序宿主票与独立序号 %d"%k)
	garden.advance(31.)
	var before: Dictionary=zone.snapshot()
	var slot:=Slot.new("replay_"+str(Time.get_ticks_usec())+"_"+str(int(Time.get_unix_time_from_system())))
	ok(slot.store(zone,G.ORIGIN,0.,0.,false,false),"跨 490 次操作写档")
	zone.restore(garden.initial())
	ok(slot.load_to(zone).exists and zone.snapshot()==before,"跨 490 次操作回读")
	ok(act("stock",0,"pick","旧票").repeated and zone.snapshot()==before,"超过 96 条的旧取种不重发")
	ok(act("plot",0,"reap","@27_visit/1").repeated and zone.snapshot()==before,"早期本地票不重复采收")
	ok(act("plot",0,"reap","@27_visit/247").ok and garden.sum_of("harvests")==1,"新序号仍可采收")
	var copy: Dictionary=zone.snapshot()
	copy.plots[0].moist=NAN
	copy.plots[1].herb=9999
	copy.plots[2]="坏畦"
	copy.bag.seeds[3]=30
	copy.bag.tea="坏茶"
	copy.stories[5]=-1
	copy.held={"herb":-3}
	zone.restore(copy)
	ok(garden.warnings.size()>=6 and is_finite(garden.state.plots[0].moist) and garden.state.plots[1].herb==-1 and garden.state.held.is_empty(),"异常类型与非数恢复")
	ok(garden.total()<=garden.CAP and garden.total(garden.state.chest)>0,"异常溢出寄存")
	ok(garden.state.plots[0].cycles==1 and garden.sum_of("harvests")==1,"其余进度保留")
	var clone: Dictionary=zone.snapshot()
	clone.plots[0].herb=11
	ok(garden.state.plots[0].herb==0,"快照深拷贝")
	print("迟到重传　245 个倒序宿主票，245 个独立序号，写档再读后旧票不结算")
	group("迟到重传、非法操作、异常字段与独立快照")

func host_mount() -> void:
	# 模拟宿主放置。模块本身、对外方法、坐标记录和新档保持岛内坐标。
	var host:=Node3D.new()
	root.add_child(host)
	var delta:=Vector3(28672,-.15,8192)
	host.position=delta
	var local_anchors: Array=zone.anchors()
	var before: Dictionary=zone.snapshot()
	zone.reparent(host,false)
	await physics_frame
	await physics_frame
	ok(zone.transform==Transform3D.IDENTITY and zone.anchors()==local_anchors,"宿主挂载不改岛内锚点")
	ok(zone.get_node("Spawn").global_position.distance_to(G.ORIGIN+delta)<.001,"宿主只加一次偏移")
	for p in [G.ORIGIN,G.ORIGIN+Vector3(0,0,-43),G.ORIGIN+Vector3(0,8.8,-43)]:
		zone.set_focus(p)
		var q: Vector3=p+delta
		var ray:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*.38,q-Vector3.UP*.41,1)
		var hit: Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(ray)
		ok(not hit.is_empty() and q.distance_to(hit.position)<.002 and absf(zone.floor_height(p)-p.y)<.001,"宿主射线与岛内层高")
		ok(zone.blocked(q) and zone.floor_height(q)==-INF,"拒绝误传世界坐标")
	zone.set_gate_open("非邻口",true)
	ok(true not in zone.land.enabled.values() and zone.snapshot()==before,"未知口无效，挂载不改档")
	zone.reparent(root,false)
	host.queue_free()
	group("宿主父节点偏移演练")

func run() -> void:
	var started:=Time.get_ticks_msec()
	print("盘根药圃　GT-D1.0　",Engine.get_version_info().string)
	enter()
	await physics_frame
	await physics_frame
	base_contract()
	await gate_contract()
	space_contract()
	flora_contract()
	paired_plants()
	garden_contract()
	save_contract()
	replay_contract()
	await host_mount()
	await process_frame
	await physics_frame
	var elapsed:=Time.get_ticks_msec()-started
	print("27 汇总　",checks," 项　失败 ",errors,"　无窗口耗时 ",elapsed," 毫秒")
	var folder:=ProjectSettings.globalize_path("res://.27_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var out:=FileAccess.open(folder.path_join("27_verify.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":errors,"groups":groups,"godot":Engine.get_version_info().string,
		"elapsed_ms":elapsed,"pair_axes":["plot_00_herb","plot_01_herb","harvested_leaf_count_per_bed"],"pair_yields":pair_yields},"\t"))
	out.close()
	zone.queue_free()
	await process_frame
	quit(0 if errors==0 else 1)
