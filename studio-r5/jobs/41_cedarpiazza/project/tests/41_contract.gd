extends SceneTree
# 结构、混音、隔离记录与宿主开口实验。这里允许逐项回到固定采样点，里程一律不计入长线。
const Driver=preload("41_input_walk.gd")
const Stay=preload("res://districts/glass_deep/41_cedarpiazza/41_stay.gd")
const Geo=preload("res://districts/glass_deep/41_cedarpiazza/41_ground.gd")
const Q=preload("res://districts/glass_deep/41_cedarpiazza/41_quarters.gd")
const V=preload("41_views.gd")
const Support=preload("41_support.gd")
var d:=Driver.new()
var game
var city
var sound
var pawn
var info:={}
var report:=""

func _initialize() -> void:call_deferred("_run")
func expect(value:bool,message:String) -> bool:return d.check(value,message)

func _addresses() -> void:
	var found:={}
	var internal:=0
	for x in range(24,40):
		for z in range(24,40):
			var start:=Vector3(256*x-16384,-228,256*z-16384)
			for dx in [0.,255.998]:
				for dz in [0.,255.998]:
					var pos:=start+Vector3(dx,0,dz)
					var cell:=Vector2i(floori((pos.x+16384.)/256),floori((pos.z+16384.)/256))
					found[cell]=true
					if Geo.inside(pos-city.ORIGIN) and cell==Vector2i(x,z):internal+=1
	expect(internal==1024 and found.size()==256,"半开边界内寻址错误")
	for x in [-10240.,-6144.]:
		for z in [-10240.,-6144.]:
			for y in [-680.,-96.]:
				var p:=Vector3(x,y,z)
				expect(Geo.inside(p-city.ORIGIN)==(x==-10240. and z==-10240. and y==-680.),"三轴半开边界 "+str(p))
	var lines:=0
	for j in 33:
		for k in [-1.5,0.,1.5]:
			var foot:Vector3=city.ORIGIN+Vector3(k,0,7.26*j/32.)
			if not city.blocked(foot) and city.floor_height(foot)==foot.y:lines+=1
	expect(lines==99,"入口到归处不足三米")
	var keys:={}
	for point in city.anchors():
		expect(not keys.has(point.id) and (point.id.begins_with(city.PREFIX) or point.id in ["D36_41","D41_42"]),"锚点重名或跨组 "+point.id)
		keys[point.id]=true
	# Return 同时承担七步中的最后一步和存退入口，按业务编号只登记一次。
	var required:=["D36_41","D41_42"]
	for id in ["Spawn","Return","buy","mill","oven","side","table"]+Q.VISITS.keys():required.append(city.PREFIX+id)
	expect(required.size()==25 and keys.size()==required.size() and keys.has_all(required) and not city.has_node("Traveler"),"锚点数量或模块职责异常")
	info.addresses={"cells":found.size(),"in_half_open":internal,"min":[24,24],"max":[39,39],"spawn_to_return":lines,"unique_anchors":keys.size()}
	print("冻结坐标  ",info.addresses)

