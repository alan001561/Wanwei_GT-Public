extends RefCounted

## 仅向 Viewport 投递输入。没有改写行旅位置、切换运动脚本或替换碰撞。
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const Actor=preload("res://demo/42_guest.gd")
var tree:SceneTree
var actor:Actor
var route_name:=""
var stage:=""
var num_ticks:=0
var motion_events:=0
var button_events:=0
var walked:=0.
var maximum_step:=0.
var maximum_error:=0.
var maximum_lateral:=0.
var peak_mem:=0
var biggest_usec:=0
var costs:=PackedInt32Array()
var motion_costs:=PackedInt32Array()
var segments:Dictionary={}
var passed:Dictionary={}
var stations:Dictionary={}
var failures:Array=[]
var observations:=[]
var traces:=[]
var last_sample:=-100.
var start_ticks:=0
var origin_recoveries:=0
var longest_air:=0
var current_air:=0
var last_axis:=Vector2.INF
var turns:=0
var last_addr:=Vector2i(-200,-200)
var cells:Dictionary={}
var synthetic_time:=0.
var pads:Dictionary={}
var spine:=false
var spine_a:=Vector3.ZERO
var spine_dir:=Vector3.FORWARD
var spine_length:=0.
var ledger:=[]

func _init(t:SceneTree,g:Actor) -> void:
	tree=t
	actor=g
	origin_recoveries=g.recoveries
	start_ticks=Time.get_ticks_usec()

func _err(reason:String) -> void:
	if not failures.is_empty(): return
	var detail:={"reason":reason,"stage":stage,"segment":route_name,"tick":num_ticks,"at":str(actor.body.position),"velocity":str(actor.body.velocity)}
	failures.append(detail)
	printerr("行走中止　",JSON.stringify(detail))

func _joy(id:int,on:bool) -> void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=id
	ev.pressed=on
	ev.device=0
	tree.root.push_input(ev,true)
	button_events+=1

func _axis(want:Vector2) -> void:
	# 由岛内方向还原到实际相机坐标，供手柄左右轴消费。
	var v:=want.rotated(actor.yaw)
	if last_axis.is_equal_approx(v): return
	last_axis=v
	for i in 2:
		var ev:=InputEventJoypadMotion.new()
		ev.axis=JOY_AXIS_LEFT_X if i==0 else JOY_AXIS_LEFT_Y
		ev.axis_value=clampf(v[i],-1.,1.)
		ev.device=0
		tree.root.push_input(ev,true)
		motion_events+=1

func _step() -> void:
	var p:=actor.body.position
	var start:=Time.get_ticks_usec()
	await tree.physics_frame
	var micros:=Time.get_ticks_usec()-start
	costs.append(micros)
	if actor.profile_motion: motion_costs.append(actor.last_motion_usec)
	biggest_usec=maxi(biggest_usec,micros)
	num_ticks+=1
	var now:=actor.body.position
	var change:=p.distance_to(now)
	maximum_step=maxf(maximum_step,change)
	walked+=change
	synthetic_time+=actor.get_physics_process_delta_time()
	if change>.235: _err("不连续位移 %.4f 米"%change)
	if actor.recoveries!=origin_recoveries: _err("触发意外回拉")
	if not actor.body.is_on_floor():
		current_air+=1
		longest_air=maxi(longest_air,current_air)
		if current_air>5: _err("连续失去地面接触")
	else: current_air=0
	var y:=actor.district.floor_height(now)
	if not is_finite(y): _err("无可达面")
	var err:=absf(y-now.y)
	maximum_error=maxf(maximum_error,err)
	if err>.135: _err("物理和查高不一致 %.3f 米"%err)
	if spine:
		var t:=clampf((now-spine_a).dot(spine_dir),0.,spine_length)
		var dev:=now.distance_to(spine_a+spine_dir*t)
		maximum_lateral=maxf(maximum_lateral,dev)
		if dev>.75: _err("偏离实测边 %.3f 米"%dev)
	var addr:=L.cell(now)
	if addr!=last_addr:
		if addr.x<40 or addr.x>55 or addr.y<24 or addr.y>39: _err("越出冻结地址")
		cells[addr]=true
		last_addr=addr
		turns+=1
	if walked-last_sample>=20.:
		last_sample=walked
		traces.append([num_ticks,roundi(walked*1000.),roundi(now.x*1000.),roundi(now.y*1000.),roundi(now.z*1000.),route_name])
		peak_mem=maxi(peak_mem,int(Performance.get_monitor(Performance.MEMORY_STATIC)))

func _stop() -> void:
	_axis(Vector2.ZERO)
	for i in 23:
		if not failures.is_empty(): return
		await _step()
		var v:=actor.body.velocity
		if i>1 and Vector2(v.x,v.z).length()<.028: return

