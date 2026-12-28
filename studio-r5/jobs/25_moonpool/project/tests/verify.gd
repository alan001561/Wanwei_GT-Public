extends SceneTree

const SCENE=preload("res://districts/glass_deep/25_moonpool/module.tscn")
const A=preload("res://districts/glass_deep/25_moonpool/25_atlas.gd")
const F=preload("res://districts/glass_deep/25_moonpool/25_fishery.gd")
const Store=preload("res://demo/25_store.gd")
const Walker=preload("res://demo/25_walk.gd")
const EntryTest=preload("res://tests/25_entry.gd")
var d
var player
var errors:=PackedStringArray()
var checks:=0
var start_usec:=0
var probes:=0
var ray_error:=0.0
var arrivals:={}
var secured:=[]
var initial: Dictionary
var physics_world: PhysicsDirectSpaceState3D

func _initialize() -> void:
	if DisplayServer.get_name()!="headless":
		push_error("25_moonpool 只在无窗口模式运行隔离测试")
		quit(2)
		return
	start_usec=Time.get_ticks_usec()
	call_deferred("_exercise")

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		errors.append(label)
		if errors.size()<35: print("未通过  ",label)

func _exercise() -> void:
	print("25_moonpool  无窗口验收  ",Engine.get_version_info().string,"  ",DisplayServer.get_name())
	d=SCENE.instantiate()
	d.auto_advance=false
	root.add_child(d)
	player=Walker.new()
	root.add_child(player)
	player.setup(d,A.SPAWN)
	await physics_frame
	await physics_frame
	physics_world=d.get_world_3d().direct_space_state
	initial=d.snapshot()
	d.milestone.connect(func(v):secured.append(v))
	_structure()
	_seams()
	await physics_frame
	_walk()
	_fishing()
	_saves()
	_switches()
	print("投射采样 ",probes," 次  路心与真实碰撞最大高差 ",snappedf(ray_error,.00001)," 米")
	print("资源统计  节点 ",d.find_children("*","",true,false).size(),"  承重三角形 ",d.land.floors.size(),"  静态内存 ",OS.get_static_memory_usage()," 字节  进程峰值 ",OS.get_static_memory_peak_usage()," 字节")
	player.queue_free()
	d.queue_free()
	await process_frame
	await process_frame
	# 裸模块已卸载，再按项目配置单独加载入口，避免两份环境同时驻留。
	var entry=EntryTest.new()
	var entry_passed: bool=await entry.run(self,check)
	check(entry_passed,"项目配置的独立主场景与交互存退")
	print("结果  检查 ",checks," 项  失败 ",errors.size()," 项  总耗时 ",snappedf((Time.get_ticks_usec()-start_usec)/1000000.0,.001)," 秒")
	quit(0 if errors.is_empty() else 1)

func _structure() -> void:
	check(d.position==Vector3.ZERO,"模块必须位于岛内原点")
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(d.has_method(method),"接口 "+method)
	for type in ["Camera3D","WorldEnvironment"]:
		check(d.find_children("*",type,true,false).is_empty(),"模块禁止接管 "+type)
	check(d.get_node("Spawn").position==Vector3(8192,-228,0),"出生点")
	check(d.get_node("Return").position.distance_to(A.SPAWN)>=4 and d.get_node("Return").position.distance_to(A.SPAWN)<=12,"归点距离")
	for i in 64:
		for j in 5:
			var p:=A.SPAWN+Vector3(cos(TAU*i/64),0,sin(TAU*i/64))*j
			check(d.floor_height(p)==-228.0 and not d.blocked(p),"出生坪 "+str(p))
	var cells:={}
	for x in 16:
		for z in 16:
			cells[A.address(Vector3(6144+x*256,-228,-2048+z*256))]=true
	check(cells.size()==256 and cells.has(Vector2i(88,56)) and cells.has(Vector2i(103,71)),"地址边界")
	check(A.address(Vector3(8192,-200,-.25))==Vector2i(96,63),"负数取整")
	for pt in [Vector3(10240,-240,0),Vector3(8192,-240,2048),Vector3(6143,-240,0),Vector3(8192,-96,0),Vector3(8192,-681,0),Vector3(8192,-200,-102)]:
		check(d.blocked(pt) and d.floor_height(pt)==-INF,"空层和越界 "+str(pt))
	var ids:={}
	for a in d.anchors():
		check(not ids.has(a.id) and a.has("position") and a.has("kind"),"挂点缺字段或重名 "+a.id)
		check(a.id.begins_with(A.OWNER) or a.id in A.GATES,"挂点作用域 "+a.id)
		ids[a.id]=true
	for pos in [Vector3(8327,-222,38),Vector3(8327,-235,38)]:
		check(d.floor_height(pos)==pos.y and not d.blocked(pos),"桥上下 "+str(pos))
		_raycast(pos)
	var ceiling:=physics_world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(8327,-234,38),Vector3(8327,-221,38),2))
	check(not ceiling.is_empty() and absf(ceiling.position.y+222.94)<.02,"桥腹实体")
	print("分层  高桥与下径存在 13 米层差  地址 ",cells.size(),"  挂点 ",ids.size())