func _architecture() -> void:
	var profiles:={}
	var titles:={}
	var data:=[]
	var insides:=0
	var doorways:=0
	var fit:=0
	for room in city.city.blocks:
		var key:String=room.mesh
		var origin:=Geo.vec(room.pos)
		city.set_focus(city.ORIGIN+origin)
		var library=city.view.library
		var high:ArrayMesh=library.read(key)
		var low:ArrayMesh=library.read(key+"_lo")
		var box:=high.get_aabb()
		var tr:=Transform3D(Basis(Vector3.UP,room.angle),origin)
		var actual:AABB=tr*box
		var shapes:=[]
		for model in [high,low]:
			var surface:Array=model.surface_get_arrays(0)
			var nv:int=surface[Mesh.ARRAY_VERTEX].size()
			expect(nv>0 and nv==surface[Mesh.ARRAY_NORMAL].size() and nv==surface[Mesh.ARRAY_COLOR].size() and nv==surface[Mesh.ARRAY_TEX_UV].size() and model.surface_get_material(0)==library.stone,key+" 网格通道或材质异常")
			shapes.append(roundi(surface[Mesh.ARRAY_INDEX].size()/3.))
		expect(shapes[0]>shapes[1] and shapes[1]>0,key+" 低档网格无效")
		expect(Geo.inside(actual.position) and Geo.inside(actual.end),key+" 旋转包围超界")
		var levels:=PackedInt32Array()
		levels.resize(18)
		# 正视与侧视各九段的顶点最高处。刻度为厘米，和名称或三角形数无关。
		for v in high.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			for axis in [0,2]:
				var i:=clampi(floori((v[axis]-box.position[axis])*9./box.size[axis]),0,8)+(9 if axis==2 else 0)
				levels[i]=maxi(levels[i],roundi(v.y*100.))
		var stamp:=str(levels)
		expect(not profiles.has(stamp),"正侧顶线重合 "+key)
		profiles[stamp]=true
		titles[room.name]=true
		if actual.position.y<=.001 and actual.position.y>=-.18:fit+=1
		if room.indoors:
			insides+=1
			var id:String=Q.BY_ROOM[room.use]
			var end:Vector3=game.way.graph.get_point_position(game.way.stops[id])
			var begin:=Geo.vec(room.door)
			var free:=true
			for j in 49:
				var pos:Vector3=city.ORIGIN+begin.lerp(end,float(j)/48)
				if city.blocked(pos) or absf(city.floor_height(pos)-pos.y)>.002:free=false
			expect(Q.protected_space(room,end) and not Q.protected_space(room,begin) and free,room.name+" 入口或落脚面不符")
			if free:doorways+=1
			expect(game.shower.shelter(end)==id and game.shower.shelter(begin)!=id,room.name+" 室内仍在淋雨")
			expect(city.nearest(city.ORIGIN+end,id)==id and city.nearest(city.ORIGIN+end+Vector3.UP*.5,id)=="",room.name+" 交互命中或悬空反例异常")
			expect(city.nearest(city.ORIGIN+Geo.vec(city.city.sites[id].p).slide(Vector3.UP)+Vector3.UP*4.,id)=="",room.name+" 顶棚误触")
		data.append({"id":key,"name":room.name,"roof":room.variant,"indoors":room.indoors,"trig_high_low":shapes,"min":V.xyz(actual.position),"max":V.xyz(actual.end),"outline_cm":Array(levels)})
	expect(data.size()==30 and profiles.size()==30 and titles.size()==30 and insides==12 and doorways==12 and fit==30,"建筑、室内、触地或轮廓不足")
	info.architecture={"rooms":data,"doorways":doorways,"different_profiles":profiles.size(),"seated":fit}
	var spans:=[]
	for key in ["north","east"]:
		var mesh:ArrayMesh=city.view.library.read("waterway_"+key)
		var span:float=mesh.get_aabb().size.z
		var level:Array=city.city.layers[key]
		var gap:float=level[0][1]-level[1][1]
		expect(span>=167. and gap>=29. and gap<32.,"跨峡水道或上下层间隔不足 "+key)
		var path:Array=city.city.paths[key]
		var span_length:=Geo.vec(path[3]).distance_to(Geo.vec(path[4]))
		spans.append({"key":key,"mesh_with_feet":span,"walkable_span":span_length,"gap":gap})
	info.aqueducts=spans
	print("建筑  正侧顶线 ",profiles.size(),"  室内进出净线 ",doorways,"  触地 ",fit,"  跨峡断面 ",spans)
	city.set_focus(pawn.position)

func _open_gates() -> void:
	var lanes:=[]
	for id in ["D36_41","D41_42"]:
		var portal:Dictionary=city.city.gates[id]
		var outward:=Geo.vec(portal.normal)
		var side:=Geo.vec(portal.tangent)
		var center:Vector3=city.ORIGIN+Geo.vec(portal.center)
		var entry:=center-outward*16.
		city.set_focus(entry)
		city.set_gate_open(id,true)
		await physics_frame
		await physics_frame
		expect(city.nearest(center-outward*10.)=="" and city.use(center-outward*10.)=="","打开时还显示独立终点 "+id)
		for shift in [-5.35,-3.,0.,3.,5.35]:
			var start:Vector3=entry+side*shift
			var end:Vector3=center+side*shift-outward*.02
			pawn.position=start
			pawn.stop()
			var go:bool=pawn.step_by(end-start,false) and pawn.position.distance_to(end)<.003
			var near:Vector3=pawn.position
			var back:bool=pawn.step_by(start-end,false) and pawn.position.distance_to(start)<.003
			var clear:=0
			for height in [.021,1.5,6.98]:
				var beam:=PhysicsRayQueryParameters3D.create(start+Vector3.UP*height,end+Vector3.UP*height,1,[pawn.get_rid()])
				beam.hit_back_faces=true
				if pawn.get_world_3d().direct_space_state.intersect_ray(beam).is_empty():clear+=1
			expect(go and back and clear==3 and not city.blocked(end),"接应通行失败 "+id+" 侧移 "+str(shift)+" "+pawn.stop_reason)
			lanes.append({"id":id,"side":shift,"start":V.xyz(start),"turn":V.xyz(near),"end":V.xyz(pawn.position),"go":go,"back":back,"clear_rays":clear})
		city.set_gate_open(id,false)
		await physics_frame
		pawn.position=entry
		var result:bool=pawn.step_by(outward*12.,false)
		expect(not result and city.nearest(pawn.position)==id and not city.blocked(pawn.position),"恢复关闭后未挡住胶囊 "+id)
		expect(pawn.step_by(entry-pawn.position,false) and pawn.position==entry,"封口退路受阻 "+id)
	city.set_gate_open("D41_99",true)
	expect(city.ground.gate_state.size()==2 and not city.ground.gate_state.values().has(true),"无效开口改变冻结状态")
	info.open_lanes=lanes
	print("宿主显式开口  往返通道 ",lanes.size(),"  每线净空射线 3  距边 0.02 米掉头  重封后退出")
	pawn.position=city.ORIGIN
	city.set_focus(pawn.position)

