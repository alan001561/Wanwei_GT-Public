extends SceneTree

## 保持连续落脚的整区去回。计量使用去重后的实测分段，回走、支路公共段与原地调整不重计。
const REGION := preload("res://districts/glass_deep/36_slatequay/module.tscn")
const BODY := preload("res://demo/36_walker.gd")
const DT := 1.0/45.0
var area
var actor
var failures := 0
var ticks := 0
var legs := {}
var casts := 0
var worst := 0.0
var travel := 0.0
var last_ray_distance := -10.0
var measured := 0.0
var tracing := PackedStringArray(["时步,岛内X,岛内Y,岛内Z,水平累计米,射线差米,街段"])
var label := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		if failures<8:
			print("失配 ",reason,"，位置 ",actor.global_position-area.BASE)
		failures+=1

func cast_now() -> void:
	var p: Vector3=actor.global_position
	var y:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.325,p-Vector3.UP*.477,1)
	var hit: Dictionary=actor.get_world_3d().direct_space_state.intersect_ray(y)
	casts+=1
	if hit.is_empty():
		check(false,"落脚物理面缺失")
		return
	var diff: float=absf(hit.position.y-p.y)
	worst=maxf(worst,diff)
	check(diff<.004,"射线差米 %.6f"%diff)
	tracing.append("%d,%.4f,%.4f,%.4f,%.4f,%.6f,%s"%[ticks,p.x,p.y,p.z,actor.odometer,diff,label])
	last_ray_distance=actor.odometer

func steer(next: Vector3, stop: bool) -> bool:
	var stall:=0
	for j in range(1800):
		var p: Vector3=actor.global_position-area.BASE
		var vector:=next-p
		vector.y=0.0
		var gap:=vector.length()
		if gap<.185 and not stop:
			return true
		if gap<.108 and actor.velocity.length()<.15:
			return true
		var move:=vector.normalized()
		if stop:
			move*=minf(1.0,sqrt(29.0*gap)/actor.FAST) if gap>.03 else 0.0
		var before: float=actor.odometer
		actor.advance(move,true,DT)
		ticks+=1
		if actor.odometer-before<.0001:
			stall+=1
		else:
			stall=0
		if actor.odometer-last_ray_distance>=5.1:
			cast_now()
		if stall>24:
			break
	check(false,"去往 %s 停步 %s"%( [str(next),actor.hit] ))
	return false

func link(a: String,b: String, measure: bool) -> bool:
	label=a+"-"+b
	var curve: PackedVector3Array=area._links[a+"/"+b]
	var length0: float=actor.odometer
	var projected:=0.0
	for i in range(1,curve.size()):
		var delta:=curve[i]-curve[i-1]
		projected+=Vector2(delta.x,delta.z).length()
		var brake:=i==curve.size()-1
		if not brake:
			var next:=curve[i+1]-curve[i]
			brake=delta.normalized().dot(next.normalized())<.61
		if not steer(curve[i],brake):
			return false
	cast_now()
	var length_m: float=actor.odometer-length0
	var key:=a+"/"+b if a<b else b+"/"+a
	var count:=0.0
	if measure and not legs.has(key):
		# 去除每段两端各五米，即使两条不同道路共用街心也不计。
		count=maxf(0,minf(length_m,projected)-10.0)
		legs[key]=count
		measured+=count
	print("路段 ",label,"　实走 %.3f 米　保守计入 %.3f 米"%[length_m,count])
	check(absf(projected-length_m)<maxf(.35,projected*.0065),"区段偏离 "+label)
	return true

func walk(seq: Array) -> bool:
	for j in range(1,seq.size()):
		var a: String=seq[j-1]
		var b: String=seq[j]
		if not link(a,b,(a.begins_with("fork_") or b.begins_with("fork_"))):
			return false
		if b.begins_with("D36_"):
			check(area.interact(actor.global_position)=="guide","关闭终点能交互 "+b)
			var route: PackedVector3Array=area.guide_line(actor.global_position)
			check(route.size()>10 and route[-1].distance_to(Vector3(-6,0,2))<.001,"返程引导 "+b)
			var out:=Vector3.RIGHT if b=="D36_37" else Vector3.BACK
			for k in range(22):
				actor.advance(out,true,DT)
			check(actor.hit==b,"禁止走空 "+b)
			for k in range(15):
				actor.advance(Vector3.ZERO,false,DT)
			check(steer(area._points[b],true),"末段掉头")
		if b=="home":
			check(actor.global_position.distance_to(area.BASE)<.161,"回到出生点")
		if failures>8:return false
	return true

func _run() -> void:
	area=REGION.instantiate()
	root.add_child(area)
	actor=BODY.new()
	root.add_child(actor)
	actor.start(area,area.BASE)
	await physics_frame
	await physics_frame
	do_long()
	quit(0 if failures==0 else 1)

func do_long() -> void:
	var start:=Time.get_ticks_usec()
	var completed:=walk(["home","quay","alley","split","rise","landing","fork_e","D36_37","fork_e","fork_s","D36_41","fork_s","pier","home"])
	if completed:
		completed=walk(["home","pier","fork_s","D36_41","fork_s","fork_e","D36_37","fork_e","landing","rise","rainhall","split","alley","quay","home"])
	if completed:
		completed=walk(["home","quay","tow","under","pier","under","tow","quay","home"])
	check(completed and legs.size()==5 and measured>=6000,"五段非重合路线须达六公里")
	var elapsed: float=(Time.get_ticks_usec()-start)*.000001
	print("去重水平实走保守 %.3f 米，含往返总平距 %.3f 米，脚步 %d，推进 %d 帧，落脚射线 %d，最大差 %.6f 米，异常 %d"%[measured,actor.odometer,actor.walked_steps,ticks,casts,worst,failures])
	print("无窗口逻辑批测 %.3f 秒，静态内存峰值 %d 字节，不代表 GPU 帧时或手机性能。"%[elapsed,OS.get_static_memory_peak_usage()])
	var dir:="res://.slatequay36/test36_trace/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file:=FileAccess.open(dir+"36_travel.csv",FileAccess.WRITE)
	if file:
		file.store_string("\n".join(tracing)+"\n")
		file.close()