func _seam_error(g: String,observed: PackedVector3Array) -> String:
	var centers:={"D24_25":Vector3(6144,-300,160),"D20_25":Vector3(7648,-252,-2048),"D25_30":Vector3(7648,-264,2048)}
	var axis:=Vector3.BACK if g=="D24_25" else Vector3.RIGHT
	for i in 5:
		var expect: Vector3=centers[g]+axis*(i*3.-6.)
		if observed[i].distance_to(expect)>.0002:
			return "%s 地坪[%d] 偏差 %.6f 米"%[g,i,observed[i].distance_to(expect)]
	return ""

func _seams() -> void:
	var frozen:=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
	for g in A.GATES:
		var e: Array=A.GATES[g]
		var datum: Dictionary=d.land.measured[g]
		check(d.get_node(g) is Marker3D and d.get_node(g).position==e[0],"接缝坐标 "+g)
		check((-d.get_node(g).basis.z).distance_to(e[1])<.00001,"接缝朝向 "+g)
		check(_seam_error(g,datum.floor)=="","实际剖面 "+g)
		check(datum.surface=="deep_slate_01","岩板材质 "+g)
		for i in 7:
			var point: Vector3=e[0]+e[2]*frozen[i][0]+Vector3.UP*frozen[i][1]
			check(point==datum.shell[i],"拱顶点 "+g+str(i))
		check(d.blocked(e[0]-e[1]*9),"缺省关闭 "+g)
		d.set_gate_open(g,true)
		for s in [.025,4.,9.5,12.,16.]:
			for k in [-5.998,-3.,0.,3.,5.998]:
				var pt: Vector3=e[0]-e[1]*s+e[2]*k
				check(not d.blocked(pt) and absf(d.floor_height(pt)-pt.y)<.0002,"接应段 "+g+str(pt))
				_raycast(pt)
		d.set_gate_open(g,false)
		check(d.blocked(e[0]-e[1]*9),"再次关闭 "+g)
	var changed: PackedVector3Array=d.land.measured.D24_25.floor.duplicate()
	changed[2].y+=.001
	var msg:=_seam_error("D24_25",changed)
	check(msg.contains("D24_25 地坪[2]"),"毫米故障定位")
	changed[2].y=-300
	check(_seam_error("D24_25",changed)=="","毫米故障恢复")
	print("故障注入  ",msg,"  恢复后重测 ",_seam_error("D24_25",changed)=="")

func _raycast(p: Vector3) -> void:
	probes+=1
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.68,p-Vector3.UP*.69,1)
	var result:=physics_world.intersect_ray(ray)
	if result.is_empty():
		check(false,"无实体路面 "+str(p))
		return
	var miss:=absf(result.position.y-p.y)
	if miss>ray_error and miss>.01: print("记录路面残差 ",p," ",snappedf(miss,.00001))
	ray_error=maxf(ray_error,miss)
	check(miss<.055,"实体与查询高差 "+str(miss)+" "+str(p))
	if absf(p.z)>2032 or p.x<6160: check(result.normal.y>.99999,"接缝法线")

