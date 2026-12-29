extends SceneTree

## 本次专验。一个无窗口进程内顺次建两套真实主场景，物理世界与网络子树分离。
## 通过暂停一端的收包，确定性制造房主已记账而来客未收回执的间隙。
const Base="res://districts/glass_deep/35_reunion/"
const Feast=preload("res://districts/glass_deep/35_reunion/35_banquet.gd")
const Link=preload("res://districts/glass_deep/35_reunion/35_link.gd")
const Cabinet=preload("res://districts/glass_deep/35_reunion/demo/35_cabinet.gd")
const HOME=Vector3(8192,-228,8192)
const LOCAL="127.0.0.1"
var server
var visitor
var ports: Array=[]
var probe
var packed: PackedScene
var session_id: String
var who: String=""
var checks:=0
var problems: Array=[]
var fail_stop:=false
var start_time:=0
var before_visit: Dictionary
var private_page: String=""

func _initialize() -> void:
	start_time=Time.get_ticks_msec()
	session_id="v35_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	run.call_deferred()

func _process(_dt: float) -> bool:
	if Time.get_ticks_msec()-start_time>55000:
		printerr("35 超时中止　请检查此前的脚本错误")
		quit(3)
		return true
	return false

func check(value: bool,note: String) -> bool:
	checks+=1
	if not value:
		problems.append(note)
		printerr("未满足　",note)
	return value

func wait_for(cond: Callable,note: String,ms:=3800) -> bool:
	if fail_stop:return false
	var stop:=Time.get_ticks_msec()+ms
	while not cond.call() and Time.get_ticks_msec()<stop:
		if not multiplayer_poll and server.link.registered:server.link.api.poll()
		await process_frame
	var ok: bool=check(cond.call(),note)
	if not ok:fail_stop=true
	return ok

func make_view(label: String):
	var screen:=SubViewport.new()
	screen.name="35_"+label
	screen.size=Vector2i(1440,810)
	screen.own_world_3d=true
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(screen)
	ports.append(screen)
	var main=packed.instantiate()
	main.test_case=session_id+"_"+label
	main.auto_input=false
	screen.add_child(main)
	return main

func client_action(key: String,args: Dictionary={},wanted:=true) -> bool:
	if fail_stop:return false
	var seq: int=visitor.world.party.next(who)
	if not check(visitor.command(key,args),"主场景发送 "+key):return false
	if not await wait_for(func():return visitor.link.pending==0,"接收回执 "+key):return false
	check(visitor.last_receipt.get("sequence")==seq,"请求序号 "+key)
	check(visitor.last_receipt.get("ok")==wanted,"回执 "+key+" "+str(visitor.last_receipt.get("text")))
	return consistency(key)

func consistency(note: String) -> bool:
	var a: Dictionary=server.world.party.data
	var b: Dictionary=visitor.world.party.data
	var stable: bool=check(a==b,"双端宴簿一致 "+note)
	check(Feast.validate(a)=="" and Feast.validate(b)=="","出入与食材守恒 "+note)
	check(visitor.tracked_seat==a.chairs.find(who),"座位回显 "+note)
	check(visitor.walker.holding==(a.players[who].dishes.max()>0),"食盒显隐 "+note)
	check(visitor.plates_seen==a.plates.count(true) and server.plates_seen==visitor.plates_seen,"菜数回显 "+note)
	var shown:=0
	for item in visitor.world.scene.packs:
		if not item.group.begins_with("dish"):continue
		if item.node!=null and item.node.visible:shown+=1
	check(shown==visitor.plates_seen,"可见成品网格计数 "+note)
	return stable

func go_to(x: float,z: float) -> bool:
	# 只为网络验收设近距离脚点，不将这些点计入实走里程。
	if fail_stop:return false
	var begin: Vector3=visitor.walker.position
	var target:=HOME+Vector3(x,0,z)
	var count:=ceili(begin.distance_to(target)/1.13)
	for i in range(1,count+1):
		var p:=begin.lerp(target,float(i)/count)
		p.y=visitor.world.floor_height(p)
		if not check(p.is_finite() and not visitor.world.blocked(p),"脚点可走 "+str(p-HOME)):
			fail_stop=true
			return false
		visitor.walker.set_feet(p)
		visitor.link.publish_pose(visitor.walker.position,.37)
		if not await wait_for(func():return server.link.poses[who][0].distance_to(p)<.016,"房主核对脚点 "+str(p-HOME)):
			return false
	return true

