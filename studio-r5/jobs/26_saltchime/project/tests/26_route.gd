extends RefCounted

const Steps = preload("res://demo/26_steps.gd")
const Diary = preload("res://demo/26_diary.gd")
var walker: CharacterBody3D
var region: Node3D
var notes := []
var checks := 0
var max_gap := 0.
var max_rise := 0.
var samples := 0
var logged := {}
var track_id := ""
var unique_length := 0.
var traced_cells := {}
var pages := {}
var ray_count := 0
var max_ray_delta := 0.

func start(parent: Node, obj: Node3D) -> void:
	region = obj
	walker = Steps.new()
	walker.setup(region)
	parent.add_child(walker)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		notes.append(message)
		printerr("失败 · ",message)

func walk(target: Vector3, label: String, streaming: bool = false) -> bool:
	var budget := 20+ceili(target.distance_to(walker.feet())/.128)
	var left := 0.
	var now: Vector3 = walker.feet()
	for time in budget:
		var move := target-now
		move.y = 0
		left = move.length()
		if left < .011:
			return true
		var before := now
		var advance: float = walker.go(move.limit_length(.231))
		now = walker.feet()
		samples += 1
		if track_id!="":
			var ix := Vector3i(floori(now.x/2.),floori(now.y/2.),floori(now.z/2.))
			if not traced_cells.has(ix):
				traced_cells[ix] = track_id
			if traced_cells[ix]==track_id:
				unique_length+=advance
		pages[Vector2i(floori((now.x+16384.)/256.),floori((now.z+16384.)/256.))] = true
		if samples%14 == 0:
			var params := PhysicsRayQueryParameters3D.create(now+Vector3.UP*.72,now-Vector3.UP*.78,1)
			var hit := walker.get_world_3d().direct_space_state.intersect_ray(params)
			ray_count += 1
			if hit.is_empty():
				check(false,label+" 踩面射线落空 "+str(now))
				return false
			var gap := absf(hit.position.y-region.floor_height(now))
			max_ray_delta = maxf(gap,max_ray_delta)
			if gap>.012:
				check(false,label+" 物理与查询高度差 "+str(gap)+" "+str(now))
				return false
		max_gap = maxf(max_gap,absf(now.y-region.floor_height(now)))
		max_rise = maxf(max_rise,absf(now.y-before.y))
		if streaming and samples%42 == 0:
			region.set_focus(now)
		if advance<.0002 or now.distance_squared_to(before)<.00000002:
			break
	check(false,label+" 受阻 "+str(now-region.HOME)+" 目标 "+str(target-region.HOME)+" 剩余 "+str(left))
	return false

func trip(points: Array, label: String) -> bool:
	for q in points:
		if not walk(region.HOME+Vector3(q[0],0,q[1]),label):
			return false
	return true

func work(what: String, item: int = 0) -> void:
	var result: Dictionary = region.interact(walker.feet(),what,item,region.workshop.s.serial+1)
	check(result.ok,what+" "+str(result))

