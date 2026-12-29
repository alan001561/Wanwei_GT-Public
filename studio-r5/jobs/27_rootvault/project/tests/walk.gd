extends SceneTree
## 使用试玩层同一移动函数，沿输入方向按 0.21 米小步递进。迭代脱离实时帧速。
const M := preload("res://districts/glass_deep/27_rootvault/module.tscn")
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var world
var errors := 0
var rays := 0
var steps := 0
var pages := {}
var audit := []
var peak_error := 0.
var unique := 0.
var track: FileAccess
var edge_count := 0

func _initialize() -> void:
	run.call_deferred()

func fail(text: String) -> void:
	errors+=1
	if errors<=18:print("失败　",text)

func sample(p: Vector3,title: String) -> void:
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.42,p-Vector3.UP*.69,1)
	var hit: Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
	rays+=1
	if hit.is_empty():
		fail("%s 物理射线脱空 %s"%[title,p])
		return
	var e:=absf(hit.position.y-p.y)
	peak_error=maxf(peak_error,e)
	if e>.003:fail("%s 行走高度与物理相差 %.5f 米 @%s"%[title,e,p])

func traverse(line: PackedVector3Array,title: String,reverse: bool,measure: bool) -> float:
	if reverse:line.reverse()
	var p:=line[0]
	var t:=0.
	var distance:=0.
	var max_jump:=0.
	var start_fails:=errors
	var follow:=0.
	var log_dist:=0.
	world.set_focus(p)
	for i in range(1,line.size()):
		var goal:=line[i]
		var watchdog:=0
		while Vector2(goal.x-p.x,goal.z-p.z).length()>.002:
			watchdog+=1
			var dx:=goal-p
			dx.y=0.
			var next: Vector3=world.land.move(p,dx.limit_length(.21))
			steps+=1
			var step:=p.distance_to(next)
			if step<.0001 or watchdog>700 or absf(next.y-goal.y)>maxf(1.6,dx.length()*.5):
				var q:=p-G.ORIGIN+dx.limit_length(.21)
				fail("%s 第 %d 段停滞 %s → %s，前方 %s，层 %s"%[title,i,p,goal,world.land.obstacle(q),world.land.layers(q)])
				return 0.
			distance+=step
			if step>.39:fail("%s 跳变 %.4f"%[title,step])
			max_jump=maxf(max_jump,absf(p.y-next.y))
			p=next
			var address:=G.address(p)
			pages[address]=true
			t+=step
			if distance>=log_dist:
				if track:track.store_line("%s,%d,%.3f,%.4f,%.4f,%.4f,%d,%d"%[title,int(reverse),distance,p.x,p.y,p.z,address.x,address.y])
				log_dist+=9.
			if distance>=follow:
				world.set_focus(p)
				follow+=53.
			if t>6.5:
				sample(p,title)
				t=0.
		if absf(p.y-goal.y)>.031:
			fail("%s 路心 Y %.4f 偏离 %.4f 位置 %s"%[title,goal.y,p.y,goal])
			return 0.
	sample(p,title)
	world.set_focus(p)
	if start_fails==errors and measure and not reverse:unique+=distance
	audit.append([title,reverse,snappedf(distance,.001),snappedf(max_jump,.001)])
	return distance

func run() -> void:
	world=M.instantiate()
	root.add_child(world)
	world.suspended=true
	var folder:=ProjectSettings.globalize_path("res://.27_test")
	DirAccess.make_dir_recursive_absolute(folder)
	track=FileAccess.open(folder.path_join("27_walk.csv"),FileAccess.WRITE)
	if track:track.store_line("路线,倒走,累计米,X,Y,Z,ix,iz")
	await physics_frame
	await physics_frame
	for i in world.geometry.paths.size():
		var path: Dictionary=world.geometry.paths[i]
		var line:=PackedVector3Array()
		for q in path.line:
			var p:=G.vec(q)+G.ORIGIN
			if world.geometry.seams.has(path.b) and p.distance_to(G.ORIGIN+G.vec(world.geometry.seams[path.b].p))<10.:continue
			line.append(p)
		var outward:=traverse(line.duplicate(),path.title,false,true)
		await physics_frame
		var inward:=traverse(line.duplicate(),path.title,true,false)
		print("%02d %s　去 %.2f m　回 %.2f m"%[i,path.title,outward,inward])
		await physics_frame
	for id in world.land.gates:
		var line: PackedVector3Array=world.land.gate_line(id)
		var terminal: Vector3=G.ORIGIN+world.land.gates[id][0]-world.land.gates[id][1]*10.
		if line.is_empty() or line[0]!=G.ORIGIN or line[-1].distance_to(terminal)>.001:
			fail("端点 "+id)
			continue
		var outward:=traverse(line.duplicate(),"入口至"+id,false,false)
		await physics_frame
		var inward:=traverse(line.duplicate(),id+"返坪",true,false)
		if outward>0 and inward>0:edge_count+=1
		print(id," 入口连续去回　%.2f / %.2f 米"%[outward,inward])
		await physics_frame
	if track:track.close()
	if unique<6000. or edge_count!=4:fail("未达到去重六公里或四口连续去回")
	var data:={"unique_m":unique,"routes":audit,"steps":steps,"physics_rays":rays,"max_error_m":peak_error,"addresses":pages.size(),"gates":edge_count,"failures":errors}
	var out:=FileAccess.open(folder.path_join("27_walk.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(data,"\t"))
	out.close()
	print("实走　去重 %.3f 米　移动 %d 步　地址 %d　物理射线 %d　最大误差 %.6f 米　往返口 %d　失败 %d"%[unique,steps,pages.size(),rays,peak_error,edge_count,errors])
	world.queue_free()
	await process_frame
	quit(0 if errors==0 else 1)