func _go(to:Vector3,stop:bool=true) -> void:
	if not failures.is_empty(): return
	var flat:=Vector2(to.x,to.z)
	var dist:=Vector2(actor.body.position.x,actor.body.position.z).distance_to(flat)
	var remaining:=ceili((dist+6.)*14.)+40
	var previous:=dist
	var idle:=0
	while remaining>0 and failures.is_empty():
		var p:=actor.body.position
		var d:=flat-Vector2(p.x,p.z)
		if d.length()<(.149 if stop else .36): break
		if absf(previous-d.length())<.003: idle+=1
		else: idle=0
		if idle>34:
			_err("受阻，目标 "+str(to))
			return
		previous=d.length()
		var desired:=1.
		if stop:
			# 保留 29 m/s² 的真实起停，减速区内越近给越小的推杆。
			desired=clampf(sqrt(41.*d.length())/8.53,.16,1.)
		else:
			desired=clampf(d.length()*.75,.65,1.)
		var aim:=d.normalized()
		var v:=Vector2(actor.body.velocity.x,actor.body.velocity.z)
		var cross:=v-aim*aim.dot(v)
		aim=(aim-cross*.109).normalized()
		_axis(aim*(.17+.83*desired))
		await _step()
		remaining-=1
	if remaining<=0: _err("步数超限，目标 "+str(to))
	if stop: await _stop()
	if failures.is_empty() and Vector2(actor.body.position.x,actor.body.position.z).distance_to(flat)>.58:
		_err("终点偏离 "+str(to))

func _press(key:String,result:="") -> void:
	if not failures.is_empty(): return
	var nearest:=actor.district.nearest(actor.body.position)
	if nearest.get("key","")!=key:
		_err("预期交互 "+key+" 检出 "+nearest.get("key","无"))
		return
	_joy(JOY_BUTTON_A,true)
	await _step()
	_joy(JOY_BUTTON_A,false)
	await _step()
	if actor.last_event!=(key if result.is_empty() else result): _err("交互未收到 "+key+"，实际 "+actor.last_event)
	stations[key]=stations.get(key,0)+1

func _path(points:Array) -> void:
	for p:Vector3 in points:
		if not failures.is_empty(): return
		await _go(p,true)

func _travel(id:String,reverse:=false) -> void:
	if not failures.is_empty(): return
	var r:Dictionary=actor.district.layout.routes[id]
	var points:PackedVector3Array=r.pts
	route_name=id+("-" if reverse else "+")
	var before:=walked
	var count_before:=num_ticks
	var sum:=0.
	var n:=points.size()
	var begin:=points[-1] if reverse else points[0]
	if actor.body.position.distance_to(begin)>6.25: _err("没有步行接到 "+id+" 起点")
	await _go(begin)
	var accepted:={}
	for j in range(1,n):
		if not failures.is_empty(): return
		var i:=n-1-j if reverse else j-1
		var a:=points[i+1] if reverse else points[i]
		var b:=points[i] if reverse else points[i+1]
		var dir:=a.direction_to(b)
		var size:=a.distance_to(b)
		var pre:=actor.body.position
		var distance_start:=walked
		spine=true
		spine_a=a
		spine_dir=dir
		spine_length=size
		await _go(b,j==n-1)
		spine=false
		var post:=actor.body.position
		if not failures.is_empty(): return
		# 只统计在两个经过物理验证的端点之间，沿中心线正投影实际覆盖的长度。
		# 任一端保留 10 米连接区不计程。同一条物理边正反方向只登记一次。
		var lo:=clampf(dir.dot(pre-a),0.,size)
		var hi:=clampf(dir.dot(post-a),0.,size)
		var deviation:=maxf(pre.distance_to(a+dir*lo),post.distance_to(a+dir*hi))
		maximum_lateral=maxf(maximum_lateral,deviation)
		if deviation>.67: _err("偏离路心 %.3f 米"%deviation)
		var unique:=_edge(a,b)
		if r.arc[i]>=10. and r.arc[i+1]<=r.length-10. and not segments.has(unique) and not accepted.has(unique):
			var credit:=maxf(0.,minf(walked-distance_start,hi-lo))
			accepted[unique]=credit
			ledger.append([route_name,i,roundi(lo*1000.),roundi(hi*1000.),floori(credit*1000.),num_ticks,
				roundi(a.x*1000.),roundi(a.y*1000.),roundi(a.z*1000.),roundi(b.x*1000.),roundi(b.y*1000.),roundi(b.z*1000.)])
			sum+=credit
	if not failures.is_empty(): return
	segments.merge(accepted)
	passed[route_name]=passed.get(route_name,0)+1
	var row:={"road":route_name,"title":r.name,"walk_m":snappedf(walked-before,.001),"new_m":snappedf(sum,.001),"edges":accepted.size(),"ticks":num_ticks-count_before}
	observations.append(row)
	print("实走　",JSON.stringify(row))
	route_name="连接"

