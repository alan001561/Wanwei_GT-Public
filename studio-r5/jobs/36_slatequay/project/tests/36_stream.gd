extends SceneTree

## 无窗口分段换景、灯位、湿度与声音距离检查。采样时切换焦点，不用于里程或显卡性能。
const GUEST:=preload("res://demo/36_guest.tscn")
const SHOTS:=preload("res://tests/36_samples.gd")
var game
var area
var view
var fails:=0
var highest_bytes:=0
var highest_nodes:=0
var sample_count:=0
var boat_count:=0
var boat_gap:=0.
var visits:={}

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,label:String) -> void:
	if not ok:
		if fails<10:print("换景失配 ",label,"，焦点 ",area.focus)
		fails+=1

func footsteps() -> void:
	var audio=game.audio
	var old: Dictionary=area.snapshot()
	area.rain=.91
	for k in ["river","fire","wheel","steam"]:
		var node=audio.ambience[k]
		check(node is AudioStreamPlayer3D and node.bus==audio.channels.air,"环境声路 "+k)
		check(node.stream==audio.streams[k] and node.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"循环源 "+k)
	check(audio.ambience.quay is AudioStreamPlayer and audio.ambience.quay.bus==audio.channels.tune,"短调独立")
	check(audio.ambience.drizzle is AudioStreamPlayer,"雨幕跟随听者")
	game.avatar.place(area.BASE)
	audio._process(8.)
	var rain: float=audio.ambience.drizzle.volume_db
	var steam: float=audio.ambience.steam.volume_db
	var wheel: float=audio.ambience.wheel.volume_db
	var shore: float=audio.ambience.river.volume_db
	check(not audio.roof,"开场雨幕")
	game.avatar.place(area.BASE+Vector3(0,-3.2,-49))
	audio._process(8.)
	check(audio.ambience.wheel.volume_db>wheel+9.,"水轮走近")
	game.avatar.place(area.BASE+Vector3(-9,-3.2,-24.5))
	audio._process(8.)
	check(audio.ambience.river.volume_db>shore+9.,"河岸走近")
	var hot=old.duplicate(true)
	hot.stage=2
	hot.rain=.91
	hot.steam=2.
	area.restore(hot)
	game.avatar.place(area.BASE+Vector3(103,3.2,-32.4))
	audio._process(8.)
	check(audio.roof and view.effects.current_shelter,"进屋雨声")
	check(audio.ambience.drizzle.volume_db<rain-6.,"进屋避雨")
	check(audio.ambience.steam.volume_db>steam+36.,"近灶增声")
	check(audio.ambience.steam.global_position.distance_to(area.BASE+area.ground.v(area.layout.special.lid))<.0011,"声源定位")
	print("环境声 4 个三维节点，雨幕与短调居中。入屋雨差 %.2f dB，近笼蒸汽差 %.2f dB。"%[
		audio.ambience.drizzle.volume_db-rain,audio.ambience.steam.volume_db-steam])
	game.avatar.place(area.BASE+area._points.rainhall)
	audio._process(8.)
	check(audio.roof and not area.blocked(game.avatar.global_position),"听雨廊")
	game.avatar.place(area.BASE+area._points.under)
	audio._process(8.)
	check(audio.roof,"桥下避雨")
	game.avatar.place(area.BASE+Vector3(80,5,-24))
	audio._process(8.)
	check(not audio.roof,"同一水平位置桥上淋雨")
	area.restore(old)
	game.avatar.place(area.BASE)
	area.rain=0.
	area.wetness=.98
	area._process(27.)
	check(area.wetness<.56 and area.wetness>.53,"石面逐渐退湿")
	area._process(48.)
	check(is_equal_approx(area.wetness,.055),"雨后石面收干")
	area.restore(old)

func mounting() -> void:
	var original: Dictionary=area.snapshot()
	var basket:=original.duplicate(true)
	basket.stage=1
	area.restore(basket)
	area.bind_carry_hook(game.avatar.carry)
	var carrier: Node3D=view._shelf
	check(carrier.is_visible_in_tree() and carrier.get_child(0).visible,"筐绑到现有挂点")
	check(carrier.global_position.distance_to(game.avatar.carry.global_position)<.0011,"物件原点吻合")
	var parent: Node=game.avatar.carry.get_parent()
	area.bind_carry_hook(null)
	check(not carrier.visible and game.avatar.carry.get_parent()==parent,"解除不接管挂点")
	area.restore(original)
	view.follow_hand(game._near_food,true)
	print("外接挂点取放与解除完成，未接入人体。")

