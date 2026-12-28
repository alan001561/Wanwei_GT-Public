extends SceneTree

const ENTRY := preload("res://districts/glass_tide/island.tscn")
const PORT := Vector3(-66,2.4,64)
const VIEW := Vector3(-91,30,84)
const FAR := Vector3(-14848,0,-1024)
const EDGE := Vector3(768.5,8,64)
var group_name: String
var baseline := false
var failures := 0
var checks := 0
var route_samples := 0
var island
var loader

func _initialize() -> void:
	_run.call_deferred()

func check(pass_condition: bool, label: String) -> void:
	checks += 1
	if not pass_condition:
		failures += 1
		if failures <= 18:
			print("FAIL ",label)

func settle() -> int:
	var ticks := 0
	while not loader._pending.is_empty() and ticks < 180:
		var before: int = loader._pending.size()
		loader._process(1.0/60)
		check(loader._pending.size() == maxi(0,before-3),"每帧三项预算")
		ticks += 1
	check(loader._pending.is_empty(),"队列收敛")
	return ticks

func move(p: Vector3) -> void:
	island.set_focus(p)
	settle()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	group_name = args[0]
	baseline = args[1]=="baseline"
	print("R5_BEGIN ",args," engine=",Engine.get_version_info().string," headless=",DisplayServer.get_name())
	island = ENTRY.instantiate()
	island.set_focus(PORT)
	island.set_low_detail(true)
	island.set_night(0.65)
	root.add_child(island)
	loader = island.get_node("StreamLoader")
	loader.set_process(false)
	var state: Dictionary = island.module_state()
	print("入口 ",state," 地块 ",loader.stream_state())
	if group_name=="interrupted":
		check(state.invalid==["09_arch"] and island.get_module_by_id("09")==null and loader.stream_state().total==0,"损坏成员脚本不进入场景")
	else:
		check(state.invalid.is_empty(),"依赖完整")
	check(loader.stream_state().center==Vector2i(63,64) and loader.low_detail,"首次入树前的焦点与档位")
	island.set_low_detail(false)
	island.set_night(0.0)
	settle()
	_grid()
	if group_name in ["port","coast"]:
		await _port()
	elif group_name=="empty":
		check(state.accepted.is_empty() and loader.stream_state().total==0,"缺件空岛")
		check(island.floor_height(PORT)==-INF,"不虚构地面")
	elif group_name=="local":
		_local()
	if group_name=="coast":
		_coast()
	if group_name=="port":
		_all_edges()
		_turns()
	if group_name in ["local","port"]:
		await _detach()
	if group_name in ["port","coast"]:
		_anchor_copy()
	island.free()
	await process_frame
	await process_frame
	print("R5_END ",group_name," checks=",checks," failures=",failures," peak_bytes=",OS.get_static_memory_peak_usage())
	quit(int(not baseline and failures>0))

func _anchor_copy() -> void:
	var original: Array = island.anchors()
	var copy: Array = island.anchors()
	var count: int = island.module_state().rejected_anchors.size()
	var item: Dictionary = copy[0]
	item.local_position = FAR
	item.position = FAR
	item.world_position = island.island_to_world(FAR)
	item.id = " "+item.id+" "
	island._merge_anchor(item.owner,item)
	var rejected: Array = island.module_state().rejected_anchors
	check(rejected.size()==count+1 and rejected[-1].reason=="duplicate","重复挂点不抢占")
	check(island.anchors()==original and not original[0].has("world_position"),"外部修改副本不污染岛内坐标")
	print("重复挂点拒收 ",rejected[-1] if rejected.size()>count else null)

