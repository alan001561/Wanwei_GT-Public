extends SceneTree

## 从石埠一气走完八园。默认用摇杆事件走路，--quick 只在查阻挡时改为同一胶囊的小步扫掠。
const Guest := preload("res://demo/44_guest.gd")
const Entry := preload("res://demo/44_guest.tscn")
var guest: Guest
var district
var paths: Dictionary
var problems: Array[String] = []
var steps := 0
var meters := 0.0
var checks := 0
var seen_views := {}
var readings := {}
var seats := {}
var doors := 0
var closeups:=0
var pad := true
var slot := "user://44_gardens_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
var t0 := Time.get_ticks_msec()
var frame_limit := 240000
var _finished := false
var _exit_with_feast:=false

func _initialize() -> void:
	pad = "--quick" not in OS.get_cmdline_user_args()
	call_deferred("_go")

func _process(_dt:float) -> bool:
	if not _finished and Time.get_ticks_msec()-t0>frame_limit:
		printerr("44 八园超时，未通过")
		quit(3)
	return false

func check(ok:bool, msg:String) -> bool:
	checks+=1
	if not ok:
		problems.append(msg)
		printerr("44 八园失败 ",msg," 当前位置 ",guest.walker.position," 当前交互 ",district.nearby(guest.island_position()).get("id","-")," 提示 ",guest.last_notice)
	return ok

