extends SceneTree
## 从工程明示的入口开场。每次重进先释放上一个实例，只读写本次匿名测试代次。
const Windows := preload("33_windows.gd")
const Cues := preload("33_cues.gd")
const Contract := preload("33_entry_contract.gd")
const Duel := preload("res://districts/glass_deep/33_flamehorn/33_duel.gd")
const Store := preload("res://districts/glass_deep/33_flamehorn/33_store.gd")
const DIR := "res://districts/glass_deep/33_flamehorn/"
const CRAFT_SHA := "1eb3110d78e92b52367d4d0bcf5165cce7104856b81f4b8fc4d5607515185878"
const SOUND_SHA := "049287b4f0fb10571f595d99ce8117b3a52ddad47f635af8289652d7bb3d7801"
var checks:=0
var errors:=PackedStringArray()
var app
var pack:PackedScene
var token:=""
var path_name:=""
var rate:=60
var totals:={}
var stages:={}
var timing:={}
var last_instance:=0
var reopens:=0
var repaired:=0
var retried:=false
var saves:=0
var elapsed:=0.
var walked:=0.
var frame:=0
var initial_meals:=0
var enter_count:=0
var last_record:=""
var main_pass:=false
var suite:=Windows.new()

func _initialize():call_deferred("run")

func check(value:bool,why:String) -> bool:
	checks+=1
	if not value:
		var info:="%s / %s / 外帧 %d / %s"%[path_name,str(rate) if rate else "抖动",frame,why]
		errors.append(info)
		if errors.size()<25:print("33_不符 ",info)
	return value

func run() -> void:
	print("33_验收开始 Godot ",Engine.get_version_info().string," 设备=",DisplayServer.get_name())
	if not suite.run():errors.append_array(suite.errors)
	checks+=suite.checks
	path_name="开场"
	var entry:String=ProjectSettings.get_setting("application/run/main_scene","")
	if not check(entry==DIR+"33_guest.tscn" and ResourceLoader.exists(entry),"独立入口缺失或越区 "+entry):done();return
	pack=load(entry)
	if not check(pack!=null and pack.can_instantiate(),"主场景加载失败"):done();return
	check(FileAccess.get_sha256(DIR+"33_craft.bin")==CRAFT_SHA,"造物库内容与审计复查不符")
	check(FileAccess.get_sha256(DIR+"33_sound.bin")==SOUND_SHA,"声音库内容与审计复查不符")
	for how in ["meal","skill"]:
		path_name=how
		await journey(how)
		if not errors.is_empty():break
	if is_instance_valid(app):await retire()
	for i in 12:await process_frame
	done()

func done() -> void:
	check(main_pass and reopens==11 and repaired==4 and retried,"主场景、重进、损坏恢复或写入重试未全部执行")
	print("33_验收结束 检查=",checks," 失败=",errors.size()," 独立场景=",enter_count," 重进=",reopens," 写档=",saves," 关键档恢复=",repaired)
	quit(0 if errors.is_empty() else 1)

func open_app(hz:int,resume:bool) -> bool:
	rate=hz;frame=0
	app=pack.instantiate();app.test_token=token;app.auto_tick=false
	root.add_child(app);enter_count+=1
	if not check(app.session_ready and app.district.ready33,"主场景未就绪"):return false
	check(app.get_instance_id()!=last_instance,"复用了旧实例")
	last_instance=app.get_instance_id()
	check(app.store.directory.begins_with("res://.33_saves/tests/"),"隔离目录越界")
	check(app.loaded==resume,"读档状态不符 "+str(app.store.report))
	if resume:
		reopens+=1
		if not last_record.is_empty():check(app.store.last_path==last_record,"未读取预期的完整存档代次")
	else:
		check(app.store.report.size()==1 and app.store.last_path.is_empty(),"新档应定位到缺档")
		check(app.district.journey.duel.pos==Duel.START,"入口不符")
	if not errors.is_empty():return false
	await physics_frame
	await physics_frame
	app.camera33.place(1./60.,app.district)
	check(app.camera33.current and app.camera33.clear_distance>.1,"相机未启动或无安全视距")
	check(app.district.poll().is_empty() and app.events_last.is_empty(),"读档重放了交互或受击事件")
	app.district.performance_layer.show_frame(.016)
	return errors.is_empty()

func retire() -> void:
	var old_id:int=app.get_instance_id()
	app.mixer.release_audio()
	for i in 3:await process_frame
	app.free();app=null
	for i in 3:await process_frame
	check(not is_instance_id_valid(old_id),"重建前旧场景未释放")

