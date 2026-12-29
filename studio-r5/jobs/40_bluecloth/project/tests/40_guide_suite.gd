extends "res://tests/40_input_suite.gd"
const Paths40=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
var layout_count:=0
var max_labels:=0
var edge_samples:=0
var contacts:=0

func _navigation() -> void:
	var guide=demo.guide
	var graph:AStar3D=guide.graph
	var ward=demo.district
	var links:=0
	var failed:=0
	var total:=0.
	for key in graph.get_point_ids():
		var a:=graph.get_point_position(key)
		for target in graph.get_point_connections(key):
			if target<=key:continue
			var b:=graph.get_point_position(target)
			links+=1
			var segments:=maxi(1,ceili(a.distance_to(b)/.24))
			total+=a.distance_to(b)
			for j in range(segments+1):
				var q:=a.lerp(b,float(j)/segments)
				var h:float=ward.floor_data.floor_at(q)
				edge_samples+=1
				if not is_finite(h) or absf(h-q.y)>.065 or ward.floor_data.stops(Vector3(q.x,h,q.z)):
					failed+=1
					if failed<7:print("40 阻断导线 ",key,"→",target," 采样 ",q," 地面 ",h)
	_check(failed==0,"导航边障碍 "+str(failed))
	print("40 导线 ",graph.get_point_count()," 节点，",links," 边，按不超过 0.24 米复核 ",edge_samples," 点，阻断 ",failed,"。此项不计入实走。")
	for mode in ["D39_40","D40_45","return","story"]:
		guide.select(mode)
		for test:Vector3 in [Vector3.ZERO,Vector3(-2036.5,-84,480),Vector3(-608,-36,2036.5),Vector3(0,-5.4,-25),Vector3(-36.2,0,-39),Vector3(36.2,0,-5)]:
			guide.update(test,true)
			_check(not guide.route.is_empty() and guide.route[0]==test and guide.route[-1].distance_to(guide.point)<.1,"导航断开 "+mode+" "+str(test))
			if test.y< -5. and test.z==-25.:
				var bank:=false
				for p:Vector3 in guide.route:
					if absf(p.x)>57. and absf(p.z+25.)<.2:bank=true
				_check(bank,"桥下引路错误跨层 "+mode)
	guide.select("story")
	guide.update(Vector3.ZERO,true)

func _crossable(p:Vector3,q:Vector3) -> bool:
	var n:=maxi(1,ceili(p.distance_to(q)/.087))
	for i in range(1,n+1):
		var sample:=p.lerp(q,float(i)/n)
		if demo.district.floor_data.stops(sample):return false
	return true

func _departures() -> void:
	# 路网自身可走仍不足以证明从物件侧面能接上，另查脚点接线与画面上的第一个箭头。
	var guide=demo.guide
	var positions:=PackedVector3Array()
	var life=demo.district.life
	for stop:Dictionary in life.stops:
		if stop.kind=="lamp":
			positions.append(stop.pos-Vector3.RIGHT*float(life.STOPS[stop.index][2])*1.34)
		elif stop.kind=="craft":
			positions.append(stop.pos-Vector3.RIGHT*float(Paths40.ROOMS[stop.index][2])*1.38)
		elif stop.kind=="story" and stop.index<8:
			var r:Array=Paths40.ROOMS[stop.index]
			var x:float=r[0]+r[2]*2.238
			if absf(x-stop.pos.x)>1.913:x=stop.pos.x-r[2]*1.71
			positions.append(Vector3(x,0.,stop.pos.z))
	for p in guide.MEETING:positions.append(p)
	for p:Vector3 in [Vector3(-11.4,0.,-57.82),Vector3(15.6,0.,-46.77),Vector3(-46.5,0.,-15.85),Vector3(46.28,0.,-15.21),Vector3(-1.97,0.,-13.41),Vector3(6.87,0.,-40.69),Vector3(-8.9,0.,-36.13),Vector3(6.89,0.,-8.52),Vector3(12.71,0.,-20.47)]:
		positions.append(p)
	var failed:=0
	var total:=0
	for mode in ["return","D39_40","D40_45","story"]:
		guide.select(mode)
		for p in positions:
			_check(not demo.district.floor_data.stops(p),"离点测试本身无支承 "+str(p))
			guide.update(p,true)
			total+=1
			var gate:bool=not guide.route.is_empty() and guide.route[0]==p and guide.route[-1].distance_to(guide.point)<.1
			if gate and guide.route.size()>1:gate=_crossable(p,guide.route[1])
			var aim:bool=_crossable(p,guide.aim)
			if not gate or not aim:
				if failed<16:print("40 离点受阻 ",mode," ",p," 首段可行 ",gate," 指向 ",guide.aim," 箭头可行 ",aim)
				failed+=1
	_check(failed==0,"巷口接线穿墙、跨案或越层 "+str(failed))
	print("40 交互后离点 ",total," 次，接线或箭头受阻 ",failed)
	guide.select("story")
	guide.update(Vector3.ZERO,true)