func carrying_frame() -> void:
	# 对运行模型的每个顶点做相机投影。只查视锥和画布中心区，不代表实帧可见面积。
	var original:Dictionary=area.snapshot()
	var old_size:=root.size
	var old_distance:float=game.current_distance
	var minimum:=1.
	var n:=0
	var near_z:=INF
	for dim in [Vector2i(1280,720),Vector2i(844,390),Vector2i(1024,1024),Vector2i(360,800)]:
		root.size=dim
		await process_frame
		await process_frame
		var screen:Vector2=game.get_viewport().get_visible_rect().size
		var ratios:=[]
		for low in [false,true]:
			area.set_low_detail(low)
			for j in [0,1]:
				var state:=original.duplicate(true)
				state.stage=1 if j==0 else 4
				area.restore(state)
				var obj:MeshInstance3D=view._shelf.get_child(j)
				var vertices:PackedVector3Array=obj.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for distance in [3.18,.106]:
					game.current_distance=distance
					game.position_carry()
					view._carry()
					var count:=0
					var centered:=0
					var bounds:=Rect2()
					for i in range(vertices.size()):
						var p:Vector3=obj.global_transform*vertices[i]
						var uv:Vector2=game.camera.unproject_position(p)/screen
						near_z=minf(near_z,-game.camera.to_local(p).z)
						if Rect2(0,0,1,1).has_point(uv):count+=1
						if Rect2(.34,.25,.32,.36).has_point(uv):centered+=1
						bounds=Rect2(uv,Vector2.ZERO) if i==0 else bounds.expand(uv)
					var ratio:=float(count)/vertices.size()
					minimum=minf(minimum,ratio)
					ratios.append(snappedf(ratio,.001))
					n+=1
					check(ratio>.80 and centered==0 and bounds.size.x>.09,"近镜实物视锥 "+str([dim,low,j,distance,ratio,centered,bounds]))
		print("近镜实物　视口 ",dim,"，高低档筐与碗收臂前后顶点入框比例 ",ratios)
	check(near_z>game.camera.near,"收臂越过近裁面")
	print("持物视锥 ",n," 组，顶点入框比例最低 %.3f，镜头前沿最小深度 %.4f 米。未采像素。"%[minimum,near_z])
	game.current_distance=old_distance
	root.size=old_size
	area.set_low_detail(false)
	area.restore(original)
	await process_frame

func poses() -> void:
	var book: Array=JSON.parse_string(FileAccess.get_file_as_string(SHOTS.BOOK))
	var problems:=SHOTS.validate_book(area)
	check(problems.is_empty(),"机位册 "+str(problems))
	var pending:=0
	var ages:=[]
	var start: Dictionary=area.snapshot()
	game.camera_test=true
	for row in book:
		if row.get("needs_actor",false):
			check(not SHOTS.apply_shot(game,row),"无授权角色时应跳过 "+row.id)
			pending+=1
			continue
		check(SHOTS.apply_shot(game,row),"机位状态 "+row.id)
		await process_frame
		check(game.camera.global_position.distance_to(area.BASE+area.ground.v(row.eye))<.00021,"相机 "+row.id)
		check(not area.blocked(game.avatar.global_position),"视点不可站 "+row.id)
		if row.has("foot_age"):
			var n: int=view.effects.spots.size()
			var wet:=0.
			for s in view.effects.spots:wet+=float(s[1].get_shader_parameter("freshness"))
			ages.append([row.foot_age,n,snappedf(wet,.001)])
			check(game.avatar.global_position.distance_to(area.BASE+area.ground.v(row.feet))<.11,"足迹终点 "+row.id)
		if row.get("carry",false):
			var offset: Vector3=game.camera.to_local(view._shelf.global_position)
			check(view._shelf.visible and offset.z<-.28 and offset.y<-.27,"手持对位 "+row.id)
		if row.has("trail"):check(game.guide[-1]==area._points[row.trail],"地图路线 "+row.id)
	check(ages.size()==3 and ages[0][2]>ages[1][2] and ages[1][2]>0 and ages[2][1]==0,"实踏鞋印时序 "+str(ages))
	print("无窗口预演 ",book.size()-pending," 个机位状态，跳过人物 ",pending,"。鞋印 [秒,存量,湿度和] ",ages)
	area.restore(start)
	view.follow_hand(game._near_food,true)
	view.effects.set_process(true)
	area.set_process(true)
	game.camera_test=false
	game.avatar.place(area.BASE)
	game.change_mode("play")
	game.hud.visible=true
	await process_frame

