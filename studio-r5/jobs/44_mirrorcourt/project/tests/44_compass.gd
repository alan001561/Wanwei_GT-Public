extends SceneTree

## 通过窗口输入队列测试园图、焦点切换、触控、手柄和键鼠。只核对布局与命令，不把画布回调计作实绘。
const Entry:=preload("res://demo/44_guest.tscn")
const Demo:=preload("res://demo/44_guest.gd")
var demo:Demo
var checks:=0
var errors:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,msg:String) -> void:
	checks+=1
	if ok:return
	errors+=1
	if errors<20:printerr("44 导览失败 ",msg)

func send(event:InputEvent) -> void:
	# parse_input_event 使用窗口像素，测试坐标来自逻辑画布。匹配窗口到视口的真实逆变换。
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		event=event.xformed_by(root.get_final_transform())
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(k:int,mode:int=0) -> void:
	for down in [true,false]:
		if (down and mode<0) or (not down and mode>0):continue
		var e:=InputEventKey.new()
		e.keycode=k as Key
		e.pressed=down
		send(e)

func joy(k:int) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=k as JoyButton
		e.pressed=down
		send(e)

func touch(i:int,p:Vector2,down:bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=i
	e.pressed=down
	e.position=p
	send(e)

func tap(p:Vector2) -> void:
	touch(0,p,true)
	touch(0,p,false)

func drag(i:int,p:Vector2,delta:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=i
	e.position=p
	e.relative=delta
	send(e)

func mouse(p:Vector2,down:bool,button:MouseButton) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=p
	e.pressed=down
	send(e)

func labels() -> void:
	var c:=demo.chart
	for j in c.labels.size():
		var rect:Rect2=c.labels[j].rect
		check(c.board.encloses(rect) and not rect.grow(5).has_point(c.pos(c.ground(c.marker))),"标名压边或遮住当前位置 "+c.labels[j].text)
		for i in j:check(not rect.intersects(c.labels[i].rect),"标名相交")

func contrast() -> void:
	var c:=demo.chart
	var least:=100.0
	var cases:=[
		["题签",Demo.INK,Color.BLACK.blend(Color("fff3dbee"))],
		["操作提示",Demo.IVORY,Color.WHITE.blend(Color("112f32ee"))],
		["描边正文",Demo.IVORY,demo._feedback.get_theme_color("font_outline_color")],
		["菜单",Demo.INK,Color.BLACK.blend(Color("fff3dbfb"))],
		["触摸键",Demo.INK,Color.BLACK.blend(Color("fff3dbf5"))],
		["图签",c.PAPER,c.INK],["目的地",c.RUST,c.PAPER],["北标",c.GOLD,c.INK],["进度",c.LEAF,c.INK]]
	for pair in cases:
		var l:float=pair[1].srgb_to_linear().get_luminance()
		var r:float=pair[2].srgb_to_linear().get_luminance()
		var ratio:float=(maxf(l,r)+.05)/(minf(l,r)+.05)
		least=minf(ratio,least)
		check(ratio>=4.5,"色票对比不足 "+pair[0]+" "+str(ratio))
	print("界面色票  组合 ",cases.size(),"  名义最小对比 %.2f 比 1  屏幕实际像素待验"%least)

func board() -> void:
	var c:=demo.chart
	var g:=c.guide
	print("视口 ",root.size," 画布 ",root.get_visible_rect()," 视口到窗口 ",root.get_final_transform()," 屏幕变换 ",root.get_screen_transform())
	check(g.visited.size()==g.points.size(),"节点断开 "+str(g.points.size()-g.visited.size()))
	check(g.stations.size()==13 and c.roads.size()==30 and c.plots.size()>200,"缺导线或地坪")
	var outside:=0
	for k in g.points.size():
		if not is_finite(g.cost[k]):
			print("不可达导点 ",g.points[k])
			continue
		if demo.court.blocked(Demo.START+g.points[k]):outside+=1
	check(outside==0,"导览拐点受阻 "+str(outside))
	var samples:=0
	var broken:=0
	for edge in g.edges:
		var a:=g.points[edge.x]
		var b:=g.points[edge.y]
		var count:=ceili(a.distance_to(b)/.295)
		for j in range(1,count+1):
			var p:=a.lerp(b,float(j)/count)
			samples+=1
			var y:float=demo.court.surface.walkable(p)
			if not is_finite(y) or absf(y-p.y)>.135:
				if broken<10:print("受阻线段 ",a," 至 ",b,"  ",p," 支承 ",y)
				broken+=1
				break
	check(broken==0,"导览线段穿物或缺支承")
	print("导线中段  采样 ",samples,"  步长上限 0.295 米  受阻线段 ",broken)
	print("路图  共点 ",g.points.size(),"  路段 ",g.edges.size(),"  连通 ",g.visited.size(),"  园内三角 ",c.plots.size(),"  轮廓 ",c.shapes.size(),"  受阻导点 ",outside)
	for a in g.stations.size():
		g.select(a)
		check(g.visited.size()==g.points.size(),"目的地断路 "+str(a))
		for b in g.stations.size():
			var start:Vector3=g.points[g.stations[b].id]
			var path:=g.trace(start,true)
			var end:Vector3=g.points[g.stations[a].id]
			check(is_finite(g.distance) and path[-1].distance_to(end)<.05,"导览终点 %d → %d"%[b,a])
			var walked:=0.0
			for k in range(1,path.size()):walked+=path[k-1].distance_to(path[k])
			check(absf(walked-g.distance)<.22,"导览里程 "+str(walked-g.distance))
	g.select(0)
	var offroad:=0
	var blocked_links:=0
	for court in demo.court.library.terrain.courts:
		for local in [Vector3(-3.19,0,-3.03),Vector3(-1.24,0,-2.96),Vector3(-7.306,0,-1.79),
				Vector3(3.186,0,-.47),Vector3(-3.319,0,2.218),Vector3(3.319,0,2.218),Vector3(-3.319,0,5.817),Vector3(3.319,0,5.817)]:
			var start:Vector3=g.vec(court.p)+Basis(Vector3.UP,court.yaw)*local
			var link:=g.trace(start,true)
			offroad+=1
			if link.size()<2 or not is_finite(g.distance) or not g.reachable(start,link[1]):blocked_links+=1
			check(link.size()>1 and is_finite(g.distance) and g.reachable(start,link[1]),"园内接路隔墙 "+str(start))
	print("八园窗内外、屏风后与席旁  接路 ",offroad,"  受阻 ",blocked_links)
	for height in [2.4,-2.4]:
		var route:=g.trace(Vector3(1.3,height,-23.1),true)
		check(route.size()>=3 and absf(route[1].y-height)<.05,"桥层误连 "+str(route.slice(0,3)))
		print("桥层 ",height," → 归程钟  沿路 ",snappedf(g.distance,.1)," 米  前三点 ",route.slice(0,3))
	key(KEY_W,1)
	key(KEY_TAB)
	await physics_frame
	await process_frame
	check(demo._mode=="map" and c.visible and demo._keys.get(KEY_W,false)==false,"切图残留键位")
	check(c.labels.size()>=8,"中央八庭标名不足 "+str(c.labels.size()))
	labels()
	var base:=c.zoom
	var cursor:=c.board.get_center()+Vector2(125,-115)
	var before:=c.inverse(cursor)
	mouse(cursor,true,MOUSE_BUTTON_WHEEL_UP)
	print("滚轮前后 ",base," / ",c.zoom," 锚点 ",cursor," 位移 ",c.inverse(cursor)-before)
	check(c.zoom>base and c.inverse(cursor).distance_to(before)<.002,"鼠标滚轮未按锚点放大")
	mouse(cursor,true,MOUSE_BUTTON_LEFT)
	var m:=InputEventMouseMotion.new()
	m.relative=Vector2(91,48)
	m.position=cursor+m.relative
	send(m)
	mouse(cursor+m.relative,false,MOUSE_BUTTON_LEFT)
	check(c.inverse(cursor+m.relative).distance_to(before)<.01,"鼠标拖动")
	key(KEY_R)
	await process_frame
	var gate_names:=[]
	for label in c.labels:
		if label.text in ["西渡","东渡","北渡"]:gate_names.append(label.text)
	check(gate_names.size()==3,"全图区口缺失 "+str(gate_names))
	labels()
	key(KEY_C)
	for j in 4:key(KEY_E)
	await process_frame
	check(c.zoom>15 and c.inverse(c.pos(Vector2(19.34,-2.889))).distance_to(Vector2(19.34,-2.889))<.001,"高倍定位")
	labels()
	print("地图  控件 ",c.size,"  导览目标 ",g.stations.size(),"  全图 ",gate_names,"  近景倍率 ",snappedf(c.zoom,.01),"  近景标注 ",c.labels.size(),"  回调次数 ",c.drawn)
	key(KEY_TAB)
	joy(JOY_BUTTON_BACK)
	joy(JOY_BUTTON_Y)
	check(c.guide.goal==1 and c.visible,"手柄选择目标")
	joy(JOY_BUTTON_B)
	check(demo._mode=="walk" and not c.visible,"手柄退图")
	joy(JOY_BUTTON_START)
	joy(JOY_BUTTON_DPAD_DOWN)
	check(demo._help_choice==4,"手柄菜单未按行切换")
	joy(JOY_BUTTON_DPAD_UP)
	joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_DPAD_RIGHT)
	check(demo._mode=="help" and demo._help_choice==2,"手柄菜单焦点")
	joy(JOY_BUTTON_A)
	check(demo._mode=="walk" and FileAccess.file_exists(demo._record_path(0)),"手柄保存")

func multitouch() -> void:
	var yaw0:=demo._yaw
	var start:=demo.walker.position
	touch(0,Vector2(180,530),true)
	touch(1,Vector2(987,512),true)
	drag(0,Vector2(180,457),Vector2(0,-73))
	drag(1,Vector2(1035,512),Vector2(48,0))
	print("按下映射 ",demo._fingers," 行走向量 ",demo._touch_move," 视角差 ",yaw0-demo._yaw)
	for j in 9:await physics_frame
	check(demo._touch_move.y<-.8 and demo.walker.position.distance_to(start)>.09 and absf(yaw0-demo._yaw)>.1,"两指移动和转向")
	touch(1,Vector2(1035,512),false)
	check(demo._touch_move.y<-.8,"抬起第二指取消了第一指")
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(demo._fingers.is_empty() and demo._touch_move==Vector2.ZERO and demo._motion==Vector3.ZERO and demo._left_finger==-1,"失焦残留")
	touch(0,Vector2(180,457),false)
	var size44:=demo._touch_page.size
	tap(Vector2(size44.x-182,44))
	check(demo._mode=="map","触屏开图")
	var old:=demo.chart.zoom
	tap(Vector2(size44.x*.25,size44.y-38))
	check(demo.chart.zoom>old,"触屏放大")
	var origin:=demo.chart.center
	touch(3,Vector2(424,310),true)
	drag(3,Vector2(383,295),Vector2(-41,-15))
	touch(3,Vector2(383,295),false)
	check(demo.chart.center.distance_to(origin)>1,"触屏移图")
	tap(Vector2(size44.x*.919,size44.y-38))
	check(demo._mode=="walk" and demo._fingers.is_empty(),"触屏退图")
	print("输入  键鼠缩放拖动、手柄选路与保存、两指行走转向、失焦和切图  触屏事件模拟")

func shapes() -> void:
	var old:=root.size
	for dimensions in [Vector2i(1280,720),Vector2i(960,432),Vector2i(800,600)]:
		root.size=dimensions
		await process_frame
		await process_frame
		var canvas:=demo._touch_page.size
		var space:=Rect2(Vector2.ZERO,canvas)
		check(absf(canvas.aspect()-Vector2(dimensions).aspect())<.01,"逻辑画布纵横比错误 "+str(canvas))
		key(KEY_TAB)
		await process_frame
		var c:=demo.chart
		var n:=c.labels.size()
		await process_frame
		check(c.tiles_shown>3000 and c.terrain_batches==1,"地景三角未形成单次提交")
		check(n>=8,"园图标名过少 "+str(canvas))
		labels()
		for i in c.guide.stations.size():
			c.change_stop(i-c.guide.goal)
			check(c.labels.any(func(d):return d.accent),"当前目的地缺焦点 "+str(i))
			labels()
		c.change_stop(-c.guide.goal)
		for scale44 in [1.31,2.94,4.65,8.29,17.55,26.0]:
			c.scale_around(scale44/c.zoom)
			c.pan(Vector2(3.31,-7.024))
			await process_frame
			labels()
			check(c.terrain_batches==1 and c.tiles_shown>0,"缩放时地景未提交")
		key(KEY_R)
		labels()
		check(c.labels.filter(func(d):return d.text in ["西渡","东渡","北渡"]).size()==3,"小屏全图区口缺失")
		key(KEY_TAB)
		key(KEY_H)
		await process_frame
		check(space.encloses(demo._panel.get_rect()),"帮助面板越界")
		key(KEY_H)
		demo._last_input="触摸"
		demo._update_hud()
		await process_frame
		for node in [demo._touch_bar,demo._prompt,demo._tools,demo._title,demo._touch_head]:
			check(space.encloses(node.get_rect()),"界面越界 "+str(node.get_rect()))
		check(not demo._prompt.get_rect().intersects(demo._touch_bar.get_rect()),"触屏提示和操作重叠")
		check(not demo._title.get_rect().intersects(demo._tools.get_rect()) and not demo._touch_head.get_rect().intersects(demo._tools.get_rect()),"题签和操作重叠")
		print("模拟窗口 ",dimensions,"  逻辑画布 ",canvas,"  园图初始标名 ",n,"  触摸提示区 ",demo._prompt.get_rect())
	root.size=old

func _run() -> void:
	demo=Entry.instantiate()
	root.add_child(demo)
	demo._save_prefix="user://44_compass_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	await physics_frame
	await physics_frame
	contrast()
	await board()
	await multitouch()
	await shapes()
	demo.queue_free()
	await process_frame
	await process_frame
	print("导览  检查 ",checks,"  失败 ",errors)
	if errors==0:print("44_COMPASS_PASS")
	quit(0 if errors==0 else 1)