func _luma(c:Color) -> float:
	var lin:=c.srgb_to_linear()
	return .2126*lin.r+.7152*lin.g+.0722*lin.b

func _contrast() -> void:
	var ui=demo.hud
	var low:=INF
	for pair in [[ui.SHADOW,ui.CREAM],[ui.SHADOW,ui.JADE],[ui.SHADOW,ui.GOLD],[ui.PAPER,ui.INK],[ui.PAPER,ui.RED],[ui.PAPER,ui.SEA],[Color("233b48"),Color("f7ecd3")]]:
		var a:=_luma(pair[0])
		var b:=_luma(pair[1])
		var ratio:=(maxf(a,b)+.05)/(minf(a,b)+.05)
		_check(ratio>=4.5,"固定色对对比 "+str(pair)+" "+str(ratio))
		low=minf(low,ratio)
	print("40 固定字色/实底或描边 7 对最低明暗比 %.3f，未抽取实绘像素。"%low)

func _map_frame(size:Vector2i,zoom:float,center:Vector2,phone:bool) -> void:
	var ui=demo.hud
	host.root.size=size
	await host.process_frame
	demo.touch_enabled=phone
	ui.ppm=zoom
	ui.chart_center=center
	ui.queue_redraw()
	await host.process_frame
	await host.process_frame
	var boxes:Array[Rect2]=ui.map_labels
	var falls:=0
	for i in boxes.size():
		var box:Rect2=boxes[i]
		if box.position.y<90. or box.end.y>ui.size.y-90.:falls+=1
		for j in range(0,i):
			if box.intersects(boxes[j].grow(3.99)):falls+=1
		for btn:Rect2 in ui.touch_regions.values():
			if btn.intersects(box):falls+=1
	_check(ui.map_open and falls==0,"地图题签重叠 "+str([size,zoom,falls]))
	_check(ui.caption_count==boxes.size() and ui.last_annotated.size()==boxes.size(),"题签计数")
	_check(boxes.size()>0,"地图无落字 "+str([size,zoom]))
	if phone:_check(ui.touch_regions.size()==6,"收图与缩放触区")
	var ratio:float=minf(float(size.x)/ui.size.x,float(size.y)/ui.size.y)
	var nominal:float=ratio*minf(18.,ui.small_type())
	_check(nominal>=13.45,"地图最小标称字过小 "+str([size,nominal]))
	for region:Rect2 in ui.touch_regions.values():
		_check(minf(region.size.x,region.size.y)*ratio>=48.,"小屏图面触区过小")
	if zoom<1.:
		_check(not ui.last_annotated.has("盐罐结") and ui.last_annotated.has("靛雨灯街"),"总图层级")
	elif zoom>9. and center.y> -58.:
		_check(boxes.size()>8,"放大题签层级")
	max_labels=maxi(max_labels,boxes.size())
	layout_count+=1
	print("40 图面逻辑 输入尺寸 ",size," 布局 ",ui.size," 缩尺 ",zoom," 像素/米，题签 ",boxes.size(),"，冲突 ",falls,"，触区 ",ui.touch_regions.size(),"，最小标称字号折算 %.2f px"%nominal)

func _overview(size:Vector2i) -> void:
	var ui=demo.hud
	if size.x==1440:_tap(KEY_TAB)
	elif size.x==854:
		var tap:Vector2=ui.touch_regions.overview.get_center()
		_touch(16,tap,true)
		_touch(16,tap,false)
	else:
		_pad(JOY_BUTTON_BACK,true)
		_pad(JOY_BUTTON_BACK,false)
	for j in 3:await host.process_frame
	var safe:=Rect2(36.,106.,ui.size.x-(168. if demo.touch_enabled else 72.),ui.size.y-212.)
	var lost:=0
	var pts:=0
	for path:Dictionary in demo.district.floor_data.trails:
		for p:Vector3 in path.p:
			pts+=1
			if not safe.has_point(ui._project(p)):lost+=1
	for key:String in Paths40.GATES:
		var g:Array=Paths40.GATES[key]
		_check(ui.last_annotated.has(g[3]) and safe.has_point(ui._project(g[0])),"全图缺口 "+key+" "+str(ui.last_annotated))
	_check(ui.last_annotated.has("靛雨灯街") and lost==0,"总图行程越出可见区")
	for name in ui.touch_regions:
		for other in ui.touch_regions:
			if name!=other:_check(not ui.touch_regions[name].intersects(ui.touch_regions[other]),"图面触键重叠")
	print("40 自动适配全图 ",size," 缩尺 %.4f，主支路样点 %d，越界 %d，含西南两口"%[ui.ppm,pts,lost])