func check_state_rejection(m) -> void:
	var original:Dictionary=m.snapshot()
	var previous:int=m.journey.duel.get_instance_id()
	var bad:=[["owner",33],["schema","5"],["position",[0,-96,8192]],["position",[2048,-228,8192]],
		["facing",[null,0]],["weapon",.5],["hp",0],["meals",-1],["incense",1],["polished",[]],
		["guide",{}],["home_route",false],["night",2],["seen",[0,0.]],["fed",[3]],["fed",false],
		["stops",["33_flamehorn/stop/-1"]],["stops",["33_flamehorn/stop/foo01"]],["upright","true"],
		["result",false],["result","skill"],["lit",true],["lit","false"]]
	for sample in bad:
		var data:=original.duplicate(true)
		data[sample[0]]=sample[1]
		check(not m.journey.check_state(data).is_empty(),"错误字段被接受 "+str(sample))
	for key in m.journey.REQUIRED:
		var data:=original.duplicate(true);data.erase(key)
		check(m.journey.check_state(data).has("缺字段 "+key),"缺字段未定位 "+key)
	var old_schema:=original.duplicate(true);old_schema.erase("home_route")
	check(m.journey.check_state(old_schema).is_empty(),"原有可选字段缺省时不兼容")
	check(m.snapshot()==original and m.journey.duel.get_instance_id()==previous,"验证异常字段影响了当前旅程")
	print("33_存档字段 错误值=",bad.size()," 缺失必填=",m.journey.REQUIRED.size()," 缺省兼容=home_route")

func check_entry() -> void:
	var m=app.district
	Contract.new().run(self,m)
	check_state_rejection(m)
	check(m.get_node("Spawn") is Marker3D and m.get_node("Return") is Marker3D,"出生与返回标记")
	check(m.position==Vector3.ZERO and m.get_node("Spawn").position==Duel.START and m.get_node("Return").position==Vector3(0,-228,8200),"根坐标或标记")
	check(m.find_children("*","Camera3D",true,false).is_empty() and m.find_children("*","WorldEnvironment",true,false).is_empty(),"可移植模块接管了环境或镜头")
	check(app.get_node("Environment").environment!=null and app.camera33.get_parent()==app,"演示镜头和环境归属")
	check(m.actor_hook.get_child_count()==0,"未获准角色")
	var lib=m.library;var total_v:=0;var total_t:=0
	for k in lib.book:
		var mesh:ArrayMesh=lib.part(k)
		var v:=mesh.surface_get_array_len(0);var indices:=mesh.surface_get_array_index_len(0)
		check(v==lib.book[k][1] and indices==lib.book[k][2] and mesh.surface_get_material(0) is ShaderMaterial,"网格解码或材质 "+k)
		total_v+=v;total_t+=floori(float(indices)/3.)
	check(lib.meshes.size()==98 and total_v==107792 and total_t==154658,"网格总量与审计不符")
	var bank=app.mixer;var frames:=0;var loops:=0
	for k in bank.clips:
		var item:AudioStreamWAV=bank.clips[k];var length3:=item.data.size()/2
		check(not item.stereo and item.mix_rate==24000 and item.format==AudioStreamWAV.FORMAT_16_BITS,"声音解码 "+k)
		if item.loop_mode==AudioStreamWAV.LOOP_FORWARD:
			loops+=1;check(item.loop_begin==0 and item.loop_end==length3,"循环边缘 "+k)
		frames+=length3
	check(bank.clips.size()==39 and loops==4 and frames==2050920,"音频数量与审计不符")
	for bus in bank.CHANNELS:check(AudioServer.get_bus_index(bus)>0,"缺少总线 "+bus)
	for i in 6:check(bank.clips.has("warn%d"%i) and 120.*bank.clips["warn%d"%i].get_length()<=Windows.WIND[i],"前摇音侵占危险窗 %d"%i)
	var previous:int=bank.serial
	bank.set_silent(true);bank.sound("warn0");bank.set_silent(false)
	check(bank.serial==previous,"静音仍播放")
	var key:=InputEventKey.new();key.physical_keycode=KEY_W;key.pressed=true
	app.control.on_event(key,Vector2(1440,810),"")
	app._physics_process(1./60.)
	key.pressed=false;app.control.on_event(key,Vector2(1440,810),"")
	check(m.journey.duel.pos.z<8192.,"开场不能立即前进")
	app.panel("map");var before:Vector3=m.journey.duel.pos
	app._physics_process(1./60.);app.panel("")
	check(m.journey.duel.pos==before and app.control.held.is_empty() and app.control.taps.is_empty(),"切图未清输入")
	check(m.journey.duel.hp==100 and not m.journey.duel.active,"开场强制进入战斗")
	for i in 16:
		var q:=Duel.START+Vector3.BACK.rotated(Vector3.UP,TAU*i/16.)*4.
		check(is_equal_approx(m.floor_height(q),-228.) and not m.blocked(q),"安全地坪 %d"%i)
	print("33_审计实载 网格=",lib.meshes.size()," 顶点=",total_v," 三角形=",total_t," 声音=",bank.clips.size()," 总采样帧=",frames," 循环=",loops)
	var cues:=Cues.new()
	if not cues.run(app,suite):errors.append_array(cues.faults)
	checks+=cues.counts
	main_pass=errors.is_empty()

