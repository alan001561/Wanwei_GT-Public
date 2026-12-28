extends SceneTree
## 加速时只增加同一帧内的物理步数。禁止直接写船位、航向、船速。
var game
var failed := false
var travelled := 0.0
var cells := {}
var gates := {}
var max_speed := 0.0
var steps := 0
var resumed := false
var ferries := 0

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool,detail: String) -> bool:
	if not ok:
		failed=true
		push_error(detail)
	return ok

func crossing(label: String) -> bool:
	if not require(game.start_pilot(),"无法从当前位置启航"):
		return false
	var start: Vector3=game.pos
	var guard := 0
	var keel := INF
	var overhead := INF
	var idx: int=game.course_index
	var unknown: int=game.pilot.unknown_count
	var delta := 1.0/30.0
	while game.guided:
		var prev: Vector3 = game.pos
		if not game.steer(delta):
			return require(false,"%s leg=%s 在 %s 受阻 %s (%s)"%[label,idx,game.pos,game.pilot.reason,game.pilot.first_obstacle])
		steps+=1
		var step: float=prev.distance_to(game.pos)
		if not require(step<=30.0*delta+.008,"单步位移超限"):
			return false
		travelled+=step
		cells[game.island.chunk_for_island(game.pos)]=true
		max_speed=maxf(max_speed,game.cruise)
		keel=minf(keel,game.pilot.under_keel)
		overhead=minf(overhead,game.pilot.overhead)
		guard+=1
		if not resumed and game.pos.x< -5472:
			var p: Vector3=game.pos
			var angle: float=game.yaw
			if not require(game.save_game() and game.restore(),"跨区存档恢复"):
				return false
			if not require(game.guided and game.course_index==idx and p==game.pos and is_equal_approx(angle,game.yaw),"续航位置/朝向/进度"):
				return false
			resumed=true
			print("RESUME ",p," yaw=",game.yaw," leg=",idx)
		if guard>24000:
			return require(false,"%s %d 舵向不收敛 %s"%[label,idx,game.pos])
		if game.course_index!=idx:
			print("LEG ",label," ",idx," ",start," -> ",game.pos," keel=",snappedf(keel,.001),
				" overhead=",overhead," unknown=",game.pilot.unknown_count-unknown," steps=",guard)
			for gate in game.sea.route_manifest().gates:
				if game.pos.distance_to(game.Navigation.point(gate.position))<25:
					gates[gate.id]=true
			if not require(keel>=0 and overhead>=0 and game.pilot.unknown_count==unknown,"净空或未知区间"):
				return false
			start=game.pos
			idx=game.course_index
			guard=0
			keel=INF
			overhead=INF
		if steps%512==0:
			game._update_camera(.05)
			await physics_frame
	return require(game.course_index==game.course.size(),"提前离开领航")

func key(code: int) -> void:
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=pressed
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await physics_frame
	for i in 80:
		if not game.traveling:
			break
		await physics_frame
	require(not game.traveling,"接驳转场未结束")

func shore(route: int) -> bool:
	var origin: Vector3=game.pos
	var heading: float=game.yaw
	var stamp: int=game.logbook
	if not require(game.can_visit(),"实航到达后不能上岸"):
		return false
	await key(KEY_F)
	if not require(game.shore_party and game.site==route and game.by_ferry(),"渡船接驳上岸"):
		return false
	var fair: int=game.festival-1
	var road: PackedVector3Array=game.island.trails[fair].duplicate()
	var back:=road.duplicate()
	back.reverse()
	var place: Node3D=game.fair_stop(fair)
	if place.has_method("return_walk"):
		back=place.return_walk()
	for leg: PackedVector3Array in [road,back]:
		for marker: Vector3 in leg:
			var start: Vector3=game.pos
			var count:=ceili(start.distance_to(marker)/.11)
			for tick in range(1,count+1):
				var target:=start.lerp(marker,float(tick)/count)
				var flat:=Vector3(1,0,1)
				game.walk((target-game.pos)*flat)
				if not require(((target-game.pos)*flat).length()<.01,"接驳步行受阻 %s -> %s"%[game.pos,target]):
					return false
		if leg==road:
			await key(KEY_E)
			await key(KEY_F)
			if not require(game.shore_party and (game.imprints&(1<<fair))!=0,"远离渡口不可瞬回船只"):
				return false
			await key(KEY_R)
			await key(KEY_F9)
			if not require(game.shore_party and game.nearby_imprint()==fair,"重载后接驳丢失"):
				return false
	if not require(game.by_ferry(),"缺失返航接驳点"):
		return false
	await key(KEY_F)
	if not require(game.mode==game.SAIL and not game.shore_party and game.pos==origin and
			is_equal_approx(game.yaw,heading) and game.course_id==route and game.can_visit() and
			game.logbook==stamp,"回船改变原航线、航印或实际船姿"):
		return false
	ferries+=1
	print("FERRY ",route," ",origin," yaw=",heading," returned=true")
	return true

func run() -> void:
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.automated=true
	game.save_path="user://sea_trial_%d.cfg"%Time.get_ticks_usec()
	await physics_frame
	await physics_frame
	for route in game.trips.size():
		game.board()
		game.select_trip(route)
		var label: String = game.trips[route].id
		if not await crossing(label+"-OUT"):
			break
		if route==0:
			require(gates.has("WC") and gates.has("W0"),"必须实航经 WC 到达 W0")
			require(game.pos.x> -16384 and game.pos.x< -16355,"西端回旋区")
		game.interact()
		require((game.logbook & (1<<route))!=0,label+" 航印")
		if route in [2,4,7,8] and not await shore(route):
			break
		if await crossing(label+"-HOME"):
			require(game.pos.distance_to(game.MOORING)<2,"未抵达泊位")
			game.disembark()
			require(game.mode==game.WALK and game.pos==game.DOCK,"下船")
		else:
			break
	require(gates.size()==13 and game.gate_marks==8191 and game.logbook==1023 and game.seen==511,"九区或口门未通航")
	require(resumed and max_speed>29.9 and travelled>32500 and cells.size()>60,"满帆里程与续航")
	require(ferries==4 and game.imprints==30,"四个异地接驳实航往返")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(game.save_path+suffix):
			DirAccess.remove_absolute(game.save_path+suffix)
	print("SEA TRIAL ","FAIL" if failed else "PASS"," metres=",roundi(travelled),
		" steps=",steps," cells=",cells.size()," gates=",gates.keys()," max_speed=",max_speed)
	quit(1 if failed else 0)
