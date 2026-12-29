extends SceneTree

## 隔离测试槽。错误注入只对 44_records_ 加本次进程票据的文件进行。
const Entry:=preload("res://demo/44_guest.tscn")
const Demo:=preload("res://demo/44_guest.gd")
var demo:Demo
var area
var errors:=0
var checks:=0
var slot:=""
var expected:Dictionary

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,msg:String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		printerr("44 恢复失败 ",msg,"  ",demo.last_notice)
	return ok

func key(k:int,action:int=0) -> void:
	for down in [true,false]:
		if (action>0 and not down) or (action<0 and down):continue
		var event:=InputEventKey.new()
		event.keycode=k as Key
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func _finish(label:String) -> void:
	demo.queue_free()
	await process_frame
	await process_frame
	print("存退  检查 ",checks,"  失败 ",errors)
	if errors==0:print(label)
	quit(0 if errors==0 else 1)

func _run() -> void:
	demo=Entry.instantiate()
	root.add_child(demo)
	area=demo.court
	var args:=OS.get_cmdline_user_args()
	var ticket:="%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	for a in args:
		if a.begins_with("--ticket="):
			var code:=a.trim_prefix("--ticket=")
			if not code.is_valid_hex_number(false) or code.length()!=24:
				printerr("不符合隔离存退票据")
				quit(2)
				return
			ticket=code
	slot="user://44_records_"+ticket
	if "--resume-feast" in args:slot="user://44_fullroute_"+ticket
	demo._save_prefix=slot
	await physics_frame
	await physics_frame
	if "--depart" in args:
		await _depart()
	elif "--resume-feast" in args:
		check(demo.island_position()==Demo.START and not area._harvested and area._plates.is_empty(),"本地开场串档")
		key(KEY_F9)
		await physics_frame
		var stored:Dictionary=area.snapshot()
		check(demo._read_bank(0).get("serial",0)==3,"归席主槽序号")
		check(demo.walker.position.distance_to(Vector3(0,0,8))<.14 and demo.court.nearby(demo.island_position()).id=="return","新进程归程位置")
		check(stored.harvested and stored.held==-1 and stored.basket.is_empty() and stored.notes.count(true)==13,"食笼或叙事丢失")
		check(stored.night==1.0 and stored.wet==1.0,"夜雨丢失")
		check(area.flavors().size()==8 and area._dishes.size()==8 and area.display.live.has("home_lamp"),"新进程未恢复席面")
		var far_count:=0
		for i in 8:
			var lamp:Dictionary=area.display.marks["souvenir_"+str(i)]
			var far:bool=lamp.v.distance_to(area.display.focus)>area.display._limits(lamp.m).z
			if far:far_count+=1
			check(area.display.live.has("souvenir_"+str(i))!=far,"按归程钟距离加载庭灯 "+str(i))
		print("归程钟焦点  远端卸载庭灯 ",far_count,"  逐一切换加载焦点复查，不计行走")
		for i in 8:
			if i>=stored.plates.size() or i>=area._dishes.size():break
			area.set_focus(Demo.START+Demo.District.Ground.vec(area.library.terrain.courts[i].approach))
			await physics_frame
			var plate:Dictionary=stored.plates[i]
			var pos:Vector2=area.chair(i)
			check(plate.table==8 and plate.turn==i and Vector2(plate.x,plate.z).distance_to(pos)<.001,"排席位置或方向")
			check(area._dishes[i].get_child(0).name=="44_taste_"+str(plate.flavor),"糕印错位")
			var lamp:Dictionary=area.display.marks["souvenir_"+str(i)]
			check(area.display.live.has("souvenir_"+str(i)) and not area.display.live.has("taste_"+str(i)),
				"庭灯及糕模状态 "+str([i,area.display.live.has("souvenir_"+str(i)),area.display.live.has("taste_"+str(i)),lamp.v,lamp.v.distance_to(area.display.focus),area.display._limits(lamp.m)]))
			for side in 2:
				var index:int=2*i+side
				var leaf:String=area._keys[index]
				var open:bool=i%2==side
				var angle:float=area._angle(index) if open else .0
				check(stored.windows[index]==open and is_equal_approx(area.display.rotations[leaf],angle),"窗扇反向 "+leaf)
				check(area.display.live.has(leaf) and area.display.live[leaf].transform.is_equal_approx(area.display.transform_for(area.display.marks[leaf])),"可见窗扇姿态 "+leaf)
		area.set_focus(demo.island_position())
		check(stored==area.snapshot(),"跨页回读改变进度")
		var decoded:Dictionary=JSON.parse_string(JSON.stringify(stored,"",true,true))
		print("完整归席快照 ",JSON.stringify(decoded,"",true,true).sha256_text())
		print("跨进程恢复  归程钟 ",demo.island_position(),"  八味 ",area.flavors().size(),"  读物 ",stored.notes.count(true),"  开窗 ",stored.windows.count(true),"  夜雨 ",stored.night," / ",stored.wet)
		await _finish("44_FEAST_REENTRY_PASS")
	elif "--resume" in args:
		check(demo.island_position()==Demo.START and not area._harvested,"重开必须从起点创建本地新旅程")
		key(KEY_F9)
		check(demo.walker.position.distance_to(Vector3(0,0,8))<.63,"进程重启未找到归程钟")
		check(area._notes[2] and area._wet>.99 and area._night>.53,"进程重启状态丢失")
		print("新进程从出生点读档  恢复至 ",demo.island_position(),"  钟声旧物 ",area._notes[2],"  暮雨 ",area._night," / ",area._wet)
		await _finish("44_REENTRY_PASS")
	else:
		await _invalid()
		await _finish("44_RECORDS_PASS")