func reconnect_as(status: String) -> bool:
	if fail_stop:return false
	var i: int=visitor.view.action_ids.find("reconnect")
	if not check(visitor.view.menu_open and i>=0,"席笺有重新回席操作"):return false
	visitor.view.options.get_child(i).pressed.emit()
	if not check(visitor.joining and visitor.link.registered,"由真实按钮进入等待回席"):return false
	if not await wait_for(func():return visitor.can_act() and visitor.link.identity==who,"原席签回席"):return false
	check(visitor.restored.get("status")==status,"回席状态与预期 "+status+" 一致，实际 "+str(visitor.restored.get("status")))
	check(visitor.walker.position.distance_to(server.link.poses[who][0])<.035,"主体回到上次房主认可的脚点")
	check(visitor.link.pending==0 and visitor.link.journal.is_empty(),"没有自动发起第二单")
	check(visitor.view.last_message==visitor.restored.get("text",""),"回席结果出现在界面")
	print("回席　",visitor.view.last_message.replace("\n","　"),"　脚点 ",visitor.walker.position-HOME)
	return consistency("回席 "+status)

func offline_both() -> bool:
	return not visitor.link.registered and not server.world.party.data.players[who].online

func cut_post_commit(cmd: String,args: Dictionary,host_signs_last:=false) -> bool:
	if fail_stop:return false
	var seq: int=visitor.world.party.next(who)
	var rev: int=visitor.world.party.data.revision
	var earlier=visitor.last_receipt.duplicate(true)
	multiplayer_poll=false
	# 暂停客户端收件，只让服务端正常轮询并完成裁决。
	var submitted: bool=visitor.command(cmd,args)
	if not check(submitted and visitor.link.pending==seq,"客户端进入等待 "+cmd):
		multiplayer_poll=true
		return false
	visitor.link.wire.host.flush()
	check(not visitor.command(cmd,args),"等待回执时禁止二次提交")
	visitor.link._answer(cmd,{"ok":true,"action":cmd,"sequence":seq-1,"text":"过期"})
	check(visitor.link.pending==seq and visitor.last_receipt==earlier,"真实等待中忽略旧回执")
	if not await wait_for(func():return server.world.party.data.requests[who].sequence==seq,"房主真实裁决 "+cmd):
		multiplayer_poll=true
		return false
	check(server.world.party.data.requests[who].response.ok,"房主裁决已成功 "+cmd)
	if host_signs_last:
		check(server.command("confirm",args) and server.last_receipt.get("transferred",false),"来客先签后东家完成交付")
	check(visitor.world.party.data.revision==rev and visitor.link.pending==seq,"断开瞬间来客确未收包")
	print("断开瞬间　",cmd," 第 ",seq," 笔　房主已处理 ",server.world.party.data.requests[who].sequence,
		"　来客仍见 ",visitor.world.party.data.requests[who].sequence,"　待回执 ",visitor.link.pending)
	visitor.link.stop()
	multiplayer_poll=true
	if not await wait_for(offline_both,"主客分离 "+cmd,5600):return false
	check(visitor.view.menu_open and "reconnect" in visitor.view.action_ids,"断线直接提供回席操作")
	check(not visitor.command(cmd,args) and not visitor.save_here(),"离线来客不能结算或写档")
	check(FileAccess.get_file_as_string(private_page)==before_visit.file,"离线未影响独行存档页")
	check(server.world.party.data.chairs[1]==who,"仍替掉线来客留座")
	return true

