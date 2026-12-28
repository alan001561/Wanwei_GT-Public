extends SceneTree
## 从默认入口出发，测试只发视口输入。身位、转向响应、刹停、碰撞和 E 互动均走试玩原逻辑。
const R=preload("24_routes.gd")
const A=R.A
const Meter=R.Meter
const Walk=preload("res://demo/24_walk.gd")
const FLOOR_TOL:=.003
const RAY_TOL:=.015
const HOME_TOL:=.18
var game:Walk
var meter:=Meter.new()
var gate:=""
var leg:=""
var link:=""
var segment:=-1
var issue:=""
var frame0:=0
var start_ms:=0
var last_progress_ms:=0
var sample0:=0
var ticks:=0
var total:=0.
var max_step:=0.
var max_floor:=0.
var max_ray:=0.
var prev:=Vector3.ZERO
var active_layer:=-1
var layer_key:=""
var layers:Dictionary={}
var turns:=PackedStringArray()
var signaled_at:=Vector3.INF
var arrivals:=0
var returns:=0
var at_curtain:=false
var gate_pushes:=0
var gentle:=false

func _initialize() -> void:
	call_deferred("_exercise")

func _process(_dt:float) -> bool:
	# 不带 --fixed-fps 的常速回放约需 33 分钟。只监测停滞，每段另有步数上限。
	if last_progress_ms and Time.get_ticks_msec()-last_progress_ms>120000:
		_fail("无窗口验证超过两分钟未推进")
		quit(3)
	return false

func _fail(msg:String) -> bool:
	if issue.is_empty():
		issue=msg
		printerr("失败  ",gate,"  ",leg,"  ",link,"  折线 ",segment,"  第 ",ticks," 步  足点 ",
			game.motor.feet if is_instance_valid(game) else prev,"  ",msg)
	return false

func _key(code:Key,down:bool) -> void:
	if game.held.has(code)==down: return
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)

func _grip(down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=down
	root.push_input(e,true)

func _face(d:Vector3) -> void:
	var angle:=wrapf(game.yaw-atan2(-d.x,-d.z),-PI,PI)
	if absf(angle)<.00001: return
	var e:=InputEventMouseMotion.new()
	e.relative=Vector2(angle/.004,0)
	e.button_mask=MOUSE_BUTTON_MASK_RIGHT
	root.push_input(e,true)

func _turn(id:String,p:Vector3) -> void:
	turns.append(id)
	signaled_at=p

func _ray(p:Vector3) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.68,p-Vector3.UP*.68,1)
	q.hit_back_faces=true
	return root.world_3d.direct_space_state.intersect_ray(q)

func _two_levels(p:Vector3,reference:=false) -> bool:
	var hs:=game.zone.land.levels(p)
	if hs.size()!=2 or hs[1]-hs[0]<10.: return _fail("同一 XZ 未保持两个分层地面 "+str(hs))
	var ray_y:PackedFloat64Array=[]
	for i in 2:
		var floor_p:=Vector3(p.x,hs[i],p.z)
		var hit:=_ray(floor_p)
		var target:="24_deck_solid" if i==1 else "deep_slate_01_solid"
		if hit.is_empty() or hit.collider.name!=target or absf(hit.position.y-hs[i])>RAY_TOL:
			return _fail("分层射线未命中对应路面 "+str([target,floor_p,hit]))
		if absf(game.zone.floor_height(floor_p)-hs[i])>FLOOR_TOL:
			return _fail("分层取高错误 "+str(floor_p))
		ray_y.append(hit.position.y)
	if reference:
		print("交叉点物理复核  XZ (4076,-126)  下层 %.6f  上层 %.6f  两条射线 %.6f / %.6f 米"%
			[hs[0],hs[1],ray_y[0],ray_y[1]])
		return true
	if absf(hs[active_layer]-p.y)>FLOOR_TOL: return _fail("实走吸附到另一层 "+str(hs))
	var old:=prev.x-R.CROSS.x if active_layer==1 else prev.z-R.CROSS.z
	var now:=p.x-R.CROSS.x if active_layer==1 else p.z-R.CROSS.z
	var entry:Dictionary=layers[layer_key]
	entry.samples+=1
	if (old>0. and now<=0.) or (old<0. and now>=0.):
		if (leg=="去程")!=(old>0.): return _fail("穿过桥区的方向错误")
		entry.passes+=1
		print("穿过桥区  ",gate,"  ",layer_key,"  足点 ",p,
			"  下层 %.6f  上层 %.6f  脚下射线 %.6f  层差 %.6f 米"%
			[hs[0],hs[1],ray_y[active_layer],hs[1]-hs[0]])
	return true

