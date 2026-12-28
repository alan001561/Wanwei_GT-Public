extends "res://tests/16_route_test.gd"

# 由出生点连续步行。两次外口交互均跟随试玩路标回井台。分段首过只计一次。
var seen_edges := {}
var single_pass := 0.0
var measured := 0.0
var longest_drift := 0.0
var visited_cells := {}
var largest_population := 0

func sample() -> void:
	visited_cells[Plan.cell(g.pivot.position)]=true
	var land=g.district.land
	largest_population=maxi(largest_population,land.visible_items.size())
	note_resources()

func stride_toward(dest: Vector3) -> void:
	move_toward_local(dest)
	if frames%90==0:
		sample()

func line(segments: Array,label: String,credit:=false) -> bool:
	var begin: float=g.travel
	key(KEY_SHIFT,true)
	for k in range(1,segments.size()):
		var a: Vector3=segments[k-1]
		var b: Vector3=segments[k]
		var traveled: float=g.travel
		var delta: float=a.distance_to(b)
		var limit:=ceili(145.0+delta*13)
		for j in limit:
			if g.pivot.position.distance_to(Plan.SPAWN+b)<.28:
				break
			stride_toward(b)
			var user: Vector3=g.pivot.position-Plan.SPAWN
			var distance:=user.distance_to(Geometry3D.get_closest_point_to_segment(user,a,b))
			if credit:
				longest_drift=maxf(longest_drift,distance)
			if frames%300==0:
				await process_frame
		if g.pivot.position.distance_to(Plan.SPAWN+b)>=.28:
			check(false,label+" 未到达第 "+str(k)+" 点 "+str(b))
			return false
		if credit:
			var pair:=[a,b] if a<b else [b,a]
			check(not seen_edges.has(pair),"重复计入的区段")
			if not seen_edges.has(pair):
				seen_edges[pair]=true
				single_pass+=delta
				measured+=g.travel-traveled
	stop()
	sample()
	print(label," · ",segments.size()-1," 段，输入行走 %.2f 米，落脚 "%(g.travel-begin),where())
	return errors==0

func return_home(id: String) -> bool:
	var spec: Array=Plan.GATES[id]
	var goal: Vector3=spec[0]
	var out: Vector3=spec[1]
	var end_name:="16_cloudwell/end/"+id
	key(KEY_SHIFT,true)
	for i in 75:
		stride_toward(goal)
	stop()
	var delta: Vector3=goal+Plan.SPAWN-g.pivot.position
	check(delta.dot(out)>10.45 and delta.dot(out)<10.65,"闭口拦住快行 "+id)
	check(g.nearest.get("id")==end_name and not g.district.surface.gate_flags[id],"关闭的旅途终点 "+id)
	use("home")
	check(g.guiding and g.guide.id=="16_cloudwell/return","返程提示")
	print(id," 闭口折返 · 余距 %.3f 米，路标 %.2f 米，首向朝内 "%[delta.dot(out),g.guide.distance],(g.guide.p-g.pivot.position).dot(out)<0)
	var start: float=g.travel
	key(KEY_SHIFT,true)
	var best: float=g.guide.distance
	var slow:=0
	for i in 29000:
		if g.nearest.get("kind")=="return" and g.guide.distance<1.15:
			stop()
			check(g.nearest.get("kind")=="return" and not w.joined,"不接水可返程")
			print(id," 循路回井台 · %.2f 米，终点 "%(g.travel-start),where())
			tap(KEY_R)
			return errors==0
		stride_toward(g.guide.p-Plan.SPAWN)
		if frames%300==0:
			await process_frame
		if g.guide.distance<best-.4:
			best=g.guide.distance
			slow=0
		else:
			slow+=1
		if slow>240:
			break
	check(false,"未跟随路标回到井台 "+id+" 目标 "+str(g.guide.p-Plan.SPAWN)+" 剩余 "+str(g.guide.distance))
	return false

func circuit() -> void:
	sample()
	var east: Array=Plan.ROADS.east.duplicate()
	var south: Array=Plan.ROADS.south.duplicate()
	var cut: Array=Plan.ROADS.cut.duplicate()
	var main: Array=Plan.ROADS.main.slice(0,13)
	var approach_east: Array=main+Plan.ROADS.p3.slice(2)
	if not await line(approach_east,"井台至分粮牌"):
		return
	if not await line(east,"东路首过",true) or not await return_home("D16_17"):
		return
	if not go(Vector3.ZERO,"返回出生点"):
		return
	if not await line(south,"南路首过",true) or not await return_home("D16_21"):
		return
	if not go(Vector3.ZERO,"回程接入"):
		return
	var a:=south.find(cut[-1])
	var b:=east.find(cut[0])
	check(a>0 and b>0,"横穿路支点")
	if not await line(south.slice(0,a+1),"由南路至岔口"):
		return
	cut.reverse()
	if not await line(cut,"两条长路间横穿",true):
		return
	tap(KEY_R)
	check(g.guide.id=="16_cloudwell/return","岔口返程")
	key(KEY_SHIFT,true)
	if not follow("16_cloudwell/return",17000):
		return
	check(g.nearest.get("kind")=="return" and not w.joined,"全程未接水即可返程")
	check(single_pass>=6000 and measured>=6000,"实走去重距离")
	check(longest_drift<.70,"长路最大偏差")
	check(visits==["home","home"],"两次返程事件")
	print("分段去重 · ",seen_edges.size()," 段，标线 %.3f 米，首趟输入累计 %.3f 米，偏离最大 %.3f 米"%[single_pass,measured,longest_drift])

func test() -> void:
	before_visitor=fingerprint()
	var start:=Time.get_ticks_msec()
	await spawn()
	await circuit()
	check(before_visitor==fingerprint(),"访客卷不变")
	print("模拟输入连续步行 · ",frames," 帧，",injections," 次事件，含折返 %.2f 米，最大单步 %.4f 米"%[g.travel,largest],"，寻址 ",visited_cells.size()," 格")
	report_resources()
	print("沿路挂接网格 ",mounted.models.size(),"，单次采样普通网格节点最多 ",largest_population,"，无窗口峰值 %.2f MiB"%(OS.get_static_memory_peak_usage()/1048576.0))
	print("长路检查 ",checks,"，失败 ",errors,"，用时 ",Time.get_ticks_msec()-start," 毫秒，访客卷不变 ",before_visitor==fingerprint())
	await release_scene()
	quit(1 if errors else 0)