func _edge(a:Vector3,b:Vector3) -> String:
	var x:=Vector3i((a*100.).round())
	var y:=Vector3i((b*100.).round())
	return str(x)+"/"+str(y) if x<y else str(y)+"/"+str(x)

func _approach(which:String,back:=false) -> void:
	var plans:={
		"w":[L.S,L.p(0,2),L.p(-48,2)],
		"e":[L.S,L.p(0,4),L.p(48,4)],
		"n":[L.S,L.p(0,-58.5),L.p(-18,-58.5),L.p(-18,-61)]
	}
	var way:Array=plans[which]
	if back: way.reverse()
	await _path(way)

func _north(back:=false) -> void:
	var across:=[L.p(-18,-193),L.p(-18,-200),L.p(0,-200),L.p(0,-218)]
	if back:
		across.reverse()
		await _path(across)
		await _travel("wglass",true)
	else:
		await _travel("wglass")
		await _path(across)

func _gate(id:String,which:String,first:String,second:String) -> void:
	if not failures.is_empty(): return
	stage=id
	var before:=walked
	await _approach(which)
	if which=="n": await _north()
	await _travel(first)
	await _travel(second)
	if not failures.is_empty(): return
	var g:Array=L.GATES[id]
	var wanted:Vector3=g[0]-g[1]*10.78
	await _go(wanted)
	await _press("end_"+id)
	if not failures.is_empty(): return
	# 持续向外推杆，实体拦索必须挡住，再从静止状态反向起步。
	_axis(Vector2(g[1].x,g[1].z))
	for i in 32: await _step()
	await _stop()
	var terminal:=actor.body.position
	var clearance:float=(g[0]-terminal).dot(g[1])
	if clearance<10. or clearance>10.58: _err("未在拦索内侧停稳")
	var outward:=walked-before
	if actor.home_gate!=id or actor.chart.plan.get("mode")!="home" or actor.chart.plan.get("left",0.)<2000.: _err("未收到归庭路线")
	if not failures.is_empty(): return
	# 独立旅程在界索处结束。在本区内模拟宿主明确许可，只走至边内六十厘米并退出。
	var permission_start:=walked
	actor.district.set_gate_open(id,true)
	await _step()
	if not actor.district.nearest(actor.body.position).is_empty(): _err("已开放的关口仍有止步交互")
	await _go(g[0]-g[1]*.62)
	var approach:float=(g[0]-actor.body.position).dot(g[1])
	if approach<.42 or approach>.83 or actor.district.blocked(actor.body.position): _err("开放口无法抵达边内安全线")
	await _go(wanted)
	actor.district.set_gate_open(id,false)
	await _step()
	if actor.district.nearest(actor.body.position).get("key")!="end_"+id or not actor.district.blocked(g[0]-g[1]*9.): _err("退出后未能重新封口")
	var host_probe:=walked-permission_start
	await _travel(second,true)
	await _travel(first,true)
	if which=="n": await _north(true)
	await _approach(which,true)
	if actor.body.position.distance_to(L.S)>.5: _err("无法回到入场地坪")
	if failures.is_empty():
		if not actor.home_gate.is_empty(): _err("归庭后仍有残留导航")
		pads[id]={"out_m":snappedf(outward,.01),"back_m":snappedf(walked-before-outward-host_probe,.01),"open_probe_m":snappedf(host_probe,.01),"open_margin_m":snappedf(approach,.001),"stop_xyz":[terminal.x,terminal.y,terminal.z],"distance_to_gate_m":snappedf(clearance,.001),"spawn_error_m":snappedf(actor.body.position.distance_to(L.S),.001)}
		print("关口实走并原路返回　",id," ",JSON.stringify(pads[id]))