func advance(cmd:Dictionary={},expect_reject:=false) -> Array:
	var dt:float=1./rate if rate>0 else Windows.VARIATION[frame%Windows.VARIATION.size()]
	frame+=1;elapsed+=dt
	var m=app.district
	var old:Vector3=m.journey.duel.pos
	var revision:int=m.journey.revision
	var previous_save:int=app.saved_revision
	var events:Array=app.travel(dt,cmd)
	walked+=old.distance_to(m.journey.duel.pos)
	if expect_reject:
		check(revision!=m.journey.revision and not app.last_save_ok and app.saved_revision==previous_save,"故障时写入错误地标为成功")
	elif revision!=m.journey.revision:
		check(app.last_save_ok and FileAccess.file_exists(app.store.last_path),"自动落盘失败 "+app.last_save_error)
	if previous_save!=app.saved_revision:
		last_record=app.store.last_path;saves+=1
	for e in events:
		totals[e.id]=totals.get(e.id,0)+1
		if e.id=="warn":
			stages[e.stage]=true;timing[e.move]=e.tick
			check(app.mixer.totals.has("warn%d"%e.move),"预警音未随起手发出")
		if e.id=="danger":check(e.tick-timing.get(e.move,0)==Windows.WIND[e.move],"实战预警错位")
	if not events.is_empty() or frame%7==0:
		m.performance_layer.show_frame(dt);m.place.advance(dt)
		if m.journey.duel.mode=="wind":
			var shown:=0
			for item in m.performance_layer.hints:
				if item.visible:
					shown+=1
					check(item.paint.render_priority==5 and item.mesh!=null,"地面预警层级或网格")
			check(shown==m.journey.duel.zones().size(),"预警数量与判定不符")
	return events

func walk_to(x:float,z:float) -> bool:
	var target:=Vector3(x,0,z)
	var idle:=0;var before:=walked
	var stop_dist:=.185 if rate>0 else .413
	for i in 4800:
		var p:Vector3=app.district.journey.duel.pos
		var vector:=Duel.flat(target-p)
		if vector.length()<=stop_dist:
			for b in range(ceili(.146*(float(rate) if rate>0 else 61.))):advance()
			return check(not app.district.blocked(app.district.journey.duel.pos),"停在阻挡体内 "+str(app.district.journey.duel.pos))
		var v:=vector.normalized()*clampf(vector.length()*.965,.19,1.)
		advance({"walk":v,"aim":v.normalized()})
		if p==app.district.journey.duel.pos:idle+=1
		else:idle=0
		if idle>29 or walked>before+105. or not errors.is_empty():break
	return check(false,"行走未达 "+str(target)+"，实际 "+str(app.district.journey.duel.pos))

func battle() -> void:
	var d=app.district.journey.duel
	var duration:=elapsed
	var first:=true
	while elapsed-duration<48. and d.resolved.is_empty() and not d.failed and errors.is_empty():
		var toward:=Duel.flat(d.boss-d.pos).normalized()
		var cmd:={"aim":toward}
		if d.finishing>=0:cmd.feed=true;cmd.finish=true
		elif d.mode=="open":cmd.finish=true
		elif first:cmd.attack=true;first=false
		elif d.mode=="wind" and int(Duel.MOVES[d.move_id][1])-d.timer<=76:
			cmd.guard=int(Duel.MOVES[d.move_id][1])-d.timer<=21
		elif d.mode=="hit" and not d.damaged:cmd.guard=true
		elif d.attack_tick<0:cmd.attack=true
		advance(cmd)
	check(d.resolved=="skill" and d.hp>0 and d.shells==0 and d.hits>0,"真实卸壳与终结未完成，阶段 %d 壳 %d 体力 %d"%[d.stage,d.shells,d.hp])
	check(stages.size()==3 and totals.get("finisher",0)==1 and totals.get("final_impact",0)==1,"三阶段起手和终结事件")
	check(totals.get("parry",0)>0 and totals.get("counter",0)>0,"格挡反击未触发")
	print("33_实战 阶段=",stages.keys()," 命中=",d.hits," 格挡=",d.guards," 反击=",totals.get("counter",0)," 终结=",totals.get("final_impact",0)," 体力=",d.hp)