func _touch_menu() -> void:
	var ui=demo.hud
	demo.touch_enabled=true
	for size:Vector2i in [Vector2i(854,480),Vector2i(720,1280)]:
		host.root.size=size
		for j in 3:await host.process_frame
		ui.queue_redraw()
		await host.process_frame
		await host.process_frame
		_check(ui.touch_regions.has("menu"),"无触屏行囊")
		if not ui.touch_regions.has("menu"):return
		var at:Vector2=ui.touch_regions.menu.get_center()
		_touch(11,at,true)
		_touch(11,at,false)
		await host.process_frame
		_check(ui.menu.visible and ui.menu_buttons.size()==6,"小屏打开行囊失败")
		if not ui.menu.visible:return
		for j in 4:
			_pad(JOY_BUTTON_DPAD_DOWN,true)
			_pad(JOY_BUTTON_DPAD_DOWN,false)
			await host.process_frame
			_check(ui.menu_buttons[j+1].has_focus(),"小屏行囊第 "+str(j+2)+" 项未获焦点")
		var focused:Control=host.root.gui_get_focus_owner()
		print("40 小屏行囊手柄焦点 ",(focused.text if focused is Button else "无"))
		_pad(JOY_BUTTON_A,true)
		_pad(JOY_BUTTON_A,false)
		for j in 5:await host.process_frame
		_check(ui.menu_mode=="settings" and ui.menu_buttons.size()==7,"偏好菜单焦点与手柄确认")
		if ui.menu_mode!="settings":
			print("40 小屏菜单返回 ",ui.menu_mode)
			if ui.menu.visible:_tap(KEY_ESCAPE)
			return
		var panel:Rect2=ui.menu.get_global_rect()
		_check(Rect2(Vector2.ZERO,ui.size).encloses(panel),"小屏偏好面板越界 "+str(panel))
		var ratio:float=minf(float(size.x)/ui.size.x,float(size.y)/ui.size.y)
		var min_target:=INF
		for b:Button in ui.menu_buttons:
			min_target=minf(min_target,b.size.y*ratio)
			_check(panel.encloses(b.get_global_rect()),"按钮越出行囊 "+b.text)
		_check(min_target>46.,"偏好菜单按钮太小")
		print("40 触屏开行囊与手柄选偏好 ",size,"，面板 ",panel,"，键高折算 %.2f px"%min_target)
		_pad(JOY_BUTTON_B,true)
		_pad(JOY_BUTTON_B,false)
		await host.process_frame
		_check(not ui.menu.visible,"小屏返回后未收起")

func _screen() -> void:
	var ui=demo.hud
	_tap(KEY_M)
	var start:float=ui.ppm
	var pointer:=Vector2(441.2,312.6)
	var survey:Vector2=ui.chart_center+(pointer-ui.size*.5)/start
	ui.zoom(1.32,pointer)
	_check(survey.distance_to(ui.chart_center+(pointer-ui.size*.5)/ui.ppm)<.001,"缩放时锚点漂移")
	for s:Vector2i in [Vector2i(1440,900),Vector2i(854,480),Vector2i(720,1280)]:
		for params in [[.215,Vector2(-774,713)],[7.6,Vector2(0,-26.5)],[14.,Vector2(0,-26.5)],[3.2,Vector2(-3,-91)]]:
			await _map_frame(s,params[0],params[1],s.x<1000)
		await _overview(s)
	if ui.touch_regions.has("chart"):
		var p:Vector2=ui.touch_regions.chart.get_center()
		_touch(5,p,true)
		_touch(5,p,false)
		_check(not ui.map_open and demo.view_finger<0,"屏幕触区收图")
	if ui.map_open:_tap(KEY_M)
	await _touch_menu()
	demo.touch_enabled=false
	host.root.size=Vector2i(1440,900)
	await host.process_frame
	await host.process_frame
	_pad(JOY_BUTTON_START,true)
	_pad(JOY_BUTTON_START,false)
	await host.process_frame
	_check(ui.menu.visible and ui.menu_buttons.size()>1 and ui.menu_buttons[0].has_focus(),"手柄开行囊焦点")
	_pad(JOY_BUTTON_DPAD_DOWN,true)
	_pad(JOY_BUTTON_DPAD_DOWN,false)
	await host.process_frame
	_check(ui.menu_buttons.size()>1 and ui.menu_buttons[1].has_focus(),"手柄焦点下移")
	_pad(JOY_BUTTON_B,true)
	_pad(JOY_BUTTON_B,false)
	_check(not ui.menu.visible,"手柄退回")
	_tap(KEY_L)
	_check(demo.district.low_detail and not demo.beam.shadow_enabled,"L 轻量档")
	_tap(KEY_L)
	_check(not demo.district.low_detail and demo.beam.shadow_enabled,"L 完整档")
	_tap(KEY_T)
	_check(not demo.district.life.state.raining,"T 雨歇")
	_tap(KEY_T)
	_check(demo.district.life.state.raining,"T 再落雨")
	for phase:float in [.16,.49,.86]:
		_tap(KEY_N)
		_check(is_equal_approx(demo.district.life.state.night,phase),"N 三时段")
	_tap(KEY_H)
	_keyboard(KEY_W,true)
	_advance(6)
	_check(demo.walker.position.is_zero_approx(),"说明页误行走")
	_keyboard(KEY_W,false)
	_tap(KEY_H)
	_check(ui.show_help and not ui.menu.visible and not ui.map_open,"回到街道")

