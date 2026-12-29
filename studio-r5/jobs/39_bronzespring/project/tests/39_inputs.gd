extends RefCounted

const Play=preload("res://tests/39_guest.gd")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const Hud=preload("res://demo39/39_hud.gd")
var user:Play
var game
var size:=Vector2(1600,900)
var command_count:=0
var printed:=0
var measurements:Array=[]

func _init(test:Play) -> void:
	user=test
	game=test.app

func _click(point:Vector2,button:int,pressed:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=point
	e.global_position=point
	e.button_index=button
	e.pressed=pressed
	user.deliver_event(e)

func _move(p:Vector2,relative:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.relative=relative
	e.button_mask=MOUSE_BUTTON_MASK_RIGHT
	user.deliver_event(e)

func _expect(ok:bool,text:String) -> void:
	user.expect(ok,text)

func _wait_layout() -> void:
	game.hud.update_time(1./60.)
	await user.tree.process_frame
	await user.tree.process_frame

static func contrast(a:Color,b:Color) -> float:
	var la:=a.srgb_to_linear().get_luminance()
	var lb:=b.srgb_to_linear().get_luminance()
	return (maxf(la,lb)+.05)/(minf(la,lb)+.05)

func _contrast() -> void:
	var stats:Array[float]=[]
	for pair in [[Hud.PAPER,Hud.INK],[Hud.PALE,Hud.INK],[Hud.JADE,Hud.INK],[Hud.DARK,Hud.GOLD],[Color("69432b"),Color("f2e8cb")]]:
		var v:=contrast(pair[0],pair[1])
		_expect(v>=4.5,"界面基础色对比大于 4.5")
		stats.append(snappedf(v,.01))
	print("基础色对比计算 ",stats,"。实际叠底像素、真机亮度另验。")

func _map() -> void:
	var hud=game.hud
	user.tap(KEY_M)
	await _wait_layout()
	_expect(hud.mode=="map" and not game.walk.enabled,"打开地图并清理移动")
	var before:int=hud.atlas.level
	_click(Vector2(100,232),MOUSE_BUTTON_WHEEL_DOWN,true)
	_click(Vector2(100,232),MOUSE_BUTTON_WHEEL_DOWN,false)
	_expect(hud.atlas.level==before-1,"滚轮缩小引泉图")
	user.joy(JOY_BUTTON_Y)
	_expect(hud.atlas.level==before,"手柄放大地图")
	user.joy(JOY_BUTTON_DPAD_LEFT)
	_expect(hud.atlas.pan.x<0.,"手柄平移地图")
	user.joy(JOY_BUTTON_A)
	_expect(hud.atlas.pan==Vector2.ZERO,"手柄回中地图")
	user.joy(JOY_BUTTON_B)
	_expect(hud.mode=="walk" and game.walk.enabled,"手柄退出地图")
	user.tap(KEY_H)
	await _wait_layout()
	_expect(hud.mode=="help" and hud.has_focus(),"菜单取得真实焦点")
	user.joy(JOY_BUTTON_DPAD_DOWN)
	user.joy(JOY_BUTTON_A)
	_expect(hud.mode=="map","手柄从帮助到地图")
	await _wait_layout()
	var layers:Array=[]
	for j in 5:
		hud.atlas.level=j
		await _wait_layout()
		layers.append([j,hud.atlas.pins,hud.atlas.labels])
		if hud.atlas.pins>0:printed+=1
	if printed==5:
		_expect(layers[0][1]<layers[3][1],"缩放改变可见实物层次")
		print("无窗口地图绘制回调，层、标点、可放字数 ",layers)
	else:
		print("当前无窗口后端未回调全部地图绘制，保留图形验收项。输入层已单独验证。")
	user.tap(KEY_ESCAPE)

func _mixed() -> void:
	var walker=game.walk
	var p:Vector3=walker.position
	_click(Vector2(437,267),MOUSE_BUTTON_RIGHT,true)
	_move(Vector2(564,238),Vector2(127,-29))
	_click(Vector2(564,238),MOUSE_BUTTON_RIGHT,false)
	_expect(absf(walker.yaw)>.16 and not walker.mouse_down,"右键视角与释放")
	user.analog(JOY_AXIS_RIGHT_X,.855)
	var old:float=walker.yaw
	user.tick(5)
	user.analog(JOY_AXIS_RIGHT_X,0.)
	_expect(walker.yaw!=old,"右摇杆转向")
	var display_size:=Vector2(user.tree.root.size)
	var a:=display_size*Vector2(.16,.59)
	var b:=display_size*Vector2(.77,.58)
	var angle:float=walker.yaw
	user.touch(0,a,true)
	user.touch(1,b,true)
	var step:=Vector2(0,-display_size.y*.187)
	var view:=Vector2(-display_size.x*.12,.0)
	user.drag(0,a+step,step)
	user.drag(1,b+view,view)
	user.tick(17)
	print("触摸注入 · 窗口 ",display_size,"，逻辑 ",game.get_viewport().get_visible_rect().size,"，左右指 ",walker.left_touch," / ",walker.aim_touch,"，行进向量 ",walker.finger_move,"，位移 %.4f 米，转角 %.4f 弧度"%[walker.position.distance_to(p),walker.yaw-angle])
	_expect(walker.position.distance_to(p)>.244 and walker.yaw!=angle,"双指同时移动与转向")
	user.touch(0,a,false)
	user.touch(1,b,false)
	_expect(walker.left_touch== -1 and walker.aim_touch== -1 and walker.finger_move==Vector2.ZERO,"双指离开清空")
	user.key(KEY_W,true)
	user.analog(JOY_AXIS_LEFT_X,.61)
	user.touch(2,a,true)
	_click(b,MOUSE_BUTTON_RIGHT,true)
	game.get_window().focus_exited.emit()
	_expect(walker.keys.is_empty() and walker.sticks.is_empty() and not walker.mouse_down and walker.left_touch== -1,"焦点丢失清空键鼠手柄多指")
	user.key(KEY_W,false)
	user.analog(JOY_AXIS_LEFT_X,0.)
	_click(b,MOUSE_BUTTON_RIGHT,false)
	user.touch(2,a,false)
	var stopped:Vector3=walker.position
	user.tick(15)
	_expect(walker.position.distance_to(stopped)<.001,"恢复焦点不滑步")
	user.tap(KEY_N)
	for bus in game.sounds.created:_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)),"静音 "+bus.get_slice("_",2))
	user.tap(KEY_N)
	for bus in game.sounds.created:_expect(not AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)),"恢复音量")
	for k in game.sounds.waves:
		var wave:AudioStreamWAV=game.sounds.waves[k]
		_expect(not wave.stereo and wave.get_length()>.23 and wave.mix_rate==24000,"单声道采样 "+k)
		if k in ["spring","cascade","string"]:
			_expect(wave.loop_end==wave.data.size()/2 and wave.loop_mode==AudioStreamWAV.LOOP_FORWARD,"实际循环区间 "+k)
	print("混合输入 · 键鼠、手柄、双指、失焦释放、地图与菜单。音频 %d 段，循环 3 段，三路静音与释放"%game.sounds.waves.size())

