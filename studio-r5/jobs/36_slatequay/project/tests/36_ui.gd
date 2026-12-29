extends SceneTree

## 在无窗口画布提交控件命令并实测可用尺寸、命中框、标注避让、调色板和输入。
## 只核验布局与事件。不能据此判读像素、手机物理字号或实际观感。
const DEMO:=preload("res://demo/36_guest.tscn")
var guest
var failures:=0
var hit_count:=0
var map_count:=0
var short_edge:=INF

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,text:String) -> void:
	if not ok:
		print("布局失配 ",text)
		failures+=1

func draw() -> void:
	guest.hud.queue_redraw()
	await process_frame
	await process_frame

func post(e:InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		post(event)

func point(key:String,touch:bool) -> void:
	if not guest.touchzones.has(key):
		check(false,"缺点击框 "+key)
		return
	var q: Vector2=root.get_screen_transform()*guest.touchzones[key].get_center()
	for down in [true,false]:
		if touch:
			var finger:=InputEventScreenTouch.new()
			finger.position=q
			finger.index=3
			finger.pressed=down
			post(finger)
		else:
			var click:=InputEventMouseButton.new()
			click.position=q
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=down
			post(click)
	hit_count+=1

func validate_layout() -> void:
	var outer:=Rect2(Vector2.ZERO,guest.hud.size)
	var keys: Array=guest.touchzones.keys()
	for i in range(keys.size()):
		var a: Rect2=guest.touchzones[keys[i]]
		check(outer.encloses(a),"越界 "+keys[i]+" "+str(a))
		check(a.size.y>=40.,"过矮 "+keys[i])
		var actual:=root.get_screen_transform().basis_xform(a.size)
		short_edge=minf(short_edge,minf(actual.x,actual.y))
		check(minf(actual.x,actual.y)>=34.,"缩放后热区过小 "+keys[i]+" "+str(actual))
		for j in range(i):
			check(not a.intersects(guest.touchzones[keys[j]]),"点击区重叠 "+keys[i]+"/"+keys[j])
	var tags: Array=guest.hud.label_positions
	for i in range(tags.size()):
		var r: Rect2=tags[i]
		for j in range(i):
			check(not r.grow(3.99).intersects(tags[j]),"标注挤压")
		for k in keys:check(not r.intersects(guest.touchzones[k]),"标注压住 "+k)
		if guest.hud.card_rect.has_area():check(not r.intersects(guest.hud.card_rect),"手记遮标")
		map_count+=1

func contrast(a:Color,b:Color) -> float:
	var u:=a.srgb_to_linear().get_luminance()
	var v:=b.srgb_to_linear().get_luminance()
	return (maxf(u,v)+.05)/(minf(u,v)+.05)

func palette() -> void:
	var paper=guest.hud
	var combos: Array=[
		[paper._ink(),paper._paper(),"正文"],[paper.SOOT,paper._paper(),"提示"],
		[paper.BLEACH,paper._teal(),"聚焦"],[paper.BLEACH,paper._rust(),"键帽"],
		[paper._rust(),paper._paper(),"朱字"]]
	var bound:=7. if guest.contrast else 4.5
	for item in combos:
		var ratio:=contrast(item[0],item[1])
		print("高对比 " if guest.contrast else "普通 ",item[2]," %.3f∶1"%ratio)
		check(ratio>=bound,"色对比 "+item[2])

func viewport_case(dim:Vector2i) -> void:
	# 实例运行于无窗口显示服务，仅改变当前测试树的尺寸。
	root.size=dim
	guest.change_mode("play")
	guest._update_status(1)
	await draw()
	print("请求视口 ",dim,"，画布 ",guest.hud.size,"，热区 ",guest.touchzones.keys())
	if guest.touchzones.is_empty():
		check(false,"画布未提交")
		return
	validate_layout()
	point("menu",false)
	await draw()
	check(guest.mode=="menu","鼠标进入行囊")
	check(guest.touchzones.has("dismiss") and guest.touchzones.has("continue"),"合与继续分区")
	if guest.compact:
		tap(KEY_RIGHT)
		check(guest.menu_index==6,"双列向右")
		tap(KEY_LEFT)
		check(guest.menu_index==0,"双列向左")
	validate_layout()
	point("dismiss",true)
	await draw()
	check(guest.mode=="play","触控合上行囊")
	validate_layout()
	point("map",true)
	await draw()
	check(guest.mode=="map","触控开图")
	check(guest.hud.label_positions.size()>=4,"近图有地名")
	var near: Dictionary=guest.hud.chart.detail
	check(near["河段"]>0 and near["屋檐"]>0 and near["廊桥"]>0 and near["实物"]>0,"近图地物 "+str(near))
	validate_layout()
	point("look",true)
	await draw()
	check(guest.hud.note_index==0 and guest.hud.card_rect.has_area(),"回读手记")
	validate_layout()
	point("previous",true)
	await draw()
	check(guest.hud.note_index==guest.area.notes.size()-1,"手记倒翻")
	tap(KEY_F)
	check(guest.hud.note_index==0,"手记正翻")
	tap(KEY_Q)
	check(guest.hud.note_index==guest.area.notes.size()-1,"键盘倒翻")
	var page_center: Vector2=guest.hud.paper_center
	point("close_note",true)
	await draw()
	check(guest.hud.note_index==-1 and guest.hud.paper_center==page_center,"只合上手记，不重定位地图")
	point("look",false)
	await draw()
	point("center",false)
	await draw()
	check(guest.hud.note_index==-1 and guest.hud.paper_center==Vector2(43,-18),"寻我复位")
	guest.hud.paper_center=Vector2(103,-29)
	for j in range(6):tap(KEY_EQUAL)
	await draw()
	var indoor: Dictionary=guest.hud.chart.detail
	check(guest.hud.mag==26. and indoor["平面"]>0 and indoor["实物"]>0 and indoor["水迹"]>0,"细图屋内实物 "+str(indoor))
	validate_layout()
	point("trail",true)
	await draw()
	check(guest.area.trail=="D36_37" and guest.guide[-1]==guest.area._points.D36_37,"触控锁定东口")
	check(guest.hud.chart.detail["河段"]>100,"远图河道来自实际水面")
	for q in guest.guide:
		var point36: Vector2=guest.hud._xy(Vector2(q.x,q.z))
		check(Rect2(15.,17.,guest.hud.size.x-30.,guest.hud.size.y-34.).has_point(point36),"择路未完整显示")
	tap(KEY_N)
	await draw()
	check(guest.area.trail=="D36_41" and guest.guide[-1]==guest.area._points.D36_41,"键盘锁定南口")
	tap(KEY_G)
	check(guest.area.return_guide and guest.guide[-1]==Vector3(-6,0,2),"临时回埠")
	tap(KEY_G)
	check(not guest.area.return_guide and guest.guide[-1]==guest.area._points.D36_41,"恢复所选")
	for j in range(5):tap(KEY_N)
	check(guest.area.trail=="" and guest.area.goal_key()=="take","回到委托指引")
	for j in range(13):tap(KEY_MINUS)
	await draw()
	validate_layout()
	check(guest.hud.mag<=.25 and guest.hud.label_positions.size()>=3,"远图有地名")
	point("map",true)
	await draw()
	check(guest.mode=="play" and guest.keys.touch_left<0 and guest.keys.touch_right<0,"切图清指")

func _run() -> void:
	guest=DEMO.instantiate()
	guest.set_meta("_36_isolated",true)
	root.add_child(guest)
	await physics_frame
	check(guest.test_driver,"本组测试隔离")
	if failures>0:
		quit(1)
		return
	# 本测试针对已读列表排版。实际逐项读到由 36_notes.gd 检查。
	for row in guest.area.layout.story:guest.area.notes.append(row.id)
	palette()
	for dim in [Vector2i(1280,720),Vector2i(960,540),Vector2i(1024,768),Vector2i(844,390)]:
		await viewport_case(dim)
	tap(KEY_C)
	check(guest.contrast,"按键开启高对比")
	palette()
	await viewport_case(Vector2i(800,450))
	await viewport_case(Vector2i(1280,800))
	await viewport_case(Vector2i(640,360))
	await viewport_case(Vector2i(390,844))
	await viewport_case(Vector2i(360,800))
	print("埠图截面 ",guest.hud.chart.channels.size(),"，室内与桥廊轮廓 ",guest.hud.chart.edges.size(),
		"，岸上图记 ",guest.hud.chart.icons.size(),"。择路、恢复、合页与寻我分开检查。")
	print("点击与触控命中 ",hit_count,"，标注矩形复核 ",map_count,"，缩放后热区最短边 %.2f"%short_edge,"，布局异常 ",failures)
	print("无窗口画布和调色值检查，未取得屏幕像素、物理手机或实体手柄样本。")
	await guest.audio.drain()
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
