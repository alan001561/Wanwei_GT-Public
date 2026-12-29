extends Node3D

## 本地试玩只连接本机。独行、开席和作客共用同一套交互与宴簿。
const Feast=preload("../35_banquet.gd")
const Link=preload("../35_link.gd")
const Walk=preload("35_walk.gd")
const Lens=preload("35_lens.gd")
const Cabinet=preload("35_cabinet.gd")
const HOME=Vector3(8192,-228,8192)
const LOCAL="127.0.0.1"
const CARDINAL=["北","东北","东","东南","南","西南","西","西北"]
@onready var world=$"35_reunion"
@onready var link=$"35_Room/35_Link"
@onready var view=$"35_View"
@onready var key_light: DirectionalLight3D=$"35_GuiLight"
@onready var air: WorldEnvironment=$"35_Sky"
var walker=Walk.new()
var eye=Lens.new()
var cabinet
var test_case: String=""
var auto_input:=true
var role: String="solo"
var me: String=Feast.HOST
var before_visit: Dictionary={}
var current_port:=Link.DEFAULT_PORT
var screen: String=""
var pose_elapsed:=0.
var hud_elapsed:=0.
var idle:=false
var quick_target: String=""
var leaving_to_solo:=false
var joining:=false
var last_receipt: Dictionary={}
var restored: Dictionary={}
var current_spot: Dictionary={}
var guest_start:=false
var booted:=false
var plates_seen:=0
var tracked_seat: int=-1
var touches: Dictionary={}
var thumb:=Vector2.ZERO
var touch_sprint:=false
var look_drag:=false
var quit_requested:=false

func _ready() -> void:
	var args:=OS.get_cmdline_user_args()
	guest_start="--guest" in args
	if test_case=="" and guest_start:test_case="guest"
	cabinet=Cabinet.new(test_case)
	restored=cabinet.load_into(world)
	add_child(walker)
	walker.place(world,restored.get("feet",HOME))
	eye.name="35_ThirdPerson"
	add_child(eye)
	eye.yaw=restored.get("yaw",0.)
	eye.pitch=restored.get("pitch",-.132)
	air.environment=air.environment.duplicate()
	link.allowed=world.close_enough
	link.ground=_safe_pose
	link.changed.connect(_refresh_table)
	link.feedback.connect(_on_result)
	link.joined.connect(_on_arrival)
	link.offline.connect(_on_offline)
	link.notice.connect(_say)
	link.recovered.connect(_on_recovered)
	link.pose_changed.connect(world.actor_pose)
	view.selected.connect(_choose)
	_update_light()
	_refresh_table(true)
	eye.frame(walker.position,1./60.)
	booted=true
	if cabinet.report.size()>0:
		_say("存档检查　"+str(cabinet.report[0])+"\n"+("已回到上一页" if not restored.is_empty() else "未载入损坏页"))
	elif not restored.is_empty():
		_say("席灯还在，接着上回的宴席吧")
	else:
		_say("沿左前方的金桂低枝入席　·　也可以先去走走",4.4)
	if "--host" in args:start_room()
	elif "--join" in args:visit()
	print("35 主场景就绪　", "独立访客" if guest_start else "本地", "　起点 ",walker.position,"　模式 ",role)

func _safe_pose(p: Vector3) -> bool:
	return absf(world.floor_height(p)-p.y)<.62 and not world.blocked(p)

func _update_light() -> void:
	var darkness: float=world.night
	key_light.light_energy=lerpf(1.29,.387,darkness)
	key_light.shadow_enabled=not world.economy
	air.environment.ambient_light_energy=lerpf(.86,.426,darkness)
	air.environment.fog_density=lerpf(.0037,.00654,darkness)
	air.environment.background_color=Color("2e5662").lerp(Color("0b1826"),darkness)

func _say(text: String,duration: float=4.2) -> void:
	view.notify(text,duration)