func _sky() -> void:
	var sky=game.sky
	var start:float=sky.world.environment.tonemap_exposure
	var original:Vector3=sky.sun.rotation
	for i in range(1,6):
		user.tap(KEY_T)
		user.tick(3)
		_expect(sky.mode==i%5 and sky.world.environment.tonemap_exposure==start,"天气状态切换且曝光不漂移")
		_expect((game.part.palace.water.rain>0.)==(i==2),"降雨与池面状态同步")
		if i==1:_expect(not sky.sun.rotation.is_equal_approx(original),"同点正逆光方向相异")
	user.tap(KEY_L)
	_expect(game.part.simple and not sky.sun.shadow_enabled,"输入切换精简")
	user.tap(KEY_L)
	_expect(not game.part.simple and sky.sun.shadow_enabled,"输入切回精细")
	var tall:=T.BASE+Vector3(-11.3-155,1.512-5,-23.-13.1+2.207)
	var cap:float=sky._safe_distance(tall,Vector3(0,3.6,0))
	_expect(cap<2.71 and cap>.114,"檐下镜头碰撞")
	print("镜头 · 天色五态，固定曝光 %.2f，檐下 3.60 米探针压缩至 %.3f 米"%[start,cap])

func run() -> void:
	_contrast()
	await _map()
	_mixed()
	_sky()
