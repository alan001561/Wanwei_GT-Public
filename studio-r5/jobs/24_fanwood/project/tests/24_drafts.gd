extends SceneTree
## 独立物理工况。各次从相应风口绑定胶囊，不计入任何实走长度。
const Scene=preload("res://districts/glass_deep/24_fanwood/module.tscn")
const Zone=preload("res://districts/glass_deep/24_fanwood/24_module.gd")
const Body=preload("res://demo/24_body.gd")
const Motor=preload("res://districts/glass_deep/24_fanwood/24_motion.gd")
const A=Motor.A
const Geo=Motor.Geo
const CASES:=["顺风","逆风起步","空中逆风","松手","撞崖","低帧","空中重进","失焦"]
var z:Zone
var body:Body
var motor:Motor
var start:=0
var runs:=0
var steps:=0
var probes:=0
var max_step:=0.
var entries:=0
var exits:=0
var status:=""
var faults:=PackedStringArray()
var first_foot:=Vector3.INF
var last_safe:=Vector3.INF
var high:=0.
var landed:=Vector3.INF
var down_step:=0
var landed_clear:=false
var foot_before:=Vector3.INF

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if start>0 and Time.get_ticks_msec()-start>120000:
		printerr("失败  风道超时 ",status)
		quit(3)
	return false

func _fault(msg:String) -> bool:
	faults.append(status+" "+msg)
	printerr("失败  ",status,"  ",msg,"  足点 ",motor.feet,"  高 ",motor.lift,"  碰撞 ",motor.bump_count,"  临边 ",motor.edge_count,"  卡滞 ",motor.snags)
	return false

func _on_up(where:Vector3) -> void:
	entries+=1
	first_foot=where

func _on_down(where:Vector3) -> void:
	exits+=1
	landed=where
	down_step=motor.sample_count
	landed_clear=where.distance_to(body.position)<.001 and not z.blocked(where) and absf(z.floor_height(where)-where.y)<.003

func _bind(p:Vector3) -> void:
	motor=Motor.new()
	motor.takeoff.connect(_on_up)
	motor.touchdown.connect(_on_down)
	motor.bind(z,body)
	motor.reseat(p)
	foot_before=motor.feet
	first_foot=Vector3.INF
	last_safe=z.bag.safe
	landed=Vector3.INF
	landed_clear=false
	down_step=0
	entries=0
	exits=0
	high=0.

func _frame(dt:float,direction:Vector3,button:bool,rush:=false) -> bool:
	var previous:=motor.sample_count
	var was_safe:=z.bag.safe
	motor.move(dt,direction,button,rush)
	var n:=motor.sample_count-previous
	var f:=motor.feet
	var delta:=foot_before.distance_to(f)
	steps+=n
	var h:=motor.land_y
	if n!=ceili(dt/Motor.STEP) or delta>.295*n or motor.recovery_count or not A.owns(f):
		return _fault("步长/补帧/边界异常 "+str([n,delta,motor.recovery_count]))
	max_step=maxf(max_step,delta/n)
	var floor_p:=Vector3(f.x,h,f.z)
	if f.distance_to(body.position)>.001 or absf(f.y-motor.lift-h)>.0021 or absf(z.floor_height(floor_p)-h)>.003:
		return _fault("层面、实体胶囊或升力不一致")
	var query:=PhysicsRayQueryParameters3D.create(floor_p+Vector3.UP*.68,floor_p-Vector3.UP*.68,1)
	query.hit_back_faces=true
	var hit:=root.world_3d.direct_space_state.intersect_ray(query)
	probes+=1
	if hit.is_empty() or absf(hit.position.y-h)>.015:
		return _fault("脚下真实路床射线异常 "+str(floor_p))
	if not motor.sailing and motor.lift==0.:
		if z.blocked(f) or z.bag.safe.distance_to(f)>.003: return _fault("着陆没有足够站立空间")
		last_safe=z.bag.safe
	elif n==1 and z.bag.safe!=was_safe: return _fault("空中写入了悬空存点")
	high=maxf(high,motor.lift)
	foot_before=f
	return true

func _closest(road:Dictionary,p:Vector3) -> float:
	var best:=INF
	var along:=0.
	for i in road.p.size()-1:
		var v:=Geometry3D.get_closest_point_to_segment(p,road.p[i],road.p[i+1])
		var d:=p.distance_squared_to(v)
		if d<best:
			best=d
			along=road.len[i]+v.distance_to(road.p[i])
	return along

func _walk_out(w:Dictionary) -> float:
	# 先让惯性衰减，再循地面折回八米。落在风尾平台时先沿平台弦回到路心。
	for i in 30:
		if not _frame(Motor.STEP,Vector3.ZERO,false): return -1.
		if motor.velocity.is_zero_approx(): break
	var old:=motor.feet
	var s:=_closest(w.road,old)
	var signum:=-1. if s>10. else 1.
	var dest:=z.land.sample(w.road,s+signum*9.3)
	for i in 240:
		var p:=motor.feet
		var here:=_closest(w.road,p)
		var delta:Vector3=dest.p-p
		if Geo.flat(delta).length()<.52: break
		var next:=z.land.sample(w.road,here+signum*minf(absf(here-s-signum*9.3),2.65))
		if not _frame(Motor.STEP,Geo.flat(next.p-p).normalized(),false): return -1.
		if motor.sailing or motor.lift!=0.: return -1.
	var walked:=old.distance_to(motor.feet)
	if walked<7.85 or motor.feet.distance_to(dest.p)>.64: return -1.
	return walked

