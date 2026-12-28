extends SceneTree

var fails := 0
var game

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		push_error(label)

func check_feast() -> void:
	var finishes := {}
	for item:MeshInstance3D in game.store.find_children("*","MeshInstance3D",true,false):
		var material:=item.get_active_material(0) as StandardMaterial3D
		expect(material!=null,"没有摊位材质 "+str(item.name))
		if not material:
			continue
		finishes[str(item.name)]=true
		expect(material.emission_enabled==(item.name==&"Paper"),"只有灯纸可自发光 "+str(item.name))
		if item.name==&"Paper":
			expect(material==game.stall_paper and material!=item.mesh.surface_get_material(0),"昼夜不应改写共享灯纸")
			expect(item.get_aabb().position.y>1.53 and item.get_aabb().end.y<2.06,"灯纸不得混入食物或绣纹")
	for finish in ["Jade","Paper","Weft","Glaze","Soup","Chive","Rice","Squash","Chopstick"]:
		expect(finishes.has(finish),"缺少摊位部件 "+finish)
	var particles:=0
	for i in 3:
		var emitter:=game.store.get_node_or_null("汤汽%d"%(i+1)) as CPUParticles3D
		expect(emitter!=null,"没有汤汽 %d"%i)
		if emitter:
			expect(emitter.position.distance_to(Vector3((i-1)*.62,1.225,0))<.01
				and emitter.emission_box_extents.length()<.16 and emitter.emitting
				and emitter.lifetime>=.2 and emitter.lifetime<=.4,"蒸汽须在碗口收束 %d"%i)
			expect(emitter.mesh.material.billboard_keep_scale and emitter.scale_amount_max<=.16,
				"面向相机的蒸汽应保留粒子尺寸，不能放大遮住整碗")
			particles+=emitter.amount
	expect(particles==20,"汤汽粒子预算")
	print("FEAST finishes=",finishes.size()," steam=",particles)

func leg(target: Vector3) -> bool:
	for i in range(1350):
		var off: Vector3 = target - game.pos
		off.y=0
		if off.length()<.1:
			return true
		var p: Vector3 = game.pos
		if not game.walk(off.limit_length(.10)):
			push_error("步行中断 %s -> %s，地面 %s，阻挡 %s"%[p,target,game.island.floor_height(p+off.limit_length(.10)),game.island.blocked(p)])
			return false
		if i%40==0:
			game.island.set_focus(game.pos)
	return false

func run() -> void:
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.automated=true
	game.save_path="user://test_%d.cfg"%Time.get_ticks_usec()
	await process_frame
	var isle=game.island
	var state: Dictionary = isle.module_state()
	print("WORLD ",state.accepted," anchors=",isle.anchors().size()," rejected=",state.rejected_anchors.size())
	expect(state.accepted.size()==13 and state.invalid.is_empty(),"模块不齐")
	if state.accepted.size()!=13:
		quit(1)
		return
	for node in ["Dock","Spawn","Summit"]:
		expect(isle.get_node(node) is Marker3D,node)
	var suns := 0
	for light in game.find_children("*","DirectionalLight3D",true,false):
		if light.is_visible_in_tree():
			suns+=1
	expect(suns==1,"唯一主光")
	check_feast()
	expect(state.rejected_anchors.is_empty(),"存在被拒绝的挂点")
	var lagoon_water = isle.get_module_by_id("11").get_node_or_null("潮面/浅海潟湖")
	expect(lagoon_water != null and not lagoon_water.visible,"莲糖湾应使用统一海面")
	expect(game.sea.floor_height(game.MOORING)<-1.2 and is_finite(game.sea.floor_height(game.MOORING)),"系船水深")
	expect(game.sea.blocked(game.SPAWN),"干地不可通船")
	var anchors := {}
	for record in isle.anchors():
		expect(not anchors.has(record.id) and record.position is Vector3 and record.position.is_finite(),"重复或无效挂点"+str(record.id))
		anchors[record.id]=true
	var counts := {}
	for x in 128:
		for z in 128:
			var c := Vector2i(x,z)
			var p: Vector3 = isle.chunk_origin(c)
			var owner: String = isle.region_for_chunk(c)
			expect(isle.chunk_for_island(p)==c and isle.world_to_island(isle.island_to_world(p)).is_equal_approx(p),"坐标")
			counts[owner]=counts.get(owner,0)+1
	expect(counts.size()==9,"地表所有者")
	for i in 30:
		isle.set_focus(Vector3(-.3 if i%2 else .3,3,-.25 if i%3 else .25))
		if i%5==0:
			isle.set_low_detail(i%2==0)
		await process_frame
	expect(anchors.size()==isle.anchors().size(),"跨块丢挂点")
	game.home()
	expect(leg(game.DOCK),"出生点到港")
	game.interact()
	expect(game.phase==1,"取鱼")
	var porch := Vector3(-16,2.8,45)
	expect(leg(game.SPAWN) and leg(porch) and leg(game.INN),"港口到客栈")
	game.interact()
	expect(game.phase==2,"备席")
	var door := Vector3(-16,2.8,41.4)
	expect(leg(door),"客栈门前")
	var room=game.rooms
	expect(not room.nearest_door(door).is_empty() and room.nearest_door(game.DOCK).is_empty(),"门扇提示范围")
	expect(room.interact_nearest(door),"开门")
	for i in 45:
		await physics_frame
	expect(leg(Vector3(-16,2.8,38.8)) and leg(door),"穿过客栈门槛并退出")
	expect(room.interact_nearest(door),"关门")
	expect(leg(porch) and leg(game.SPAWN) and leg(game.DOCK),"返回港口")
	game.interact()
	expect(game.phase==3 and game.meals==1,"开席")
	game.board()
	for i in 180:
		game.sail(Vector2(0,1),1.0/60.0)
	print("SAIL ",game.MOORING," -> ",game.pos)
	expect(game.pos.x < game.MOORING.x-20,"起航")
	expect(game.save_game(),"存航记")
	var saved: Vector3 = game.pos
	game.home()
	expect(game.restore() and game.mode==game.SAIL and game.pos.is_equal_approx(saved) and game.phase==3,"读档还原航行")
	for i in 130:
		game.sail(Vector2(0,-1),1.0/60.0)
	expect(game.pos.distance_to(game.MOORING)<34,"倒船靠岸")
	game.disembark()
	game.interact()
	expect(game.phase==0 and game.meals==1,"重启航程")
	for i in 9:
		game.view(i)
		game._update_camera(1)
		game._apply_sky(i%5)
		expect(is_finite(game.sea.floor_height(game.pos)) and game.depth_cache.size()<=9,"水深切换 %d"%i)
		expect(game.eye.position.is_finite() and game.eye.position.distance_to(game.VIEWS[i])<.01,"观景 %s"%i)
		await process_frame
	expect(game.seen==511,"舆图")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(game.save_path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path+suffix))
	print("VOYAGE ", "PASS" if fails==0 else "FAIL", " failures=",fails)
	quit(0 if fails==0 else 1)
