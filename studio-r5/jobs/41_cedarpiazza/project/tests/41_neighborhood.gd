extends SceneTree
# 按手记选路，用同一行走体从出生点连贯走过所有街坊再回到归处。
const Q=preload("res://districts/glass_deep/41_cedarpiazza/41_quarters.gd")
const Stay=preload("res://districts/glass_deep/41_cedarpiazza/41_stay.gd")
const Drive=preload("41_input_walk.gd")
const Sight=preload("41_sightlines.gd")
const Views=preload("41_views.gd")
const ORDER=["trace_seed","trace_rim","trace_drift","trace_honey","trace_clay","trace_script",
	"trace_pair","trace_leaf","trace_dye","trace_bath","trace_seat","trace_guest","trace_music",
	"trace_cup","trace_wheat","trace_cold"]
var driver:=Drive.new()
var sight:=Sight.new()
var views:=Views.new()
var game
var city
var pawn
var records:=[]
var inside:={}
var outside:={}
var report_dir:=""
var session:=""
var reload_run:=false

func _initialize() -> void:call_deferred("_run")

func check(ok:bool, message:String) -> bool:return driver.check(ok,message)

func _target(id:String) -> bool:
	if id=="return":
		driver.press(KEY_TAB)
	else:
		driver.press(KEY_J)
		if not check(game.menu=="book" and game.options.size()==16,"手记缺页"):return false
		var ix:int=game.options.find(id)
		if not check(ix>=0,"没有手记 "+id):return false
		if absi(ix-game.cursor)>=8:driver.press(KEY_RIGHT)
		for i in 8:
			if ix==game.cursor:break
			driver.press(KEY_DOWN if ix>game.cursor else KEY_UP)
		driver.button(JOY_BUTTON_A)
	game._refresh()
	return check(game.menu=="" and game.way.cue==id and not game.way.route.is_empty(),"不能选择去处 "+id)

func _road(id:String) -> bool:
	if not _target(id):return false
	var before:float=pawn.step_total
	var events:int=driver.events
	var goal:Vector3=game.way.graph.get_point_position(game.way.stops[id])
	var through:PackedVector3Array=game.way.route.duplicate()
	for target in through:
		if not driver.drive([[target.x,target.z]]):return false
		var pos:Vector3=pawn.position-city.ORIGIN
		var y:float=city.floor_height(pawn.position)
		if not check(absf(y-pawn.position.y)<.002 and not city.blocked(pawn.position),"站位与地形不符 "+str(pos)):return false
		for room_id in city.journey.rooms:
			var room:Dictionary=city.journey.rooms[room_id]
			if Q.protected_space(room,pos):inside[room_id]=true
			elif inside.has(room_id):outside[room_id]=true
	game._refresh()
	var p:Vector3=pawn.position-city.ORIGIN
	if not check(p.distance_to(goal)<.145 and game.raw_prompt==id,"未到 "+id+" 现场 "+str(p)+" 命中 "+game.raw_prompt):return false
	var distance:float=pawn.step_total-before
	var row:={"id":id,"meters":distance,"nodes":through.size(),"events":driver.events-events,"foot":[p.x,p.y,p.z]}
	records.append(row)
	print("沿街到达 ",id,"  落脚 ",p,"  本段 ",snappedf(distance,.001)," 米  运动输入 ",row.events)
	return true

