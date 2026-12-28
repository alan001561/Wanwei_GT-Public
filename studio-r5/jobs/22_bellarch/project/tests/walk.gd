extends "22_runner.gd"

func run_tests() -> void:
	name_of_test = "22_四出三联实走"
	var branches := {Route.WJ:"22_bellarch/盐脊",Route.WW:"22_bellarch/旧水尺",Route.EJ:"22_bellarch/空瓮湾"}
	var trips := 0
	for id in Route.PORTS:
		var access := Route.access(id)
		await follow(access,"入口到"+id)
		if stalled: return
		var path: PackedVector3Array = world.tunnels.roads[id].duplicate()
		var normal: Vector3 = Route.PORTS[id][1]
		var terminal := path[-1]
		path[-1] = terminal-normal*10.86
		var previous := 0
		for i in path.size():
			if not branches.has(path[i]):
				continue
			await follow(path.slice(previous,i+1),id+"到分岔",true)
			if stalled: return
			previous = i
			var tag: String = branches[path[i]]
			var branch: PackedVector3Array = world.tunnels.roads[tag]
			await follow(branch,tag+"去",true)
			if stalled: return
			await follow(reverse_path(branch),tag+"回",true)
			if stalled: return
		await follow(path.slice(previous),id+"出",true)
		if stalled: return
		expect(world.gate_by(controller.position)==id,id+" 应可触发终点")
		for j in 12:
			await idle_tick(normal,true)
		var dist := current().distance_to(terminal)
		expect(dist>=10.4 and dist<11.0,id+" 关闭越界或提前阻挡 "+str(dist))
		expect(world.act("循标返程",controller.position),id+" 缺返程引导")
		world.set_gate_open(id,true)
		await idle_tick()
		var tail := PackedVector3Array([terminal-normal*10.86,terminal-normal*.44])
		await follow(tail,id+"开口至边内",true)
		if stalled: return
		expect(current().distance_to(terminal)<.52,id+" 距离端点偏大")
		await follow(reverse_path(tail),id+"开口折回",true)
		if stalled: return
		world.set_gate_open(id,false)
		await follow(reverse_path(path),id+"返",true)
		if stalled: return
		await follow(reverse_path(access),id+"回到入口")
		if stalled: return
		expect(current().length()<.13,id+" 未回到入口")
		trips += 1
		world.set_low_detail(trips%2==1)
		world.set_night(.89 if trips%2 else .1)
	expect(trips==4,"少于四次往返")
	expect(distinct>=6000,"去重实走不足六公里")
	expect(air_frames==0 and max_y_error<.093,"途中脚底脱离")
	expect(streamed_cells.size()>25,"实走地址异常")
