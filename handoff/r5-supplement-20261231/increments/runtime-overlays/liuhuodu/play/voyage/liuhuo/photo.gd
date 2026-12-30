extends SceneTree
## 只在独立验收画面中拍摄。探索验证走输入测试，这里只检查构图、摆件与色彩。
var g
var work:String
var fails:=0
var plate:=false
func _initialize() -> void:
	run.call_deferred()

func shot(key:String,frames:=6) -> void:
	for j in frames:
		await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var result:=ERR_CANT_CREATE
	if img:
		result=img.save_jpg(work.path_join(key+".jpg"),.929) if plate else img.save_png(work.path_join(key+".png"))
	if result!=OK:
		fails+=1
	else:
		print("FRAME ",key," ",img.get_size())

func look(p:Vector3,dest:Vector3,weather:int,mode:int) -> void:
	var delta:Vector3=(p+(Vector3.UP*1.66 if mode==0 else Vector3.ZERO)).direction_to(dest)
	g._place(p,mode,atan2(-delta.x,-delta.z),asin(delta.y))
	g._apply_sky(weather)
	g._update_camera(1.)
	g.chart.toast=""
	g.chart.pulse=0.
	for j in 180:
		if g.market._pending==-1 and g.market._wanted.is_empty():
			break
		await process_frame

func run() -> void:
	var opts=OS.get_cmdline_user_args()
	work=ProjectSettings.globalize_path("res://../验收/").path_join("现场" if opts.is_empty() else opts[0].get_file())
	DirAccess.make_dir_recursive_absolute(work)
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	g=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(g)
	g.automated=true
	g.save_path="user://journey_test_photo_%s.cfg"%OS.get_process_id()
	var f=g.market
	var o:Vector3=f.CENTER
	await process_frame
	g.chart.hidden_hud=true
	if opts.has("--folio"):
		plate=true
		await folio()
	elif not opts.has("--book"):
		await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.29,1,0)
		print("RACK ",f.rack.keys()," actors=",f.people.keys())
		for mat in f.rack.Store0.get_surface_count():
			print("MATERIAL ", f.rack.Store0.surface_get_material(mat).resource_name)
		await shot("01-渡口")
		await look(o+Vector3(22.41,0,.71),o+Vector3(5,1.42,.01),0,0)
		await shot("02-灶街")
		await look(o+Vector3(11,12,18),o+Vector3(-1.2,0,0),1,2)
		await shot("03-薄暮")
		g.host_met=1
		g.firelights=255
		g.signatures=16383
		g.last_table=1
		g.seatings=1
		g.meals=1
		g.met=16383
		f.apply_record()
		for i in 9:
			await look(f.service(i),f.actor_pos(i)+Vector3.UP*1.36,2 if i in [2,3,5,7] else 1,0)
			await shot("cook%d"%i)
		await look(o+Vector3(23,0,.45),o+Vector3(-14,1.76,0),2,0)
		await shot("04-入夜")
		await look(o+Vector3(-20.21,0,.29),o+Vector3(-23,.93,0),2,0)
		await shot("05-席面")
		await look(o+Vector3(33,14,19),o+Vector3(-2,0,0),2,2)
		await shot("06-全貌")
		await look(o+Vector3(9.62,0,.21),o+Vector3(-6,.93,-2.4),4,0)
		await shot("07-雨中")
	else:
		await menus(opts)
	for suffix in ["",".bak",".new",".bak.new"]:
		if FileAccess.file_exists(g.save_path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path+suffix))
	g.queue_free()
	await process_frame
	await process_frame
	print("PHOTO ","PASS" if fails==0 else "FAIL", " failures=",fails)
	quit(0 if fails==0 else 1)