func start_test() -> bool:
	var entry: String=ProjectSettings.get_setting("application/run/main_scene")
	if not check(entry==Base+"demo/35_demo.tscn" and ResourceLoader.exists(entry),"主场景路径"):return false
	packed=load(entry)
	if not check(packed!=null,"载入主场景"):return false
	server=make_view("host")
	await physics_frame
	visitor=make_view("guest")
	await physics_frame
	check(server.booted and visitor.booted and server.eye.current and visitor.eye.current,"两个演示层分别就绪")
	check(server.get_world_3d()!=visitor.get_world_3d(),"独立物理世界")
	check(server.walker.position==HOME and visitor.walker.position==HOME,"冻结起点")
	for api in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(server.world.has_method(api),"模块接口 "+api)
	check(visitor.world.get_node("Return").position==HOME+Vector3(0,0,7),"返回点")
	check(visitor.world.find_children("*","Camera3D",true,false).is_empty(),"模块没有抢相机")
	for id in ["D34_35","D30_35"]:
		check(not server.world.gate_states[id] and server.world.floor_data.profile_report(id).is_empty(),"冻结边口 "+id)
	visitor.walker.set_feet(HOME+Vector3(-3.,0,-6.2))
	visitor.interact()
	check(visitor.world.party.data.harvest==[5,0,0,0],"作客前独行采桂")
	check(visitor.save_here(),"保存独行隔离页")
	private_page=visitor.cabinet.folder+visitor.cabinet.source_page
	before_visit={"file":FileAccess.get_file_as_string(private_page),"bank":visitor.world.snapshot(),"feet":visitor.walker.position}
	var bound:=false
	for port in range(37535,37545):
		if server.start_room(port):
			bound=true
			break
	if not check(bound,"本机开席"):return false
	server.walker.set_feet(HOME+Vector3(1.9,0,-12.45))
	server.interact()
	check(server.view.menu_open and server.view.action_ids.count("lay")==3,"主场景三套菜单")
	server.view.options.get_child(0).pressed.emit()
	check(server.world.party.data.menu==0,"从菜单铺席")
	check(server.command("seat",{"index":0}) and server.tracked_seat==0,"东家首席")
	if not check(visitor.visit(server.current_port),"主场景作客"):return false
	if not await wait_for(func():return visitor.can_act() and visitor.role=="guest","等候入席"):return false
	who=visitor.me
	check(who==Feast.GUESTS[1] and visitor.world.party.data.harvest==[0,0,0,0],"独行物品不带入房间")
	check(not visitor.save_here(),"在线来客也不能覆盖独行档")
	check(LOCAL==visitor.link.endpoint.get_slice(":",0),"只用回环")
	print("主场景双端就绪　",server.current_port,"　角色 ",Feast.display(who),"　模块接口 9 个")
	return consistency("进入主场景")

func duplicate_identity() -> bool:
	var pending_room=Node.new()
	pending_room.name="35_OtherEntry"
	root.add_child(pending_room)
	probe=Link.new()
	probe.name="35_Link"
	pending_room.add_child(probe)
	var bank=Feast.new()
	var snapshot: Dictionary=server.world.party.snapshot()
	if not check(probe.enter(bank,LOCAL,server.current_port,visitor.link.resume_key)==OK,"重复席签申请"):return false
	if not await wait_for(func():return not probe.registered,"拒绝同时使用同一席签"):return false
	check(probe.identity=="" and snapshot==server.world.party.data and visitor.can_act(),"原连接和宴簿未变")
	pending_room.queue_free()
	probe=null
	return true

func before_commit() -> bool:
	var data: Dictionary=server.world.party.snapshot()
	# 房主先关闭对端，再让尚未读到断线事件的来客提交。请求不进入宴簿。
	multiplayer_poll=false
	var pid: int=visitor.link.wire.get_unique_id()
	server.link.wire.disconnect_peer(pid)
	var submitted: bool=visitor.command("cook",{"index":0})
	check(submitted and visitor.link.pending>0,"发出请求时来客尚未收到断线通知")
	multiplayer_poll=true
	if not await wait_for(offline_both,"裁决前断线",5700):return false
	var now: Dictionary=server.world.party.data
	check(now.requests[who]==data.requests[who] and now.made==data.made and now.players[who].bag==data.players[who].bag,"房主未入账不扣料")
	return await reconnect_as("uncommitted")