func _grid() -> void:
	var counts := {}
	for z in 128:
		for x in 128:
			var c := Vector2i(x,z)
			var p: Vector3 = island.chunk_origin(c)
			var region: String = island.region_for_chunk(c)
			counts[region] = counts.get(region,0)+1
			check(island.chunk_for_island(p)==c and island.chunk_for_island(p+Vector3(255.99,0,255.99))==c,"半开边界")
			check(island.world_chunk(c)==c+Vector2i(48,-32),"世界块")
			check(island.world_to_island(island.island_to_world(p)).is_equal_approx(p),"单次坐标")
	for p in [Vector3(16384,0,0),Vector3(0,0,16384),Vector3(-16385,0,0),Vector3.INF]:
		check(island.chunk_for_island(p)==Vector2i(-1,-1) and island.blocked(p) and island.floor_height(p)==-INF,"岛外")
	print("归属 ",counts)
	check(counts.size()==9 and not counts.has("ocean_reserved"),"九区完整")
	check(island.gate_records().size()==13 and island.west_channel().size()==16,"门与西航道")
	check(island.get_module_by_id("+2")==null and island.get_module_by_id("16")==null,"只准两位编号或全名")

func _port() -> void:
	var port: Node = island.get_module_by_id("02")
	check(port!=null and port==island.get_module_by_id("02_harbor"),"按编号取港区")
	if not port:
		return
	var node: Node3D = port.get_node("Tile_063_064")
	var ground: MeshInstance3D = node.get_node("Ground")
	var original := ground.mesh
	var anchors: Array = island.anchors()
	print("港口 ",island.get_node("Spawn").position," ",island.get_node("Dock").position," ",island.get_node("Summit").position)
	check(island.get_node("Spawn").position.is_equal_approx(PORT) and not island.blocked(PORT),"出生可走")
	check(island.get_node("Dock").position.is_equal_approx(Vector3(-96,1.25,64)),"靠岸甲板挂点")
	check(island.get_node("Summit").position.is_equal_approx(Vector3(736,190,-736)),"峰顶挂点")
	var at_port: float = island.floor_height(PORT)
	move(VIEW)
	move(FAR)
	var active_water := 0
	for water in port.find_children("TidalWater","MeshInstance3D",true,false):
		active_water += int(water.is_visible_in_tree())
	var colonies: Node3D = node.get_node_or_null("IntertidalColonies")
	print("离港 可见潮水=",active_water," 礁群=",colonies!=null and colonies.is_visible_in_tree()," ",loader.stream_state())
	check(active_water==0,"离港潮水回卸")
	check(colonies!=null and not colonies.is_visible_in_tree(),"离港礁群回卸")
	var bodies := port.find_children("Collision","StaticBody3D",true,false)
	check(bodies.size()==64 and bodies.all(func(b): return b.process_mode==Node.PROCESS_MODE_DISABLED),"离港碰撞回卸")
	move(EDGE)
	_proxy(original,ground.mesh)
	var seen := {}
	var start := Time.get_ticks_usec()
	for i in 8:
		move(PORT)
		check(ground.mesh==original and node.is_visible_in_tree(),"回港恢复原件")
		move(EDGE)
		seen[ground.mesh.get_instance_id()]=true
	print("往返8次 同块远景唯一实例=",seen.size()," 总微秒=",Time.get_ticks_usec()-start," ",loader.stream_state())
	check(seen.size()==1,"同块远景复用")
	move(FAR)
	island.set_focus(Vector3.ZERO)
	check(loader.stream_state().collision>=4,"四块交点立即补碰撞")
	for i in 30:
		island.set_focus(Vector3(-0.35 if i%2 else 0.35,0,-0.35 if i%3 else 0.35))
		loader._process(1.0/60)
	island.set_focus(PORT)
	island.set_focus(PORT)
	settle()
	check(loader.stream_state().collision==9,"急转后碰撞收敛")
	for low in [true,false]:
		island.set_low_detail(low)
		island.set_night(float(low))
		move(FAR)
		move(PORT)
		check(port.low_detail==low and port.night_amount==float(low) and port.focus==PORT,"昼夜档位与焦点同步")
		check(island.floor_height(PORT)==at_port and not island.blocked(PORT),"行走一致")
		check(island.anchors()==anchors,"挂点不丢")
		check(colonies!=null and colonies.is_visible_in_tree()!=low,"细节档跟随原件")
		await physics_frame
		await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(PORT+Vector3.UP*20,PORT-Vector3.UP*40)
		var hit: Dictionary = port.get_world_3d().direct_space_state.intersect_ray(ray)
		print("实物射线 low=",low," 查询=",at_port," 命中=",hit.get("position")," ",loader.stream_state())
		check(not hit.is_empty() and absf(hit.position.y-at_port)<0.01,"地面与物理接触")