func menus(opts:PackedStringArray) -> void:
	var f=g.market
	var b=g.nightbook
	g.chart.hidden_hud=false
	if opts.has("--street"):
		await stalls()
		return
	if not opts.has("--night"):
		await shot("01-港口",14)
		b.ferry_intro()
		await shot("02-船票",19)
		b.close()
		await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.29,1,0)
		await shot("03-登渡")
		b.visit_cook(8)
		await shot("04-余晚",30)
		b.close()
		g.host_met=1
		b.target=0
		f.apply_record()
		await look(f.CENTER+Vector3(19.21,0,.12),f.actor_pos(1)+Vector3.UP*1.29,1,0)
		await shot("05-指路",24)
		for i in 8:
			await look(f.service(i),f.actor_pos(i)+Vector3.UP*1.19,2 if i in [1,3,5,7] else 1,0)
			b.visit_cook(i)
			if not b.mode==b.SPEAK:
				fails+=1
				continue
			b.advance()
			b.advance()
			await shot("work%d"%i,32)
			b.start_demo()
			await shot("watch%d"%i,[119,86,136,166,54,57,95,134][i])
			b.end_demo()
			b.close()
			g.firelights|=1<<i
			f.apply_record()
		await look(f.CENTER+Vector3(0,0,.12),f.actor_pos(3)+Vector3.UP*1.34,2,0)
		g.chart.help=true
		g.chart.atlas.level=4
		g.chart.atlas.update_center()
		await shot("06-舆图",22)
		g.chart.help=false
		for i in 4:
			b.unfold(i)
			b.selected=[3,12,1,3][i]
			await shot("menu%d"%i)
			if i in [0,1]:
				b.flip_story()
				await shot("original%d"%i)
				for row in b.tab_len():
					b.selected=row
					await RenderingServer.frame_post_draw
				b.flip_story()
			for j in b.tab_len():
				b.selected=j
				await RenderingServer.frame_post_draw
		b.close()
	g.host_met=1
	g.firelights=255
	g.meals=1
	g.phase=3
	g.signatures=16383
	g.logbook=510
	g.met=16383
	b.target=8
	f.apply_record()
	await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.27,2,0)
	b.visit_cook(8)
	for i in 6:
		if b.mode==b.SPEAK:b.advance()
	if b.mode==b.WORK:
		await shot("work8",32)
		b.start_demo()
		await shot("watch8",102)
		b.end_demo()
		for j in 3:
			b.kit.cursor=int(b.kit.rec.answer[j])
			b.verify_step()
		b.advance()
	await shot("07-选席",25)
	for i in 2:
		b.choice=i
		b.choose()
		for j in 4:
			await shot("night%d-%d"%[i,j],32)
			b.movie_next()
		await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.27,2,0)
	await shot("08-回到渡口",23)
	if not opts.has("--night"):await stalls()
	if b.overflow>0:fails+=b.overflow
	print("STORY INK overflow=",b.overflow," modes=",b.mode," size=",b.size," scale=",b.zoom)

func stalls() -> void:
	var f=g.market
	var b=g.nightbook
	var group=g.neighbors
	g.chart.hidden_hud=false
	g.signatures=0
	g.met=0

	for row in preload("res://voyage/neighbor_test.gd").WALKS:
		if row.size()<3:continue
		var i:int=row[2]
		var p:Vector3=Vector3(row[0],group.feet[i].y,row[1])
		p.y=g.island.floor_height(p)
		await look(p,group.feet[i]+Vector3.UP*1.3,0 if i%2==0 else 1,0)
		for k in 380:
			if group.live.has(i) and group.current==i and g.running_time>group.lock_until:break
			await process_frame
		if not (group.live.has(i) and group.current==i):
			push_error("街坊取景 "+str(i)+" position="+str(p)+" current="+str(group.current)+" live="+str(group.live.has(i)))
			fails+=1
			continue
		b.visit_local(i)
		b.advance()
		b.advance()
		if b.mode!=b.WORK:
			fails+=1
			b.close()
			continue
		if plate:
			g.chart.hidden_hud=true
			g.target_yaw=b.work_yaw-.045
			g.target_pitch=atan2(group.feet[i].y-p.y-.534,p.distance_to(group.feet[i]))
		await shot("street%02d"%i,33)
		if not plate:
			b.start_demo()
			await shot("local%02d"%i,52)
			b.end_demo()
		b.close()
		await process_frame
	g.met=16383
	g.signatures=16383
	f.apply_record()
	g.chart.hidden_hud=true
	for i in 2:
		var side:float=(i*2-1)
		var top:Vector3=f.CENTER+f.SIDEBOARD*Vector3(1,1,side)
		await look(top+Vector3(0,0,-side*2.273),top+Vector3(0,.919,0),2,0)
		await shot("pantry%d"%i,23)
	if b.overflow>0:fails+=b.overflow
	print("STREET INK overflow=",b.overflow," labels=",b.wrap_cache.size())

func folio() -> void:
	var f=g.market
	var b=g.nightbook
	var o:Vector3=f.CENTER
	g.chart.hide()
	b.hide()
	g.chart.hidden_hud=true
	await look(g.VIEWS[0],g.LOOK[0],1,2)
	await shot("harbor",16)
	g.host_met=1
	g.met=16383
	g.firelights=255
	g.signatures=16383
	g.last_table=1
	g.seatings=1
	g.meals=1
	g.phase=3
	f.apply_record()
	await look(o+Vector3(23,0,.45),o+Vector3(-14,1.76,0),2,0)
	await shot("lights",28)
	await look(o+Vector3(31,16,24),o+Vector3(0,0,0),1,2)
	await shot("bay",18)
	await look(o+Vector3(13,0,.12),o+Vector3(-4,1.68,-2.13),1,0)
	await shot("market",22)
	for i in 9:
		await look(f.service(i)+Vector3(.163,0,0),f.actor_pos(i)+Vector3.UP*1.245,2 if i in [2,3,4,5,7] else 1,0)
		b.from_town=false
		b.talking=i
		b.begin_hands()
		b.start_demo()
		await shot("chef%d"%i,[119,86,136,166,54,57,95,134,102][i])
		b.close()
	await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.24,2,0)
	for i in 2:
		b.choice=i
		b.choose()
		for j in 4:
			g.chart.hidden_hud=true
			await shot("film%d-%d"%[i,j],39)
			b.movie_next()
		await look(f.LANDING,f.actor_pos(8)+Vector3.UP*1.29,2,0)
	await stalls()
