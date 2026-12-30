extends "res://voyage/liuhuo/street_test.gd"
## 从新档到第九封回信。只用主场景键盘输入，航程按游戏内 K 的正常倍率走。
## 继承街坊、帮厨、归灯、两席的步行与交互用例。外部脚本不进入游戏清单。
var letters:=0
var sea_frames:=0
var path_length:=0.
var mid_load:=false

func run() -> void:
	var main:String=ProjectSettings.get_setting("application/run/main_scene","")
	if not expect(main=="res://voyage/harbor.tscn" and not OS.get_cmdline_user_args().has("--capture") and FileAccess.get_file_as_string("res://voyage/harbor.gd").contains("voyage_test_save"),"主场景支持隔离航记"):
		await finish()
		return
	var isolated:="user://journey_test_whole_%d_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec(),randi()]
	for suffix in SAVE_SUFFIXES:
		if not expect(not FileAccess.file_exists(isolated+suffix),"隔离档名未占用"):
			await finish()
			return
	save_path=isolated
	set_meta("voyage_test_save",save_path)
	if not expect(change_scene_to_file(main)==OK,"启动同一主场景"):
		await finish()
		return
	await scene_changed
	game=current_scene
	await frames(3)
	if not expect(game.save_path==save_path and not game.automated and game.is_physics_processing() and game.pos==game.SPAWN and game.mode==game.WALK and game.phase==0 and game.meals==0 and game.met==0 and game.logbook==0 and game.signatures==0 and game.firelights==0 and game.seatings==0 and game.host_met==0,"空档新旅程"):
		await finish()
		return
	physics_frame.connect(resume_motion)
	print("ONE NEW RUN scene=",main," automated=",game.automated," start=",game.pos," isolated=",save_path)
	await exercise()
	await finish()

func whole() -> bool:
	return game.seatings==3 and game.firelights==255 and game.host_met==1 and game.signatures==16383 and game.met==16383 and game.meals==1 and game.logbook==letters and not game.winter

func voyage(home_leg:bool) -> bool:
	var unknown:int=game.pilot.unknown_count
	await tap(KEY_T)
	if not expect(game.mode==game.SAIL and game.guided and game.inbound==home_leg,"领航及往返方向"):return false
	for k in 2:
		if game.passage_speed<24:await tap(KEY_K)
	if not expect(game.passage_speed==24,"K 原生加速"):return false
	var prev:Vector3=game.pos
	for t in 4000:
		if not game.guided:break
		if t==317 and not mid_load:
			await tap(KEY_F6)
			var u:Dictionary=saved_fields()
			if not expect(u.get("guided")==true and u.get("logbook")==letters and u.get("signatures")==16383,"航行中存档"):return false
			if not await travel(KEY_F9):return false
			if not expect(game.guided and whole() and game.pos.distance_to(u.pos)<15.,"中途读档后保持航线和全员进度"):return false
			for k in 2:
				if game.passage_speed<24:await tap(KEY_K)
			mid_load=true
			prev=game.pos
		await physics_frame
		sea_frames+=1
		var d:float=game.pos.distance_to(prev)
		if d>12.04:return expect(false,"正常 K 航速越限 "+str(d))
		path_length+=d
		prev=game.pos
	if not expect(not game.guided and game.course_index==game.course.size() and unknown==game.pilot.unknown_count and whole(),"正常到达，不提前写印"):return false
	return true

func mail_trip(i:int) -> bool:
	stage="同档出海 · "+str(b.cooks[i].port)
	await tap(KEY_M)
	for n in 4:
		if b.tab==2:break
		await tap(KEY_RIGHT)
	for z in 8:
		if b.selected==i:break
		await tap(KEY_DOWN)
	if not expect(b.mode==b.BOOK and b.tab==2 and b.selected==i and not b.marked(i),"信未拆"):return false
	await tap(KEY_E)
	if not expect(not b.reading() and game.course_id==i+1 and game.pos==game.DOCK,"栈桥从笺页择线"):return false
	if not await travel(KEY_F):return false
	if not await voyage(false):return false
	await frames(3)
	if not expect(game.messenger.visible and not game.messenger.stamp and not f.stars[i].visible,"遇见信鲤"):return false
	await tap(KEY_E)
	letters|=1<<(i+1)
	await tap(KEY_M)
	if not expect(b.tab==2 and b.selected==i and b.marked(i) and whole() and f.stars[i].visible and saved_fields().get("logbook")==letters,"拓印、亮灯、读家书，其他进度完整"):return false
	await tap(KEY_C)
	if not expect(b.origins and b.cooks[i].field.length()>29,"查故乡风物"):return false
	await tap(KEY_ESCAPE)
	if not await voyage(true):return false
	if not await travel(KEY_F):return false
	print("PORT ",b.cooks[i].port," mail=",letters," stamps=",game.signatures," endings=",game.seatings," hearths=",game.firelights," meals=",game.meals," pos=",game.pos)
	return expect(game.mode==game.WALK and game.pos==game.DOCK and not game.messenger.visible,"回到灯穗港")

func exercise() -> void:
	await super.exercise()
	if failures or not expect(whole() and game.pos==game.DOCK and not b.reading(),"同档已完成全部街坊、灶船和两席"):return
	for i in [4,0,3,7,5,6,1,2]:
		if not await mail_trip(i):return
	stage="返渡，读信"
	if not await travel(KEY_X):return
	if not expect(whole() and f.in_market() and mid_load and letters==510,"全部收齐后搭小渡"):return
	if not await go_to_stove(0):return
	await tap(KEY_X)
	if not expect(b.next=="repeat" and b.lines.size()==2 and b.lines[1].contains(b.cooks[0].letter),"小桥回访会捎来原信"):return
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	for foot in [Vector3(game.pos.x,f.CENTER.y,f.CENTER.z),f.CENTER+f.TABLE+Vector3(2.28,0,0)]:
		if not await drive(foot):return
	await tap(KEY_F6)
	if not await home_and_restore():return
	await tap(KEY_X)
	if not expect(b.title=="第九封回信" and b.next=="reply" and b.lines.size()==5,"长桌发现第九封"):return
	for i in 4:
		await tap(KEY_E,1)
		if not expect(b.page==i+1 and b.lines[b.page]==game.tales.reply[i],"余晚的第九封，逐页到月牙"):return
	await tap(KEY_E)
	if not expect(whole() and not b.reading() and not b.lost_save and saved_fields().get("seatings")==3 and path_length>265000.,"长航后双结局、街坊、开席和邮灯全部保留"):return
	print("LIUHUO COMPLETE PASS cooks=23 fire=8 signs=14 nights=2 letters=8 reply=1 speed=24 mid_load=1 sea_frames=",sea_frames," measured_metres=",roundi(path_length))

func home_and_restore() -> bool:
	var seat:Vector3=game.pos
	await home()
	if not await travel(KEY_F9):return false
	return expect(whole() and game.pos.distance_to(seat)<.1 and f.in_market(),"同档重载仍在长桌旁")
