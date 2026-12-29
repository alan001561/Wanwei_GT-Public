extends "verify.gd"
## 由本组复跑脚本在上个进程退出后单独调用。仅接收测试名和对应收席文件名。

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	path_name="另进程"
	if not check(DisplayServer.get_name()=="headless" and args.size()==4,"需按分食、卸壳顺序传入两组测试名和文件名"):
		quit(1);return
	var entry:String=ProjectSettings.get_setting("application/run/main_scene","")
	if not check(entry==DIR+"33_guest.tscn" and ResourceLoader.exists(entry),"独立主场景不符"):
		quit(1);return
	pack=load(entry)
	var names:=RegEx.new();names.compile("^33_验收_(meal|skill)_([0-9]+)_([0-9]+)$")
	var file:=RegEx.new();file.compile("^33_[0-9]{16}_[0-9]{6}\\.json$")
	for i in 2:
		path_name=["meal","skill"][i]
		token=args[2*i];var record:=args[2*i+1]
		var parsed:=names.search(token)
		if not check(parsed!=null and parsed.get_string(1)==path_name and file.search(record)!=null,"只接受本组隔离样本"):break
		var source_pid:=int(parsed.get_string(3))
		if not check(source_pid!=OS.get_process_id(),"未更换引擎进程"):break
		var folder:=Store.new(token).directory
		last_record=folder+"/"+record
		if not check(FileAccess.file_exists(last_record),"指定收席档不存在"):break
		var before:=FileAccess.get_sha256(last_record)
		var before_names:=DirAccess.get_files_at(folder)
		totals.clear();walked=0.
		if not await open_app(15 if i==0 else 240,true):break
		var j=app.district.journey
		check(j.near.get("kind")=="return" and j.result==path_name and j.lit and j.meals==2,"未恢复至收席后的返回点")
		check(app.district.place.hot.visible and not j.has_coal(),"重启后灶火和炭不符")
		if not walk_to(0.,8153.6):break
		ask_again()
		check(not j.duel.active and j.result==path_name and j.meals==2 and j.lit,"重启后可再次开战或消耗")
		for id in ["coal","settled","start","light","final_impact","hurt"]:
			check(totals.get(id,0)==0,"重启重复事件 "+id)
		check(app.read_slot(false) and app.district.poll().is_empty() and j.near.get("kind")=="return","再读时发生事件或位置异常")
		check(app.store.last_path==last_record and FileAccess.get_sha256(last_record)==before and DirAccess.get_files_at(folder)==before_names,"重开核验改变了原测试档")
		print("33_跨进程 ",path_name," 写入进程=",source_pid," 读回进程=",OS.get_process_id()," 帧率=",rate," 重发=",totals.get("coal",0)," 重燃=",totals.get("light",0)," 剩余米团=",j.meals," 灶火=",j.lit)
		await retire()
		if not errors.is_empty():break
	if is_instance_valid(app):await retire()
	for i in 12:await process_frame
	check(reopens==2 and saves==0,"跨进程两路未全部完成或发生意外写档")
	print("33_重启结束 检查=",checks," 失败=",errors.size()," 重进=",reopens," 写档=",saves)
	quit(0 if errors.is_empty() else 1)