func check_progress(lit:bool,meals:int,where:String) -> void:
	var m=app.district
	var j=m.journey
	m.performance_layer.show_frame(0.)
	check(j.upright and j.result==path_name and j.duel.resolved==path_name,where+" 结算路线改变")
	if path_name=="skill":check(j.duel.shells==0 and j.duel.stage==3,where+" 卸壳后又恢复为满壳或第一阶段")
	check(j.lit==lit and j.has_coal()!=lit and j.meals==meals,where+" 炭、灶火或米团错误 "+str(m.snapshot()))
	check(m.place.hot.visible==lit and m.place.bright==lit and not m.place.coals.visible,where+" 灶火或香炉显示错误")
	check(m.performance_layer.coal.visible!=lit,where+" 所持香炭与灶火不符")
	check(not j.duel.active and not j.duel.ready_to_fight and j.duel.mode=="rest",where+" 已结算的守炉兽仍可开战")
	check(totals.get("right",0)==1 and totals.get("coal",0)==1 and totals.get("settled",0)==1,where+" 重放或遗漏一次性事件 "+str(totals))
	check(totals.get("light",0)==int(lit),where+" 复燃次数错误 "+str(totals))
	check(totals.get("start",0)==int(path_name=="skill"),where+" 重开战斗")

func ask_again() -> void:
	check(app.district.journey.duel.gap()<5.92,"重复交互时未到守炉兽身边")
	var old_revision:int=app.district.journey.revision
	for cmd in [{"feed":true},{"use":true},{"attack":true,"aim":Vector3.FORWARD},{"feed":true,"finish":true,"use":true}]:
		advance(cmd)
	for i in ceili(.86*(float(rate) if rate else 61.)):advance()
	check(old_revision==app.district.journey.revision,"重复交互触发了存档")

func damaged_step(older:String,latest:String,event_id:String,meals:int) -> void:
	# 只给本次产生的测试代次制作分支。截短的是新建样本，连原测试文件也不改。
	token+="_"+event_id
	var copy:=Store.new(token)
	var folder:=copy.directory
	var base:=latest.get_base_dir()
	if not check(base.begins_with("res://.33_saves/tests/") and base==older.get_base_dir() and not DirAccess.dir_exists_absolute(folder),"故障试验隔离目录不符"):return
	if not check(DirAccess.make_dir_recursive_absolute(folder)==OK,"无法建立故障试验目录"):return
	var target:=folder+"/"+latest.get_file()
	for file in DirAccess.get_files_at(base):
		if file==older.get_file() or file.begins_with(latest.get_file()+"."):
			if not check(DirAccess.copy_absolute(base+"/"+file,folder+"/"+file)==OK,"无法复制隔离代次 "+file):return
	var damaged:=FileAccess.open(target,FileAccess.WRITE)
	if not check(damaged!=null,"无法建立断写样本"):return
	damaged.store_string(FileAccess.get_file_as_string(latest).left(41));damaged.close()
	var hash_before:=FileAccess.get_sha256(target)
	last_record=""
	if not await open_app(75 if event_id=="coal" else 30,true):return
	var recovered:String=app.store.last_path
	var report:=" ".join(app.store.report)
	var prior_count:int=totals.get(event_id,0)
	var before:Dictionary=app.district.snapshot()
	if event_id=="coal":
		if not walk_to(0.,8153.6):return
		advance({"feed":true,"use":true,"finish":true})
	else:
		if app.district.journey.duel.pos.z<8186. and not walk_to(0.,8187.):return
		if not walk_to(-3.34,8189.5):return
		advance({"use":true})
	var repeated:int=totals.get(event_id,0)-prior_count
	print("33_损坏重进 ",path_name," 目标=",event_id," 读档后路线=",before.result," 复燃=",before.lit," 米团=",before.meals," 重放事件=",repeated," 诊断=",report)
	check(before.result==path_name and before.lit==(event_id=="light") and before.meals==meals,"关键档损坏后丢失已付出的米团、香炭或灶火")
	check(repeated==0 and totals.get(event_id,0)==1,"关键档损坏导致二次结算 "+event_id)
	check(recovered==target+".reserve" and report.contains("同代") and report.contains("外层损坏"),"未恢复到同一代的完整保护记录")
	check(FileAccess.get_sha256(target)==hash_before,"损坏样本被改写")
	if errors.is_empty():repaired+=1
	await retire()

