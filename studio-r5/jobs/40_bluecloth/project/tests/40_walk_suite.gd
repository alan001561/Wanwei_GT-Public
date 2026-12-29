extends RefCounted
var host:SceneTree
## 实例化游戏同一胶囊。物理帧内连续推进，不切页传送，不在路点重设位置。
const Demo=preload("res://demo/40_guest.tscn")
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
var zone
var guest
var demo
var errors:=PackedStringArray()
var unique:={}
var travelled:={}
var sections:={}
var trace:=[]
var witness:=[]
var segment_log:=[]
var writing:=false
var samples:=0
var clearance:=0
var largest_error:=0.
var checkpoints:=0

func _fail(text:String) -> void:
	errors.append(text)
	print("实走失效  ",text)

func _rays(p:Vector3,key:String,side:String,stop:int) -> void:
	var upward:=p+Paths.ORIGIN+Vector3.UP*1.09
	var ray:=PhysicsRayQueryParameters3D.create(upward,upward-Vector3.UP*2.17,1)
	ray.hit_back_faces=true
	var hit:Dictionary=guest.get_world_3d().direct_space_state.intersect_ray(ray)
	samples+=1
	if hit.is_empty():
		if errors.size()<18:_fail("缺碰撞 %s"%str(p))
		return
	var err:=absf(float(hit.position.y)-(p.y+Paths.ORIGIN.y))
	largest_error=maxf(largest_error,err)
	var foot:=p+Paths.ORIGIN
	var overhead:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.08,foot+Vector3.UP*1.81,2)
	overhead.hit_back_faces=true
	var cover:Dictionary=guest.get_world_3d().direct_space_state.intersect_ray(overhead)
	clearance+=1
	if not cover.is_empty() and errors.size()<18:_fail("行走净高不足 %s %s"%[str(p),cover.collider.name])
	if writing:witness.append([key,side,stop,p.x,p.y,p.z,float(hit.position.y)-Paths.ORIGIN.y,err,guest.distance,guest.sweeps])
	if err>.048 and errors.size()<18:_fail("碰撞差 %.4f 米 %s"%[err,str(p)])

func _run(route:PackedVector3Array,key:String,forward:bool) -> bool:
	var pts:=route.duplicate()
	if not forward:pts.reverse()
	var side:="去" if forward else "回"
	var start:float=guest.distance
	if guest.position.distance_to(pts[0])>.075:
		_fail(key+side+" 起点未衔接 "+str(guest.position)+" / "+str(pts[0]))
		return false
	for i in range(1,pts.size()):
		var target:=pts[i]
		var from:Vector3=guest.position
		var length:float=guest.distance
		var delta:=Vector2(target.x-guest.position.x,target.z-guest.position.z)
		if delta.length()<.0003:continue
		var n:=maxi(1,ceili(delta.length()/3.75))
		for j in n:
			var to:=from.lerp(target,(j+1.)/n)
			guest.walk_delta(Vector2(to.x-guest.position.x,to.z-guest.position.z),false)
			if Vector2(to.x-guest.position.x,to.z-guest.position.z).length()>.053:
				_fail("%s%s 站点%d/%d 目标%s 停在%s 扫掠%d 接触%d 支承拒绝%d"%[key,side,i,j,str(to),str(guest.position),guest.sweeps,guest.contacts,guest.rejected])
				return false
			_rays(guest.position,key,side,i)
		if i%9==0 or i==pts.size()-1:
			zone.set_traveller(guest.global_position,atan2(-delta.x,-delta.y),true)
			trace.append([key,side,i,guest.position.x,guest.position.y,guest.position.z,guest.distance])
			checkpoints+=1
		var s:float=guest.distance-length
		var a:=(pts[i-1].snapped(Vector3.ONE*.01))
		var b:=(target.snapped(Vector3.ONE*.01))
		travelled[str(a)+"|"+str(b)]=s
		if i%47==0:await host.physics_frame
	var actual:float=guest.distance-start
	sections[key+side]=actual
	print("实走 ",key,side," %.3f 米，终点 "%actual,guest.position)
	return true

