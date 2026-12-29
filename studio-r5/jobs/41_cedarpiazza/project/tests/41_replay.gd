extends SceneTree
# 总控录像用的单线跟拍。无窗口分支串行走完四条摄影路线，只交位姿和路面数据。
# 只借用真实行走、碰撞和相机。录像由图形排期中的总控自行启动，脚本不抓屏或收音。
const R=preload("41_routes.gd")
const Stay=preload("res://districts/glass_deep/41_cedarpiazza/41_stay.gd")
const Views=preload("41_views.gd")
const OPTIONS=["north","east","valley","valley_back"]
const LABELS=["北水道往返","东水道往返","谷底西进南归","谷底南进西归"]
var game
var city
var pawn
var dry:=true
var low:=false
var selected:=""
var weather:=0
var steps:=[]
var segments:=[]
var route_started:=false
var fault:=""
var origin:=Vector3.ZERO
var path_index:=0
var frames:=PackedInt32Array()
var last_tick:=0
var marker:=""
var waits:=0.
var desired_yaw:=0.
var progress:=0.
var distance_at_start:=0.
var at_gate:=false
var look:=[false,false]
var shortest:=INF
var longest:=0.
var samples:=0
var spots:=[]

func _initialize() -> void:call_deferred("_begin")

func _accept() -> bool:
	dry=DisplayServer.get_name()=="headless"
	var reserved:=false
	for arg in OS.get_cmdline_user_args():
		if arg=="--scheduled41":reserved=true
		elif arg=="--low41":low=true
		elif arg.begins_with("--route41="):selected=arg.trim_prefix("--route41=")
		elif arg.begins_with("--weather41=") and arg.trim_prefix("--weather41=").is_valid_int():weather=int(arg.trim_prefix("--weather41="))
		elif arg!="--guest":return false
	if not "--guest" in OS.get_cmdline_user_args() or weather not in range(6):return false
	if dry:return not reserved and selected=="" and not low and weather==0
	return reserved and selected in OPTIONS and RenderingServer.get_current_rendering_method()=="gl_compatibility"

func _begin() -> void:
	if not _accept():
		print("本机只做无窗口访客排演。图形跟拍需总控单线排期、天色和访客参数。")
		quit(2)
		return
	if dry:root.size=Vector2i(1280,720)
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.set_process_input(false)
	game.guide.visible=false
	city=game.city
	pawn=game.pawn
	origin=city.ORIGIN
	await physics_frame
	await physics_frame
	if not game.booted or not game.guest or pawn.position!=origin:
		quit(3)
		return
	if not dry:
		_create(selected)
		route_started=true
		last_tick=Time.get_ticks_usec()
		return
	for index in OPTIONS.size():
		weather=[0,1,2,5][index]
		low=index%2==1
		_create(OPTIONS[index])
		# 相机轨迹每约 1.24 米取样，行走胶囊仍按至多 .235 米的小步推进。
		while path_index<steps.size() and fault=="":_advance(.14)
		if fault!="":break
		_finalize_leg()
		await physics_frame
	if fault=="" and segments.size()==OPTIONS.size():
		var folder:=Stay.workspace().path_join("scratch/reports")
		if DirAccess.make_dir_recursive_absolute(folder)!=OK:fault="无法写入报告"
		else:
			var f:=FileAccess.open(folder.path_join("41_跟拍排演.json"),FileAccess.WRITE)
			if f==null:fault="无法保存跟拍排演"
			else:
				f.store_string(JSON.stringify({"mode":"无窗口位姿排演，未收音、出帧或录像","legs":segments},"\t",true,true)+"\n")
				f.close()
	await game.stop_scene()
	if fault.is_empty():print("41_REPLAY_OK  ",segments.size()," 条连续跟拍排演完成，另计，不进入去重里程")
	else:print("排演失败 ",fault)
	quit(0 if fault.is_empty() else 1)

func _create(id:String) -> void:
	var paths:Dictionary=city.city.paths
	selected=id
	steps.clear()
	marker=""
	if id in ["north","east"]:
		var upper:Array=(R.NORTH if id=="north" else R.EAST)+paths[id]
		steps=R.path(upper+R.rev(upper))
		marker="D36_41" if id=="north" else "D41_42"
	else:
		var lower:Array=R.WEST+paths.valley+R.SOUTH
		steps=R.path(lower if id=="valley" else R.rev(lower))
	if pawn.position.distance_to(origin)>.005:fault="回程没有连续接回原点"
	path_index=0
	waits=1.24
	shortest=INF
	longest=0.
	progress=0.
	samples=0
	look=[false,false]
	spots=[]
	at_gate=false
	desired_yaw=0.
	distance_at_start=pawn.step_total
	pawn.running=true
	pawn.moving=true
	pawn.yaw=0
	pawn.pitch=-.107
	city.set_low_detail(low)
	game.get_node("Sun").shadow_enabled=not low
	game.set_weather(weather)
	city.set_focus(pawn.position)
	pawn.view_update(.01)
	print("准备跟拍  ",LABELS[OPTIONS.find(id)],"  天色 ",game.SUN[weather][0],"  低档 ",low)

