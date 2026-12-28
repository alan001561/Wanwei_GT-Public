extends RefCounted
const Route=preload("26_route.gd")
const Surface=preload("res://districts/glass_deep/26_saltchime/26_surface.gd")
const Salt=preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
var r:=Route.new()
var world: Node3D
var visited:={}
var ready_cues:=[]

func got_ready(kind: String, index: int, at: Vector3) -> void:
	ready_cues.append([kind,index,at])

func as_foot(q: Vector3) -> Vector3:
	var p: Vector3=world.HOME+q
	var y: float=world.floor_height(p+Vector3.UP*.4)
	if is_finite(y): p.y=y
	return p

func run(root: Node, region: Node3D) -> Array:
	world=region
	r.start(root,region)
	await root.get_tree().physics_frame
	r.check(world.layout.rooms.size()>=6,"可入建筑数量")
	for room in world.layout.rooms:
		var path: Array=room.approach
		r.walker.feet_at(as_foot(Surface.vec(path[0])))
		var ok:=true
		for waypoint in path:
			ok=ok and r.walk(as_foot(Surface.vec(waypoint)),room.name+" 入")
		var site: Dictionary=world.nearby(r.walker.feet())
		r.check(site.get("kind","")==room.kind,room.name+" 工位 "+str(site))
		for j in range(path.size()-1,-1,-1):
			ok=ok and r.walk(as_foot(Surface.vec(path[j])),room.name+" 出")
		if ok: visited[room.kind]=true
	print("门廊实进实出 ",visited.keys()," · ",visited.size()," 间")
	r.check(world.layout.stories.size()>=12,"手札数量")
	for i in world.layout.stories.size():
		var data: Dictionary=world.layout.stories[i]
		var p:=Surface.vec(data.p)
		var direction:=Vector3(sin(data.direction),0,cos(data.direction))
		var here:=as_foot(p+direction*1.268)
		world.set_focus(here)
		r.check(not world.blocked(here),"旧物前接触点 "+data.title)
		var got: Dictionary=world.nearby(here)
		r.check(got.get("kind","")=="story" and got.get("i",-1)==i,"旧物定位 "+data.title+" "+str(got))
		var answer: Dictionary=world.interact(here,"read",i,world.workshop.s.serial+1)
		r.check(answer.ok,"手札记录 "+data.title)
		r.check(not world.interact(here,"read",i,world.workshop.s.serial+1).ok,"重复记录 "+data.title)
	r.check(world.workshop.s.seen==4095,"手札齐读")
	print("手札去重位图 ",world.workshop.s.seen," · 旧事 ",world.layout.stories.size())
	world.set_focus(world.HOME)
	world.batch_ready.connect(got_ready)
	await root.get_tree().physics_frame
	var full_count: int=world.art.active.size()
	var heights:=[]
	for i in range(9):
		var pond: Dictionary=world.layout.pools[i]
		var mark: String=Salt.POOL_NAMES[i]
		var center:=as_foot(Surface.vec(pond.p))
		var shore:=as_foot(Surface.vec(pond.stop))
		var dock: Dictionary=world.nearby(shore)
		r.check(dock.get("kind","")=="pool" and dock.i==i,mark+" 木闸定位 "+str(dock))
		r.check(not world.blocked(shore),mark+" 池边脚点")
		r.check(absf(center.y-world.HOME.y+.37)<.003,mark+" 干池底")
		world.restore(world.workshop.fresh())
		r.walker.feet_at(world.HOME+Vector3(-7.,0.,1.1))
		r.work("draw")
		r.walker.feet_at(shore)
		r.work("cut",i)
		r.work("pour",i)
		r.check(world.blocked(center),mark+" 积液挡入")
		r.check(not world.art.terrain.waters[i].shape.disabled,mark+" 湿池挡面")
		world.advance_time(9)
		var distill: ShaderMaterial=world.art.liquids["brine"+str(i)]
		r.check(is_equal_approx(distill.get_shader_parameter("pond_progress"),36./84.),mark+" 液面时间")
		var partial: Dictionary=world.snapshot()
		r.work("reverse",i)
		r.check(not world.blocked(center) and world.workshop.s.pail==36,mark+" 逆倒放行")
		world.restore(partial)
		r.check(world.blocked(center),mark+" 读档水位")
		r.check(ready_cues.size()==i,mark+" 恢复时没有补发提示")
		world.advance_time(12)
		r.check(not world.blocked(center) and world.art.season["rime"+str(i)],mark+" 结晶放行")
		world.advance_time(1.)
		r.check(ready_cues.size()==i+1 and ready_cues[-1][0]=="pool" and ready_cues[-1][1]==i,mark+" 起晶反馈只发一次")
		r.work("rake",i)
		r.check(world.art.season["mark"+str(i)] and not world.art.season["rime"+str(i)],mark+" 水痕保留")
		await root.get_tree().physics_frame
		for j in 7:
			var p:=shore.lerp(center,j/6.)
			p.y=world.floor_height(p)
			heights.append([p,world.floor_height(p),world.blocked(p)])
		r.walk(center,mark+" 下池")
		var pose: Vector3=r.walker.feet()
		world.set_low_detail(true)
		world.set_night(1.)
		r.check(distill.get_shader_parameter("economical") and distill.get_shader_parameter("night")==1.,mark+" 水面昼夜和分档")
		await root.get_tree().physics_frame
		r.check(pose==r.walker.feet() and not world.blocked(pose),mark+" 低档换面")
		r.check(world.art.active.size()<full_count,"精简可拆饰")
		for sample in heights:
			r.check(world.floor_height(sample[0])==sample[1] and world.blocked(sample[0])==sample[2],"换档查询改变")
		r.walk(shore,mark+" 池底回岸")
		world.set_low_detail(false)
		world.set_night(0.)
		await root.get_tree().physics_frame
		r.check(world.art.active.size()==full_count,mark+" 复原装饰")
	world.restore(world.workshop.fresh())
	for i in 9:
		r.walker.feet_at(world.HOME+Vector3(-7.,0.,1.1))
		r.work("draw")
		r.walker.feet_at(as_foot(Surface.vec(world.layout.pools[i].stop)))
		r.work("cut",i)
		r.work("pour",i)
		world.advance_time(1.)
	var distinct:={}
	for i in 9:
		var m: ShaderMaterial=world.art.liquids["brine"+str(i)]
		distinct[m.get_shader_parameter("pond_progress")]=true
	r.check(distinct.size()==9,"九池相互独立")
	world.advance_time(30.)
	r.check(ready_cues.size()==18,"九池跨结晶点一次触发")
	var completed: Dictionary=world.snapshot()
	world.restore(completed)
	world.advance_time(10.)
	r.check(ready_cues.size()==18,"并发九池恢复不重发")
	r.walker.feet_at(as_foot(Surface.vec(world.layout.pools[0].stop)))
	r.work("rake")
	r.walker.feet_at(world.HOME+Vector3(11.,0.,-13.78))
	r.work("build")
	r.work("cook",1)
	world.advance_time(2.)
	world.advance_time(5.)
	r.check(ready_cues.size()==19 and ready_cues[-1][0]=="stove" and ready_cues[-1][1]==1,"旺火熄火反馈一次")
	world.batch_ready.disconnect(got_ready)
	print("晒池与工位 · ",r.checks," 项断言，失败 ",r.notes.size()," · 池边样本 ",heights.size()," · 脚底差峰值 ",r.max_gap," m · 起晶与熄火反馈 ",ready_cues.size()," 次")
	world.restore(world.workshop.fresh())
	r.walker.queue_free()
	await root.get_tree().process_frame
	return r.notes