func _visit(id:String) -> bool:
	if not _road(id):return false
	var old:Dictionary=city.snapshot()
	var cue:String=Q.VISITS[id][3]
	var count:int=game.music.triggers.get(cue,0)
	if not check(game.action_name()==Q.VISITS[id][1],"动手提示与器物不符 "+id):return false
	driver.press(KEY_R)
	driver.hold(2)
	_face(id,0)
	city.set_low_detail(true)
	driver.hold(2)
	_face(id,0)
	city.set_low_detail(false)
	driver.press(KEY_E)
	var post:Dictionary=city.snapshot()
	check(game.music.triggers.get(cue,0)==count+1 and game.music.last_action==cue,"动作声音不符 "+id)
	if not check(city.journey.last_event=="story" and post.notes.size()==old.notes.size()+1 and id in post.notes and post.step==0 and post.coins==3 and game.hint==Q.VISITS[id][2],"首次走访错误 "+id):return false
	driver.button(JOY_BUTTON_A)
	check(city.journey.last_event=="recall" and city.snapshot()==post and game.hint==city.city.notes[id].text,"重复动手改变了结果 "+id)
	check(game.music.triggers.get(cue,0)==count+(2 if id=="trace_music" else 1),"复访时多次播音或未能重拨弦 "+id)
	records[-1].audio=cue
	records[-1].note=city.city.notes[id].title
	records[-1].action=Q.VISITS[id][1]
	records[-1].recall=game.hint
	if id=="trace_bath":_float_scoop()
	else:city.view._process(.36)
	driver.press(KEY_R)
	driver.hold(2)
	_face(id,1)
	for low in [false,true]:
		city.set_low_detail(low)
		driver.hold(2)
		if low:_face(id,1)
		sight.survey(game,id+("低档" if low else "近景"),true)
	city.set_low_detail(false)
	return true

func _face(id:String,variant:int) -> void:
	var items:Array=city.view.crafts.states[id]
	var obj:MeshInstance3D=items[variant]
	var mesh:ArrayMesh=obj.mesh
	var lens:Camera3D=pawn.lens
	var eye:Vector3=lens.global_position
	var models:=views.sight._visible_near(city,eye,13.)
	var tris:=mesh.get_faces()
	var good:=0
	var taken:=0
	var clipped:=0
	var hits:={}
	var n:=int(tris.size()/3.)
	var bounds:=Rect2(Vector2.INF,Vector2.ZERO)
	var visible_bounds:=Rect2()
	for i in mini(n,81):
		var j:=int(i*n/float(mini(n,81)))*3
		var point:=obj.global_transform*((tris[j]+tris[j+1]+tris[j+2])/3.)
		taken+=1
		if not lens.is_position_in_frustum(point):
			clipped+=1
			continue
		var trace:=views.hits_between(city,eye,point+(point-eye).normalized()*.006,models)
		var first:String="无" if trace.is_empty() else trace[0].mesh
		hits[first]=hits.get(first,0)+1
		if first!=mesh.resource_name:continue
		var pixel:=lens.unproject_position(point)
		if good==0:bounds=Rect2(pixel,Vector2.ZERO)
		else:bounds=bounds.expand(pixel)
		good+=1
	if good>0:visible_bounds=bounds
	var result:={"name":mesh.resource_name,"triangles":n,"sampled":taken,"hits":hits,"visible":good,"clipped":clipped,
		"size":[visible_bounds.size.x,visible_bounds.size.y],"eye":Views.xyz(eye-city.ORIGIN),"aim":Views.xyz(city.view.crafts.aim(id))}
	var key:String="before" if variant==0 else "after"
	records[-1][key+("_low" if city.low_detail else "")]=result
	print("实物前向 ",mesh.resource_name," 低档 ",city.low_detail," 可见 ",good," / ",taken," 首个命中 ",hits)
	check(obj.visible and not items[1-variant].visible and mesh.surface_get_material(0)==city.view.library.stone and city.view.crafts.enabled[id]==bool(variant),"器物状态或材质错误 "+id)
	check(good>=3 and clipped<taken and visible_bounds.size.length()>5.,"现场操作物没有进入有效视野 "+mesh.resource_name)
	if id=="trace_bath" and variant==1:
		check(good>=48 and visible_bounds.size.y>=13.,"贝勺入水后仍被池沿大幅遮挡 "+str(result))