func _courtyard() -> void:
	var route=game.way
	var passed:=[]
	var pieces:=0
	for link in route.links:
		if link[2]!="蓄水庭院":continue
		pieces+=1
		var a:Vector3=route.graph.get_point_position(link[0])
		var b:Vector3=route.graph.get_point_position(link[1])
		var side:=Vector3.UP.cross((b-a).normalized())
		for delta in [-.56,0.,.56]:
			var start:Vector3=city.ORIGIN+a+side*delta
			var end:Vector3=city.ORIGIN+b+side*delta
			pawn.position=start
			pawn.stop()
			city.set_focus(start)
			var go:bool=not city.blocked(start) and pawn.step_by(end-start,false) and pawn.position.distance_to(end)<.003
			var back:bool=go and pawn.step_by(start-end,false) and pawn.position.distance_to(start)<.003
			expect(go and back,"蓄水庭院未能双向通过 "+str([a,b,delta,pawn.stop_reason]))
			passed.append({"from":V.xyz(a),"to":V.xyz(b),"shift":delta,"go":go,"back":back})
	expect(pieces==5 and passed.size()==15,"庭院支路缺少街角采样")
	info.courtyard={"links":pieces,"trials":passed}
	print("蓄水庭院  ",pieces," 段  往返 ",passed.size()," 次，独立采样不并入里程")
	pawn.position=city.ORIGIN
	city.set_focus(pawn.position)

func _waves() -> void:
	var rows:=[]
	var keys:={}
	var total:=0
	var loops:=0
	var counts:=[0,0,0]
	for id in sound.bank:
		var wave:AudioStreamWAV=sound.bank[id]
		var samples:PackedByteArray=wave.data
		var path:String=sound.DIRECTORY+id+".s41"
		var signature:=FileAccess.get_sha256(path)
		expect(not keys.has(signature) and signature.length()==64,"重复或缺失声音 "+id)
		keys[signature]=true
		total+=samples.size()+44
		var n:=int(samples.size()/2.)
		var peak:=0
		var energy:=0.
		var continuity:=0
		var dc:=0.
		var prev:=samples.decode_s16(0)
		for j in n:
			var a:=samples.decode_s16(j*2)
			peak=maxi(peak,absi(a))
			energy+=float(a)*a
			dc+=a
			continuity=maxi(continuity,absi(a-prev))
			prev=a
		var rms:=sqrt(energy/n)
		var seam:=absi(samples.decode_s16(0)-prev)
		var cycle:bool=id in sound.LOOP
		if cycle:loops+=1
		var route:int=sound.bus[id]
		counts[route]+=1
		expect(wave.format==AudioStreamWAV.FORMAT_16_BITS and not wave.stereo and wave.mix_rate==22050 and samples.size()==n*2,"单声道格式错误 "+id)
		expect(peak>2048 and peak<32767 and rms>100. and absf(dc/n)<40.,"声源为空、偏置或削波 "+id)
		if cycle:
			expect(wave.loop_mode==AudioStreamWAV.LOOP_FORWARD and wave.loop_begin==0 and wave.loop_end==n and seam<=continuity and sound.players[id].playing,"循环范围、接点或播放异常 "+id)
		else:
			expect(wave.loop_mode==AudioStreamWAV.LOOP_DISABLED and seam==0 and prev==0,"单发起落不为零或循环 "+id)
		rows.append({"id":id,"route":sound.ROUTES[route],"samples":n,"peak":peak,"rms":snappedf(rms,.01),"mean":snappedf(dc/n,.001),"wrap_jump":seam,"largest_step":continuity,"loop":cycle,"sha256":signature})
	expect(keys.size()==30 and loops==6 and counts==[5,24,1] and sound.failures.is_empty(),"声源数目或三路归属不符")
	info.audio={"device":AudioServer.get_driver_name(),"unique":keys.size(),"bytes":total,"sample_rate":22050,"mono":true,"routes":counts,"waves":rows}
	print("波形  单声道 22050 Hz  PCM16  唯一 ",keys.size(),"  循环 ",loops,"  三路 ",counts,"  后端 ",AudioServer.get_driver_name())

