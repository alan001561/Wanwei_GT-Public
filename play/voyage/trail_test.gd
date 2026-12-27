extends SceneTree
## 地标手工路线与实际整岛高度、碰撞和玩家的步行控制器必须相合。
var game
var samples := 0
var failures := 0
var length := 0.0

func _initialize() -> void:
	run.call_deferred()

func trace(route: PackedVector3Array, label: String) -> bool:
	var start: Vector3=game.safe_walk(route[0])
	if not start.is_finite():
		print("TRACE fail at entry ",label," ",route[0]," y=",game.island.floor_height(route[0])," blocked=",game.island.blocked(route[0]))
		return false
	game._place(start,game.WALK,0.0,0.0)
	for j in range(1,route.size()):
		var a:=route[j-1]
		var b:=route[j]
		var steps:=ceili(a.distance_to(b)/.114)
		for i in range(1,steps+1):
			var q:=a.lerp(b,float(i)/steps)
			var before: Vector3=game.pos
			game.walk((q-before)*Vector3(1,0,1))
			samples+=1
			length+=before.distance_to(game.pos)
			if Vector2(q.x-game.pos.x,q.z-game.pos.z).length()>.01 or absf(game.pos.y-q.y)>.62 or game.island.blocked(game.pos):
				print("TRACE fail ",label," leg=",j," i=",i,"/",steps," pos=",before," target=",q," actual=",game.pos,
					" floor=",game.island.floor_height(q)," wall=",game.island.blocked(q))
				return false
	return true

func coast_walk() -> void:
	var world=game.island
	if not world.coast or not world.coast._initialized or world.coast._visible_cells.size()!=46 or world.coast._cells.size()!=132:
		failures+=1
		push_error("收坡网格尚未装入总装")
		return
	for route:Array in [[Vector3(170,38,-1020),-65],[Vector3(-9518,24,-9988),65],
			[Vector3(-46,4,-9476),21],[Vector3(10498,14,-10244),65]]:
		var p:Vector3=route[0]
		p.y=world.floor_height(p)
		game._place(p,game.WALK,0,0)
		var origin:Vector2i=world.chunk_for_island(p)
		var crossed:=false
		var count:=0
		for way in [1,-1]:
			for j in absi(route[1])*8:
				var prior:Vector3=game.pos
				if not game.walk(Vector3(0,0,signi(route[1])*.125*way)):
					push_error("收坡步行受阻 "+str(game.pos))
					failures+=1
					return
				count+=1
				if j%48==0:
					world.set_focus(game.pos)
					await physics_frame
				if world.chunk_for_island(game.pos)!=origin and is_finite(world.coast.floor_height(game.pos)):
					crossed=true
				if absf(prior.y-game.pos.y)>.18 or world.blocked(game.pos):
					push_error("接缝坡度或阻挡异常 "+str(game.pos))
					failures+=1
					return
		if not crossed or p.distance_to(game.pos)>.002:
			push_error("未跨入收坡并原路返回 "+str(p))
			failures+=1
		print("APRON ",p," steps=",count," crossed=",crossed," return=",game.pos)

func run() -> void:
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var world=game.island
	if world.festivals.size()!=5 or not world.module_state().missing.is_empty():
		failures+=1
	for i in world.FESTIVALS.size():
		var stop=world.festivals.get(world.DISTRICTS[i])
		if not stop:
			continue
		var route: PackedVector3Array=stop.trail()
		var label: String=world.FETE_NAMES[i]
		var back:=route.duplicate()
		back.reverse()
		if stop.has_method("return_walk"):
			back=stop.return_walk()
			if not back[0].is_equal_approx(route[-1]):
				back.insert(0,route[-1])
		print("TRACE ",label," steps=",route.size()," ",route[0]," -> ",route[-1]," -> ",back[-1])
		for low in [false,true]:
			world.set_low_detail(low)
			if not trace(route,label) or not trace(back,label+" 回程"):
				failures+=1
			await physics_frame
	await coast_walk()
	print("TRAIL ","PASS" if failures==0 else "FAIL"," failures=",failures," samples=",samples," length=",length)
	quit(0 if failures==0 else 1)