func _walk_points(line: PackedVector3Array,tag: String) -> bool:
	for j in range(1,line.size()):
		var dest:=line[j]
		var delta: Vector3=dest-player.position
		var flat:=Vector3(delta.x,0,delta.z)
		var steps:=maxi(1,ceili(flat.length()/1.2))
		var a: Vector3=player.position
		for n in steps:
			var target:=a+flat*(float(n+1)/steps)
			player.go(target-player.position,false)
			if A.xz(player.position-target).length()>.019:
				check(false,"路阻 "+tag+" 顶点 "+str(j)+" "+str(player.position)+" "+player.last_wall)
				for obs in d.land.traps.get(d.land.cell(player.position),[]):
					if obs[0].distance_to(player.position)<1.24: print("邻近实物 ",obs)
				return false
			if n%3==0: _raycast(player.position)
		check(absf(player.position.y-dest.y)<.22,"路节点层高 "+tag+str(player.position))
	return true

func _walk() -> void:
	var unique:=0.0
	var elapsed:=Time.get_ticks_usec()
	for g in A.GATES:
		var p: PackedVector3Array=d.atlas.route("home",g)
		p[-1]=A.end_point(g)-A.GATES[g][1]*.8
		player.position=A.SPAWN
		var outward:=_walk_points(p,g+" 去")
		check(d.target(player.position).get("id","")==g,"可用的终点交互 "+g)
		p.reverse()
		var back:=outward and _walk_points(p,g+" 回")
		check(back and player.position.distance_to(A.SPAWN)<.01,"接缝返程 "+g)
		if back: arrivals[g]=true
		print("实走  ",g,"  到终点灯索 ",outward,"  返高岸 ",back)
	for path in d.land.paths:
		var r: Dictionary=path.road
		var v: PackedVector3Array=path.spine.duplicate()
		player.position=v[0]
		var before: float=player.motion_total
		var ok:=_walk_points(v,r.name+" 正")
		var count: float=player.motion_total-before
		v.reverse()
		if ok and _walk_points(v,r.name+" 倒"):
			unique+=count
			print("单向计入  ",r.name,"  ",snappedf(count,.01)," 米")
	check(unique>=6000.0,"可双向实走的单向路长不足六公里")
	print("实走统计  独立路段单向总和 ",snappedf(unique,.01)," 米  走动采样累计 ",snappedf(player.motion_total,.01)," 米  回环脚本 ",snappedf((Time.get_ticks_usec()-elapsed)*.000001,.001)," 秒")
	player.position=A.SPAWN
	d.set_focus(A.SPAWN)

func _cast() -> void:
	d.set_focus(F.SEAT+Vector3.BACK*.95)
	d.act()
	check(d.fish.phase==F.SIT,"坐上石座")
	d.act()
	for j in 36:
		d.advance(.13,false)
		if d.fish.phase==F.BITE: break
	check(d.fish.phase==F.BITE and d.fish.ripple=="bite","可辨咬口")
	d.act()
	check(d.fish.phase==F.REEL,"提竿")

func _reel(dt: float) -> void:
	var hold:=true
	for j in 1500:
		if d.fish.pull>.675: hold=false
		if d.fish.pull<.35: hold=true
		d.advance(dt,hold)
		if d.fish.phase!=F.REEL: break
	check(d.fish.phase==F.NEAR and d.fish.level==0,"收线不结算 dt="+str(dt))