func _advance(dt:float) -> void:
	if path_index>=steps.size() or fault!="":return
	var p:Vector3=pawn.position-origin
	var aim:Vector2=steps[path_index]
	var to:=aim-Vector2(p.x,p.z)
	var pitch:=-.107
	if waits>0.:
		waits=maxf(0.,waits-dt)
	elif to.length()<.003:
		if marker!="" and not at_gate and path_index==int(steps.size()/2.)-1:
			if city.nearest(pawn.position)!=marker or city.blocked(pawn.position):
				fault="未到旅途终点 "+marker
				return
			at_gate=true
			waits=1.6
			desired_yaw=pawn.yaw+PI
			spots.append({"name":marker,"local":Views.xyz(p)})
		path_index+=1
	else:
		var dir:=to.normalized()
		desired_yaw=atan2(-dir.x,-dir.y)
		var v:=Vector3(dir.x,0,dir.y)
		if not pawn.step_by(v*minf(to.length(),dt*pawn.RUN),false):
			fault=selected+" "+str(p)+" "+pawn.stop_reason
			return
		pawn.heading=lerp_angle(pawn.heading,desired_yaw,1.-exp(-dt*9.))
		pawn.hanger.rotation.y=pawn.heading
		city.set_focus(pawn.position)
		game.shower.update_sky(city,pawn.position,weather==5)
		if p.y<-20 and marker=="":
			# 从谷底回望横跨两岸的券洞。跟随相机仍由正常防穿查询限制。
			for i in 2:
				var site:=Vector3(-38,-31,-338) if i==0 else Vector3(346,-33,45)
				var distance:=p.distance_to(site)
				if distance<68. and (site-p).dot(v)>0.:
					var amount:=smoothstep(12.,39.,distance)*(1.-smoothstep(48.,68.,distance))
					pitch=lerpf(pitch,.488,amount)
					if amount>.91 and not look[i]:
						look[i]=true
						spots.append({"name":"北谷望拱" if i==0 else "东谷望拱","local":Views.xyz(p)})
	pawn.yaw=lerp_angle(pawn.yaw,desired_yaw,1.-exp(-3.4*dt))
	pawn.pitch=lerpf(pawn.pitch,pitch,1.-exp(-dt*3.65))
	pawn.view_update(dt)
	var length:float=pawn.camera_distance
	shortest=minf(shortest,length)
	longest=maxf(longest,length)
	if length<.16 or length>3.2 or city.blocked(pawn.position) or not pawn.lens.global_transform.is_finite():
		fault="跟拍镜距、位姿或落点异常 "+str(p)
	progress=pawn.step_total-distance_at_start
	samples+=1
	if progress>6000. or samples>160000:fault="路线超限 "+selected

func _finalize_leg() -> void:
	if pawn.position.distance_to(origin)>.005 or progress<2100. or (marker!="" and not at_gate) or (marker=="" and not (look[0] and look[1])):
		fault="未按规定走完 "+selected
		return
	var row:={"route":selected,"meters":progress,"shortest":shortest,"longest":longest,"samples":samples,
		"stops":spots,"weather":game.SUN[weather][0],"low":low,"return_error":pawn.position.distance_to(origin)}
	segments.append(row)
	print("跟拍回到出生点  ",selected,"  ",snappedf(progress,.001)," 米  镜头采样 ",samples,"  最短镜臂 ",snappedf(shortest,.001))

func _physics_process(dt:float) -> bool:
	if not dry and route_started and not game.paused_input:_advance(dt)
	return false

func _process(_dt:float) -> bool:
	if dry or not route_started:return false
	var stamp:=Time.get_ticks_usec()
	if not game.paused_input and waits==0.:frames.append(stamp-last_tick)
	last_tick=stamp
	if fault!="" or path_index>=steps.size():
		route_started=false
		call_deferred("_performance")
	return false

func _performance() -> void:
	if fault.is_empty():_finalize_leg()
	if not fault.is_empty() or frames.size()<240:
		print("拍摄未完成 ",fault)
		await game.stop_scene()
		quit(4)
		return
	var folder:=Stay.workspace().path_join("scratch/41_frames")
	var stamp:="41_"+selected+"_"+str(OS.get_process_id())+"_"+str(int(Time.get_unix_time_from_system()))
	var destination:=folder.path_join(stamp+".json")
	var ordered:=frames.duplicate()
	ordered.sort()
	var data={"result":segments[0],"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"window":str(root.size),"engine_static_peak_bytes":OS.get_static_memory_peak_usage(),"frame_interval_us":Array(frames),
		"p50_us":ordered[floori(ordered.size()*.5)],"p95_us":ordered[floori(ordered.size()*.95)],"p99_us":ordered[floori(ordered.size()*.99)],
		"scope":"窗口消息帧间隔，剔除停留和失焦。没有采集录像、设备序号或麦克风。"}
	if DirAccess.make_dir_recursive_absolute(folder)!=OK or FileAccess.file_exists(destination):
		quit(5)
		return
	var f:=FileAccess.open(destination,FileAccess.WRITE)
	if f==null:
		quit(5)
		return
	f.store_string(JSON.stringify(data)+"\n")
	f.close()
	print("41_REPLAY_TIMED  scratch/41_frames/",stamp,".json")
	await game.stop_scene()
	quit(0)
