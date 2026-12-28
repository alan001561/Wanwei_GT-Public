extends "24_walk.gd"
## 与四口共用视口输入、刹停、物理步检查。新增回路不改动原去重账本。
const P=Walk.P
const Slot=Walk.Slot
const RINGS:={
	"留席":["home","dew","lip","lift","lee","mill","steam","fork","home"],
	"溪谷":["home","fork","low","under","lee","mill","steam","fork","home"],
	"北林":["home","dew","lip","lift","lee","mill","w1","nw","n1","under","low","fork","home"],
	"南林":["home","dew","lip","e1","e2","se","s1","home"]
}
const EXTRA:=["mill→steam","steam→fork","under→lee","w1→nw","nw→n1","e2→se","se→s1"]
var main:PackedScene
var label:=""
var rooms:Dictionary={}
var stories:Dictionary={}
var roads:Dictionary={}
var outside:=""
var events:=PackedStringArray()
var drift:=false
var air_distance:=0.
var air_steps:=0
var ground_steps:=0
var saved_foot:=Vector3.INF
var short:=false
var leaps:=0

func _tick() -> bool:
	if not drift:
		if not await super._tick(): return false
		ground_steps+=1
	else:
		await physics_frame
		ticks+=1
		var m:=game.motor
		var foot:=m.feet
		var delta:=foot.distance_to(prev)
		if Engine.get_physics_frames()-frame0!=ticks or m.sample_count-sample0!=ticks:
			return _fail("空中物理步号错位")
		if m.recovery_count or m.snags or m.bump_count or m.edge_count or delta>.31 or not A.owns(foot):
			return _fail("滑翔有恢复、碰撞或异常位移 "+str([m.recovery_count,m.bump_count,m.edge_count,delta]))
		var below:=Vector3(foot.x,m.land_y,foot.z)
		var hit:=_ray(below)
		if hit.is_empty() or absf(hit.position.y-below.y)>.015 or absf(foot.y-m.lift-m.land_y)>.003 or foot.distance_to(game.body.position)>.001:
			return _fail("空中脚点、地面高度与实体不一致")
		total+=delta
		if m.sailing or m.lift>0.:
			air_distance+=delta
			air_steps+=1
		else:
			ground_steps+=1
			if game.zone.blocked(foot): return _fail("降落处没有净空")
		prev=foot
		if gentle and ticks%5==0: OS.delay_msec(8)
		if ticks%60==0: last_progress_ms=Time.get_ticks_msec()
	if not outside.is_empty() and prev.distance_to(A.at(outside))>10.:
		if _under_roof(outside): return _fail("离屋十米仍被同一屋覆盖")
		print("出屋  ",P.ROOMS[outside][2],"  足点 ",prev)
		rooms[outside]=true
		outside=""
	return true

func _under_roof(id:String) -> bool:
	var hall:MeshInstance3D=game.zone.craft.rooms[id]
	var q:=PhysicsRayQueryParameters3D.create(prev+Vector3.UP*1.8,prev+Vector3.UP*9.3,2)
	q.hit_back_faces=true
	var hit:=root.world_3d.direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hall.is_ancestor_of(hit.collider)

func _wait(n:int) -> bool:
	for i in n:
		if not await _tick(): return false
	return true

func _press(code:Key) -> bool:
	_key(code,true)
	if not await _tick(): return false
	_key(code,false)
	return await _tick()

func _at(p:Vector3) -> bool:
	# 室内一两步就到的器物，实际速度可能尚未升至步速，刹车距离随速度缩短。
	_key(KEY_SHIFT,false)
	for n in ceili(prev.distance_to(p)*16.)+60:
		var wish:=R.Geo.flat(p-prev)
		var speed:=game.motor.velocity.length()
		if wish.length()<maxf(.058,speed*speed/82.+.012): break
		_face(wish)
		_key(KEY_W,true)
		if not await _tick(): return false
	if not await _brake(): return false
	if prev.distance_to(p)>.18: return _fail("停点超差 "+str(p))
	return true