func _fishing() -> void:
	d.restore(initial)
	d.set_focus(F.SEAT+Vector3.BACK)
	d.act()
	d.act()
	d.advance(.4,false)
	d.advance(.4,false)
	d.act()
	check(d.fish.phase==F.SIT and d.fish.ripple=="empty","空竿的一圈波纹")
	d.release_tools()
	_cast()
	var before: float=d.fish.pull
	d.pause_play(true)
	d.advance(.4,true)
	d.act()
	check(d.fish.pull==before and not d.is_holding,"失焦清理")
	d.pause_play(false)
	for j in 8: d.advance(.25,true)
	check(d.fish.phase==F.SIT and d.fish.level==0 and d.fish.ripple=="break","持续满力必须断线")
	d.release_tools()
	_cast()
	for j in 15: d.advance(.22,false)
	check(d.fish.phase==F.SIT and d.fish.level==0,"长松线脱钩")
	d.release_tools()
	for tide in [-.36,.4]:
		d.fish.tide(tide)
		_cast()
		_reel(.2)
		var out: Dictionary=d.snapshot()
		d.restore(out)
		check(d.fish.level==0 and d.fish.phase==F.WALK,"收线退出不结算")
		check(absf(d.fish.water-F.WATER-tide)<.001,"水位重进")
		_cast()
		_reel(1./60.)
		d.act()
		for j in 3: d.advance(.5,false)
		check(d.fish.phase==F.LIFT and d.fish.level==0,"未上岸不进鱼篓")
		d.restore(d.snapshot())
		check(d.fish.level==0,"抄鱼中断")
	_cast()
	_reel(.125)
	d.act()
	for j in 14: d.advance(.125,false)
	check(d.fish.level==1,"上岸结算一次")
	d.set_focus(d.atlas.knots.fire+Vector3.FORWARD*.72)
	d.act()
	d.act()
	for j in 18: d.advance(.25,false)
	check(d.fish.level==2,"羹舍成品")
	d.set_focus(d.atlas.knots.reed)
	d.act()
	for j in 9: d.advance(.2,false)
	for j in 5: d.act()
	check(d.fish.level==3 and secured==[1,2,3],"放归去重 "+str(secured))
	print("钓台  空竿、咬口、失焦、断线、脱钩、低帧、两水位、中断和成品  结算序列 ",secured)

func _saves() -> void:
	var store=Store.new(true)
	store.root+="trial_%d_%d_%d/"%[OS.get_process_id(),int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
	var good: Dictionary=d.snapshot()
	check(not store.load_latest(d) and store.issue=="缺档","首次缺档")
	check(store.save_state(good),"隔离档回写")
	var bad:=good.duplicate(true)
	bad.erase("course")
	check(store.save_state(bad),"注入缺字段")
	d.restore(initial)
	check(store.load_latest(d) and store.issue.contains(".course") and d.fish.level==3,"缺字段定位并恢复")
	print("故障注入  ",store.issue,"  已恢复进度 ",d.fish.level)
	check(store.save_state(good),"恢复后再次保存")
	var f:=FileAccess.open(store.root+store.selected,FileAccess.WRITE)
	if f:
		f.store_string("{")
		f.close()
	check(store.load_latest(d) and store.issue.contains("校验不符"),"截断档回退")
	d.act()
	check(secured==[1,2,3],"重载放归去重")
	bad=good.duplicate(true)
	bad.released=0
	d.restore(bad)
	check(d.last_issue.contains("released") and d.fish.level==3,"矛盾字段必须原子拒绝")
	d.restore(good)
	check(d.last_issue.is_empty(),"正常恢复")

func _switches() -> void:
	d.set_night(1.3)
	check(d.night==1 and d.stone.get_shader_parameter("night")==1.0,"夜色夹取")
	d.set_low_detail(true)
	check(d.simple and d.stone.get_shader_parameter("simple"),"低配开启")
	d.set_low_detail(false)
	d.set_night(-.2)
	check(not d.simple and d.night==0,"高配恢复")
	for k in A.ROOMS:
		if k=="fire": continue
		d.set_focus(d.atlas.knots[k])
		d.act()
		check(d.fish.switches.get(k,false),"房间交互 "+k)
	for tale in d.atlas.stories:
		d.set_focus(tale.p+Vector3(.4,0,0))
		d.act()
	check(d.fish.discoveries==12,"物证去重 "+str(d.fish.read))
	print("可操作房间 ",A.ROOMS.size(),"  已读物证 ",d.fish.discoveries)