func _proxy(original: Mesh, proxy: Mesh) -> void:
	var full := original.surface_get_arrays(0)
	var reduced := proxy.surface_get_arrays(0)
	var rim := {}
	var box := original.get_aabb()
	for p: Vector3 in full[Mesh.ARRAY_VERTEX]:
		if p.x in [box.position.x,box.end.x] or p.z in [box.position.z,box.end.z]:
			rim[p]=true
	var before := rim.size()
	for p in reduced[Mesh.ARRAY_VERTEX]:
		rim.erase(p)
	print("远景 原/现顶点=",full[0].size(),"/",reduced[0].size()," 边界缺失=",rim.size(),"/",before,
		" UV2=",reduced[Mesh.ARRAY_TEX_UV2]!=null)
	check(reduced[0].size()<full[0].size(),"确实简化")
	check(rim.is_empty(),"完整共享边")
	check(reduced[Mesh.ARRAY_TEX_UV2]!=null,"保留水深与铺装")
	check(proxy.surface_get_material(0)==original.surface_get_material(0),"材质身份")

func _all_edges() -> void:
	var inspected := 0
	var lost := 0
	var changed := 0
	var bad_faces := 0
	var input_count := 0
	var output_count := 0
	var protected := 0
	var max_error := 0.0
	for x in range(60,68):
		var pos := Vector3((x-60)*256+64,12,64)
		island.set_focus(pos)
		move(pos)
		for piece in loader._pieces:
			if piece.first.x!=x:
				continue
			inspected += 1
			var original: Mesh = piece.original
			var mesh: Mesh = piece.source.mesh
			var patch: bool = piece.first==Vector2i(64,63) and ResourceLoader.exists("res://districts/glass_tide/modules/02_harbor/pad_contact.gd")
			if patch:
				check(mesh==original,"H04/H06 不规则收口须尊重原拓扑")
				protected+=1
			else:
				check(mesh!=original,"普通第四圈实物简化")
			check(mesh.surface_get_material(0)==original.surface_get_material(0),"原材质复用")
			var src := original.surface_get_arrays(0)
			var dst := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = dst[Mesh.ARRAY_VERTEX]
			var tris: PackedInt32Array = dst[Mesh.ARRAY_INDEX]
			var box := original.get_aabb()
			var original_index := {}
			var edge := {}
			input_count += src[0].size()
			output_count += vertices.size()
			for i in src[0].size():
				var p: Vector3 = src[0][i]
				original_index[p]=i
				if p.x in [box.position.x,box.end.x] or p.z in [box.position.z,box.end.z]:
					edge[p]=true
			for i in vertices.size():
				var p := vertices[i]
				edge.erase(p)
				if not original_index.has(p) or dst[Mesh.ARRAY_TEX_UV2]==null:
					changed+=1
					continue
				var j: int = original_index[p]
				for channel in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
					var delta: float = src[channel][j].distance_to(dst[channel][i])
					max_error=maxf(max_error,delta)
					changed+=int(delta>0.0001)
			lost+=edge.size()
			var area := 0.0
			for i in range(0,tris.size(),3):
				var a := vertices[tris[i]]
				var b := vertices[tris[i+1]]
				var c := vertices[tris[i+2]]
				var twice := (c-a).cross(b-a).y
				bad_faces+=int(twice<=0)
				area+=twice*0.5
			check(absf(area-65536.0)<0.001,"投影恰好覆盖256米方格")
	print("全港实测 地块=",inspected," 原样保护=",protected," 顶点=",input_count," -> ",output_count," 边界丢失=",lost,
		" 属性异常=",changed," 最大属性差=",max_error," 翻面或退化=",bad_faces)
	check(inspected==64 and lost==0 and changed==0 and bad_faces==0,"全港边界、法线、UV及绕序")
	if not baseline:
		check(loader.stream_state().fallbacks==protected,"不规则结构仅检查一次")

