extends SceneTree
var game
var errors:=0
var checks:=0
func _initialize()->void:
	run.call_deferred()
func check(value:bool,label:String)->void:
	checks+=1
	if not value:
		errors+=1
		if errors<12:push_error(label)
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").begins_with(OS.get_environment("TIDE_PROFILE").replace("\\","/")+"/"):
		quit(2);return
	seed(91837);set_meta("voyage_test_save","user://journey_test_coast.cfg")
	game=preload("res://voyage/harbor.tscn").instantiate();root.add_child(game)
	await process_frame
	await physics_frame
	var g=game.island.get_module_by_id("02");var st=game.island.get_module_by_id("03");var w=st._watch
	var b=w.skiff;var u=g.hillside
	check(game.automated and game.soundings.active,"存档隔离与海图")
	check(w.steps.size()==8 and w.blocked(w.Tower.CENTER+Vector3.UP*3.),"基础碰撞")
	for step:Dictionary in w.steps:check(step.base<step.grade and step.base<g.floor_height(step.at),"踏步悬空")
	var near_road:=0;var bad:=0
	for p:Vector3 in u.roots:
		if is_finite(st.floor_height(p)):bad+=1
		if g.Profile.surface(Vector2(p.x,p.z)).z<.19:near_road+=1
	check(bad==0 and near_road==0,"穿路草簇")
	print("LAND grass=",u.grass_count," raised=",bad," paved=",near_road," pine=",u.tree_count," reefs=",w.shore.rocks)
	var peak:=0.;var vertices:=0;var unchanged:=0;var channel:=0
	for grid:Dictionary in g._grids.values():
		for p:Vector3 in grid.vertices:
			vertices+=1
			if p.x< -190. and p.z<0.:peak=maxf(peak,p.y)
			if p.y<.0 and p.x< -105. and absf(p.z-64.)<14. and p.x> -267.:
				channel+=1
				if p.y< -1.2:unchanged+=1
	check(peak>78. and peak<235.,"远岭顶高")
	check(channel>0 and unchanged==channel,"航道水深")
	print("RIDGE high=",peak," mesh=",vertices," deep=",unchanged,"/",channel)
	for p:Vector3 in [Vector3(-497,0,-337),Vector3(-349,0,-126),Vector3(-659,0,42),Vector3(451,0,216),Vector3(-16,0,40),Vector3(-66,0,64),Vector3(736,0,-736)]:
		var y:float=g.floor_height(p)
		var ray:=PhysicsRayQueryParameters3D.create(game.island.to_global(p+Vector3.UP*255.),game.island.to_global(p-Vector3.UP*20.))
		var hit:Dictionary=game.island.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider.get_parent().name.begins_with("Tile_"):
			check(absf(game.island.to_local(hit.position).y-y)<.015,"碰撞与地面不合 "+str(p))
			print("CONTACT ",p," y=",y)
	for pos:Vector3 in [Vector3(-66,2.4,64),Vector3(-96,1.25,64),Vector3(-147,0,64),Vector3(-231,0,64)]:check(not w.blocked(pos),"港内受阻")
	for x in range(-266,-113,4):
		for z in [54,64,74]:check(game.pilot.clear(Vector3(x,0,z),PI/2),"航道净空 "+str(x)+"/"+str(z))
	check(not game.pilot.clear(b.BERTH,PI/2),"系泊区应拦船")
	for i in b.depth.size():check(b.depth[i]<-.40,"船底触地 "+str(b.depth[i]))
	var y0:=INF;var y1:=-INF;var error:=0.;var yaw:=0.
	for i in 181:
		w.ocean._clock=.1*i;w.elapsed=.1*i;w._rotate_light();b.float_on_sea(w.ocean)
		y0=minf(y0,b.hull.position.y);y1=maxf(y1,b.hull.position.y)
		for j in 2:
			error=maxf(error,(b.lines[j].transform*Vector3.RIGHT).distance_to(b.hull.transform*b.HOOKS[j]))
			error=maxf(error,b.lines[j].position.distance_to(b.POSTS[j]))
		var light:Vector2=w.ocean._material.get_shader_parameter("watch_direction")
		check(light.is_equal_approx(w.bearing) and light.is_equal_approx(w.lens.get_shader_parameter("direction")),"镜片水面不同步")
		if i==0:yaw=w.bearing.angle()
	check(absf(w.bearing.angle()-yaw)<.0001 and error<.001 and y1-y0>.003,"灯周期或缆绳")
	print("SKIFF depth=",b.depth," travel=",y1-y0," tether=",error)
	for index in 5:
		game._apply_sky(index)
		check(is_equal_approx(w.strength,[.024,.61,1.,.95,.83][index]),"天气 "+str(index))
		for low in [true,false]:
			game.island.set_low_detail(low)
			check(w.low==low and u.off==low and u.patches[0].visible!=low,"画质 "+str(index))
			check(w.shaft.visible==(index!=0 and not low),"雾灯 "+str(index))
	st.set_focus(Vector3(1384,0,314));check(not w.is_processing() and not b.visible,"离港")
	st.set_focus(game.SPAWN);check(w.is_processing() and b.visible,"返港")
	game.home()
	for i in 280:
		if not game.walk(Vector3(-.1,0,0)):break
	check(game.pos.distance_to(game.DOCK)<.32,"步行栈桥 "+str(game.pos));game.board()
	check(game.mode==game.SAIL,"登船");game.disembark();check(game.mode==game.WALK,"下船")
	print("COAST ","PASS" if not errors else "FAIL", " checks=",checks," failures=",errors)
	game.queue_free();await process_frame;await process_frame;quit(1 if errors else 0)
