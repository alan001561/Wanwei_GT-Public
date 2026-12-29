extends SceneTree
## 从同一个新档连续经过全区工位。只给寻路目标，不重置脚点、不切换地图。
const Visit:=preload("res://demo/27_visit.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var visit
var log_rows:=[]
var encountered:={}
var faults:=0
var calls:=0
var frames:=0
var furthest:=0.
var services:={}
var crossings:=0
var last_tile:=G.address(G.ORIGIN)
var high_point:=0.

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,what: String) -> void:
	calls+=1
	if value:return
	faults+=1
	if faults<=32:print("失败　",what)

func walk_tick(dt: float) -> void:
	visit.update_walk(dt)
	visit.zone.garden.advance(dt)
	if frames%4==0:visit.zone.refresh()
	var tile:=G.address(visit.p)
	if tile!=last_tile:
		crossings+=1
		last_tile=tile
	high_point=maxf(high_point,visit.p.y-G.ORIGIN.y)
	frames+=1

func go(target: Dictionary,cmd: String="") -> bool:
	var start: float=visit.walked
	var begin:=frames
	visit.start_walk(target)
	var dt:=.065 if visit.low else .073
	while visit.travel.travelling and frames-begin<7200:
		walk_tick(dt)
		if frames%173==0:await process_frame
	var end: Vector3=G.ORIGIN+G.vec(target.access)
	var delta:=end.distance_to(visit.p)
	furthest=maxf(furthest,delta)
	var found: String=visit.near.get("id","")
	var good: bool=found==target.id and delta<.41 and not visit.travel.travelling
	check(good,"循灯目标 %s 实到 %s 余距 %.3f 米　脚下 %s　%s"%[target.id,found,delta,visit.p,visit.travel.note])
	if not good:
		print("停在 ",visit.p-G.ORIGIN,"　前往 ",target.access,"　层 ",visit.zone.land.layers(visit.p-G.ORIGIN))
		return false
	encountered[target.id]=true
	check(not visit.zone.blocked(visit.p),"临近站立 "+target.id)
	visit.update_camera(.08,true)
	check(visit.camera.global_position.is_finite() and visit.camera_length>=.235,"镜头 "+target.id)
	if cmd:
		visit.command(cmd)
		check(visit.last_result.get("ok",false),target.title+" "+str(visit.last_result))
		if target.has("segment") and visit.last_result.get("ok",false):services[target.id]=true
	log_rows.append({"id":target.id,"step_count":frames-begin,"land":[visit.p.x,visit.p.y,visit.p.z],
		"error_m":delta,"leg_m":visit.walked-start,"low":visit.low,"cmd":cmd,"bag":visit.zone.garden.total()})
	await process_frame
	return true

func home() -> bool:
	for i in 12:
		if not await go(visit.site("stock",i),"tertiary"):return false
	for i in 8:
		if not await go(visit.site("stock",i),"secondary"):return false
		if not await go(visit.site("plot",i),"primary"):return false
	for i in 4:
		if not await go(visit.site("story",i),"primary"):return false
	if not await go(visit.site("mist"),"primary"):return false
	if not await go(visit.site("soil"),"primary"):return false
	if not await go(visit.site("seedbank"),"primary"):return false
	check(absf(visit.p.y-G.ORIGIN.y-8.8)<.001,"上阁取种")
	if not await go(visit.site("store"),"primary"):return false
	visit.command("secondary")
	check(visit.last_result.ok,"室内取回")
	for i in 4:
		if not await go(visit.site("plot",i),"primary"):return false
	check(visit.zone.garden.sum_of("leaf")>=6,"山行备叶")
	for station in ["brew","share"]:
		for i in 2:
			if not await go(visit.site(station,i),"primary"):return false
	print("走遍圃内工位与悬阁，已近接 ",encountered.size()," 处，背篓带叶 ",visit.zone.garden.sum_of("leaf"))
	return true

func trail(segment: int) -> bool:
	var stop: Dictionary=visit.travel.stops[segment]
	if not await go(stop,"primary"):return false
	if stop.kind=="store":
		if segment==12:
			# 滴水长湾外还有六片野圃和四处种柜，只捎四枚叶给沿路的风炉。
			for j in 4:
				visit.command("tertiary")
				check(visit.last_result.ok and visit.zone.garden.total()==j+1,"逐枚取回茶叶")
			check(visit.zone.garden.total(visit.zone.garden.state.chest)>0,"其余种苗仍在木屉")
		else:
			visit.command("secondary")
			check(visit.last_result.ok,"驿站寄存后取回 "+stop.title)
	return true

func fork(index: int) -> bool:
	if not await go(visit.site("story",index+4),"primary"):return false
	for n in 3:
		if not await go(visit.site("wild",index*3+n),"secondary" if n==0 else "tertiary"):return false
	return true

func loop() -> void:
	if not await home():return
	# 西进，沿四条回接山路连接北、东、南、西。每到一口下达原路返回，再中途改道。
	var order:=[0,2,1,3]
	var cross:=[12,13,14,15]
	for j in 4:
		var i: int=order[j]
		visit.apply_detail(j%2==1)
		visit.apply_night(float(j%2))
		if j==0 and not await trail(i*3):return
		if not await fork(i*2):return
		if not await trail(i*3+1):return
		if not await fork(i*2+1):return
		if not await trail(i*3+2):return
		if not await go(visit.site("gate",i),"primary"):return
		check(visit.travel.travelling and visit.travel.pin=="A","终点接续步行返坪")
		for n in 19:walk_tick(.067)
		visit.command("back")
		check(not visit.travel.travelling,"途中手动接管")
		if i!=0:
			if not await trail(i*3):return
		if not await trail(cross[j]):return
		print("山口与回路　","WENS"[i],"　累计到达 ",encountered.size(),"　行程 %.1f 米"%visit.walked)
	if not await go(visit.site("return"),"primary"):return
	check(visit.hud.summary and visit.saved_once,"本地结束")
	check(visit.zone.garden.sum_of("stories")==12 and visit.zone.garden.state.walked.size()==4,"十二则旧事与四口留记")
	check(visit.zone.garden.sum_of("tea")==4 and visit.zone.garden.sum_of("shared")==2,"山炉成茶与圃内共席")
	check(visit.zone.art.shared_lamp.visible and visit.zone.garden.state.plots[7].age==1.,"远行回圃灯火与成熟植株")

func run() -> void:
	visit=Visit.instantiate()
	visit.test_mode=true
	root.add_child(visit)
	visit.set_physics_process(false)
	visit.zone.suspended=true
	await physics_frame
	await physics_frame
	await loop()
	check(encountered.size()==visit.zone.geometry.sites.size(),"覆盖全部可访点")
	check(services.size()==16,"十六处路歇动作")
	var report:={"checks":calls,"failures":faults,"sites":encountered.size(),"stops":services.size(),
		"tile_changes":crossings,"max_error_m":furthest,"input_ticks":frames,"distance_m_with_repeats":visit.walked,
		"rows":log_rows,"seen_gates":visit.zone.garden.state.walked}
	print("连续引路　到访 ",encountered.size(),"　路歇操作 ",services.size(),"　跨块 ",crossings,"　实走（含折返） %.2f 米　最大余距 %.3f 米　检查 %d　失败 %d"%[visit.walked,furthest,calls,faults])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var result:=FileAccess.open("res://.27_test/27_outing.json",FileAccess.WRITE)
	result.store_string(JSON.stringify(report,"\t"))
	result.close()
	await visit.audio.drain()
	visit.queue_free()
	await process_frame
	quit(0 if faults==0 else 1)