func _local() -> void:
	var p := Vector3(-10360,3,10350)
	for i in 4:
		move(p)
		check(loader.get_child_count()==1 and loader.get_child(0).get_child(0).shape is ConcavePolygonShape3D,"临时三角碰撞")
		move(FAR)
		check(loader.get_child_count()==0,"临时碰撞回卸")

func _turns() -> void:
	move(PORT)
	island.set_focus(Vector3(8,0,64))
	check(loader.stream_state().ahead.x>loader.stream_state().center.x,"向东预取")
	island.set_focus(PORT)
	check(loader.stream_state().ahead.x<loader.stream_state().center.x,"立即反向预取")
	move(PORT)
	# 西北角、东北角每帧切换。z=67 在两个视野外，不能因队列持续重排而永久占用。
	var late := 0
	var peak := 0
	for frame in 64:
		var p := Vector3(-950 if frame%2 else 950,12,-950)
		island.set_focus(p)
		var c: Vector2i = island.chunk_for_island(p)
		var pending: int = loader._pending.size()
		loader._process(1.0/60.0)
		check(loader._pending.size()==maxi(0,pending-3),"重排三项预算")
		late=0
		for piece in loader._pieces:
			if piece.first==c:
				check(piece.colliding and piece.source.mesh==piece.original and piece.source.is_visible_in_tree(),"远跳落脚")
			if piece.first.y==67 and (piece.source.is_visible_in_tree() or piece.colliding):
				late+=1
		var state: Dictionary = loader.stream_state()
		peak=maxi(peak,state.pending)
		if state.has("warm"):
			check(state.warm<=state.warm_limit,"换向缓存不越限")
	print("连续64帧折返 持续视野外残留=",late," 最大排队=",peak)
	check(late==0,"连续换向回卸不可饿死")
	move(PORT)
	var done: Dictionary = loader.stream_state()
	check(done.visible==25 and done.collision==9 and done.proxy==39,"最终无陈旧请求")

func _detach() -> void:
	var p := PORT if group_name=="port" else Vector3(-10360,3,10350)
	move(p)
	var prior: int = loader.stream_state().total
	var saved: Array = island.anchors()
	var originals := {}
	var enabled := {}
	for piece in loader._pieces:
		if piece.original:
			originals[piece.source]=piece.original
		enabled.merge(piece.body_modes)
	root.remove_child(island)
	var unrestored := 0
	for source in originals:
		unrestored+=int(source.mesh!=originals[source] or not source.visible or not source.get_parent().visible)
	for body in enabled:
		unrestored+=int(body.process_mode!=enabled[body])
	print("离树 未复位=",unrestored," 运行碰撞=",loader.get_child_count()," ",loader.stream_state())
	check(unrestored==0 and loader.get_child_count()==0,"离树归还原件")
	check(loader.stream_state().total==0 and loader.stream_state().get("warm",0)==0,"离树释放索引与缓存")
	root.add_child(island)
	var immediate: Dictionary = loader.stream_state()
	print("重入当帧 ",immediate)
	check(immediate.total==prior and immediate.collision>0,"重进当帧脚下就绪")
	await process_frame
	settle()
	check(loader.stream_state().total==prior and loader.stream_state().collision>0,"重入重新索引")
	check(island.anchors()==saved,"重入不重复挂点")

