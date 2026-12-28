extends RefCounted
## 仅供排期后在同一趟主场景键盘实走中取景。无窗口只能核对到达的机位，绝不落图。
const Demo = preload("res://demo/22_demo.gd")
const R = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
const ROUTE := ["桥头远景","倚栏望驳","东岸中景","外梯转角","提食架近景","北舷挂箱","带载乘台","楼上接饭","返程转弯坪","南索回望","空桌","开席","归铃"]
const COMPARE := ["桥头远景","外梯转角","提食架近景","北舷挂箱","开席"]
var real := false
var folder := ""
var reached := {}
var images: Array[Dictionary] = []
var issues: Array[String] = []
var timing := PackedInt64Array()
var previous := 0
var taking := false
var peak_mem := 0
var peak_draw := 0
var table_view := Transform3D.IDENTITY
var worst_arm := INF
var worst_pose := Vector3.ZERO
var corner_arm := INF

func begin(play: Demo) -> bool:
	real = "--capture-22" in OS.get_cmdline_user_args()
	if not real:
		return true
	if DisplayServer.get_name()=="headless" or not play.is_test or not play.dev_guest:
		print("22_FAIL 真绘仅限排期后的本组游客测试槽，禁止无窗口输出")
		return false
	folder = ProjectSettings.globalize_path("res://").path_join("../scratch/captures").simplify_path()
	folder = folder.path_join("22_%d_%d"%[Time.get_unix_time_from_system(),OS.get_process_id()])
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		print("22_FAIL 取景目录不可用")
		return false
	RenderingServer.frame_post_draw.connect(_post)
	return true