func _tick() -> bool:
	await physics_frame
	ticks+=1
	if ticks%60==0: last_progress_ms=Time.get_ticks_msec()
	var m:=game.motor
	var p:=m.feet
	if Engine.get_physics_frames()-frame0!=ticks or m.sample_count-sample0!=ticks:
		return _fail("物理帧与移动器子步不一一对应 "+str([Engine.get_physics_frames()-frame0,m.sample_count-sample0]))
	if game.finished or m.recovery_count or m.snags or m.sailing or m.lift!=0. or not A.owns(p):
		return _fail("越界、离地、意外恢复或卡滞 "+str([m.recovery_count,m.snags,m.lift]))
	if game.body.global_position.distance_to(p)>.001 or game.zone.bag.safe.distance_to(p)>.003:
		return _fail("实际胶囊、足点与安全点不同步 "+str([game.body.global_position,game.zone.bag.safe]))
	var d:=prev.distance_to(p)
	var floor_error:=absf(game.zone.floor_height(p)-p.y)
	if d>Meter.MAX_STEP or not is_finite(floor_error) or floor_error>FLOOR_TOL or game.zone.blocked(p):
		return _fail("步长、贴地或净空异常 "+str([d,floor_error,game.zone.blocked(p)]))
	var hit:=_ray(p)
	if hit.is_empty() or not game.zone.is_ancestor_of(hit.collider):
		return _fail("实际脚下未命中本区地面碰撞  %.10f %.10f %.10f"%[p.x,p.y,p.z])
	var ray_error:=absf(hit.position.y-p.y)
	if ray_error>RAY_TOL: return _fail("实际脚下碰撞高度不符 "+str([hit.position,ray_error]))
	if active_layer>=0 and R.Geo.flat(p-R.CROSS).length()<=2.:
		if not _two_levels(p): return false
	if m.edge_count or (not at_curtain and m.bump_count!=gate_pushes):
		return _fail("非止步帘接触或触及路沿 "+str([m.edge_count,m.bump_count,gate_pushes]))
	max_step=maxf(max_step,d)
	max_floor=maxf(max_floor,floor_error)
	max_ray=maxf(max_ray,ray_error)
	total+=d
	meter.step(prev,p)
	prev=p
	# 主循环固定步长，主动给同机工作留出时间，不更改游戏时间比例。
	if gentle and ticks%5==0: OS.delay_msec(8)
	elif not gentle and ticks%10==0: OS.delay_msec(1)
	return true

func _approach(target:Vector3,stop:bool,fast:bool) -> bool:
	var max_ticks:=ceili(prev.distance_to(target)*15.)+80
	for n in max_ticks:
		var delta:=R.Geo.flat(target-prev)
		var distance:=delta.length()
		if distance<(.40 if stop else .19): return true
		_face(delta)
		_key(KEY_SHIFT,fast and not (stop and distance<4.))
		_key(KEY_W,true)
		if not await _tick(): return false
	return _fail("未能靠近转向点 "+str(target))

func _brake() -> bool:
	_key(KEY_SHIFT,false)
	_key(KEY_W,false)
	for i in 20:
		if not await _tick(): return false
		if game.motor.velocity.is_zero_approx(): return true
	return _fail("松键后未能停稳")