func _refresh_table(already_synced:=false) -> void:
	if not already_synced:world.sync_party()
	var s: Dictionary=world.party.data
	plates_seen=s.plates.count(true)
	tracked_seat=s.chairs.find(me)
	walker.holding=s.players.has(me) and s.players[me].dishes.max()>0
	walker.unstick()
	_redraw_hud()
	if view.menu_open and screen in ["menu","table","gift","stove","network"]:
		_show(screen)

func _on_arrival(who: String) -> void:
	if role=="guest" and who==link.identity:
		joining=false
		me=who
		world.sync_party(true)
		var pose: Array=link.poses[me]
		# 保留最后一次由房主验过的脚点。若离线期间铺了桌，向最近空地让一步。
		walker.position=pose[0]
		walker.heading=pose[1]
		walker.unstick()
		walker.set_feet(walker.position)
		eye.initial=true
		eye.frame(walker.position,.0167)
		_close()
	elif who!=me:_say(Feast.display(who)+"已到席")

func _on_recovered(outcome: Dictionary) -> void:
	restored=outcome.duplicate(true)
	last_receipt.clear()
	_refresh_table()

func _on_offline() -> void:
	if not booted or not is_inside_tree() or not view.is_inside_tree() or not walker.is_inside_tree():return
	joining=false
	if role=="guest":
		if leaving_to_solo:
			_restore_solo()
			return
		# 保留只读视图。没有连接的来宾永远不能经由单人分支结算或落盘。
		walker.velocity=Vector3.ZERO
		_show("network")
	elif role=="host":
		role="solo"
		me=Feast.HOST
	_refresh_table()

func _on_result(cmd: String,r: Dictionary) -> void:
	if r.get("replay",false):return
	last_receipt=r.duplicate(true)
	if r.ok:world.play_action(me,cmd,walker.position)
	_say(r.text,7.6 if cmd in ["letter","ring"] else 3.7)
	_redraw_hud()

func start_room(port: int=Link.DEFAULT_PORT) -> bool:
	if role!="solo" or link.registered:return false
	var err: int=link.host(world.party,LOCAL,port)
	if err!=OK:
		_say("未能开席　"+error_string(err))
		return false
	current_port=port
	role="host"
	me=Feast.HOST
	link.publish_pose(walker.position,walker.heading)
	_close()
	_refresh_table()
	return true

func visit(port: int=Link.DEFAULT_PORT) -> bool:
	if role!="solo" or link.registered:return false
	before_visit={"module":world.snapshot(),"feet":walker.position,"yaw":eye.yaw,"pitch":eye.pitch}
	current_port=port
	role="guest"
	me=""
	restored={}
	leaving_to_solo=false
	return reconnect()

func reconnect() -> bool:
	if role!="guest" or link.registered or joining:return false
	joining=true
	_close()
	var err: int=link.enter(world.party,LOCAL,current_port)
	if err!=OK:
		joining=false
		_say("未能回席　"+error_string(err))
		_show("network")
		return false
	_say("灯信已送出，正在等东家应门")
	return true

func _restore_solo() -> void:
	if link.registered or before_visit.is_empty():return
	link.forget_room()
	role="solo"
	me=Feast.HOST
	world.restore(before_visit.module)
	walker.set_feet(before_visit.feet)
	eye.yaw=before_visit.yaw
	eye.pitch=before_visit.pitch
	eye.initial=true
	before_visit.clear()
	restored={}
	joining=false
	leaving_to_solo=false
	_close()
	_refresh_table()
	_say("已取回独行时的食盒与位置")

func go_solo() -> void:
	if role=="guest":
		leaving_to_solo=true
		if link.registered:link.depart()
		else:_restore_solo()
	elif role=="host":
		link.stop()
		_close()
		_say("已收起本机席笺")

func can_act() -> bool:
	return role=="solo" or (link.registered and link.identity!="" and not link.departing and not joining)

func command(key: String,args: Dictionary={}) -> bool:
	if not can_act():
		_say("请先重新回席，断线期间食盒已封存")
		return false
	if role=="solo":
		var r: Dictionary=world.interact(Feast.HOST,key,args,walker.position)
		last_receipt=r.duplicate(true)
		_refresh_table(true)
		_say(r.text,7.6 if key in ["letter","ring"] else 3.7)
		return r.ok
	if link.pending!=0:
		_say("上一笔还在等东家回信")
		return false
	link.publish_pose(walker.position,walker.heading)
	return link.request(key,args)