func _coast() -> void:
	var accepted: Array = island.module_state().accepted
	check(accepted.size()==11 and island.module_state().missing==["03_streets","04_rooms"],"实物依赖组合")
	for id in accepted:
		var module: Node = island.get_module_by_id(id)
		check(module==island.get_module_by_id(id.left(2)) and island.CONTRACT.all(module.has_method),"保留六接口 "+id)
	check(island.get_module_by_id("13").get_node("OceanSurface").visible,"共享海水")
	island.set_ocean_enabled(false)
	check(not island.get_module_by_id("13").get_node("OceanSurface").visible,"禁用海水")
	island.set_ocean_enabled(true)
	var before: Array = island.anchors()
	var found := {}
	for item in before:
		check(not found.has(item.id) and item.position==item.local_position and item.position.is_finite(),"挂点唯一且岛内")
		found[item.id]=item
	check(island.festivals.size()==5,"五地标实际进入")
	for i in island.trails.size():
		var trail: PackedVector3Array = island.trails[i]
		var stop: Node3D = island.festivals.get(island.DISTRICTS[i])
		if not stop or trail.size()<2:
			check(false,"缺少地标路线")
			continue
		var id: String = island.FESTIVALS[i]
		var back := trail.duplicate()
		back.reverse()
		if stop.has_method("return_walk"):
			back=stop.return_walk()
			if not back[0].is_equal_approx(trail[-1]):
				back.insert(0,trail[-1])
		var vista: PackedVector3Array = stop.vista()
		check(vista.size()>=2 and vista[0].is_finite() and vista[0]!=vista[1],"原观景点")
		check(found[id+"_fete_arrival"].position==trail[0] and found[id+"_fete_imprint"].position==trail[-1],"到达与印记")
		for low in [false,true]:
			island.set_low_detail(low)
			island.set_night(float(low))
			move(trail[0])
			check(stop.visible and stop.process_mode!=Node.PROCESS_MODE_DISABLED,"抵达可见")
			var sky: Dictionary = island.get_module_by_id("14").current_state()
			check(sky.focus==trail[0] and sky.low_detail==low and sky.night_amount==float(low),"天光联动")
			_trace(trail,id+" 去")
			_trace(back,id+" 返")
			move(trail[-1]+Vector3(1200,0,0))
			check(stop.visible,"退出滞回带")
			move(trail[-1]+Vector3(1301,0,0))
			check(not stop.visible and stop.process_mode==Node.PROCESS_MODE_DISABLED,"回卸地标")
			move(trail[-1]+Vector3(1200,0,0))
			check(not stop.visible,"进入滞回带")
			move(trail[-1]+Vector3(1149,0,0))
			check(stop.visible,"重入地标")
			move(FAR)
		print("地标 ",island.FETE_NAMES[i]," 原机位=",vista," 去/回节点=",trail.size(),"/",back.size())
	check(island.anchors()==before,"沿岸全程挂点不变")
	var gate := Vector3(10240,0,512)
	var deck := Vector3(-422,1.7,9954)
	var below := Vector3(deck.x,0,deck.z)
	for low in [false,true]:
		island.set_low_detail(low)
		move(gate)
		check(not island.blocked(gate) and island.floor_height(gate)<.9,"鲸门水道不吸上桥")
		check(island.blocked(gate+Vector3(32,0,0)),"鲸门石柱")
		move(deck)
		check(absf(island.floor_height(deck)-deck.y)<.01 and not island.blocked(deck),"潟湖桥面")
		check(island.floor_height(below)<-1.20 and not island.blocked(below),"潟湖下层")
		check(island.blocked(Vector3(-515,1.7,10072)),"潟湖实物障碍")
		print("跨层 low=",low," 桥面=",island.floor_height(deck)," 水下=",island.floor_height(below)," 鲸门水道=",island.floor_height(gate))
	print("沿岸 模块=",accepted.size()," 挂点=",found.size()," 地标=",island.festivals.size()," 步行采样=",route_samples)

func _trace(route: PackedVector3Array, label: String) -> void:
	var errors := 0
	var last_y := route[0].y
	for j in range(1,route.size()):
		var a := route[j-1]
		var b := route[j]
		var steps := ceili(a.distance_to(b)/0.114)
		for k in range(steps+1):
			var point := a.lerp(b,float(k)/steps)
			var anchor_y := point.y
			point.y=last_y
			var height: float = island.floor_height(point)
			point.y=height
			if not is_finite(height) or absf(height-last_y)>.8 or absf(height-anchor_y)>.62 or island.blocked(point):
				if errors==0:
					print("路线首差 ",label," 段=",j," 样点=",point," 目标高=",anchor_y)
				errors+=1
			last_y=height if is_finite(height) else anchor_y
			route_samples+=1
	check(errors==0,label+" 脚底及阻挡异常数="+str(errors))