func _probe_contact(normal:Vector3) -> bool:
	# 在真实足点预测一次前推，保留物理扫掠与落脚净空的独立结果。test_move 不移动胶囊。
	var result:=KinematicCollision3D.new()
	var start:=game.body.global_transform
	var delta:Vector3=(prev+normal*game.motor.WALK/60.)-prev
	if not game.body.test_move(start,delta,result,game.motor.SKIN,false,4): return false
	var candidate:=prev+result.get_travel()
	var inward:=candidate-normal*game.motor.SKIN
	print("帘前试探  ",gate,"  起点 ",prev,"  原始碰撞点 ",candidate,
		"  碰撞体 ",result.get_collider().name,"  接触法线 ",result.get_normal(),
		"  原点受阻 ",game.zone.blocked(prev),"  候选受阻 ",game.zone.blocked(candidate),
		"  向内留皮距后受阻 ",game.zone.blocked(inward))
	return true

func _curtain() -> bool:
	var end:=A.end_of_trip(gate)
	var normal:Vector3=R.GATES[gate][1]
	var old:=game.motor.bump_count
	at_curtain=true
	_face(normal)
	_key(KEY_SHIFT,false)
	_key(KEY_W,true)
	# 到提示范围后仍继续向外走，实测实体帘能否拦下胶囊。
	var stopped:=Vector3.INF
	var probed:=false
	for i in 45:
		if not probed: probed=_probe_contact(normal)
		if not await _tick(): return false
		if i==33: stopped=prev
		if (prev-end).dot(normal)>=0.: return _fail("穿过本侧十米止步面")
	if not await _brake(): return false
	var gap:float=(A.at(gate)-prev).dot(normal)
	gate_pushes=game.motor.bump_count
	at_curtain=false
	if not probed or gate_pushes<=old or stopped.distance_to(prev)>.09 or gap<10. or gap>10.80 or prev.distance_to(end)>.84:
		return _fail("持续前推未被帘拦稳 "+str([gap,stopped,gate_pushes-old]))
	if game.zone.stop_gate(end)!=gate or game.zone.near(prev)!=gate or not game.hud.prompt.contains(A.title(gate)):
		return _fail("终点、口名或近身互动不符 "+game.hud.prompt)
	var ray:=PhysicsRayQueryParameters3D.create(prev+Vector3.UP*1.1,end+Vector3.UP*1.1+normal*.5,4)
	ray.hit_back_faces=true
	var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider!=game.zone.craft.gate_nodes[gate][1]: return _fail("帘未命中本口实体")
	print("止步  ",gate,"  足点 ",prev,"  距边 %.4f 米  帘接触 %d 步  "%[gap,gate_pushes-old],game.hud.prompt)
	_key(KEY_E,true)
	if not await _tick(): return false
	_key(KEY_E,false)
	if not await _tick(): return false
	var view:=Basis(Vector3.UP,game.yaw)*Vector3.FORWARD
	if turns.size()!=arrivals+1 or turns[-1]!=gate or signaled_at.distance_to(prev)>.002 or view.dot(-normal)<.999:
		return _fail("返程信号、原地转身或朝向不符")
	if not game.last_action.contains("止步") or not game.hud.message.contains(A.title(A.GATES[gate][2])):
		return _fail("没有显示本口返程路标 "+game.hud.message)
	if game.zone.gate_state.values().count(false)!=4: return _fail("交互意外打开外口")
	arrivals+=1
	print("转身  ",gate,"  原地朝内 ",view,"  ",game.hud.message)
	return true