func _run(w:Dictionary,which:String) -> bool:
	status="%02d %s %s"%[w.id+1,w.name,which]
	var initial:=z.land.sample(w.road,lerpf(w.f,w.t,.065 if which!="逆风起步" else .46))
	_bind(initial.p)
	var dt:=.125 if which=="低帧" else Motor.STEP
	var previous_steps:=steps
	var launched:=false
	var fired:=false
	var lateral:=Vector3.ZERO
	var last_dir:Vector3=initial.d
	var phase:=0.
	var peak_progress:=0.
	var low_progress:=1.
	var max_drop:=0.
	var was_descending:=false
	var hit_in_air:=false
	for i in ceili(31./dt):
		var field:=z.land.wind_at(motor.feet)
		var wish:=Vector3.ZERO
		var hold:=true
		if not field.is_empty():
			last_dir=field.d
			if motor.sailing:
				peak_progress=maxf(peak_progress,field.q)
				low_progress=minf(low_progress,field.q)
		if which=="逆风起步":
			wish=-last_dir
		elif not fired and motor.sailing and motor.lift>=w.height*(.93 if which=="撞崖" and w.id!=1 else .61):
			fired=true
			lateral=Geo.side(last_dir)
			if which=="空中重进":
				var snapshot:=z.snapshot()
				var old:=motor.feet
				if first_foot.distance_to(last_safe)>.003: return _fault("起飞前最后安全点丢失")
				z.restore(snapshot)
				motor.resume()
				if motor.sailing or motor.lift>0. or motor.feet.distance_to(last_safe)>.002 or not z.last_report.is_empty() or z.blocked(motor.feet):
					return _fault("空中恢复未回到安全面")
				print("空中存点  ",w.name,"  空中 ",old,"  保存并恢复 ",motor.feet)
				foot_before=motor.feet
				break
			if which=="失焦": motor.release()
		if which=="撞崖" and not fired and w.id!=1: wish=Geo.side(last_dir)
		if fired:
			match which:
				"空中逆风":
					wish=-last_dir
					if not motor.sailing: wish=Vector3.ZERO
				"松手","失焦": hold=false
				"撞崖":
					wish=lateral
					hold=false
		var old_height:=motor.lift
		var contacts:=motor.bump_count+motor.edge_count
		if not _frame(dt,wish,hold,which=="撞崖"): return false
		if which=="撞崖" and motor.bump_count+motor.edge_count>contacts and old_height>.2:
			hit_in_air=true
			if not fired:
				fired=true
				lateral=Geo.side(last_dir)
		launched=launched or motor.sailing
		phase+=dt
		max_drop=maxf(max_drop,(old_height-motor.lift)/dt)
		if motor.sailing and motor.lift<old_height and motor.lift<high*.9: was_descending=true
		if which=="逆风起步" and phase>=.78: break
		if launched and not motor.sailing and motor.lift<=0.: break
	if which=="逆风起步":
		if entries or exits or launched or high!=0. or (motor.feet-initial.p).dot(initial.d)>-2.:
			return _fault("逆风起步被吹离地或没有退路")
	else:
		if not launched or entries!=1 or not fired or motor.lift>0. or motor.sailing:
			return _fault("未完成一次风程")
		if which=="空中重进":
			if exits!=0: return _fault("恢复被误报为正常着陆")
		elif exits!=1 or not landed_clear or landed.distance_to(motor.feet)>.295*(motor.sample_count-down_step)+.002:
			return _fault("落地回声次数或脚点不符 "+str([exits,landed_clear,landed,motor.sample_count-down_step]))
		if which in ["顺风","低帧"] and (not was_descending or peak_progress<.87 or high<w.height*.86 or low_progress>.18):
			return _fault("缺完整的渐升、持平、降风 "+str([low_progress,peak_progress,high,was_descending]))
		if which=="撞崖" and not hit_in_air: return _fault("没有形成实际空中临崖接触")
		if max_drop>4.71: return _fault("下降速度突变")
	var exit_point:=motor.feet
	var hits:=motor.bump_count
	var sides:=motor.edge_count
	var retreat:=_walk_out(w)
	if retreat<0.: return _fault("徒步退路不足八米或卡死")
	if motor.recovery_count or z.blocked(motor.feet) or not A.owns(motor.feet): return _fault("退路不安全")
	print("工况  ",status,"  峰高 %.3f  最大降速 %.3f  触沿 %d  实体阻拦 %d  起落 %d/%d  终点 "%[high,max_drop,sides,hits,entries,exits],exit_point,
		"  无风步行 %.3f 米  子步 %d  恢复 %d  受阻停步 %d"%[retreat,steps-previous_steps,motor.recovery_count,motor.snags])
	runs+=1
	return true

func _exercise() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	start=Time.get_ticks_msec()
	z=Scene.instantiate()
	body=Body.new()
	root.add_child(z)
	root.add_child(body)
	await physics_frame
	await physics_frame
	z.set_physics_process(false)
	print("隔离工况  使用真实路床与 1.78 米胶囊  常规 60 Hz  低帧外步 8 Hz  最大子步 1/60 秒  不计里程")
	for w:Dictionary in z.land.winds:
		for c:String in CASES:
			_run(w,c)
			await physics_frame
			OS.delay_msec(8)
	z.queue_free()
	body.queue_free()
	await process_frame
	await process_frame
	print("风道汇总  通过 ",runs,"/48  异常 ",faults.size(),"  子步 ",steps,"  脚下射线 ",probes,"  每子步平均位移最大 %.5f 米"%max_step,"  引擎静态峰值字节 ",OS.get_static_memory_peak_usage())
	var ok:=runs==48 and faults.is_empty()
	if ok: print("24_fanwood 风道通过")
	quit(0 if ok else 1)