func _links() -> void:
	stage="穿行三处岔口"
	await _approach("w")
	for id in ["ochre","salt","ink"]: await _travel(id)
	await _travel("wind",true)
	await _approach("e",true)
	if failures.is_empty() and actor.body.position.distance_to(L.S)<.5:
		passed["west_north_east"]=1
		print("长环回接　从南券口经西、北、东岔口回到南券口")
	stage="反向沿墨泉埂和扇盐古渡回接"
	await _approach("e")
	await _travel("wind")
	for id in ["ink","salt","ochre"]: await _travel(id,true)
	await _approach("w",true)
	if failures.is_empty() and actor.body.position.distance_to(L.S)<.5:
		passed["east_north_west"]=1
		print("逆向长环回接　从南券口经东、北、西岔口回到南券口")
	stage="高低廊短环"
	await _path([L.p(0,-58.5),L.p(-43,-58.5),L.p(-43,-61)])
	await _travel("wshelf")
	await _travel("bridge")
	await _travel("ebluff")
	await _path([L.p(43,-199),L.p(18,-199),L.p(18,-193)])
	await _travel("eglass",true)
	await _path([L.p(18,-58.5),L.p(43,-58.5),L.p(43,-61)])
	await _travel("eshelf")
	await _travel("bridge",true)
	await _travel("wbluff")
	await _path([L.p(-43,-199),L.p(-18,-199),L.p(-18,-193)])
	await _travel("wglass",true)
	await _path([L.p(-18,-58.5),L.p(0,-58.5),L.S])
	if failures.is_empty() and actor.body.position.distance_to(L.S)<.5:
		passed["bridge_and_gallery"]=1
		print("短环回接　外汀、桥面、东西沉廊均由步行连接")
	stage="反向外汀与两廊"
	for side:int in [-1,1]:
		var prefix:="w" if side<0 else "e"
		await _path([L.p(0,-58.5),L.p(18*side,-58.5),L.p(18*side,-61)])
		await _travel(prefix+"glass")
		await _path([L.p(18*side,-199),L.p(43*side,-199),L.p(43*side,-193)])
		await _travel(prefix+"bluff",true)
		await _travel(prefix+"shelf",true)
		await _path([L.p(43*side,-58.5),L.p(0,-58.5),L.S])
	if failures.is_empty() and actor.body.position.distance_to(L.S)<.5:
		passed["reverse_gallery"]=1
		print("逆向短环回接　两条沉廊、外汀北段和南段走回入口")

func execute() -> Dictionary:
	actor.profile_motion=true
	_joy(JOY_BUTTON_LEFT_SHOULDER,true)
	await _gate("D41_42","w","ochre","quarry")
	await _gate("D42_43","e","wind","conch")
	await _gate("D37_42","n","ebb","ice")
	if failures.is_empty(): await _links()
	_axis(Vector2.ZERO)
	_joy(JOY_BUTTON_LEFT_SHOULDER,false)
	var tally:=0.
	for value in segments.values(): tally+=value
	if failures.is_empty():
		if pads.size()!=3 or tally<6000.: _err("通口或去重里程未达标")
		for link in ["west_north_east","bridge_and_gallery","east_north_west","reverse_gallery"]:
			if not passed.has(link): _err("回接环未闭合 "+link)
		for r in actor.district.layout.roads:
			if not passed.has(r.id+"+") or not passed.has(r.id+"-"): _err("缺路段 "+r.id)
	costs.sort()
	if costs.is_empty(): costs.append(0)
	actor.profile_motion=false
	motion_costs.sort()
	if motion_costs.is_empty(): motion_costs.append(0)
	var report:={"scenario":"三关双向及长短回接","errors":failures,"actual_m":snappedf(walked,.001),"unique_m":snappedf(tally,.001),
		"unique_edges":segments.size(),"input_axes":motion_events,"input_buttons":button_events,"steps":num_ticks,
		"max_step_m":maximum_step,"max_floor_delta_m":maximum_error,"max_path_deviation_m":maximum_lateral,"max_air_ticks":longest_air,
		"emergency_resets":actor.recoveries-origin_recoveries,"address_visits":turns,"distinct_addresses":cells.size(),
		"gates":pads,"roads":observations,"route_counts":passed,"stations":stations,"simulation_s":snappedf(synthetic_time,.001),
		"wall_s":snappedf((Time.get_ticks_usec()-start_ticks)*.000001,.001),"sampled_static_bytes":peak_mem,
		"guest_physics_cpu_us":{"p50":motion_costs[motion_costs.size()/2],"p95":motion_costs[int(motion_costs.size()*.95)],"p99":motion_costs[int(motion_costs.size()*.99)],"max":motion_costs[-1]},
		"headless_step_wait_us":{"p50":costs[costs.size()/2],"p95":costs[int(costs.size()*.95)],"max":biggest_usec}}
	print("42 路网汇总　",JSON.stringify(report))
	if "--trace42" in OS.get_cmdline_user_args():
		print("42 轨迹列　物理步,累计毫米,岛内X毫米,Y毫米,Z毫米,当前路段")
		for row in traces: print("42 轨迹　",JSON.stringify(row))
		print("42 计程列　有向道路,无向边序号,起点投影毫米,终点投影毫米,本边向下取整毫米,完成物理步,路段两端岛内 XYZ 毫米")
		for row in ledger: print("42 计程　",JSON.stringify(row))
	return report