func _observe(tag:String,text:String,where:Vector3) -> void:
	events.append(tag)
	if tag!="look": print("现场回声  ",tag,"  ",where,"  ",text)

func _action(id:String) -> bool:
	var zone:=game.zone
	var b:=zone.bag
	var kit:=zone.craft
	var loc:=P.point(id)
	var home:=A.at(P.STOPS[id][0])
	var target:=loc+loc.direction_to(home)*(2.69 if id=="bench" else 2.16)
	if id=="grain": target=R.SPAWN+Vector3.FORWARD*10.
	if not await _at(target): return false
	_face(loc-prev)
	if not await _tick(): return false
	if zone.near(prev)!=id or not game.hud.prompt.contains(P.STOPS[id][3]) or not game.hud.story.contains(P.STOPS[id][4]):
		return _fail("没有对准近景或缺来由 "+str([id,zone.near(prev),game.hud.prompt,game.hud.story]))
	var pulse:=kit.pulse_count
	var count:=events.size()
	if not await _press(KEY_E): return false
	if events.size()!=count+1 or events[-1]!=P.kind(id) or kit.pulse_count!=pulse+1 or game.last_action!=P.STOPS[id][5]:
		return _fail("交互未实际发生 "+id)
	if not kit.pulse_root.visible: return _fail("没有现场扬穗 "+id)
	if id=="grain":
		if b.grain!=2 or kit.sheaves.grain.visible: return _fail("首穗数量或外观异常")
		return true
	if not await _press(KEY_E): return false
	if events[-1]!="look" or kit.pulse_count!=pulse+1: return _fail("重复操作二次结算 "+id)
	match id:
		"mill":
			if b.grain!=1 or not b.grinding or b.flour!=0 or not kit.meal.visible: return _fail("投料结果错误")
			var begin:=kit.powder.position.y
			var half:=false
			for i in 530:
				if not b.grinding: break
				if b.flour!=0 or absf(angle_difference(-b.turn,kit.rotor.rotation.y))>.001: return _fail("未转满两圈出粉或转子不同步")
				if b.turn>TAU and not half:
					half=kit.powder.position.y>begin+.05 and kit.powder.visible
				if not await _tick(): return false
			if not half or b.grinding or b.ground!=1 or b.flour!=1 or kit.meal.visible or events.count("powder")!=1:
				return _fail("实际两圈没有一碗成粉")
			print("磨坊  接粉丘从 %.4f 升至 %.4f 米  实磨 %d 碗  待蒸 %d 碗"%[begin,kit.powder.position.y,b.ground,b.flour])
		"steam":
			if b.flour!=0 or not b.steaming or not kit.coals.visible or not kit.smoke[2].visible or kit.fresh.visible:
				return _fail("炉灶点火、扣盖或扣粉错误")
			for i in 260:
				if not b.steaming: break
				if b.buns!=0: return _fail("笼未开已经出饼")
				if not await _tick(): return false
			if b.steaming or b.cooked!=1 or b.buns!=2 or events.count("cooked")!=1 or not kit.fresh.visible or kit.lid.position.y<1.71 or kit.smoke[0].visible:
				return _fail("揭笼数量或现场错误")
			print("灶房  笼盖高 ",kit.lid.position.y," 米  出笼扇耳饼 ",b.buns)
		"bench":
			if not b.served or b.buns!=1 or not kit.supper.visible or not kit.welcome.visible or kit.fresh.visible:
				return _fail("留席或剩余数量错误")
			if kit.supper.mesh.get_faces().size()>=kit.fresh.mesh.get_faces().size(): return _fail("留席仍摆放整对")
		_:
			if not b.read.has(id) or not kit.notices[id].is_visible_in_tree() or kit.notices[id].get_child_count()==0:
				return _fail("手迹没随交互出现 "+id)
			if stories.has(P.STOPS[id][4]): return _fail("重复近景来由")
			stories[P.STOPS[id][4]]=id
			print("近景  ",id,"  足点 ",prev,"  ",P.STOPS[id][3],"  ",P.STOPS[id][4],"  新增实物 ",kit.notices[id].get_child_count())
	if not await _at(home): return false
	return true