func boats(index:int) -> void:
	var entries: Array=view.bank.clusters[index]
	for row in entries[3]:
		if row[0]!="skiff":continue
		var xform: Transform3D=view.bank.item_transform(row)
		var hook: Vector3=area.ground.v(view.bank.models.skiff.hooks["36_slatequay_缆眼"])
		var point:=xform*hook
		var error:=INF
		for cable in area.layout.special.cables:
			error=minf(error,point.distance_to(area.ground.v(cable[0])))
		boat_gap=maxf(boat_gap,error)
		check(error<.00022,"实际纵倾与缆眼偏移 "+str(error))
		var b:=xform.basis.orthonormalized()
		check(absf(xform.basis.y.normalized().dot(b.z))<.00001,"船身保持刚性")
		boat_count+=1

func inspect_scene(q: Vector3,low:bool) -> void:
	area.set_focus(area.BASE+q)
	await process_frame
	sample_count+=1
	var lights:=0
	for obj in view.lights:
		if obj.visible:lights+=1
	check(lights<=(3 if low else 6),"近灯数量")
	var path:=false
	for k: String in view.patches:
		if low:check(not k.begins_with("fine_"),"低档细物未卸载 "+k)
		if k.begins_with("body_") and view.patches[k].get_aabb().grow(.035).has_point(q):path=true
	check(path,"脚下缺少实载地坪块")
	for idx in view.groups:
		var batch: Array=view.bank.clusters[idx]
		if low:check(int(batch[2])!=0 and view.level[idx],"低档陈设")
		if not visits.has(idx):
			boats(idx)
			visits[idx]=true
	check(view.bank.faults.is_empty() and not view.groups.is_empty(),"换景空簇")
	highest_bytes=maxi(highest_bytes,OS.get_static_memory_usage())
	highest_nodes=maxi(highest_nodes,get_node_count())

func _run() -> void:
	game=GUEST.instantiate()
	game.set_meta("_36_isolated",true)
	root.add_child(game)
	area=game.area
	view=area.view
	if view==null:
		print("请传入 -- --load-visuals，仅解包场景并检查节点。")
		quit(1)
		return
	await physics_frame
	await physics_frame
	footsteps()
	mounting()
	await carrying_frame()
	await poses()
	var paths:=[["home","quay","alley","split","rise","landing","fork_e","D36_37"],
		["fork_e","fork_s","D36_41"],["fork_s","pier","home"],["quay","tow","under","pier"]]
	var focus_points:Array[Vector3]=[]
	for path in paths:
		for j in range(1,path.size()):
			var way: PackedVector3Array=area._links[path[j-1]+"/"+path[j]]
			var last:=Vector3.INF
			for q in way:
				if q.distance_to(last)>24. or q==way[-1]:
					focus_points.append(q)
					last=q
	for low in [false,true]:
		area.set_low_detail(low)
		area.set_night(.92 if low else .22)
		if low:focus_points.reverse()
		for q in focus_points:await inspect_scene(q,low)
		print("换景档位 ",low,"，抽检 ",focus_points.size()," 次，累计读取 ",visits.size()," 个陈设簇。")
	area.set_low_detail(false)
	area.set_focus(area.BASE)
	await process_frame
	await process_frame
	var base_count:=get_node_count()
	for i in range(8):
		var key: String="D36_37" if i%2==0 else "D36_41"
		area.set_low_detail(i%2==1)
		area.set_focus(area.BASE+area._points[key])
		await process_frame
		area.set_low_detail(false)
		area.set_focus(area.BASE)
		await process_frame
		await process_frame
		check(base_count==get_node_count(),"第 %d 次复位后节点数"%[i+1])
	check(base_count==get_node_count(),"多次折返后节点累积 "+str(get_node_count()-base_count))
	check(boat_count==area.layout.special.cables.size() and boat_count>0,"系缆舟数 "+str(boat_count))
	print("运行时缆眼 ",boat_count,"，最大偏差 %.3f 毫米，8 次复位前后节点 "%(boat_gap*1000.),base_count," / ",get_node_count())
	print("焦点换景 ",sample_count," 次，抽样最大节点 ",highest_nodes,"，抽样静态内存最大 ",highest_bytes," 字节，换景异常 ",fails)
	print("无窗口节点与声压参数。未测显卡占用、实际听感、混音输出或设备帧率。")
	await game.audio.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