func _depart() -> void:
	if not check(not FileAccess.file_exists(demo._record_path(0)) and not FileAccess.file_exists(demo._record_path(1)),"隔离槽已存在"):
		await _finish("")
		return
	key(KEY_S,1)
	for j in 110:await physics_frame
	key(KEY_S,-1)
	for j in 13:await physics_frame
	key(KEY_F)
	check(area._notes[2],"钟边读物")
	key(KEY_R)
	key(KEY_T)
	key(KEY_E)
	check(demo._mode=="return","归程钟提示")
	key(KEY_DOWN)
	if not check(demo._menu_choice==1,"结束焦点"):
		await _finish("")
		return
	key(KEY_E)
	if check(errors==0 and FileAccess.file_exists(demo._record_path(0)) and demo._read_bank(0).get("serial",0)==1,"菜单未写入"):
		print("归程钟输入保存并结束  位置 ",demo.island_position(),"  首槽回读成功")
		print("44_EXIT_REQUESTED")
	# 正常路径由试玩菜单的 get_tree().quit() 关闭引擎，测试不代为退出。
	for i in 20:await process_frame
	printerr("44 结束菜单未能退出")
	quit(2)

func _write_bank(index:int,value:Dictionary,break_hash:bool=false) -> void:
	var text:=JSON.stringify(value,"",true,true)
	var envelope:={"data":text,"sha256":"失效" if break_hash else text.sha256_text()}
	var f:=FileAccess.open(slot+"_"+str(index)+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()

func _reject(sample:Dictionary,word:String,hash_error:bool=false) -> void:
	_write_bank(1,sample,hash_error)
	var read:=demo._read_bank(1)
	check(word in str(read.get("error","")),"反例未定位 "+word+" 实得 "+str(read.get("error","无错误")))
	key(KEY_F9)
	check(area.snapshot()==expected and demo.walker.position==Vector3.ZERO and word in demo.last_notice,"反例未恢复 "+word)
	print("副槽拒绝  ",read.get("error","未拒绝"),"  首槽恢复 ",area.snapshot()==expected)

func _invalid() -> void:
	expected=area.snapshot()
	check(not demo.load_trip(),"缺档")
	key(KEY_F5)
	var legacy:=expected.duplicate(true)
	legacy.erase("basket")
	legacy.erase("notes")
	legacy.version=1
	area.restore(legacy)
	check(area.last_error.is_empty() and area.snapshot()==expected,"原启动阶段格式迁移")
	print("首版快照兼容  ",area.last_error.is_empty(),"  当前格式 ",area.snapshot().version)
	var row:={"serial":2,"p":[0,0,0],"yaw":.4,"state":expected.duplicate(true)}
	_reject(row,"摘要不符",true)
	for k in ["windows","notes","basket","held","plates"]:
		var r:=row.duplicate(true)
		r.state.erase(k)
		_reject(r,k+" 缺字段")
	var wrong:=row.duplicate(true)
	wrong.state.owner="44_非本区"
	_reject(wrong,"owner 不符")
	wrong=row.duplicate(true)
	wrong.state.harvested=true
	wrong.state.held=3
	wrong.state.basket=[3]
	_reject(wrong,"basket[0] 口味重复")
	var dish:={"table":8,"flavor":1,"x":.0,"z":.0,"turn":2}
	wrong=row.duplicate(true)
	wrong.state.harvested=true
	wrong.state.plates=[dish.duplicate(),dish.duplicate()]
	wrong.state.plates[1].flavor=3
	_reject(wrong,"重叠")
	wrong.state.plates[1].x=.484
	wrong.state.plates[1].flavor=1
	_reject(wrong,"flavor 重复")
	wrong.state.plates[1].x=-.674
	_reject(wrong,"茶托")
	wrong=row.duplicate(true)
	wrong.state.notes[0]="true"
	_reject(wrong,"notes[0]")
	wrong=row.duplicate(true)
	wrong.state.windows[2]=7
	_reject(wrong,"windows[2]")
	wrong=row.duplicate(true)
	wrong.p=[19,0,-18]
	_reject(wrong,"脚下无支承")
	wrong.p=[7.916,0,4.354]
	_reject(wrong,"固定实物内")
	wrong.p=[-3.32,0,-51.5]
	_reject(wrong,"窗扇内")
	wrong.state.windows[0]=true
	_write_bank(1,wrong)
	check(not demo._read_bank(1).has("error"),"读档没有使用候选窗扇角度")
	wrong.p=[-2044,-60,-608]
	_reject(wrong,"未开终点")
	wrong.p=[0,0,0]
	wrong.yaw=1.0e24
	_reject(wrong,"视角或坐标")
	var invalid:=expected.duplicate(true)
	invalid.wet=NAN
	area.restore(invalid)
	check("wet" in area.last_error and area.snapshot()==expected,"非有限雨量")
	key(KEY_R)
	var retained:Dictionary=area.snapshot()
	_write_bank(0,row,true)
	check(not demo.load_trip() and area.snapshot()==retained,"两槽皆坏时现场被改动")
	print("双槽同时损坏  当前场景保持 ",area.snapshot()==retained)
	key(KEY_F5)
	check(demo._read_bank(0).get("serial",0)==1 and demo.load_trip() and retained==area.snapshot(),"两槽皆坏后重试")
	key(KEY_L)
	for j in 42:await physics_frame
	check(area.weather.rain.visible and area.weather.last_count>0 and area.weather.last_count<=49,"低配雨滴数量")
	check(area.weather.sheltered(Vector3(0,0,-55.5)) and area.weather.sheltered(Vector3(1.3,-2.4,-23.1)),"屋顶或上层未挡雨")
	check(not area.weather.sheltered(Vector3.ZERO),"天井露天位")
	var low:int=area.weather.last_count
	key(KEY_L)
	for j in 5:await physics_frame
	check(area.weather.last_count>low,"高档雨滴数量")
	for v in area.weather.positions:
		check(not area.weather.sheltered(area.weather.last+v),"雨滴落进遮挡区")
	print("凝雨  低配 ",low,"  高配 ",area.weather.last_count,"  受檐及桥遮蔽位置已排除")
	area.weather.emit("cook",Vector3(1,1,1))
	for j in 8:await physics_frame
	check(area.weather.burst.visible and area.weather.burst.multimesh.visible_instance_count==17,"短汽未出现")
	for j in 18:await physics_frame
	check(not area.weather.burst.visible and area.weather.burst.multimesh.visible_instance_count==0,"短汽未消散")
	key(KEY_R)
	for j in 3:await physics_frame
	check(not area.weather.rain.visible,"雨歇未隐藏")
	print("短汽寿命 ",area.weather.SPAN," 秒  停雨后隐藏 ",not area.weather.rain.visible)