func _visit(id:String) -> bool:
	if P.ROOMS.has(id) and not rooms.has(id):
		if not outside.is_empty() or not _under_roof(id): return _fail("未走入实体屋檐下 "+id)
		outside=id
		print("进屋  ",P.ROOMS[id][2],"  由外部步入  ",prev,"  朝上射线命中本屋")
	for stop:String in P.STOPS:
		if P.STOPS[stop][0]==id and P.kind(stop)=="memory" and not game.zone.bag.read.has(stop):
			if not await _action(stop): return false
	if gate=="留席" and id in ["mill","steam"]:
		if not await _action(id): return false
	return true

func _air(road:Dictionary) -> bool:
	var m:=game.motor
	var start:=total
	var landings:=m.landings
	var old:=air_steps
	var peak:=0.
	var entry:Vector3=road.p[0]
	if not await _at(entry): return false
	var start_point:=prev
	_face(road.d[0])
	drift=true
	_key(KEY_W,true)
	_key(KEY_SPACE,true)
	var flown:=false
	for i in 740:
		if not await _tick(): return false
		if m.sailing:
			_key(KEY_W,false)
			flown=true
			peak=maxf(peak,m.lift)
		if flown and m.lift==0. and not m.sailing: break
	_key(KEY_SPACE,false)
	_key(KEY_W,false)
	if not flown or m.landings!=landings+1 or peak<2.9 or air_steps<=old or m.lift>0.:
		return _fail("未完成借风扬落 "+str([peak,m.landings,air_steps-old]))
	drift=false
	if not await _brake(): return false
	print("借风  ",link,"  从 ",start_point," 到 ",prev,"  峰高 %.3f 米  空中步 %d  含步行 %.3f 米"%[peak,air_steps-old,total-start])
	leaps+=1
	return await _at(A.at(road.b))

func _link(a:String,b:String) -> bool:
	link=a+"→"+b
	var land:=game.zone.land
	var road:Dictionary=land.roads[land.link_id(a,b)]
	var pts:=land.polyline(a,b)
	var start:=total
	var first:=ticks
	if gate=="留席" and a in ["dew","lift"]:
		if not await _air(road): return false
	else:
		for i in range(1,pts.size()):
			segment=i-1
			var last:=i==pts.size()-1
			if not await _approach(pts[i],last,not road.compact): return false
		if not await _brake(): return false
	if prev.distance_to(pts[-1])>.18: return _fail("没有走到下一平台 "+str(pts[-1]))
	roads[link]=true
	print("步行接回  ",gate,"  ",link,"  到 ",prev,"  步 ",ticks-first,"  %.3f 米"%(total-start))
	return await _visit(b)

func _circuit(title:String) -> bool:
	gate=title
	leg="环行"
	var route:Array=RINGS[title]
	var first:=ticks
	var start:=total
	var flying:=air_distance
	if prev.distance_to(A.START)>.18: return _fail("回路未从入口起步")
	if title=="留席":
		if not await _action("grain"): return false
	for i in route.size()-1:
		if not await _link(route[i],route[i+1]): return false
	if title=="留席":
		if not await _action("bench"): return false
	if not outside.is_empty() or prev.distance_to(A.START)>.18: return _fail("未从最后一处出屋或未接回")
	print("实走回路  ",title,"  "," → ".join(route),"  实测 %.3f 米  其中离地 %.3f 米  物理步 %d  接回误差 %.4f 米"%[total-start,air_distance-flying,ticks-first,prev.distance_to(A.START)])
	return true

func _boot() -> bool:
	game=main.instantiate() as Walk
	game.use_test_slot(label)
	root.add_child(game)
	current_scene=game
	await physics_frame
	await physics_frame
	if not game.booted or game.zone.actor!=null or game.slot==null or game.slot.root.get_file()!=label:
		return _fail("默认演示未安全挂入隔离槽")
	game.zone.feedback.connect(_observe)
	_grip(true)
	prev=game.motor.feet
	return true