func _float_scoop() -> void:
	var source:MeshInstance3D=city.view.crafts.states.trace_bath[0]
	var live:MeshInstance3D=city.view.crafts.states.trace_bath[1]
	var rest:AABB=source.transform*source.mesh.get_aabb()
	var start:AABB=live.transform*live.mesh.get_aabb()
	check(start.position.distance_to(rest.position)<.001 and absf(rest.position.y-.912)<.001,"贝勺没有从原来的搁置位置起步")
	var last:=start.get_center().z
	var peak:=start.position.y
	var ok:=true
	for i in 36:
		city.view._process(.01)
		var bounds:AABB=live.transform*live.mesh.get_aabb()
		if bounds.get_center().z>last+.0001 or last-bounds.get_center().z>.072:ok=false
		peak=maxf(peak,bounds.position.y)
		last=bounds.get_center().z
	check(ok and peak>1.01 and rest.get_center().z-last>1.4,"入水前没有抬过池沿或轨迹不连续")
	var highest_bottom:=-INF
	var lowest_top:=INF
	var radial:=0.
	var offset:Vector3=source.position
	for i in 64:
		city.view.crafts.run(.0625)
		var bounds:AABB=live.transform*live.mesh.get_aabb()
		highest_bottom=maxf(highest_bottom,bounds.position.y)
		lowest_top=minf(lowest_top,bounds.end.y)
		for j in 8:
			var corner:=bounds.get_endpoint(j)-offset
			radial=maxf(radial,Vector2(corner.x,corner.z).length())
	# 水面静高 0.74 米，运行材质上下振幅 0.022 米。此处只核几何包络。
	check(highest_bottom<.718 and lowest_top>.762 and radial<2.35,"贝勺离开水面或碰到池壁")
	records[-1].floating={"lift_steps":36,"lift_peak_m":peak,"water_steps":64,"max_bottom_m":highest_bottom,"min_top_m":lowest_top,"max_radius_m":radial}
	print("贝勺过沿与入水 ",records[-1].floating)

func _book_controls() -> void:
	driver.button(JOY_BUTTON_BACK)
	check(game.menu=="book","手柄不能打开手记")
	driver.button(JOY_BUTTON_DPAD_RIGHT)
	check(game.cursor==8,"手记无法翻页")
	driver.button(JOY_BUTTON_B)
	driver.press(KEY_M)
	await process_frame
	await process_frame
	var g=game.guide
	driver._touch(1,g.tap_book.get_center(),true)
	driver._touch(1,g.tap_book.get_center(),false)
	await process_frame
	await process_frame
	if not check(game.menu=="book" and g.book_rows.size()==8 and g.book_controls.size()==4,"触屏没有进入手记"):return
	var all:Array=g.book_rows+g.book_controls
	for i in all.size():
		check(g.arc_box.encloses(all[i]),"手记按钮越界")
		for j in i:check(not all[i].intersects(all[j]),"手记按钮相交")
	for rect in [g.book_controls[1],g.book_rows[2],g.book_controls[2]]:
		driver._touch(1,rect.get_center(),true)
		driver._touch(1,rect.get_center(),false)
		await process_frame
	check(game.way.cue=="trace_music" and game.menu=="","触屏选择琴弦小院失败 "+game.way.cue)
	driver.press(KEY_J)
	driver.press(KEY_E)
	check(game.way.pinned=="" and game.way.cue=="buy","不能取消手记路标")