func _post() -> void:
	var now := Time.get_ticks_usec()
	if taking:
		previous = 0
		return
	if previous>0:
		timing.append(now-previous)
	previous = now
	peak_mem = maxi(peak_mem,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	peak_draw = maxi(peak_draw,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

func observe(play: Demo) -> void:
	var p := play.pilot.position-R.ZERO
	var state := play.world
	var cue := play.guide.cue
	var label := ""
	if play.actual_len<worst_arm:
		worst_arm = play.actual_len
		worst_pose = p
	if p.length()<.5 and state.holder=="码头":
		label = "桥头远景"
	elif play.watching and play.watch_blend>.999:
		label = "倚栏望驳"
	elif p.x>58 and p.x<62 and absf(p.z)<1.0:
		label = "东岸中景"
	elif p.x>93 and p.x<96 and p.z>8 and p.z<10 and state.holder=="码头":
		label = "外梯转角"
	elif cue=="捧起餐箱":
		label = "提食架近景"
	elif cue=="随箱上楼":
		label = "北舷挂箱"
	elif state.holder=="挂钩" and state.lift.center_y>1 and state.lift.speed>2.5:
		label = "带载乘台"
	elif cue=="接过热饭":
		label = "楼上接饭"
	elif state.hot and p.x>96 and p.z<9.2 and p.z>7.1:
		label = "返程转弯坪"
	elif state.hot and p.z>61 and p.x>30 and p.x<34:
		label = "南索回望"
	elif cue=="摆上共桌":
		label = "空桌"
	elif state.city.tableware.visible and cue=="归铃存退":
		label = "归铃"
	elif state.city.tableware.visible:
		label = "开席"
	if not label.is_empty() and not reached.has(label):
		await _shot(play,label)
	# 热饭廊门外贴柱掉头，按实测镜臂与正常长度的比值识别，不绑定平台停靠高度。
	if state.hot and absf(p.y-12)<.1 and absf(p.x-68)<1.5 and absf(p.z-10)<1.5 and play.actual_len<play.radius*.56 and not reached.has("短镜臂"):
		corner_arm = play.actual_len
		await _shot(play,"短镜臂")

func _shot(play: Demo, label: String) -> void:
	reached[label] = str(play.pilot.position-R.ZERO)
	if not real:
		return
	var tree := play.get_tree()
	var original_pause := tree.paused
	var camera := play.cam.global_transform
	var dusk := play.world.night
	var small := play.world.low
	var hud := play.hud.show_ui
	taking = true
	tree.paused = true
	if label=="空桌":
		table_view = camera
	elif label=="开席":
		play.cam.global_transform = table_view
	if label in COMPARE:
		for night in [false,true]:
			for low in [false,true]:
				var name := label+("_暮" if night else "_晨")+("_轻" if low else "_全")
				play.world.set_night(.96 if night else .08)
				play.world.set_low_detail(low)
				play._set_atmosphere()
				await _read(play,name,false)
	else:
		await _read(play,label,false)
	if label in ["桥头远景","倚栏望驳","北舷挂箱","开席","归铃"]:
		play.world.set_night(dusk)
		play.world.set_low_detail(small)
		play._set_atmosphere()
		await _read(play,label+"_引导",true)
	play.cam.global_transform = camera
	play.world.set_night(dusk)
	play.world.set_low_detail(small)
	play._set_atmosphere()
	play.hud.show_ui = hud
	play.hud.queue_redraw()
	tree.paused = original_pause
	taking = false
	previous = 0

func _read(play: Demo, label: String, hud: bool) -> void:
	play.hud.show_ui = hud
	play.hud.queue_redraw()
	for i in 3:
		await RenderingServer.frame_post_draw
	var viewport := play.get_viewport()
	var image := viewport.get_texture().get_image()
	if image==null or image.is_empty() or image.get_width()<640 or image.get_height()<360:
		issues.append(label+" 视口读回无效")
		return
	var colors := {}
	for y in range(12,image.get_height(),41):
		for x in range(12,image.get_width(),41):
			colors[image.get_pixel(x,y).to_rgba32()] = true
	if colors.size()<24:
		issues.append(label+" 采样色值不足，拒收")
		return
	var file := "22_"+label+".png"
	var path := folder.path_join(file)
	if FileAccess.file_exists(path) or image.save_png(path)!=OK:
		issues.append(label+" 无法保存")
		return
	images.append({"file":file,"bytes":FileAccess.get_file_as_bytes(path).size(),"sha256":FileAccess.get_sha256(path),
		"size":str(image.get_size()),"view":str(play.cam.global_transform),"feet":str(play.pilot.position),
		"fov":play.cam.fov,"time":play.world.now,"dusk":play.world.night,"low":play.world.low,
		"held_by":play.world.holder,"seated":play.world.seat_count,"hud":hud})

func finish() -> bool:
	for label in ROUTE+["短镜臂"]:
		if not reached.has(label):
			issues.append("未到达 "+label)
	if absf(corner_arm-worst_arm)>.05:
		issues.append("转角机位未贴近最短镜臂")
	print("22_取景定位 ",reached.size()," 个 转角镜臂米 ",corner_arm," 最短镜臂米 ",worst_arm," 局部脚点 ",worst_pose," ",issues)
	if not real:
		print("22_仅核对实走机位，未渲染，未输出图片")
		return issues.is_empty()
	if RenderingServer.frame_post_draw.is_connected(_post):
		RenderingServer.frame_post_draw.disconnect(_post)
	if timing.size()<300 or images.size()!=ROUTE.size()+1+COMPARE.size()*3+5:
		issues.append("帧时样本或实图数量不足")
	timing.sort()
	var per_frame := {}
	if not timing.is_empty():
		for percentile in [50,95,99]:
			per_frame["P"+str(percentile)] = timing[floori(timing.size()*percentile*.01)]*.001
	var log := FileAccess.open(folder.path_join("22_取景明细.json"),FileAccess.WRITE)
	if not log:
		return false
	log.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"driver":RenderingServer.get_current_rendering_driver_name(),
		"备注":"主场景行走，固定模拟每秒 60 步。帧时为绘制结束到下次绘制结束的墙钟间隔，排除截图暂停。人物接触未验。",
		"帧数":timing.size(),"帧时毫秒":per_frame,"静态字节峰值":peak_mem,"单帧绘制调用峰值":peak_draw,
		"实图":images,"待核":issues},"  "))
	log.close()
	print("22_取景 ",folder.get_file()," 实图 ",images.size()," 帧间隔毫秒 ",per_frame," 待核 ",issues)
	return issues.is_empty()
