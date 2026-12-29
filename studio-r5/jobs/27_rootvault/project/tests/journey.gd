extends SceneTree
## 以独立试玩入口三次创建真实场景，使用同一隔离测试槽。测试布局与事件，不抓取像素。
const M:=preload("res://demo/27_visit.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
var tag:="journey_"+str(int(Time.get_unix_time_from_system()))+"_"+str(Time.get_ticks_usec())
var v
var faults:=0
var passes:=0
var layouts:=[]
var travelled:=[]
var active_buttons:=0
var exact:=true
var min_pocket_button:=INF
var min_play_button:=INF
var play_targets:=0
var leaf_pages:=0
var mix_waits:=[]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,caption: String) -> void:
	passes+=1
	if ok:return
	faults+=1
	if faults<28:print("失败　",caption)

func scene() -> void:
	v=M.instantiate()
	v.test_mode=true
	v.test_label=tag
	root.add_child(v)
	v.set_physics_process(false)
	v.zone.suspended=true
	await physics_frame
	await physics_frame

func stop() -> void:
	var cleared: bool=await v.audio.drain()
	check(cleared and v.audio.mixing_count()==0 and v.audio.players.is_empty(),"场景结束时播放实例均释放")
	mix_waits.append(v.audio.mix_wait_ms)
	v.queue_free()
	await process_frame

func repaint() -> void:
	v.hud.queue_redraw()
	await process_frame
	await process_frame

func key(code: int,state: bool=true) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=state
	v._input(event)

func tap(action: String) -> void:
	var target:=Vector2.INF
	for box in v.hud.hitboxes:
		if box[1]==action:
			target=box[0].get_center()*float(v.hud.factor)+Vector2(v.hud.off)
			break
	check(target.is_finite(),"触屏热区 "+action)
	if not target.is_finite():return
	for state in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=1
		e.position=target
		e.pressed=state
		v._input(e)

func hotzones() -> void:
	await repaint()
	var n: int=v.hud.hitboxes.size()
	check(n>0,"界面未生成热区")
	if n==0:
		exact=false
		return
	active_buttons+=n
	var rect:=Rect2(0,0,1440,900)
	for b in v.hud.hitboxes:
		check(rect.encloses(b[0]),"热区超出视口 "+b[1])
		if root.size.x==640:
			var pixels: Vector2=b[0].size*float(v.hud.factor)*Vector2(root.size)/root.get_visible_rect().size
			min_pocket_button=minf(min_pocket_button,minf(pixels.x,pixels.y))
			check(minf(pixels.x,pixels.y)>=35.,"窄屏按钮 "+b[1])
		var result: String=v.hud.hit(b[0].get_center()*float(v.hud.factor)+Vector2(v.hud.off))
		check(result==b[1],"热区遮盖 "+b[1]+" 被 "+result+" 覆盖")

func viewport_test() -> void:
	var sites:=[v.site("stock",0),v.site("brew",1)]
	for pixels in [Vector2i(64,64),Vector2i(1440,900),Vector2i(1024,768),Vector2i(960,540),Vector2i(640,360),Vector2i(2340,1080)]:
		root.size=pixels
		await process_frame
		v.update_camera(.04,true)
		var points:=[Vector3(0,21.15,-33.1),Vector3(0,16.86,-33.1)]
		for s in sites:points.append(G.vec(s.p)+Vector3.UP)
		var stats:=[]
		for q in points:
			var target: Vector3=G.ORIGIN+q
			var loc:=Vector2(v.camera.unproject_position(target))/root.get_visible_rect().size
			check(v.camera.is_position_in_frustum(target) and loc.x>.0 and loc.x<1. and loc.y>0. and loc.y<1.,"开局画幅 "+str(pixels)+" "+str(q))
			stats.append([snappedf(loc.x,.001),snappedf(loc.y,.001)])
		v.hud.touches=pixels.x<=960
		await repaint()
		for q in points:
			var projected: Vector2=v.hud.local_pt(v.camera.unproject_position(G.ORIGIN+Vector3(q)))
			check(not v.hud.last_instruction.has_point(projected),"入口指引未挡铜轮和首次动手目标 "+str(pixels))
		for j in 5:
			v.hud.show_tab(j)
			await hotzones()
			if j<3 and v.hud.touches:
				var first: int=v.hud.row
				tap("column_next")
				await hotzones()
				check(v.hud.row!=first,"窄屏后六味或后四畦")
				tap("column_prev")
				check(v.hud.row==first,"返回原页")
			if j==0 and pixels.x in [640,1440]:
				for i in 12:
					v.hud.row=i
					await repaint()
					leaf_pages+=1
			if j==3:
				tap("map_zoom")
				await hotzones()
				check(v.hud.map_mode==1 and v.hud.row_count()==6,"触控切换圃内地图")
				tap("map_stops")
				check(v.hud.map_mode==2 and v.hud.row_count()==16,"触控切换路歇")
				for k in 4:
					await hotzones()
					check(v.hud.row==k*4,"路歇翻页")
					tap("page_down")
				tap("map_stops")
				check(v.hud.map_mode==0,"触控回全区图")
		v.command("exit_book")
		layouts.append([str(pixels),str(root.get_visible_rect().size),stats])
		print("视口 ",pixels,"　铜轮上缘／轮心／母株／小灶归一坐标 ",stats)
	root.size=Vector2i(640,360)
	await process_frame
	v.hud.touches=true
	print("手札热区核对 ",active_buttons,"　有布局记录 ",exact)
	print("大小屏百草笺　",leaf_pages," 组，640×360 手札热区短边下限 %.1f 像素"%min_pocket_button)

