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
		if await crossing(label+"-HOME"):
			require(game.pos.distance_to(game.MOORING)<2,"未抵达泊位")
			game.disembark()
			require(game.mode==game.WALK and game.pos==game.DOCK,"下船")
		else:
			break
	require(gates.size()==13 and game.gate_marks==8191 and game.logbook==1023 and game.seen==511,"九区或口门未通航")
	require(resumed and max_speed>29.9 and travelled>32500 and cells.size()>60,"满帆里程与续航")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(game.save_path+suffix):
			DirAccess.remove_absolute(game.save_path+suffix)
	print("SEA TRIAL ","FAIL" if failed else "PASS"," metres=",roundi(travelled),
		" steps=",steps," cells=",cells.size()," gates=",gates.keys()," max_speed=",max_speed)
	quit(1 if failed else 0)