func _controls() -> void:
	var base:Dictionary=game.atmosphere()
	d.press(KEY_V)
	await process_frame
	await process_frame
	expect(game.menu=="sound" and game.options.size()==5 and game.guide.hits.size()==5,"未显示三路增益与静音")
	for j in 3:
		var before:Array=sound.trims.duplicate()
		for k in before[j]:d.button(JOY_BUTTON_DPAD_LEFT)
		expect(sound.trims[j]==0,"手柄调零失败 "+str(j))
		for id in sound.players:
			if sound.bus[id]==j:
				expect(sound.players[id].volume_db<=-79. and (id not in sound.LOOP or sound.players[id].stream_paused),"静音不彻底 "+id)
		for k in before[j]:d.press(KEY_RIGHT)
		expect(sound.trims==before,"调整串路 "+str(j))
		d.press(KEY_DOWN)
	d.button(JOY_BUTTON_A)
	var old:Dictionary=sound.triggers.duplicate()
	sound.play_cue("coin")
	expect(sound.muted and sound.triggers==old and sound.players.values().all(func(n):return n.volume_db<=-79.),"全局静音仍发声")
	d.press(KEY_E)
	d.press(KEY_ESCAPE)
	expect(game.atmosphere()==base,"声音菜单没有恢复")
	for j in 5:d.press(KEY_T)
	sound._process(.5)
	expect(game.shower.visible and game.shower.falling and sound.expected.rain>.2 and sound.players.rain.volume_db>-40. and city.view.library.stone.get_shader_parameter("shower"),"雨天没有同时切换声音与雨幕")
	expect(game.shower.shelter(Vector3(-38,-31,-338))=="北桥底" and game.shower.shelter(Vector3(346,-33,45))=="东桥底","谷底雨穿过桥面")
	var observed:=[]
	for key in ["mill","trace_music","oven","trace_bath"]:
		var location:Vector3=city.ORIGIN+game.way.graph.get_point_position(game.way.stops[key])
		pawn.position=location
		game.shower.update_sky(city,location,true)
		sound.reconsider()
		expect(not game.shower.visible and sound.expected.rain<.1 and sound.indoor==key,"屋内雨声或遮雨异常 "+key)
		observed.append({"id":key,"rain":sound.expected.rain,"visible":game.shower.visible})
	pawn.position=city.ORIGIN
	d.press(KEY_T)
	expect(game.weather==0 and not game.shower.visible and not game.shower.falling and sound.expected.rain==0.,"晴天雨未停")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	sound.play_cue("bell")
	expect(sound.hidden and sound.triggers==old and sound.players.values().all(func(n):return n.volume_db<=-79.),"失焦仍有声音")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(not sound.hidden and not sound.players.theme.stream_paused and sound.players.theme.volume_db>-80.,"恢复焦点后没有继续音乐")
	d.key(KEY_SHIFT,true)
	d.key(KEY_W,true)
	d.hold(29)
	d.key(KEY_W,false)
	d.key(KEY_SHIFT,false)
	d.hold(20)
	await process_frame
	d.key(KEY_S,true)
	d.hold(46)
	d.key(KEY_S,false)
	d.hold(9)
	expect(sound.triggers.get("heel",0)>0 and sound.triggers.get("quick",0)>0,"跑、走音没有由输入触发")
	info.sound_controls={"inside_rain":observed,"steps":sound.triggers.duplicate(),"restored":game.atmosphere()}
	print("声音操作  三路各自归零与恢复  静音、失焦、屋内、按键脚步 ",sound.triggers)