func test_service() -> bool:
	if not await go_to(-2.93,-6.08):return false
	if not await client_action("pick"):return false
	if not await go_to(3.33,-8.1):return false
	if not await client_action("rice"):return false
	if not await go_to(1.96,-12.39):return false
	if not await client_action("seat",{"index":1}):return false
	if not await duplicate_identity():return false
	if not await go_to(3.34,-12.53) or not await go_to(3.85,-16.29):return false
	if not await before_commit():return false
	if not await client_action("cook",{"index":0}):return false
	if not await go_to(2.59,-15.18):return false
	check(visitor.walker.holding and visitor.plates_seen==0,"端菜前来客手持一盒")
	if not await cut_post_commit("serve",{"index":0}):return false
	var saved_seq: int=server.world.party.data.requests[who].sequence
	var prior=server.world.party.snapshot()
	check(prior.served[0]==1 and prior.made[0]==1 and prior.players[who].dishes[0]==0,"主机已扣盒并落席")
	if not await reconnect_as("committed"):return false
	check(not visitor.walker.holding and visitor.plates_seen==1 and visitor.tracked_seat==1,"回席后餐盒清空、实物可见、席位保留")
	var before=server.world.party.snapshot()
	check(visitor.link.request("serve",{"index":0},saved_seq),"重新送达原上菜请求")
	if not await wait_for(func():return visitor.link.pending==0,"原请求重放获回执"):return false
	check(server.world.party.data==before,"回席后原上菜只生效一次")
	check(visitor.link.request("cook",{"index":1},saved_seq),"复用同号改为做羹")
	if not await wait_for(func():return visitor.link.pending==0,"同号改动作获拒"):return false
	check(visitor.last_receipt.get("conflict",false) and server.world.party.data==before,"冲突回执无假成功")
	return await client_action("serve",{"index":0},false)

func test_gifts() -> bool:
	if not await go_to(3.85,-16.29):return false
	if not await client_action("cook",{"index":1}):return false
	if not await client_action("offer",{"index":1,"to":Feast.HOST}):return false
	var ticket: String=server.world.party.ticket_for(who)
	if not await cut_post_commit("confirm",{"ticket":ticket}):return false
	if not await reconnect_as("cancelled"):return false
	check(server.world.party.data.deals.is_empty() and server.world.party.available(who,1)==1 and server.world.party.available(Feast.HOST,1)==0,"单签赠菜退回原食盒")
	if not await client_action("confirm",{"ticket":ticket},false):return false
	if not await client_action("offer",{"index":1,"to":Feast.HOST}):return false
	ticket=server.world.party.ticket_for(who)
	server.command("confirm",{"ticket":ticket})
	if not await wait_for(func():return visitor.world.party.data==server.world.party.data,"东家先确认"):return false
	if not await cut_post_commit("confirm",{"ticket":ticket}):return false
	if not await reconnect_as("committed"):return false
	check(server.world.party.available(who,1)==0 and server.world.party.available(Feast.HOST,1)==1,"双签只转移一份")
	check(server.command("serve",{"index":1}),"东家从礼盒上菜")
	if not await wait_for(func():return visitor.plates_seen==2,"第二道落席同步"):return false
	if not await client_action("cook",{"index":2}):return false
	if not await client_action("offer",{"index":2,"to":Feast.HOST}):return false
	ticket=server.world.party.ticket_for(who)
	if not await cut_post_commit("confirm",{"ticket":ticket},true):return false
	if not await reconnect_as("committed"):return false
	check(server.world.party.available(who,2)==0 and server.world.party.available(Feast.HOST,2)==1,"东家后签只收一份")
	check("已交到" in visitor.view.last_message and not "撤回" in visitor.view.last_message,"先签者断线回席不把已交付误报为撤回")
	check(server.command("serve",{"index":2}),"东家上最后一道菜")
	if not await wait_for(func():return visitor.plates_seen==3,"第三道落席同步"):return false
	if not await go_to(2.59,-15.18):return false
	server.walker.set_feet(HOME+Vector3(-3.87,0,-16.11))
	server.command("letter")
	if not await wait_for(func():return visitor.world.party.data.completed[0]==1,"完整一席"):return false
	server.walker.set_feet(HOME+Vector3(0,1.9,-51.53))
	server.command("ring")
	if not await wait_for(func():return visitor.world.party.data.ending,"尾声同步"):return false
	return consistency("完整结算")