func _barrier(gate:String) -> void:
	# 在封口前继续行走至实际受阻，再掉头退回接应点。独立旅程不打开外口。
	var saved:Vector3=guest.position
	var center:Vector3=Paths.GATES[gate][0]
	var outward:Vector3=Paths.GATES[gate][1]
	var stopped_before:int=guest.rejected
	guest.walk_delta(Vector2(outward.x,outward.z)*3.26,false)
	var depth:float=(center-guest.position).dot(outward)
	if depth<10.425 or depth>10.68 or guest.rejected==stopped_before:_fail(gate+" 止行距离 "+str(depth))
	var rejected:int=guest.rejected
	guest.walk_delta(Vector2(outward.x,outward.z)*1.72,false)
	if guest.rejected<=rejected or (center-guest.position).dot(outward)<10.42:_fail(gate+" 重复向外越界")
	guest.walk_delta(Vector2(saved.x-guest.position.x,saved.z-guest.position.z),false)
	if guest.position.distance_to(saved)>.011:_fail(gate+" 临界退回失败")
	print("40 ",gate," 两次抵住拦绳，足心止于距界 %.4f 米，原地掉头误差 %.5f 米"%[depth,guest.position.distance_to(saved)])

func _tap(key:Key) -> void:
	for down:bool in [true,false]:
		var press:=InputEventKey.new()
		press.keycode=key
		press.physical_keycode=key
		press.pressed=down
		Input.parse_input_event(press)
		Input.flush_buffered_events()

func _visit(gate:String) -> void:
	# 到达交互半径以后依旧只用演示层输入，不直改导航或门状态。
	demo.drive_frame(1./60.)
	var label:String=demo.current_prompt()
	if not label.contains("标出回程"):_fail(gate+" 无返程提示 "+label)
	var guide=demo.guide
	var before:Dictionary=zone.snapshot()
	_tap(KEY_E)
	if demo.last_signal.get("id","")!="wayback" or guide.TARGETS[guide.target]!="return":_fail(gate+" E 未标出回程")
	var back:float=guide.remaining
	if back<2100. or guide.route.is_empty() or guide.route[-1]!=Vector3(0.,0.,7.):_fail(gate+" 缺少实地回程路线")
	_tap(KEY_G)
	if guide.TARGETS[guide.target]!="free" or not guide.route.is_empty():_fail(gate+" 返程不可取消")
	_tap(KEY_E)
	if zone.snapshot()!=before or zone.floor_data.opened[gate] or guide.TARGETS[guide.target]!="return":_fail(gate+" 重按改写任务或启门")
	print("40 ",gate," 终点按键 ",label,"，E 引导 %.2f 米，G 取消后再次 E 回标，口保持关闭"%back)

func _write(name:String,header:Array,rows:Array) -> void:
	var f:=FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../proof/"+name).simplify_path(),FileAccess.WRITE)
	if f==null:
		_fail("无法写入 "+name)
		return
	f.store_csv_line(PackedStringArray(header))
	for row:Array in rows:
		var rec:=PackedStringArray()
		for value in row:rec.append(str(value))
		f.store_csv_line(rec)
	f.close()