func play_layout(expected: Array) -> void:
	await repaint()
	var found:=[]
	for hit in v.hud.hitboxes:
		var pt: Vector2=hit[0].get_center()*float(v.hud.factor)+Vector2(v.hud.off)
		var pixels: Vector2=hit[0].size*float(v.hud.factor)*Vector2(root.size)/root.get_visible_rect().size
		min_play_button=minf(min_play_button,minf(pixels.x,pixels.y))
		check(root.get_visible_rect().has_point(pt) and v.hud.hit(pt)==hit[1],"实操热区有效 "+hit[1])
		check(minf(pixels.x,pixels.y)>=35. and not v.hud.last_notice.intersects(hit[0]),"小屏动手按钮尺寸与消息避让 "+hit[1])
		found.append(hit[1])
		play_targets+=1
	for cmd in expected:check(cmd in found,"小屏可直接使用 "+cmd)

func reach(site: Dictionary) -> void:
	v.start_walk(site)
	for frame in range(2100):
		if not v.travel.travelling:break
		v.update_walk(.019)
	for i in 42:v.update_walk(.019)
	check(v.near.get("id","")==site.id,"到达 "+site.id)
	v.update_camera(.1)
	await repaint()

func portable_session() -> void:
	key(KEY_W)
	for i in 114:
		v.update_walk(.01667)
		if v.near.get("id","")==v.site("stock",0).id:break
	key(KEY_W,false)
	for i in 16:v.update_walk(.01667)
	check(v.near.get("id","")==v.site("stock",0).id,"新档直行即遇母株")
	await repaint()
	if exact:tap("primary")
	else:key(KEY_E)
	check(v.zone.garden.state.bag.seeds[0]==1,"种子进篓")
	await play_layout(["primary","secondary","tertiary","book","fast","guide","cycle"])
	await reach(v.site("plot",0))
	await play_layout(["primary","secondary","tertiary","soil","lift","border"])
	for cmd in ["border","soil","primary","secondary","tertiary"]:
		if exact:tap(cmd)
		else:v.command(cmd)
		await repaint()
	var bed: Dictionary=v.zone.garden.state.plots[0]
	check(bed.herb==0 and bed.border==1 and bed.soil==1 and bed.shade==1 and bed.moist>.6,"触屏或同路事件配土播种")
	v.zone.garden.advance(10.2)
	v.zone.refresh()
	v.command("lift")
	check(v.zone.garden.state.held.herb==0,"存前手持根团")
	var state: Dictionary=v.zone.snapshot()
	var before: Vector3=v.p
	v.apply_night(1.)
	v.apply_detail(true)
	v.audio.silence(true)
	check(v.save_local(false),"隔离槽写入")
	await stop()
	await scene()
	check(v.zone.snapshot()==state and v.p.distance_to(before)<.001,"场景重新实例化还原手持根团")
	check(v.suggestion()==v.site("plot",1),"带根团重进后优先指向空邻畦")
	check(v.low and v.night==1. and v.audio.muted,"档内昼夜、低配、静音")
	v.audio.silence(false)
	await reach(v.site("plot",4))
	v.command("primary")
	check(v.zone.garden.state.plots[4].herb==0 and v.zone.garden.state.held.is_empty(),"跨档移栽")
	v.zone.garden.advance(48.)
	v.zone.refresh()
	v.command("primary")
	await reach(v.site("brew",0))
	v.command("primary")
	check(v.zone.garden.sum_of("tea")==1,"室内煎茶")
	await reach(v.site("return"))
	# 把测试槽的写入目录暂时指向已有的测试文件，验证文件系统拒写后能原地重试。
	var valid_root: String=v.slot.root
	var valid_path: String=v.slot.path(v.slot.valid_slot)
	var digest:=FileAccess.get_sha256(valid_path)
	var pre_return: Dictionary=v.zone.snapshot()
	v.slot.root=valid_path
	v.command("primary")
	v.slot.root=valid_root
	check(not v.hud.summary and not v.last_result.ok and v.zone.snapshot()==pre_return,"拒写时不增加归程次数、手记或操作票")
	check(not digest.is_empty() and FileAccess.get_sha256(valid_path)==digest,"拒写时原槽保持不变")
	print("隔离写入故障　归程未记账，原槽摘要保持，恢复路径后重试")
	v.command("primary")
	check(v.hud.summary and v.zone.garden.sum_of("tea")==1 and v.zone.garden.state.endings==1,"写入恢复后带成品结束一次")
	await play_layout(["continue","quit"])
	print("640×360 栽培和归程热区　",play_targets," 个，短边下限 %.1f 像素"%min_play_button)
	await stop()
	await scene()
	check(v.zone.garden.sum_of("tea")==1 and v.zone.garden.state.endings==1,"再次进入带茶未丢失")
	v.command("secondary")
	check(v.zone.garden.sum_of("shared")==1 and v.zone.art.shared_lamp.visible,"回到席边留茶")
	print("三次独立开场　两次存退重进　根团、阴帘、灯篱、茶与归程记录")

func run() -> void:
	await scene()
	await viewport_test()
	await portable_session()
	await stop()
	var data:={"checks":passes,"failures":faults,"viewports":layouts,"hotspots":active_buttons,"layout_observed":exact,
		"botanical_pages":leaf_pages,"min_book_button_px_at_640":min_pocket_button,
		"play_targets":play_targets,"min_play_button_px_at_640":min_play_button,"mix_waits_ms":mix_waits}
	var f:=FileAccess.open("res://.27_test/27_journey.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"\t"))
	f.close()
	print("三次退出等待混音释放（毫秒） ",mix_waits)
	print("独立重访　核对 ",passes,"　失败 ",faults)
	quit(0 if faults==0 else 1)