func save_here() -> bool:
	if role=="guest":
		_say("宴簿由东家保存，来客不写独行档")
		return false
	var ok: bool=cabinet.write(world,walker.position,eye.yaw,eye.pitch)
	_say("已存入本区第 "+str(cabinet.generation)+" 页" if ok else cabinet.issue)
	return ok

func goal() -> String:
	if quick_target!="":return quick_target
	var s: Dictionary=world.party.data
	if not s.players.has(me):return ""
	var p: Dictionary=s.players[me]
	if s.ending and (s.menu<0 or s.reply):return ""
	if s.reply:return "bell"
	if s.menu<0:
		if p.bag[0]==0:return "pick"
		if p.bag[1]==0:return "rice"
		return "table"
	if not s.plates.has(false):return "letter"
	for j in 3:
		if not s.plates[j] and world.party.available(me,int(s.menu)*3+j)>0:return "table"
	for j in 3:
		if s.plates[j]:continue
		var idx: int=int(s.menu)*3+j
		for k in 4:
			if p.bag[k]<Feast.PRICES[idx][k]:return ["pick","rice","spring","malt"][k]
		return "stove"
	return "table"

func _redraw_hud() -> void:
	var s: Dictionary=world.party.data
	current_spot=world.nearby(walker.position)
	var here:=not current_spot.is_empty() and can_act()
	view.prompt.visible=here
	if here:
		view.prompt.text="E　"+current_spot.title+"　·　"+current_spot.get("hint","读一行旧事")
	var menu_title: String=Feast.MENUS[s.menu] if s.menu>=0 else "席案未铺"
	var state: String="独行" if role=="solo" else "东家" if role=="host" else Feast.display(me) if can_act() else "候席" if joining else "断线保留"
	view.title.text="桂火长宴　/　"+state
	view.step.text=menu_title+"　 "+str(plates_seen)+" / 3　"+("席灯长明" if s.ending else "食灵已回笺" if s.reply else "四季皆可来")
	var g:=goal()
	if role=="guest" and not can_act():
		view.guide.text="正在等候东家" if joining else "R 重新回席　·　食盒暂封"
	elif world.sites.has(g):
		var d: Vector3=world.site_center(g)-walker.position
		var a:=posmod(roundi(atan2(d.x,-d.z)*4./PI),8)
		var side:=wrapf(atan2(d.x,-d.z)+eye.yaw,-PI,PI)
		var cue: String="前方" if absf(side)<.44 else "后方" if absf(side)>2.65 else "右侧" if side>0 else "左侧"
		view.guide.text="可往 "+world.sites[g].title+"　"+cue+" · "+CARDINAL[a]+"　"+str(roundi(d.length()))+" 米"
	else:view.guide.text="宴罢可自由游历　·　归程灯在迎席坪南侧"
	var count:=0
	for entry in s.players.values():
		if entry.online:count+=1
	if s.players.has(me):
		var p: Dictionary=s.players[me]
		var stock:=PackedStringArray()
		for k in 4:stock.append(Feast.HERBS[k]+" "+str(p.bag[k]))
		view.bag.text="　".join(stock)
		var food:=PackedStringArray()
		for i in 9:
			if p.dishes[i]>0:food.append(Feast.DISHES[i]+"×"+str(p.dishes[i]))
		view.reminder.text="食盒　"+("空" if food.is_empty() else "　".join(food).left(19))
		if world.party.ticket_for(me)!="":view.reminder.text="有一张待确认的赠笺　·　G 查看"
		if link.pending>0:view.reminder.text="东家正在核对第 "+str(link.pending)+" 笔"
	else:
		view.bag.text="席签尚未送达"
		view.reminder.text="等候席笺　·　Tab"
	var chair_text: String="第 "+str(tracked_seat+1)+" 席" if tracked_seat>=0 else "未留座"
	view.roster.text=chair_text+"　·　到席 "+str(count)+" / 4　·　完宴 "+str(s.completed[0]+s.completed[1]+s.completed[2])

