extends "res://voyage/sea_trial.gd"
## 从寻味笺择线，逐港领航。观景、航印与家书各自记录。
var result_folder:=""
var snaps:=0
func photograph(label:String) -> void:
	if result_folder.is_empty():return
	for k in 11:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if require(img.save_jpg(result_folder.path_join(label+".jpg"),.91)==OK,"记录八方来信"):snaps+=1

func run() -> void:
	if DisplayServer.get_name()!="headless":
		var names=OS.get_cmdline_user_args()
		result_folder=ProjectSettings.globalize_path("res://../验收/").path_join(names[0].get_file() if names.size() else "来信")
		DirAccess.make_dir_recursive_absolute(result_folder)
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	game.automated=true
	game.save_path="user://journey_test_letters_%d.cfg"%Time.get_ticks_usec()
	await physics_frame
	await physics_frame
	var b=game.nightbook
	var mail=game.messenger
	var f=game.market
	for i in 8:
		var n:=i+1
		if not require(b.cooks[i].port==game.PORTS[n] and int(game.trips[n].port)==n,"家书寄出点应与实际航线对应"):break
		await key(KEY_2+i)
		await key(KEY_M)
		require(game.mode==game.VIEW and game.site==n and game.logbook==(1<<n)-2 and not f.stars[i].visible,"观景不会代写航印")
		require(b.mode==b.BOOK and b.tab==2 and b.selected==i and not b.marked(i),"观景打开当地来信，尚未拆封")
		await key(KEY_C)
		require(b.origins and b.cooks[i].field.length()>29 and not b.marked(i) and not mail.visible,"远观可读风物，信鲤仍在等船")
		await photograph("note%d"%i)
		await key(KEY_ESCAPE)
		await key(KEY_R)
		game.disembark()
		await key(KEY_M)
		await key(KEY_RIGHT)
		await key(KEY_RIGHT)
		for z in 8:
			if b.selected==i:break
			await key(KEY_DOWN)
		if not require(b.tab==2 and b.selected==i,"寻味笺选择航线"):break
		await key(KEY_E)
		await key(KEY_F)
		if not require(game.course_id==n and game.mode==game.SAIL,"在栈桥登上选中的船"):break
		if not await crossing(str(b.cooks[i].id)+"-OUT"):break
		for wait in 3:await process_frame
		require(not f.stars[i].visible and not b.marked(i),"抵达后等待亲手拓印")
		require(mail.visible and mail.at==i and not mail.stamp and mail.waterline>8.71 and not mail.beacon.visible,"信鲤位置与未领航印一致")
		var target:Vector2=game.eye.unproject_position(mail.global_position)
		var view_size:Vector2=game.eye.get_viewport().get_visible_rect().size
		require(not game.eye.is_position_behind(mail.global_position) and Rect2(Vector2.ZERO,view_size).grow(-17.).has_point(target),"船上可见信鲤 "+str(target))
		game.chart.hidden_hud=true
		await photograph("carp%d"%i)
		game.chart.hidden_hud=false
		await key(KEY_E)
		await photograph("stamp%d"%i)
		require(mail.stamp and mail.beacon.visible,"新航印点亮信鲤")
		await key(KEY_M)
		if not result_folder.is_empty():
			for frame in 4:await RenderingServer.frame_post_draw
		require(b.overflow==0 and b.cooks[i].sender.begins_with(game.PORTS[n]) and b.cooks[i].letter.length()>=54,"署名与信文排印")
		var reads:int=game.logbook
		require(b.tab==2 and b.selected==i and b.marked(i) and f.stars[i].visible and reads==(1<<(n+1))-2,"邮灯与相应家书同亮")
		var keep:int=game.course_id
		await key(KEY_DOWN)
		await key(KEY_E)
		require(b.mode==b.BOOK and game.course_id==keep and b.blip>0.,"远航途中不可远程重选航线")
		await key(KEY_ESCAPE)
		await key(KEY_F9)
		require(game.logbook==reads and f.stars[i].visible and mail.visible and mail.stamp,"航记重载保留家书")
		print("LETTER ",game.PORTS[n]," ",b.cooks[i].who," unlocked=",reads," lettersize=",b.cooks[i].letter.length()," marker=",target)
		if not await crossing(str(b.cooks[i].id)+"-HOME"):break
		await key(KEY_F)
		require(game.mode==game.WALK and game.pos==game.DOCK and not mail.visible,"回到灯穗港")
	require(game.logbook==510 and game.firelights==0 and game.meals==0 and not game.host_met and game.seatings==0 and game.signatures==0,"八封家书与帮厨进度分开")
	# 专项剧情门槛，与上方八次实航独立。用同一实航结果分别检查开席前、开席后和缺一信。
	game._place(f.CENTER+f.TABLE+Vector3(2.28,0,0),game.WALK,PI/2,-.11)
	await key(KEY_X)
	require(b.lines.size()==1 and b.title=="席边的旧木凳","还未开席不能读第九封")
	await key(KEY_ESCAPE)
	game.meals=1
	game.phase=3
	game.host_met=1
	game.firelights=255
	game.last_table=1
	game.seatings=1
	f.apply_record()
	await key(KEY_X)
	require(b.title=="第九封回信" and b.lines.size()==5 and b.lines.slice(1)==game.tales.reply and game.logbook==510,"八信加开席出现余晚回信")
	for j in 4:
		await key(KEY_E)
		require(b.page==j+1 and b.next=="reply","回信逐页读")
		await photograph(["ticket","before","ninth","moon"][j])
	await key(KEY_LEFT)
	require(b.page==3,"回看信背")
	await key(KEY_E)
	await key(KEY_E)
	require(not b.reading() and b.overflow==0,"第九封读毕正常返回")
	var evidence:int=game.logbook
	game.logbook=254
	await key(KEY_X)
	require(b.lines.size()==1 and b.title=="席边的旧木凳","缺一信时仍为长凳原话")
	await key(KEY_ESCAPE)
	game.logbook=evidence
	if not result_folder.is_empty():require(snaps==28,"八港与尾信实景")
	for suffix in ["",".bak",".new",".bak.new"]:
		if FileAccess.file_exists(game.save_path+suffix):DirAccess.remove_absolute(game.save_path+suffix)
	print("LIUHUO LETTERS ","FAIL" if failed else "PASS"," logbook=",game.logbook," metres=",roundi(travelled)," cells=",cells.size()," photos=",snaps," epilogue=1")
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