func _return() -> bool:
	if not await _at(A.START+Vector3.BACK*7.4): return false
	if game.zone.near(prev)!="return" or not game.hud.prompt.contains("保存"): return _fail("归程点不可用")
	if absf(total-game.motor.route_distance)>.003 or ticks!=ground_steps+air_steps: return _fail("胶囊路程与采样步数不匹配")
	if events.count("memory")!=stories.size(): return _fail("近景重复结算")
	saved_foot=prev
	_key(KEY_E,true)
	await physics_frame
	_key(KEY_E,false)
	if not game.finished or game.save_count!=1 or game.save_status!=OK: return _fail("归程页未提交")
	var state:=game.zone.snapshot()
	current_scene=null
	game.queue_free()
	await process_frame
	await process_frame
	if not await _boot(): return false
	var kit:=game.zone.craft
	var b:=game.zone.bag
	if not game.loaded or game.slot.epoch!=1 or saved_foot.distance_to(prev)>.002 or b.buns!=1 or b.grain!=1 or b.flour!=0:
		return _fail("重启后足点、行囊或页号错误")
	if b.read.size()!=stories.size() or b.read.keys()!=state.read or not b.served or not kit.welcome.visible or not kit.supper.visible or kit.sheaves.grain.visible or not kit.coals.visible or not kit.hearth.visible:
		return _fail("重启未恢复手迹、收穗、灶火和席面")
	for id:String in b.read:
		if not kit.notices[id].is_visible_in_tree(): return _fail("重进后缺少实物 "+id)
	print("归程复访  保存 ",saved_foot,"  重进 ",prev,"  扇穗 ",b.grain,"  粉 ",b.flour,"  怀中饼 ",b.buns,"  已留席 ",b.served,"  可见手迹 ",b.read.size(),"  炉光 ",kit.hearth.visible)
	return true

func _run() -> bool:
	var path:String=ProjectSettings.get_setting("application/run/main_scene","")
	gentle=OS.get_cmdline_user_args().has("--24-gentle")
	short=OS.get_cmdline_user_args().has("--24-short")
	if path!="res://demo/24_walk.tscn" or DisplayServer.get_name()!="headless" or Engine.time_scale!=1. or Engine.physics_ticks_per_second!=60:
		return _fail("测试只允许既有无窗口试玩入口和原物理设置")
	label="verify24_loop_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(Slot.new(label).root): return _fail("重名测试槽")
	print("全程视口输入  W、Shift、右键转向、空格、E  只在主场景存退后重载  不合并进四口账")
	main=load(path)
	if not await _boot(): return false
	frame0=Engine.get_physics_frames()
	sample0=game.motor.sample_count
	if not game.started_empty or prev!=A.START: return _fail("新档非出生点")
	for ring:String in RINGS:
		if not await _circuit(ring): return false
		if short: break
	if not short:
		for key:String in EXTRA:
			if not roads.has(key): return _fail("七条余路未齐 "+key)
		if rooms.size()!=P.ROOMS.size() or stories.size()!=14: return _fail("功能空间或近景不足")
		print("旧账外七条支路实走  ","、".join(EXTRA))
	if leaps!=2 or not await _return(): return false
	print("回路合计  进出 ",rooms.size()," 屋  近景 ",stories.size(),"  实测 %.3f 米  其中空中 %.3f 米  地面物理步 %d  空中步 %d  最大地面步 %.6f 米  射线最大差 %.6f 米"%[total,air_distance,ground_steps,air_steps,max_step,max_ray])
	return true

func _exercise() -> void:
	start_ms=Time.get_ticks_msec()
	last_progress_ms=start_ms
	var ok:=await _run()
	if is_instance_valid(game):
		current_scene=null
		game.queue_free()
		await process_frame
		await process_frame
	print("运行资源  引擎静态内存峰值字节 ",OS.get_static_memory_peak_usage(),"  用时毫秒 ",Time.get_ticks_msec()-start_ms)
	if ok and issue.is_empty(): print("24_fanwood ","短线留席通过" if short else "全区回路通过")
	quit(0 if ok and issue.is_empty() else 1)