func run(tree:SceneTree) -> bool:
	host=tree
	writing=OS.get_cmdline_user_args().has("--record40")
	demo=Demo.instantiate()
	demo.testing=true
	host.root.add_child(demo)
	demo.set_physics_process(false)
	zone=demo.district
	zone.set_process(false)
	guest=demo.walker
	await host.physics_frame
	await host.physics_frame
	var started:=Time.get_ticks_msec()
	var paths:Dictionary=zone.floor_data.walks
	for gate:String in ["D39_40","D40_45"]:
		for j in 5:
			if demo.guide.TARGETS[demo.guide.target]==gate:break
			_tap(KEY_G)
		if demo.guide.TARGETS[demo.guide.target]!=gate or demo.guide.remaining<2100.:_fail(gate+" 出发选路失败")
		var route:PackedVector3Array=paths[gate]
		if not await _run(route,gate,true):break
		var options:Array=zone.available(guest.global_position)
		if options.is_empty() or options[0].kind!="end":_fail(gate+" 终点交互缺失")
		else:_visit(gate)
		_barrier(gate)
		if not await _run(route,gate,false):break
		if guest.position.distance_to(Vector3.ZERO)>.035:_fail(gate+" 未返回入口")
	if errors.is_empty():
		for i in [5,6]:
			# 避免人为跳到一个分支，所有进入路线也实际走完并单列。
			var west:PackedVector3Array=paths.D39_40
			var gallery:PackedVector3Array=paths.gallery
			var end:Vector3=zone.floor_data.trails[1 if i==5 else 0].p[-1]
			var idx:=west.find(end)
			var enter:=west.slice(0,idx+1)
			if not await _run(enter,"往分岔"+str(i),true):break
			var branch:PackedVector3Array=paths.aqueduct if i==5 else gallery
			if not await _run(branch,"引渠" if i==5 else "上廊",i==5):break
			if not await _run(branch,"引渠" if i==5 else "上廊",i!=5):break
			if not await _run(enter,"往分岔"+str(i),false):break
	if errors.is_empty():
		var to_bank:=PackedVector3Array([Vector3.ZERO,Vector3(0,0,-15),Vector3(-27.5,0,-15)])
		if await _run(to_bank,"往溪岸",true) and await _run(paths.canal,"下穿",true) and await _run(paths.canal,"下穿",false):
			await _run(to_bank,"往溪岸",false)
	# 只取已双向实测的七条主支线。排除全市街、边口末段、下穿、连接段、去重后的反向复走。
	var verified:=0.
	if errors.is_empty():
		for item:Dictionary in zone.floor_data.trails:
			var path:PackedVector3Array=item.p
			var length:=0.
			for j in range(1,path.size()):
				var a:=path[j-1].snapped(Vector3.ONE*.01)
				var b:=path[j].snapped(Vector3.ONE*.01)
				var token:=str(a)+"|"+str(b) if a<b else str(b)+"|"+str(a)
				if unique.has(token):continue
				var ab:=str(a)+"|"+str(b)
				var ba:=str(b)+"|"+str(a)
				if not travelled.has(ab) or not travelled.has(ba):
					_fail("未覆盖双向 "+token)
					continue
				var flat:=Vector2(path[j].x-path[j-1].x,path[j].z-path[j-1].z).length()
				flat=minf(flat,minf(travelled[ab],travelled[ba]))
				unique[token]=flat
				if writing:segment_log.append([item.id,j,a.x,a.y,a.z,b.x,b.y,b.z,travelled[ab],travelled[ba],flat])
				length+=flat
			print("双向复核，去重水平投影下界 ",item.id," %.3f"%length)
			verified+=length
		if verified<6000.:_fail("去重超过六公里未达")
	print("40 双向实走 | 去重水平下界 %.3f m | 总移动 %.3f m | 扫掠 %d | 最大单步 %.5f m | 物理射线 %d | 最大离面偏差 %.6f m | 记录站 %d | 耗时 %d ms"%[verified,guest.distance,guest.sweeps,guest.peak_step,samples,largest_error,checkpoints,Time.get_ticks_msec()-started])
	print("40 岩道、屋面与拦杆碰撞三角 ",zone.floor_data.wall_faces,"，另查行走净高射线 ",clearance)
	if writing and errors.is_empty():
		_write("40_walk.csv",["行程","向","站","入口相对X","入口相对Y","入口相对Z","累计实际米"],trace)
		_write("40_support.csv",["行程","向","站","相对X","脚底相对Y","相对Z","碰撞相对Y","绝对误差米","累计实际米","累计扫掠"],witness)
		_write("40_edges.csv",["主支路","站","起X","起Y","起Z","终X","终Y","终Z","正向实际米","逆向实际米","去重水平下界米"],segment_log)
	print("40 实走缺陷 ",errors)
	demo.queue_free()
	await host.process_frame
	return errors.is_empty()