func short_route() -> void:
	var store := Diary.new("26_short_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	check(store.inspect(region).is_empty() and store.faults.is_empty(),"缺档新开")
	if not trip([[-7.,1.1]],"泉眼"):
		return
	work("draw")
	if not trip([[-6.28,-1.3],[-7.,-5.41]],"燕尾池"):
		return
	work("cut")
	work("pour")
	region.advance_time(9.25)
	var mid: Dictionary = region.snapshot()
	check(store.write(region,walker.feet(),.7),"蒸发存档")
	work("reverse")
	check(store.write(region,walker.feet(),.7),"逆倒存档")
	var latest := store.resume_from_disk(region)
	check(not latest.is_empty() and region.workshop.s.pail==37,"正常重载")
	var path := store._path(2)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var bad: Dictionary = JSON.parse_string(data.data)
	bad.state.ponds[0].erase("mark")
	data.data = JSON.stringify(bad)
	data.sha256 = data.data.sha256_text()
	var writer := FileAccess.open(path,FileAccess.WRITE)
	writer.store_string(JSON.stringify(data))
	writer.close()
	var recovered := store.resume_from_disk(region)
	print("故障档回读 · ",store.faults," · 回到第 ",store.generation," 槽次")
	check(not recovered.is_empty() and region.snapshot()==mid and str(store.faults).contains("ponds/0/mark"),"隔离档缺字段恢复")
	region.advance_time(11.75)
	work("rake")
	# 退水后穿过池心，从另一岸上来。
	if not trip([[-7.,-11.],[0.,-11.],[3.,-9.],[11.,-9.],[11.,-13.78]],"干池到盐锅"):
		return
	work("build")
	work("cook")
	region.advance_time(4.)
	work("lift")
	if not trip([[11.,-8.],[23.5,-8.],[23.5,-12.63]],"菜棚"):
		return
	work("pick")
	if not trip([[23.5,-8.],[36.3,-8.],[37.36,-16.12]],"瓮房"):
		return
	work("pickle")
	if not trip([[36.4,-8.],[31.,1.],[3.,2.],[-7.8,5.],[-7.8,11.4]],"带回路口"):
		return
	work("serve")
	if not trip([[-7.8,6.],[0.,7.5]],"归程石"):
		return
	check(store.write(region,walker.feet(),.61),"完成存档")
	var complete: Dictionary = region.snapshot()
	region.restore(region.workshop.fresh())
	check(region.workshop.s.sold[0]==0,"新档隔离")
	check(store.resume_from_disk(region).feet==walker.feet() and region.snapshot()==complete,"成品回读")
	check(region.art.season.plate0 and region.art.season.mark0 and not region.art.season.brine0,"摊面与水痕")
	print("首程连续行走 · ",snappedf(walker.walked,.01)," m，",samples," 步，最大地坪差 ",max_gap," m，最大单步高度 ",max_rise," m，失败 ",notes.size())

func segment(section: String, backwards: bool, streaming: bool) -> bool:
	var route: Dictionary = {}
	for r in region.layout.paths:
		if r.id==section:
			route=r
			break
	if route.is_empty():
		check(false,"缺少 "+section)
		return false
	var pts: Array = route.points.duplicate()
	if backwards:
		pts.reverse()
	var label: String = route.name+(" 回" if backwards else " 往")
	var start: Vector3 = region.HOME+Vector3(pts[0][0],pts[0][1],pts[0][2])
	if walker.feet().distance_to(start)>.16:
		check(false,label+" 起点未接上 "+str(walker.feet())+" 应为 "+str(start))
		return false
	var length_before: float = walker.walked
	if not logged.has(section):
		track_id = section
	for q in pts:
		if not walk(region.HOME+Vector3(q[0],q[1],q[2]),label,streaming):
			track_id=""
			return false
	var travelled: float = walker.walked-length_before
	if not logged.has(section):
		logged[section]=travelled
		print("首次实走 ",section," · ",route.name," ",snappedf(travelled,.01)," m")
	elif absf(travelled-logged[section])>1.:
		check(false,label+" 往返偏差大于 1 米")
	track_id=""
	return true

func long_routes(streaming: bool) -> void:
	for route in [
		["startE","eastA","eastB","tail0"],
		["startN","bridge","northA","northB","tail1"],
		["startS","southA","southB","tail2"],
		["startW","low","-bridge","-startN"],
		["startN","bridge","northA","upper","-eastA","-startE"],
		["startE","eastA","lower","-southA","-startS"]]:
		var last: String = route[-1]
		var gate := last.begins_with("tail")
		var ok := true
		var list: Array = route.duplicate()
		if gate:
			for j in range(route.size()-1,-1,-1):
				list.append("-"+route[j])
		for directive in list:
			var name: String = directive.trim_prefix("-")
			if not segment(name,directive.begins_with("-"),streaming):
				ok = false
				break
			if directive.begins_with("tail"):
				var spot: Dictionary = region.nearby(walker.feet())
				check(spot.get("kind","")=="gate","没有旅途终点")
				if spot.has("id"):
					var axis: Vector3 = region.GATE_AXES[spot.id]
					var endpoint: Vector3 = walker.feet()
					walker.go(axis*2.)
					check(walker.feet().distance_to(endpoint)<.53,"关闭终点未挡住")
					if not walk(endpoint,name+" 临界掉头"):
						ok = false
						break
				print("终点回身 · ",spot.get("id","缺失")," · ",walker.feet())
			if streaming:
				region.set_focus(walker.feet())
				await walker.get_tree().physics_frame
		if not ok:
			walker.feet_at(region.HOME)
		else:
			check(walker.feet().distance_to(region.HOME)<.05,"未回到入口")
			print("完整回路 ",route," · 返回 ",walker.feet())
		if not streaming:
			await walker.get_tree().physics_frame
	check(unique_length>=6000.,"去重里程不足")
	check(logged.size()==region.layout.paths.size(),"未走遍")
	print("实走汇总 · 总 ",snappedf(walker.walked,.01)," m，首次路段按 2 米空间格扣除共享段 ",snappedf(unique_length,.01)," m · 地址 ",pages.size()," · 步数 ",samples," · 附加射线 ",ray_count," · 最大物理高差 ",max_ray_delta," m · 最大脚底差 ",max_gap," m · 失败 ",notes.size())