func _show(page: String) -> void:
	screen=page
	look_drag=false
	thumb=Vector2.ZERO
	touches.clear()
	touch_sprint=false
	var s: Dictionary=world.party.data
	var options: Array=[]
	var title: String=""
	var detail: String=""
	match page:
		"menu":
			title="席间小笺"
			detail="方向键或 WASD 行走，按住 Shift 快走。右键拖动转身，滚轮调远近。靠近器物按 E，按 G 赠送。独行也能完成整席。"
			if not can_act():options.append(["回到原席","network",{},true])
			if can_act():
				options.append(["查看食盒与赠笺","gift",{},true])
				options.append(["沿灯寻路","guide"])
			options.append(["本机同席","network"])
			if role!="guest":options.append(["保存本区进度","save"])
			options.append(["切换至"+("灯夜" if world.night<.6 else "天光"),"night"])
			options.append(["切换至"+("精细陈设" if world.economy else "轻量陈设"),"detail"])
		"network":
			title="本机同席"
			if role=="solo":
				detail="一位东家，三位来客。只在本机开席，双方确认才赠送。作客时独行食盒会单独保管。"
				options=[["做东家　·　开一桌","host",{},true],["作客　·　加入本机的宴席","join"]]
			elif role=="host":
				detail="东家裁决，席间物品随宴簿留存。\n"+_chairs()
				options=[["保存宴簿","save",{},true],["结束本机同席，继续独行","solo"]]
			elif joining:
				detail="等待回信期间不结算。"
				options=[["取消等候，继续独行","solo"]]
			elif can_act():
				detail="暂离会保留席位。重连将取回房主保存的脚点和食盒，未完成的赠笺会撤回。\n"+_chairs()
				options=[["暂离　·　保留席位","pause_room"],["离席　·　释放座位","depart"],["结束作客，取回独行食盒","solo"]]
			else:
				title="灯信暂歇"
				detail=(link.last_issue if link.last_issue!="" else "在本局为你保留席签。")+"\n回席后核对食盒与宴簿，不会自动重做上一笔。"
				options=[["R　重新回席","reconnect",{},true],["放下席签，取回独行食盒","solo"]]
		"guide":
			title="沿灯寻路"
			detail="邀请可随时搁下。选一处地点，左上角会指明方向与距离。"
			options.append(["跟着本席的下一步","target",{"to":""},true])
			for id in ["pick","rice","table","stove","spring","malt","letter","bell","photo","return"]:
				options.append([world.sites[id].title+"　"+str(roundi(walker.position.distance_to(world.site_center(id))))+" 米","target",{"to":id}])
		"table":
			title="团圆案"
			detail=_chairs()
			if s.menu<0:
				for i in 3:
					options.append(["铺席　"+Feast.MENUS[i],"lay",{"index":i},i==0])
			else:
				for j in 3:
					var dish: int=s.menu*3+j
					if not s.plates[j] and world.party.available(me,dish)>0:
						options.append(["上菜　"+Feast.DISHES[dish],"serve",{"index":dish},true])
				var courses:=PackedStringArray()
				for i in 3:courses.append(("✓ " if s.plates[i] else "· ")+Feast.DISHES[s.menu*3+i])
				detail+="\n"+"　".join(courses)
				for i in 4:
					if s.chairs[i]=="":options.append(["留第 "+str(i+1)+" 席","seat",{"index":i}])
				if tracked_seat>=0:options.append(["让出我的席位","stand"])
				if me==Feast.HOST and (s.reply or not s.plates.has(true)):options.append(["收席　·　再开一桌","clear"])
		"stove":
			title="月牙灶"
			detail="选一道起锅。每份按食谱扣料，端回团圆案落席。"
			for i in 9:
				if s.menu!=-1 and int(i/3)!=s.menu:continue
				options.append([Feast.DISHES[i]+"　　"+Feast.formula(i),"cook",{"index":i},i==world.party.suggested(me)])
		"gift":
			title="互赠食盒"
			if not can_act():
				_show("network")
				return
			var ticket: String=world.party.ticket_for(me)
			if ticket!="":
				var d: Dictionary=s.deals[ticket]
				var agreed: bool=d.sent if me==d.giver else d.accepted
				detail=Feast.display(d.giver)+" 送给 "+Feast.display(d.receiver)+"　"+Feast.DISHES[d.dish]+"\n"+("已确认，等待另一方" if agreed else "双方都点确认后，食物才会交付。")
				if not agreed:options.append(["确认这份赠礼","confirm",{"ticket":ticket},true])
				options.append(["撤回赠笺","cancel",{"ticket":ticket}])
			else:
				var held:=PackedStringArray()
				for i in 9:
					var qty: int=world.party.available(me,i)
					if qty<1:continue
					held.append(Feast.DISHES[i]+"×"+str(qty))
					for who in s.players:
						if who!=me and s.players[who].online:
							options.append(["把 "+Feast.DISHES[i]+" 留给 "+Feast.display(who),"offer",{"index":i,"to":who}])
				detail=("食盒空着。去月牙灶做一味吧。" if held.is_empty() else "　".join(held))+"\n在场好友可以互赠。双方各自确认，随时可撤回。"
			if me==Feast.HOST and not s.get("sealed",{}).is_empty():
				detail+="\n\n旧席留存　·　只供核对，不随昵称转给新客"
				for who in s.sealed:
					var kept: Dictionary=s.sealed[who]
					var items:=PackedStringArray()
					for k in 4:
						if kept.bag[k]>0:items.append(Feast.HERBS[k]+"×"+str(kept.bag[k]))
					for k in 9:
						if kept.dishes[k]>0:items.append(Feast.DISHES[k]+"×"+str(kept.dishes[k]))
					detail+="\n"+Feast.display(who)+"　"+("空盒" if items.is_empty() else "　".join(items))
		"return":
			title="归程灯"
			detail="留一盏灯给下一次回来的人。"
			if role=="guest":options=[["离席并取回独行食盒","solo",{},true]]
			else:options=[["保存并结束本次旅程","exit",{},true],["保存后继续游历","save"]]
		_:return
	view.show_card(title,detail,options)