func _walk_link(a:String,b:String) -> bool:
	link=a+"→"+b
	var land:=game.zone.land
	var id:=land.link_id(a,b)
	if id<0 or land.link_id(b,a)!=id: return _fail("没有双向路段")
	var road:Dictionary=land.roads[id]
	var pts:=R.points(land,road)
	if pts.size()<2: return _fail("转向点不足或缺少十米终点")
	var forward:bool=a==road.a
	var start:=total
	var steps:=ticks
	var before:=meter.raw_cells
	var prior:=meter.cells.size()
	meter.ledger.clear()
	active_layer=1 if road.a=="lift" and road.b=="lee" else (0 if road.a=="low" and road.b=="under" else -1)
	if active_layer>=0:
		layer_key=("桥上" if active_layer else "桥下")+leg
		if layers.has(layer_key): return _fail("重复的桥区方向")
		layers[layer_key]={"samples":0,"passes":0}
	for i in pts.size()-1:
		var k:=i if forward else pts.size()-2-i
		var last:=i==pts.size()-2
		var target:=pts[k+1] if forward else pts[k]
		# k=0 从平台中心到首弦。另一端平台也只走不计，最终止步帘以内不续算。
		segment=k-1
		if segment>=0 and segment<road.p.size()-1:
			meter.begin(id,segment,road.p[segment],road.p[segment+1],forward,
				minf(road.w[segment],road.w[segment+1]),R.usable(road)-road.len[segment])
		if last and R.GATES.has(b):
			if not await _curtain(): return false
		else:
			if not await _approach(target,last,not road.compact): return false
			if last:
				if not await _brake(): return false
				if prev.distance_to(target)>HOME_TOL: return _fail("平台没有停准 "+str(target))
		meter.close()
	if active_layer>=0:
		var data:Dictionary=layers[layer_key]
		if data.passes!=1 or data.samples<15: return _fail("桥区未完整穿过 "+str(data))
		active_layer=-1
	var raw:=meter.raw_cells-before
	if raw<=0 or raw*Meter.UNIT>total-start+.001: return _fail("路段入账为空或超过实走长度")
	print("路段  ",gate,"  ",leg,"  ",link,"  足点 ",prev,"  步数 ",ticks-steps,
		"  累走 %.3f 米  完整格 %d  新增格 %d"%[total-start,raw,meter.cells.size()-prior])
	print("区间  ",gate,"  ",leg,"  ",id,"  ",1 if forward else 2,"  ",raw,"  ",";".join(meter.ledger))
	return true

func _trip(g:String) -> bool:
	gate=g
	if prev.distance_to(R.SPAWN)>HOME_TOL: return _fail("出发点未在 Spawn")
	var path:Array=R.PATHS[g].duplicate()
	for direction in 2:
		leg="去程" if direction==0 else "返程"
		var start:=total
		var first:=prev
		var steps:=ticks
		var old:=meter.cells.size()
		for i in path.size()-1:
			if not await _walk_link(path[i],path[i+1]): return false
		if direction==1:
			if prev.distance_to(R.SPAWN)>HOME_TOL or not game.motor.velocity.is_zero_approx():
				return _fail("返程未回到 Spawn 或没有停稳")
			returns+=1
		print("单程  ",gate,"  ",leg,"  ",first," → ",prev,"  物理步 ",ticks-steps,
			"  实走 %.3f 米  并集新增 %.1f 米"%[total-start,(meter.cells.size()-old)*Meter.UNIT])
		path.reverse()
	return true