func _camera() -> void:
	var walker=demo.walker
	var ward=demo.district
	_check(absf(walker.eye.position.y-1.532)<.002,"近看目高")
	walker.set_view(2)
	var max_arm:=0.
	var min_arm:=INF
	for pose in [[Vector3(4.45,0.,-2.25),PI*.5],[Vector3(-4.6,0.,-2.3),-PI*.5],[Vector3(8.22,0.,-36.),.08],[Vector3(0,-5.4,-25),.0],[Vector3(.0,0.,.0),PI]]:
		var p:Vector3=pose[0]
		_check(walker.reset_at(p,pose[1],.0),"镜头样本落位 "+str(p))
		for q in [pose[1],pose[1]+PI,pose[1]]:
			walker.yaw=q
			walker.pose_camera()
			for j in 3:await host.physics_frame
			var length:float=walker.spring.get_hit_length()
			var point:Vector3=walker.camera.get_camera_transform().origin
			var eye:Vector3=walker.eye.global_position
			var ray:=PhysicsRayQueryParameters3D.create(eye,point,3)
			var hit:Dictionary=ward.get_world_3d().direct_space_state.intersect_ray(ray)
			_check(hit.is_empty(),"机臂穿墙 "+str([p,q,length]))
			if length<5.4:contacts+=1
			max_arm=maxf(max_arm,length)
			min_arm=minf(min_arm,length)
	_check(contacts>1 and max_arm>5.4 and min_arm<1.6,"避墙臂无收展")
	print("40 机臂 5 处各快速反向两次，几何碰撞缩回 ",contacts," 次，长度 %.3f 至 %.3f 米"%[min_arm,max_arm])
	var pitches:=0
	for r in Paths40.ROOMS:
		var p:=Vector3(r[0]+r[2]*1.31,0.,r[1])
		_check(walker.reset_at(p,.0,-1.16),"屋檐试位 "+r[4])
		for j in 3:await host.physics_frame
		var eye:Vector3=walker.eye.global_position
		var query:=PhysicsRayQueryParameters3D.create(eye,eye+Vector3.UP*8.,2)
		query.hit_back_faces=true
		var roof:Dictionary=ward.get_world_3d().direct_space_state.intersect_ray(query)
		var length:float=walker.spring.get_hit_length()
		var valid:bool=not roof.is_empty() and roof.collider.name.ends_with("檐面") and roof.position.y>eye.y+2.4 and length<5.46
		if valid:pitches+=1
		_check(valid,"低头时机臂越屋 "+str([r[4],length]))
	print("40 入户按最大俯角仰查瓦面 ",pitches,"/8")
	walker.set_view(0)
	walker.reset_at(Vector3.ZERO,0.,-.096)

func run(tree:SceneTree) -> bool:
	host=tree
	host.root.size=Vector2i(1440,900)
	await _setup()
	_navigation()
	_departures()
	_contrast()
	await _screen()
	await _camera()
	_check(layout_count==12 and max_labels>8 and edge_samples>40000,"分项步骤不完整")
	print("40 导览布局 ",layout_count," 次，最多题签 ",max_labels,"，缺陷 ",errors)
	demo.queue_free()
	await host.process_frame
	await host.process_frame
	return errors.is_empty()