func _chairs() -> String:
	var labels:=PackedStringArray()
	for j in 4:
		var who: String=world.party.data.chairs[j]
		var state: String=Feast.display(who)
		if who!="" and not world.party.data.players[who].online:state+="留"
		labels.append(str(j+1)+" · "+state)
	return "　".join(labels)

func _close() -> void:
	screen=""
	view.close_card()

func interact() -> void:
	if not can_act():
		_show("network")
		return
	current_spot=world.nearby(walker.position)
	if current_spot.is_empty():
		_say("走近低垂的桂枝或亮灯的案台试试")
		return
	var key: String=current_spot.id.trim_prefix("35_reunion/")
	if quick_target==key:quick_target=""
	match key:
		"table","stove","return":_show(key)
		"pick","rice","spring","malt","letter","bell":command("ring" if key=="bell" else key)
		"photo":_photo()
		"D34_35","D30_35":
			_say("前方是本程尽头。沿原路回到席台，往南七米可见归程灯。")
			quick_target="return"
		_:
			if current_spot.has("body"):
				world.mark_read(current_spot)
				view.show_card(current_spot.title,current_spot.body,[])
				screen="note"

func _choose(key: String,args: Dictionary={}) -> void:
	match key:
		"menu","network","gift","guide":_show(key)
		"close":_close()
		"interact":interact()
		"host":start_room()
		"join":visit()
		"reconnect":reconnect()
		"pause_room":
			if role=="guest":
				link.last_issue="为你留了原座，食盒暂时封好。"
				link.stop()
		"depart":
			if role=="guest":link.depart()
		"solo":go_solo()
		"target":
			quick_target=args.to
			_close()
		"night":
			world.set_night(.96 if world.night<.6 else .096)
			_update_light()
			_close()
		"detail":
			world.set_low_detail(not world.economy)
			_update_light()
			_close()
		"save","exit":
			_close()
			if save_here() and key=="exit":
				quit_requested=true
				get_tree().quit()
		_:
			_close()
			command(key,args)