func _report() -> bool:
	if arrivals!=4 or returns!=4 or layers.size()!=4 or turns!=PackedStringArray(R.PATHS.keys()):
		return _fail("四口、返程或桥区缺项 "+str([turns,arrivals,returns,layers]))
	if absf(total-game.motor.route_distance)>.002: return _fail("逐步累计与移动器里程不符")
	var roads:=meter.tally()
	var counts:=Vector4i.ZERO
	var ids:=roads.keys()
	ids.sort()
	for id:int in ids:
		var row:Vector4i=roads[id]
		var road:Dictionary=game.zone.land.roads[id]
		if row.w<=0 or row.z*Meter.UNIT>R.usable(road)+.001 or row.x+row.y!=row.z+row.w:
			return _fail("有路段缺双向证据或计数不自洽 "+str([id,row]))
		counts+=row
		print("分账  ",id,"  ",road.a,"→",road.b,"  正向格 ",row.x,"  逆向格 ",row.y,"  并集格 ",row.z,"  双向格 ",row.w)
	if ids.size()!=24 or counts.z!=meter.cells.size() or counts.w*Meter.UNIT<6000.:
		return _fail("唯一道路数或双向重合路程不足 "+str([ids.size(),counts]))
	print("账本  单格米 0.5  入账格 ",meter.raw_cells,"  唯一格 ",counts.z,"  双向格 ",counts.w,
		"  重复格 ",meter.raw_cells-counts.z)
	print("实走汇总  到口 ",arrivals,"  回出生 ",returns,"  总步数 ",ticks,
		"  累计 %.3f 米  移动器 %.3f 米  去重 %.1f 米  其中双向均走完 %.1f 米"%
		[total,game.motor.route_distance,counts.z*Meter.UNIT,counts.w*Meter.UNIT])
	print("扣除  平台、折线余数及未完整覆盖 %.3f 米  重复实走 %.1f 米"%
		[total-meter.raw_cells*Meter.UNIT,(meter.raw_cells-counts.z)*Meter.UNIT])
	print("物理核验  每步一次脚下射线  最大步长 %.6f 米  取高最大差 %.6f 米  射线最大差 %.6f 米"%
		[max_step,max_floor,max_ray],"  恢复 ",game.motor.recovery_count,"  卡滞 ",game.motor.snags,
		"  路沿 ",game.motor.edge_count,"  帘接触步 ",gate_pushes,"  分层样本 ",layers)
	return true

func _run() -> bool:
	var path:String=ProjectSettings.get_setting("application/run/main_scene","")
	gentle=OS.get_cmdline_user_args().has("--24-gentle")
	if DisplayServer.get_name()!="headless" or path!="res://demo/24_walk.tscn" or not ResourceLoader.exists(path):
		return _fail("只允许无窗口加载已有主场景")
	if Engine.physics_ticks_per_second!=60 or Engine.time_scale!=1.: return _fail("物理频率或游戏速度改变")
	print("青扇风林  实际移动  ",path,"  视口 W、Shift、右键转向、E  物理 60 Hz  游戏时间倍率 1")
	print("无窗口让时  ","每五步让时 8 毫秒" if gentle else "每十步让时 1 毫秒")
	print("区间列  口  行程  无向路号  路表正向1或逆向2  格数  折线序号,起格,止格（左闭右开，分号分段）")
	var packed:=load(path) as PackedScene
	if packed==null: return _fail("主场景加载失败")
	game=packed.instantiate() as Walk
	if game==null: return _fail("主场景没有试玩控制器")
	root.add_child(game)
	current_scene=game
	await physics_frame
	await physics_frame
	if not game.booted or game._first_tick or game.loaded or game.slot!=null or game.zone.actor!=null:
		return _fail("试玩未就绪、接入了档案或存在额外角色")
	if game.zone.get_node("Spawn").position!=R.SPAWN or game.motor.feet!=R.SPAWN or game.zone.global_transform!=Transform3D.IDENTITY:
		return _fail("出生点或模块变换偏离岛内坐标")
	for g:String in R.GATES:
		if game.zone.get_node(g).position!=R.GATES[g][0] or A.at(g)!=R.GATES[g][0] or A.GATES[g][1]!=R.GATES[g][1]:
			return _fail("冻结出口偏移 "+g)
		if game.zone.gate_state.get(g,true) or game.zone.craft.gate_nodes[g][1].collision_layer!=4:
			return _fail("没有启用本侧止步帘 "+g)
	if not _two_levels(R.CROSS,true): return false
	game.zone.turn_back.connect(_turn)
	_grip(true)
	if not game.grab: return _fail("右键视角输入未送达")
	frame0=Engine.get_physics_frames()
	sample0=game.motor.sample_count
	prev=game.motor.feet
	for g:String in R.PATHS:
		if not await _trip(g): return false
	_grip(false)
	return _report()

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
	if ok and issue.is_empty(): print("24_fanwood 四口实走通过  关闭拦停、原地转身、桥上桥下双向、去重至少 6000 米")
	quit(0 if ok and issue.is_empty() else 1)