func button(key:int,down:bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key as Key
	event.physical_keycode = key as Key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(key:int) -> void:
	button(key,true)
	button(key,false)

func stick(v:Vector2) -> void:
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = v.x if axis==JOY_AXIS_LEFT_X else v.y
		Input.parse_input_event(e)
	Input.flush_buffered_events()

func pad_button(k:int) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=k as JoyButton
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func touch(p:Vector2) -> void:
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=down
		event.index=0
		event.position=p
		Input.parse_input_event(event.xformed_by(root.get_final_transform()))
		Input.flush_buffered_events()

func inspect_dish(index:int) -> bool:
	var before:Dictionary=district.snapshot()
	var p:=guest.walker.position
	if not check(not guest._held_cake.visible,"无外部挂点时出现悬空糕碟"):return false
	if index==2:
		touch(guest._touch_page.size-Vector2(348,51))
	elif index%2:pad_button(JOY_BUTTON_RIGHT_STICK)
	else:tap(KEY_V)
	await process_frame
	await physics_frame
	if not check(guest._mode=="dish" and is_instance_valid(guest._dish_view),"未能端详第 "+str(index)+" 味"):return false
	var dish:=guest._dish_view
	if not check(dish.plate.mesh==guest._held_cake.mesh and dish.plate.get_child(0).name=="44_taste_"+str(index),"看糕配料或网格不符"):return false
	if not check(dish.window44.find_world_3d()!=guest.get_world_3d() and dish.window44.get_camera_3d()==dish.lens44 and guest.get_viewport().get_camera_3d()==guest.lens,"看糕镜头隔离"):return false
	if not check(dish.plate.get_parent()==dish.tray and absf(dish.plate.position.y-.022)<.0001 and dish.window44.size.x>320,"漆盘承托或视口大小"):return false
	var at:=dish.lens44.position
	button(KEY_RIGHT,true)
	for j in 5:await physics_frame
	button(KEY_RIGHT,false)
	if index==2:touch(Vector2(650,304))
	else:tap(KEY_Q)
	if not check(dish.close_up and dish.lens44.position.distance_to(at)>.116 and dish.angle>.04,"端详转动与远近"):return false
	if index==2:touch(Vector2(guest._touch_page.size.x-61,39))
	elif index%2:pad_button(JOY_BUTTON_B)
	else:tap(KEY_V)
	await process_frame
	await process_frame
	if not check(guest._mode=="walk" and not is_instance_valid(dish) and district.snapshot()==before and p==guest.walker.position,"收起后视口残留或进度改变"):return false
	closeups+=1
	return true

static func xyz(p:Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func here(i:int,x:float,z:float) -> Vector3:
	var c:Dictionary = district.library.terrain.courts[i]
	return xyz(c.p)+Basis(Vector3.UP,c.yaw)*Vector3(x,0,z)

func walk(to:Vector3) -> bool:
	var stalls:=0
	for _n in 1024:
		var p:=guest.walker.position
		var difference:=to-p
		difference.y=0
		var distance:=difference.length()
		if distance<(0.066 if pad else 0.009):
			if pad:
				stick(Vector2.ZERO)
				for j in 6:await physics_frame
				meters+=p.distance_to(guest.walker.position)
			return check(guest.walker.position.distance_to(to)<0.135,"高度或门槛落点偏差 "+str(to))
		if pad:
			var dir:=Vector2(difference.x,difference.z).normalized()
			# 摇杆小分量进入死区后，最后几步沿尚未消除的坐标轴靠拢。
			var v:=dir*clampf(distance*1.43,.31,1.)
			stick(v)
			await physics_frame
		else:
			guest.advance(difference.limit_length(.157))
			if steps%99==0:await physics_frame
		steps+=1
		var length:=guest.walker.position.distance_to(p)
		meters+=length
		stalls=stalls+1 if length<.0002 else 0
		if stalls>11:break
	stick(Vector2.ZERO)
	var next:=guest.walker.position+(to-guest.walker.position).limit_length(.131)
	print("诊断 下一步 ",next," 支承 ",district.surface.walkable(next)," 占用 ",district.surface.occupied(next))
	for n in district.surface._walls.get(district.surface._index(next),[]):
		var box:Dictionary=district.surface._boxes[n]
		if district.surface._touch(box,next,.51,1.68):print("邻近碰撞 ",district.library.terrain.boxes[n])
	return check(false,"实走受阻，目标 "+str(to))

func line(points:Array,back:bool=false) -> bool:
	var order:=points.duplicate()
	if back:order.reverse()
	for p in order:
		if not await walk(xyz(p) if typeof(p)==TYPE_ARRAY else p):return false
	return true

func room(i:int,points:Array,back:bool=false) -> bool:
	var route: Array=[]
	for p in points:route.append(here(i,p[0],p[1]))
	return await line(route,back)

func note(i:int) -> bool:
	tap(KEY_F)
	var content: Array = district.library.terrain.stories[i]
	if not check(guest.last_action=="note" and guest.last_notice==content[2] and district._notes[i],"错过叙事 "+str(content[1])):return false
	readings[i]=content[1]
	var before:Dictionary=district.snapshot()
	tap(KEY_F)
	return check(before==district.snapshot(),"重读改变进度 "+str(i))

func view(i:int,side:int,outside:bool) -> bool:
	tap(KEY_Q)
	if not check(guest._mode=="view","借景未触发"):return false
	await physics_frame
	await physics_frame
	var idx:=guest._view_index
	var v:Dictionary=district.vistas[idx]
	var dir:Vector3=(xyz(v.target)-xyz(v.pos)).normalized()
	if not check(int(v.court)==i and int(v.side)==side and v.outside==outside,"借错窗 "+str(v)):return false
	if not check(guest.lens.position.distance_to(xyz(v.pos))<.004 and -guest.lens.basis.z.dot(dir)>.999,"机位朝向不符"):return false
	if not check(absf(guest.lens.position.y-guest.walker.position.y-1.518)<.017,"机位眼高"):return false
	seen_views[idx]=true
	tap(KEY_Q)
	return check(guest._mode=="walk","观景未退出")

func swing(i:int,side:int,open:bool) -> bool:
	var key:="window_"+str(i)+("_l" if side<0 else "_r")
	var idx:=2*i+(0 if side<0 else 1)
	var through:=Guest.START+here(i,side*3.32,4)
	tap(KEY_E)
	if not check(guest.last_action=="window" and district._opened[idx]==open,"开合 "+key+" "+str(open)):return false
	tap(KEY_E)
	if not check(guest.last_action=="wait" and district._opened[idx]==open,"窗扇重复输入 "+key):return false
	for j in 34:await physics_frame
	if not check(not district._swing.has(key) and district.blocked(through)!=open,"窗碰撞未跟随 "+key):return false
	var obj:MeshInstance3D=district.display.live[key]
	if not check(obj.mesh.get_aabb().size.z>.115 and obj.mesh.get_aabb().size.x>2.5,"窗格缺失厚度 "+key):return false
	return true

func window(i:int,side:int) -> bool:
	var x:=side*3.32
	if not await room(i,[[0,5.84],[x,5.81]]):return false
	if not await view(i,side,true):return false
	if not await swing(i,side,true):return false
	if not await walk(here(i,x,2.224)):return false
	tap(KEY_E)
	if not check(guest.last_action=="wait" and "退到" in guest.last_notice,"未拦住扇内危险合窗"):return false
	# 退向门心的内侧安全位置，关窗后看反向，再从室内重新开窗。
	if not await walk(here(i,1.946*side,2.268)):return false
	if not await swing(i,side,false):return false
	if not await walk(here(i,x,2.224)):return false
	if not await view(i,side,false):return false
	if not await walk(here(i,1.946*side,2.268)):return false
	if not await swing(i,side,true):return false
	if not await room(i,[[x,2.224],[x,5.816]]):return false
	if (i%2==0)==(side>0):
		if not await swing(i,side,false):return false
	doors+=1
	return await walk(here(i,0,5.84))

func garden(i:int) -> bool:
	var c:Dictionary=district.library.terrain.courts[i]
	if not await walk(here(i,0,10)):return false
	if not await window(i,-1) or not await window(i,1):return false
	if not await room(i,[[0,4],[0,-.418],[0,-5.71],[0,-9.796],[0,-5.71],[0,-.418],[3.298,-.419]]):return false
	if i==4:pad_button(JOY_BUTTON_A)
	elif i==6:touch(guest._touch_page.size-Vector2(56,55))
	else:tap(KEY_E)
	if not check(guest.last_action=="cook" and district._held==i and district._basket.size()==i,"调糕 "+str(i)):return false
	if not check(district.display.live.has("souvenir_"+str(i)) and not district.display.live.has("taste_"+str(i)) and is_instance_valid(guest._held_cake),"成品、庭灯或食材状态有误"):return false
	var prior:Dictionary=district.snapshot()
	tap(KEY_E)
	if not check(guest.last_action=="wait" and prior==district.snapshot(),"重复制糕"):return false
	if i==6:tap(KEY_L)
	if not await inspect_dish(i):return false
	if i==6:tap(KEY_L)
	var to_meal:=[[0,-.418],[0,5.479],[-5.036,5.184],[-7.445,4.812],[-7.31,.305],[-7.31,-1.863]]
	if not await room(i,to_meal):return false
	if not await note(5+i):return false
	tap(KEY_E)
	if not check(guest._mode=="seat" and guest._plate_table==i,"园席未响应"):return false
	tap(KEY_Q)
	tap(KEY_E)
	if not check(guest.last_action=="place" and district._plates.size()==1 and district._plates[0].table==i and district._plates[0].flavor==i,"园席未接到糕碟"):return false
	seats[i]=true
	tap(KEY_C)
	if not check(district._held==i and district._plates.is_empty() and district.flavors().size()==i+1,"园席收碟丢失口味"):return false
	if not await room(i,to_meal.slice(1),true):return false
	if not await walk(here(i,0,10)):return false
	print("八庭 ",i+1," ",c.name,"  正后门与左右窗双向  ",c.flavor,"糕与园席  ",readings[5+i],"  随行 ",district.flavors().size())
	return true

func travel() -> bool:
	if not await line([[-1.82,0,-2.96]]):return false
	tap(KEY_E)
	if not check(guest.last_action=="take","未采莲"):return false
	if not await line([[-3.22,0,-2.289],[-5.055,0,-2.572]]) or not note(0):return false
	if not await line([[-3.22,0,-2.289],[0,0,0],[0,0,7.62]]) or not note(2):return false
	if not await line([[0,0,0],[7.916,0,0],[7.916,0,2.992]]) or not note(1):return false
	if not await line([[7.916,0,0],[0,0,0]]) or not await line(paths.upper):return false
	if not await line([[0,0,-45.5]]) or not note(4):return false
	for i in 8:
		if not await garden(i):return false
		if i==0:
			if not await room(i,[[0,5.536],[5.033,5.23],[7.71,4.734],[10.5,0]]):return false
		if i==3:
			# 持糕、夜雨、阅读进度均在存退复原范围内。
			tap(KEY_R)
			tap(KEY_T)
			tap(KEY_T)
			tap(KEY_L)
			var stored:Dictionary=district.snapshot()
			var at:=guest.walker.position
			tap(KEY_F5)
			tap(KEY_C)
			tap(KEY_R)
			tap(KEY_F9)
			if not check(stored==district.snapshot() and guest.walker.position.distance_to(at)<.002 and district._basket.size()==3 and district._night==1.0 and district._wet==1.0,"中程持糕重读"):return false
			tap(KEY_L)
			print("夜雨低配中途存读  已读 ",district._notes.count(true),"  随行 ",district.flavors().size(),"  恢复误差 ",guest.walker.position.distance_to(at))
		var name:="ring_"+str(i+1)+str(1+(i+1)%8)
		if not await line(paths[name]):return false
	if not await line([[-11.36,0,-48.6],[-10,0,-45.5],[0,0,-45.5]]):return false
	if not await line(paths.upper,true) or not await walk(Vector3.ZERO):return false
	var branch:Array=paths.east_home.slice(0,6)
	if not await line(branch):return false
	if not await line([[47,0,-23.1],[43,0,-23.1],[31,-.965,-23.1],[15,-2.4,-23.1],[8.327,-2.4,-23.1]]):return false
	if not note(3):return false
	if not await line([[15,-2.4,-23.1],[31,-.965,-23.1],[43,0,-23.1],[47,0,-23.1]]):return false
	if not await line(branch,true):return false
	return await line([[7.916,0,0],[7.916,0,2.975]])

func feast() -> bool:
	if not check(district.flavors().size()==8 and district._basket.size()==7,"归席未收齐"):return false
	for j in 8:
		tap(KEY_E)
		if not check(guest._mode=="seat" and guest._plate_table==8,"归席位置"):return false
		if j==1:
			var before:Dictionary=district.snapshot()
			var old:Transform3D=district._dishes[0].transform
			tap(KEY_F)
			if not check(old!=district._dishes[0].transform and before==district.snapshot(),"排席预览篡改数据"):return false
			tap(KEY_ESCAPE)
			if not check(guest._mode=="walk" and old==district._dishes[0].transform and before==district.snapshot(),"取消排席回滚"):return false
			tap(KEY_E)
		if j>0:tap(KEY_F)
		for k in j:tap(KEY_Q)
		tap(KEY_E)
		if not check(guest.last_action=="place" and district._plates.size()==j+1 and district._plates[j].turn==j and district.flavors().size()==8,"落第 %d 碟"%(j+1)):return false
		if not check(district.validate_state(district.snapshot()).is_empty(),"席面状态非法"):return false
	seats[8]=true
	for j in 8:
		var plate:MeshInstance3D=district._dishes[j]
		if not check(plate.get_child_count()==1 and absf(plate.position.y-.805)<.0001 and plate.get_child(0).name=="44_taste_"+str(district._plates[j].flavor),"糕印或案面接触错误"):return false
	if not check(district._held<0 and district._basket.is_empty() and district.display.live.has("home_lamp") and "一个也没少" in guest.last_notice,"八碟归席提示"):return false
	print("归席  八碟转向、原位撤销、桌面接触及逐碟归位  ",JSON.stringify(district._plates))
	if not await line([[7.916,0,0],[0,0,0],[0,0,8]]):return false
	tap(KEY_E)
	tap(KEY_E)
	var finished:Dictionary=district.snapshot()
	if not check(guest._mode=="walk" and finished.notes.count(true)==13 and finished.windows.count(true)==8,"结束快照"):return false
	var codes:Array=district.display.seen.keys()
	codes.sort()
	print("44_实路造型 ",JSON.stringify(codes))
	guest.queue_free()
	await process_frame
	await process_frame
	await spawn()
	tap(KEY_F9)
	if not check(finished==district.snapshot() and district._dishes.size()==8 and guest.walker.position.distance_to(Vector3(0,0,8))<.136,"归程销毁后重载"):return false
	print("销毁后续游  读物 ",district._notes.count(true),"  开关窗 ",district._opened.count(true),"/",district._opened.count(false),"  留席 ",district._plates.size(),"  夜雨 ",district._night," / ",district._wet)
	return true

func spawn() -> void:
	guest=Entry.instantiate()
	root.add_child(guest)
	guest._save_prefix=slot
	district=guest.court
	paths=district.library.terrain.paths
	await physics_frame
	await physics_frame

func _go() -> void:
	print("44 八园连续实走  ",Engine.get_version_info().string,"  ",DisplayServer.get_name(),"  ","摇杆事件与按键" if pad else "同一胶囊小步与按键")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ticket="):
			var ticket:=a.trim_prefix("--ticket=")
			if ticket.length()!=24 or not ticket.is_valid_hex_number(false):
				quit(2)
				return
			slot="user://44_fullroute_"+ticket
			_exit_with_feast=true
	if FileAccess.file_exists(slot+"_0.json") or FileAccess.file_exists(slot+"_1.json"):
		printerr("44 八园隔离槽已经存在")
		quit(2)
		return
	await spawn()
	if await travel():
		if await feast():check(seen_views.size()==32 and doors==16 and seats.size()==9 and readings.size()==13,"全区计数")
	var success:=problems.is_empty() and doors==16 and seats.size()==9 and seen_views.size()==32 and readings.size()==13 and closeups==8
	print("看糕  口味 ",closeups,"  按键、手柄与触摸事件  看近、转动、收起及食笼状态")
	print("八园  检查 ",checks,"  失败 ",problems.size(),"  窗 ",doors,"  机位 ",seen_views.size(),"  故事 ",readings.size(),"  席案 ",seats.size(),"  含回程米 ",snappedf(meters,.01),"  步 ",steps,"  用时毫秒 ",Time.get_ticks_msec()-t0)
	if success and _exit_with_feast:
		# 首槽和进程内对象都经过同一遍 JSON 解码，统一整数及浮点数字的序列化形式。
		var decoded:Dictionary=JSON.parse_string(JSON.stringify(district.snapshot(),"",true,true))
		var saved_hash:=JSON.stringify(decoded,"",true,true).sha256_text()
		tap(KEY_E)
		tap(KEY_DOWN)
		tap(KEY_E)
		var final_bank:=guest._read_bank(0)
		var read_hash:=JSON.stringify(final_bank.get("state",{}),"",true,true).sha256_text()
		if guest._mode!="return" or guest._menu_choice!=1 or final_bank.get("serial",0)!=3 or read_hash!=saved_hash:
			printerr("44 八园完整存退未完成  菜单 ",guest._mode,"  选择 ",guest._menu_choice,"  轮次 ",final_bank.get("serial",0),"  快照一致 ",read_hash==saved_hash)
			quit(2)
			return
		print("完整归席快照 ",saved_hash)
		print("44_FEAST_EXIT_REQUESTED")
		print("44_COURTS_PASS" if pad else "44_COURTS_QUICK_PASS")
		for j in 20:await process_frame
		printerr("44 游园结束菜单未退出进程")
		quit(2)
		return
	guest.queue_free()
	await process_frame
	await process_frame
	_finished=true
	if success:print("44_COURTS_PASS" if pad else "44_COURTS_QUICK_PASS")
	quit(0 if success else 1)