func settle() -> bool:
	var original: Dictionary=server.world.party.snapshot()
	check(original.made==[1,1,1,0,0,0,0,0,0] and original.served==original.made and original.completed==[1,0,0],"三味各制一次与落席一次")
	check(server.save_here(),"仅东家保存结算")
	var shelf=Cabinet.new(session_id+"_host")
	var page: Dictionary=shelf.read_latest(server.world)
	if not check(not page.is_empty(),"新存档实例可回读"):return false
	var raw: Array=page.state.banquet.completed
	print("新读存档页　完席原值 ",raw,"　JSON 数字类型 ",type_string(typeof(raw[0])))
	# 先按未归一化的 JSON 值验证每个数字，再用正式 restore 路径比较完整整数账本。
	check(raw.size()==3 and raw[0]==1 and raw[1]==0 and raw[2]==0,"原始完席三项逐个等值")
	check(Feast.validate(page.state.banquet)=="","原始页符合账本及守恒约束")
	var archived:=JSON.stringify(page)
	check(not archived.contains(visitor.link.resume_key) and not archived.contains("resume_key"),"席签不落盘")
	visitor.link.depart()
	if not await wait_for(offline_both,"主动离席收束"):return false
	check(who not in server.world.party.data.chairs and server.world.party.data.requests[who]==original.requests[who],"主动释放座位且不结算")
	if not await reconnect_as("synced"):return false
	check(visitor.tracked_seat==-1,"再入后不能自动占回已让出的座位")
	if not await client_action("seat",{"index":1}):return false
	visitor.go_solo()
	if not await wait_for(func():return visitor.role=="solo","来宾取回独行物品"):return false
	check(before_visit.bank==visitor.world.snapshot() and visitor.walker.position.distance_to(before_visit.feet)<.02,"作客前后独行食盒和脚点未变")
	check(before_visit.file==FileAccess.get_file_as_string(private_page),"独行原页逐字节不变")
	server.go_solo()
	var old_server=weakref(server)
	var old_guest=weakref(visitor)
	var old_world=weakref(server.world)
	for viewport in ports:viewport.queue_free()
	ports.clear()
	await process_frame
	await process_frame
	if not check(old_server.get_ref()==null and old_guest.get_ref()==null and old_world.get_ref()==null,"旧主客场景及模块已经释放"):return false
	server=make_view("host")
	await physics_frame
	var record: Dictionary=server.restored
	var reloaded: Dictionary=server.world.party.data
	check(not record.is_empty() and server.plates_seen==3 and reloaded.ending,"主场景重新实例化后从磁盘载入三道成品和尾声")
	check(server.role=="solo" and not server.link.registered and server.link.resume_key=="","重开主场景不继承网络连接")
	check(server.walker.position.distance_to(Vector3(page.feet[0],page.feet[1],page.feet[2]))<.025,"重开脚点与存档一致")
	check(server.world.scene.row_energy[5]>.99 and "席灯长明" in server.view.step.text,"重开恢复尾声灯火与界面")
	check(server.world.party.data.plates==[true,true,true],"重开仍有三道菜")
	for field in ["harvest","made","served","completed","requests","plates","chairs"]:
		check(reloaded[field]==original[field],"落盘一致 "+field)
	check(not reloaded.players[who].online and reloaded.deals.is_empty() and Feast.validate(reloaded)=="","冷启动无幽灵在线或悬空交易")
	print("存退重进　采集 ",reloaded.harvest,"　制作 ",reloaded.made,"　落席 ",reloaded.served,
		"　完席 ",reloaded.completed,"　尾声 ",reloaded.ending,"　来客独行页保持")
	if not check(original.players[who].bag==[1,1,0,0] and original.chairs[1]==who,"旧席确有留座和剩余桂花、糯米"):return false
	if not check(server.start_room(server.current_port+2220),"从原档开下一局"):return false
	visitor=make_view("newcomer")
	if not check(visitor.visit(server.current_port),"无原席签的新人来访"):return false
	if not await wait_for(func():return visitor.can_act(),"新来客入席"):return false
	var new_ledger: Dictionary=server.world.party.data
	var new_id: String=visitor.me
	print("另开一局　新来客 ",Feast.display(new_id),"　原料 ",new_ledger.players[new_id].bag,"　座位下标 ",visitor.tracked_seat,
		"　旧席余量 ",new_ledger.get("sealed",{}).get(new_id,{}).get("bag",[]))
	check(new_id==who,"覆盖无席签复用旧昵称的情形")
	check(visitor.tracked_seat==-1 and new_id not in new_ledger.chairs,"新来客不能继承旧座位")
	check(new_ledger.players[new_id].bag==[0,0,0,0] and new_ledger.players[new_id].dishes.max()==0,"新来客不继承旧食盒")
	check(new_ledger.requests[new_id].sequence==0 and not new_ledger.players[new_id].has("delivery"),"新席签没有旧回执或交付记录")
	check(new_ledger.get("sealed",{}).get(new_id,{}).get("bag",[])==original.players[who].bag,"旧余量仍保留在原席记录")
	check(new_ledger.made==original.made and new_ledger.served==original.served and new_ledger.completed==original.completed and Feast.audit(new_ledger)=="","开新局后历史结算仍然守恒")
	check(new_ledger==visitor.world.party.data,"新旧席分离后双端仍然一致")
	check(server.save_here(),"封存后再存档")
	var stored=Feast.new()
	var stored_problem: String=stored.restore(shelf.read_latest(server.world).state.banquet)
	check(stored_problem=="" and stored.data.get("sealed")==new_ledger.get("sealed") and Feast.audit(stored.data)=="","封存余量从新页恢复后守恒")
	server._show("gift")
	check("旧席留存" in server.view.story.text and "桂花×1" in server.view.story.text and "糯米×1" in server.view.story.text,"东家可在席笺中核对旧席剩余物")
	server._close()
	var mini_scene: SubViewport=visitor.get_viewport()
	mini_scene.size=Vector2i(1280,720)
	visitor._show("menu")
	await process_frame
	await process_frame
	var rect: Rect2=visitor.view.menu.get_global_rect()
	check(rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=1280.5 and rect.end.y<=720.5,"1280×720 逻辑视口菜单可见")
	visitor._close()
	visitor._show("network")
	var pause_index: int=visitor.view.action_ids.find("pause_room")
	if not check(pause_index>=0,"本机同席有主动暂离入口"):return false
	visitor.view.options.get_child(pause_index).pressed.emit()
	if not await wait_for(offline_both,"菜单暂离"):return false
	if not await reconnect_as("synced"):return false
	# 模拟来客直接关掉演示层。宿主必须能在没有主动离席回执时继续独立结算。
	ports.erase(mini_scene)
	mini_scene.queue_free()
	await process_frame
	await process_frame
	if not await wait_for(func():return not server.world.party.data.players[who].online,"在线关闭来客场景",5400):return false
	check(not is_instance_valid(visitor) and server.can_act() and Feast.validate(server.world.party.data)=="","来客退出后东家仍可操作且账目守恒")
	print("主场景菜单　回席按钮、主动暂离、旧席核对与在线退出通过检查")
	return true

func run() -> void:
	print("35 主场景回席专项　Godot ",Engine.get_version_info().string,"　显示 ",DisplayServer.get_name())
	var ok: bool=await start_test()
	if ok:ok=await test_service()
	if ok:ok=await test_gifts()
	if ok:ok=await settle()
	check(ok and not fail_stop,"全部阶段到达")
	multiplayer_poll=true
	if is_instance_valid(probe):probe.stop()
	for inst in [visitor,server]:
		if is_instance_valid(inst):
			inst.booted=false
			if inst.link:inst.link.stop()
	for port in ports:port.queue_free()
	await process_frame
	await process_frame
	print("35 主场景回席　断言 ",checks,"　错误 ",problems.size(),"　历时 ",Time.get_ticks_msec()-start_time,
		" ms　Godot 静态内存峰值 %.2f MiB"%(OS.get_static_memory_peak_usage()/1048576.))
	quit(0 if problems.is_empty() else 1)