func _photo() -> void:
	if DisplayServer.get_name()=="headless":
		_say("无窗口模式下不生成照片")
		return
	var path: String=cabinet.album()
	if path=="":
		_say("本地相册无法写入")
		return
	view.visible=false
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	view.visible=true
	var file: String="35_"+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_msec())+".png"
	_say("合影已收入本机相册　"+file if image!=null and image.save_png(path+file)==OK else "未能保存这幅合影")

func _notification(what: int) -> void:
	if not booted:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		idle=true
		_clear_input()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		idle=false

func _clear_input() -> void:
	thumb=Vector2.ZERO
	touch_sprint=false
	touches.clear()
	look_drag=false
	walker.velocity=Vector3.ZERO

func _input(e: InputEvent) -> void:
	if not booted or not auto_input or idle:return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and not e.pressed:
		look_drag=false
	if e is InputEventScreenTouch and not e.pressed and touches.has(e.index):
		if touches[e.index][1]:
			thumb=Vector2.ZERO
			touch_sprint=false
		touches.erase(e.index)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_TAB:
				if view.menu_open:_close()
				else:_show("menu")
			KEY_R:
				if role=="guest" and not link.registered:reconnect()
			KEY_G:
				if not view.menu_open:_show("gift")
			KEY_E:
				if not view.menu_open:interact()
			_:return
		get_viewport().set_input_as_handled()
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index==JOY_BUTTON_B and view.menu_open:_close()
		elif e.button_index==JOY_BUTTON_START:_show("menu")
		elif e.button_index==JOY_BUTTON_A and not view.menu_open:interact()
		else:return
		get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if not auto_input or idle or view.menu_open:return
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT:look_drag=e.pressed
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:eye.reach=maxf(1.95,eye.reach-.39)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:eye.reach=minf(7.7,eye.reach+.39)
	if e is InputEventMouseMotion and look_drag:eye.orbit(e.relative*.0036)
	if e is InputEventScreenTouch:
		if e.pressed:touches[e.index]=[e.position,e.position.x<get_viewport().get_visible_rect().size.x*.49]
	if e is InputEventScreenDrag and touches.has(e.index):
		if touches[e.index][1]:
			var raw: Vector2=e.position-touches[e.index][0]
			thumb=(raw/103.).limit_length()
			touch_sprint=raw.length()>133.
		else:eye.orbit(e.relative*.0035)

func _physics_process(delta: float) -> void:
	if not booted or not auto_input:return
	if can_act():
		var d:=Vector2.ZERO
		var running:=false
		if not idle and not view.menu_open:
			d=thumb
			d.x+=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
			d.y+=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
			running=Input.is_key_pressed(KEY_SHIFT) or touch_sprint
			for joy in Input.get_connected_joypads():
				var left:=Vector2(Input.get_joy_axis(joy,JOY_AXIS_LEFT_X),Input.get_joy_axis(joy,JOY_AXIS_LEFT_Y))
				var right:=Vector2(Input.get_joy_axis(joy,JOY_AXIS_RIGHT_X),Input.get_joy_axis(joy,JOY_AXIS_RIGHT_Y))
				if left.length()>.18:d+=left
				if right.length()>.18:eye.orbit(right*delta*2.14)
				running=running or Input.is_joy_button_pressed(joy,JOY_BUTTON_LEFT_SHOULDER)
		walker.step(eye.planar(d),running,delta)
		world.actor_pose(me,walker.position,walker.heading)
		eye.frame(walker.position,delta)
		pose_elapsed+=delta
		if link.registered and pose_elapsed>.072:
			pose_elapsed=0.
			link.publish_pose(walker.position,walker.heading)
	hud_elapsed+=delta
	if hud_elapsed>.132:
		hud_elapsed=0.
		_redraw_hud()

func _exit_tree() -> void:
	booted=false