func _bad_records() -> void:
	var original:Dictionary=city.snapshot()
	var tests:=[]
	var cases:=[["owner",1],["format","1"],["step",1.25],["step",-1],["step",99],["step",INF],["step",NAN],
		["seconds_left",1],["seconds_left",NAN],["coins",false],["meal",null],["set_table",true],["returned",1],
		["notes",["trace_seed","trace_seed"]],["notes",["trace_unknown"]],["visited",["D41_42","D41_42"]],["visited",[1]]]
	for item in cases:
		var bad:=original.duplicate(true)
		bad[item[0]]=item[1]
		city.restore(bad)
		tests.append(city.journey.issue)
		expect(city.journey.issue.contains(item[0]) and original==city.snapshot(),"损坏字段未定位或破坏现场 "+item[0])
	city.restore(original)
	var store=game.stay
	store.setup(true)
	if not expect(store.directory.contains("/scratch/41_checks/") and not DirAccess.dir_exists_absolute(store.directory),"反例需要独占测试档"):return
	expect(store.save(city.journey) and store.latest(city.journey)==original and store.options=={},"原格式只有进度的记录无法读取")
	var legacy:String=store.restored_from
	var hash_before:=FileAccess.get_sha256(legacy)
	var path:String=store._slot(1)
	var wrong:Dictionary=game.atmosphere()
	wrong.levels=[5,1,6]
	for content in ["{","[]",JSON.stringify({"revision":2,"state":original,"scene":wrong})," ".repeat(32769)]:
		var f:=FileAccess.open(path,FileAccess.WRITE)
		f.store_string(content)
		f.close()
		expect(store.latest(city.journey)==original and store.recovered and store.version==1 and store.restored_from==legacy and store.report!="","截断、超量或场景坏档未回退")
		tests.append(store.report)
	expect(FileAccess.get_sha256(legacy)==hash_before,"回退时覆盖了老档")
	expect(store.save(city.journey,game.atmosphere()) and store.latest(city.journey)==original and not store.recovered and store.version==2,"重写损坏槽后不能回读")
	# 烘烤中途恢复。状态由现场三次按键取得，模拟宿主在窑前截取快照。
	pawn.position=city.ORIGIN
	for id in ["buy","mill","oven"]:
		pawn.position=city.ORIGIN+game.way.graph.get_point_position(game.way.stops[id])
		d.press(KEY_E)
	city._process(1.625)
	var baking:Dictionary=city.snapshot()
	expect(baking.step==3 and is_equal_approx(baking.seconds_left,2.375),"未能在烘烤中段采样")
	city._process(7.)
	d.press(KEY_E)
	expect(city.journey.step==4,"无法先完成出炉")
	city.restore(baking)
	city.view._process(.01)
	expect(city.journey.step==3 and city.view.food.visible and city.view.food.scale.y>.6 and city.view.food.scale.y<.73,"半熟烘烤恢复不符")
	city._process(2.374)
	d.press(KEY_E)
	expect(city.journey.step==3,"少一毫秒仍可拿走")
	city._process(.002)
	d.press(KEY_E)
	expect(city.journey.step==4 and not city.view.food.visible,"烘烤结束后未能出炉")
	city.restore(original)
	pawn.position=city.ORIGIN
	info.negative={"bad_fields_and_files":tests,"legacy_preserved":hash_before==FileAccess.get_sha256(legacy),"restored_revision":store.version,"baking_seconds":baking.seconds_left}
	print("损坏字段和文件 ",tests.size(),"  旧格式保留并恢复到序号 ",store.version,"  窑中余时 ",baking.seconds_left," 秒")

func _run() -> void:
	if DisplayServer.get_name()!="headless" or not "--guest" in OS.get_cmdline_user_args():
		quit(2)
		return
	var folder:=Stay.workspace().path_join("scratch/reports")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(2)
		return
	report=folder.path_join("41_全区核验.json")
	root.size=Vector2i(1280,720)
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.city.set_process(false)
	game.city.view.set_process(false)
	d.attach(game)
	city=game.city
	sound=game.music
	pawn=game.pawn
	await physics_frame
	await physics_frame
	_addresses()
	_architecture()
	await _open_gates()
	_courtyard()
	_waves()
	await _controls()
	_bad_records()
	var support:=Support.new()
	support.measure(city)
	for issue in support.problems:expect(false,issue)
	expect(support.results.size()==58 and support.problems.is_empty(),"实物触地或承托检查不完整")
	info.contact={"samples":support.results,"max_gap_m":support.worst,"issues":support.problems}
	info.engine=Engine.get_version_info().string
	info.checks=d.checks
	info.failures=d.failure
	info.unverified=["实听与外放","实机输入与像素","人物接触","邻区整合"]
	var file:=FileAccess.open(report,FileAccess.WRITE)
	if expect(file!=null,"未能写入核验报告"):
		file.store_string(JSON.stringify(info,"\t",true,true)+"\n")
		file.close()
	await game.stop_scene()
	if d.failure.is_empty():print("41_ZONE_OK  结构、开口、混音与坏档  检查 ",info.checks,"  异常 0")
	else:print("41 全区核验异常 ",d.failure.size())
	quit(0 if d.failure.is_empty() else 1)