func pending_write(older:String) -> void:
	# 让本次新建的两个 .part 文件确实占住后续代次，不改文件权限或系统时间。
	token+="_retry";totals.clear()
	var folder:=Store.new(token).directory
	if not check(older.begins_with("res://.33_saves/tests/") and not DirAccess.dir_exists_absolute(folder),"写入冲突样本未隔离"):return
	if not check(DirAccess.make_dir_recursive_absolute(folder)==OK,"写入冲突目录创建失败"):return
	last_record=folder+"/"+older.get_file()
	if not check(DirAccess.copy_absolute(older,last_record)==OK,"写入冲突样本创建失败"):return
	if not await open_app(60,true):return
	if not walk_to(0.,8153.6):return
	var store=app.store
	var j=app.district.journey
	store.last_micros=int(Time.get_unix_time_from_system()*1000000)+60000000
	var locks:=PackedStringArray()
	for i in [1,2]:
		var path:=folder+"/33_%016d_%06d.json.part"%[store.last_micros+i,store.serial+i]
		if not check(not FileAccess.file_exists(path),"写入冲突样本已存在"):return
		var stream:=FileAccess.open(path,FileAccess.WRITE)
		if not check(stream!=null,"无法建立写入冲突样本"):return
		stream.store_string("33_保留断写样本");stream.close()
		locks.append(path)
	advance({"feed":true},true)
	check(app.last_save_error.contains("已有同名代次") and store.serial==1,"自动存档未遇到预期的同名文件")
	var key:=InputEventKey.new();key.physical_keycode=KEY_F9;key.pressed=true
	app.control.on_event(key,Vector2(1440,810),"")
	app._physics_process(1./60.)
	key.pressed=false;app.control.on_event(key,Vector2(1440,810),"")
	check(not app.last_save_ok and store.serial==2 and j.has_coal() and j.meals==0 and j.result=="meal","立即读档回滚了未成功写入的奖励")
	for i in 45:advance({"feed":true})
	check(store.serial==2 and not app.last_save_ok,"失败后逐帧重写")
	for i in 30:advance()
	check(app.last_save_ok and store.serial==3 and app.saved_revision==j.revision and last_record!=older,"存档未自动补写")
	check(FileAccess.file_exists(last_record+".reserve"),"补写缺少同代记录")
	for path in locks:check(FileAccess.get_file_as_string(path)=="33_保留断写样本","覆盖了先前的未完成记录")
	check(app.read_slot(false) and app.store.last_path==last_record and app.store.report.is_empty(),"补写后读回不符")
	ask_again()
	check(j.has_coal() and j.meals==0 and totals.get("coal",0)==1 and totals.get("settled",0)==1,"写入重试发奖次数不符")
	print("33_写入冲突 同名未完成文件=",locks.size()," 写入尝试=",store.serial," 读回持炭=",j.has_coal()," 发炭=",totals.get("coal",0)," 剩余米团=",j.meals)
	retried=errors.is_empty()
	await retire()