func _report() -> void:
	var file:=FileAccess.open(report_dir.path_join("41_街坊实走.json"),FileAccess.WRITE)
	if not check(file!=null,"无法写入街坊实走记录"):return
	var result={
		"engine":Engine.get_version_info().string,"events":driver.events,"ticks":driver.frames,
		"meters":pawn.step_total,"checks":driver.checks,"errors":driver.failure,"stops":records,
		"entered":inside.keys(),"left":outside.keys(),"state":city.snapshot(),"preferences":game.atmosphere(),"audio":game.music.triggers,
		"poses":sight.samples,"blocked":sight.issues,"clearance":sight.coverage,
		"note":"同一胶囊由引擎事件驱动，按路标折线取下一次转向。机位为网格与物理探针，未读帧。"
	}
	file.store_string(JSON.stringify(result,"\t",true,true)+"\n")
	file.close()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check41="):session=arg.trim_prefix("--check41=")
		if arg=="--resume41":reload_run=true
	if DisplayServer.get_name()!="headless" or not session.is_valid_int() or session.length()>21 or not "--guest" in OS.get_cmdline_user_args():
		print("只允许无窗口访客串行核验，需独立编号")
		quit(2)
		return
	var job:=Stay.workspace()
	report_dir=job.path_join("scratch/reports")
	if DirAccess.make_dir_recursive_absolute(report_dir)!=OK:
		quit(2)
		return
	root.size=Vector2i(1280,720)
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.stay.directory=job.path_join("scratch/41_checks/visits_"+session)
	city=game.city
	pawn=game.pawn
	driver.attach(game)
	await physics_frame
	await physics_frame
	if reload_run:
		driver.press(KEY_F9)
		driver.press(KEY_DOWN)
		driver.press(KEY_ENTER)
		driver.hold(1)
		var s:Dictionary=city.snapshot()
		var formed:=0
		for id in ORDER:
			city.set_focus(city.ORIGIN+Q.VISITS[id][4])
			var pieces:Array=city.view.crafts.states[id]
			if pieces[1].visible and not pieces[0].visible and city.view.crafts.enabled[id]:formed+=1
		city.set_focus(pawn.position)
		var resumed:bool=game.weather==5 and game.shower.visible and game.shower.mesh==game.shower.small and city.low_detail and game.music.trims==[3,5,2] and not game.music.muted and game.music.expected.rain>.2
		if s.step==0 and s.notes==ORDER and s.coins==3 and pawn.position==city.get_node("Return").position and formed==16 and resumed:
			print("41_NOTE_REOPEN_OK  新进程恢复走访 ",s.notes.size()," 赴席仍可搁置  麦钱 ",s.coins," 逐个复查器物 ",formed," 细雨与音量 ",game.atmosphere())
			await game.stop_scene()
			quit(0)
		else:
			print("接续失败 ",game.stay.report)
			quit(3)
		return
	if DirAccess.dir_exists_absolute(game.stay.directory):
		print("编号已使用，保留原档")
		quit(4)
		return
	await _book_controls()
	for id in ORDER:
		if not _visit(id):break
		await physics_frame
	if records.size()==16 and city.journey.seen.size()==16:_road("return")
	check(outside.size()==10 and inside.size()==10,"十间街坊没有全部进出")
	check(records.size()==17 and city.nearest(pawn.position)=="return","没有连续回到歇脚处")
	check(sight.samples==3072 and sight.issues.is_empty(),"街坊机位不通过 "+str(sight.issues.slice(0,5)))
	for i in 5:driver.press(KEY_T)
	driver.press(KEY_L)
	driver.press(KEY_V)
	driver.press(KEY_LEFT)
	driver.press(KEY_DOWN)
	driver.press(KEY_DOWN)
	driver.button(JOY_BUTTON_DPAD_LEFT)
	driver.press(KEY_ESCAPE)
	check(game.music.trims==[3,5,2] and game.shower.visible and game.shower.mesh==game.shower.small,"归程前的音量及雨幕设置错误")
	if not driver.failure.is_empty():
		_report()
		await game.stop_scene()
		quit(5)
		return
	driver.press(KEY_E)
	driver.press(KEY_DOWN)
	driver.press(KEY_ENTER)
	_report()
	if game.pending_save_quit and game.stay.version==1 and driver.failure.is_empty():
		print("41_NOTE_EXIT_OK  走访 ",city.journey.seen.size(),"  进出室内 ",outside.size(),"  里程 ",snappedf(pawn.step_total,.001)," 米  引擎事件 ",driver.events,"  机位 ",sight.samples,"  检查 ",driver.checks)
	else:
		print("手记存退失败 ",game.stay.report)
		quit(6)