func journey(how:String) -> void:
	token="33_验收_%s_%d_%d"%[how,Time.get_ticks_usec(),OS.get_process_id()]
	if not check(not DirAccess.dir_exists_absolute(Store.new(token).directory),"测试档意外重名"):return
	totals.clear();stages.clear();timing.clear();last_record=""
	walked=0.;elapsed=0.
	var previous_reopens:=reopens
	var previous_saves:=saves
	if not await open_app(30 if how=="meal" else 60,false):return
	if how=="meal":
		check_entry()
		if not errors.is_empty():return
	initial_meals=app.district.journey.meals
	check(initial_meals==1 and not app.district.journey.upright and not app.district.journey.lit,"新档初值错")
	if not walk_to(.34,8183.72):return
	check(app.district.journey.near.get("kind")=="censer","未抵达双耳炉")
	advance({"use":true});advance({"use":true})
	check(totals.get("right",0)==1 and app.district.place.coals.visible,"扶炉动作未唯一生效")
	var right_record:=last_record
	if not walk_to(0.,8153.6):return
	check(app.district.journey.near.get("kind")=="guardian","未抵达守炉兽")
	if how=="meal":advance({"feed":true})
	else:battle()
	var left:=initial_meals-int(how=="meal")
	check_progress(false,left,"初获香炭")
	var coal_record:=last_record
	if not errors.is_empty():return
	await retire()
	if not await open_app(144,true):return
	check_progress(false,left,"持炭重进")
	ask_again()
	check_progress(false,left,"重复喂食与攻击")
	if not walk_to(0.,8187.):return
	if not walk_to(-3.34,8189.5):return
	check(app.district.journey.near.get("kind")=="hearth","未抵达合席灶")
	advance({"use":true})
	check_progress(true,left,"初次复燃")
	var light_record:=last_record
	advance({"use":true})
	check(totals.get("sip",0)==1,"复燃后未改为分汤")
	check_progress(true,2,"重复点火")
	if not errors.is_empty():return
	# 写入一份外层和校验都正确、内容缺字段的新代次。前一份完整档不可被覆盖。
	var broken:Dictionary=app.district.snapshot();broken.erase("lit")
	if not check(app.store.write(broken),"无法布置缺字段代次"):return
	var bad_path:String=app.store.last_path
	var digest:=FileAccess.get_sha256(bad_path)
	var bad_types:Dictionary=app.district.snapshot()
	bad_types.schema="5";bad_types.result=3;bad_types.lit="false"
	if not check(app.store.write(bad_types),"无法布置错误字段类型"):return
	var wrong_path:String=app.store.last_path
	var wrong_digest:=FileAccess.get_sha256(wrong_path)
	await retire()
	if not await open_app(0,true):return
	var report:=" ".join(app.store.report)
	check(report.contains("缺字段 lit") and report.contains("已退回完整代次"),"未明确报告缺字段和回退 "+report)
	check(report.contains("schema") and report.contains("result") and report.contains("lit 不是布尔值"),"错误字段类型未被逐项诊断 "+report)
	check(wrong_digest==FileAccess.get_sha256(wrong_path) and last_record!=wrong_path,"回退破坏了错误类型样本")
	check(digest==FileAccess.get_sha256(bad_path) and last_record!=bad_path,"回退覆盖了坏档")
	print("33_缺字段 ",how," ",report)
	check_progress(true,2,"复燃回退")
	advance({"use":true})
	check(totals.get("sip",0)==2,"重进后应只分汤")
	check_progress(true,2,"复燃重进后再交互")
	if not walk_to(0.,8200.):return
	advance({"use":true})
	check(app.overlay=="ended" and totals.get("end",0)==1 and app.last_save_ok,"返回点未收席或未完成写盘")
	check(advance({"use":true,"feed":true}).is_empty(),"收席面板未锁交互")
	await retire()
	if not await open_app(24,true):return
	check(app.store.report.is_empty() and app.overlay.is_empty() and app.district.journey.near.get("kind")=="return","收席后未接续返回点")
	check_progress(true,2,"收席重进")
	if not walk_to(0.,8153.6):return
	ask_again()
	check_progress(true,2,"复燃后再访守炉兽")
	var reserves:=0
	for file in DirAccess.get_files_at(app.store.directory):
		if file.ends_with(".reserve"):
			reserves+=1
			var full:String=app.store.directory+"/"+file
			check(FileAccess.get_sha256(full)==FileAccess.get_sha256(full.trim_suffix(".reserve")),"保护记录与原内容不同")
	check(reserves==2,"应只有领炭、复燃两份同代保护记录")
	print("33_路线 ",how," 模拟行走米=%.2f"%walked," 重进=",reopens-previous_reopens," 自动写档=",saves-previous_saves," 扶正=",totals.get("right",0)," 结算=",totals.get("settled",0)," 发炭=",totals.get("coal",0)," 复燃=",totals.get("light",0)," 分汤=",totals.get("sip",0)," 收席=",totals.get("end",0))
	print("33_重启样本 ",token," ",last_record.get_file())
	await retire()
	if errors.is_empty():await damaged_step(right_record,coal_record,"coal",left)
	if errors.is_empty():await damaged_step(coal_record,light_record,"light",left)
	if errors.is_empty() and how=="meal":await pending_write(right_record)
