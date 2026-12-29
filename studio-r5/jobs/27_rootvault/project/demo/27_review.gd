extends Node
## 由排期机明确传入参数，记录真实后缓冲。Dummy 渲染器直接退出，不会写出空图。
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const BODY := "res://tests/actors/27_guest.glb"
const CLIPS := "res://tests/actors/27_actions.json"
var demo
var target: String
var log_rows:=[]
var failed:=false
var actor_info:={}
var posture:={}
var actor_meshes: Array[MeshInstance3D]=[]

static func graphics_available() -> bool:
	return DisplayServer.get_name()!="headless" and not RenderingServer.get_video_adapter_name().is_empty()

static func triple(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func views(geometry: Dictionary) -> Array:
	var rows: Array=geometry.cameras.duplicate(true)
	for point in geometry.sites:
		var place:=G.vec(point.p)
		var facing:=(G.vec(point.access)-place).normalized()
		var side:=facing.cross(Vector3.UP)
		if point.has("segment") and int(point.segment) in [0,3,6,9]:
			var eye:=place+facing*7.2+side*1.09+Vector3.UP*2.24
			rows.append(["15_路歇_%02d"%int(point.segment),triple(eye),triple(place+Vector3.UP*2.07),61.])
		if point.kind=="gate":
			rows.append(["16_山口_"+point.title,triple(place+facing*13.5+Vector3.UP*1.74),triple(place+Vector3.UP*3.51),57.])
		if point.kind=="story" and int(point.i) in [5,6,9,11]:
			rows.append(["17_旧事_%02d"%int(point.i),triple(place+facing*3.83-side*.72+Vector3.UP*1.64),triple(place+Vector3.UP*1.1),51.])
	return rows

static func contacts() -> Array:
	return [["10_手边",[-.82,1.2,-3.1],[-2.61,.88,-4.84],54.,[-2.72,0,-4.33],"divide",0.,.43],
		["11_门槛",[-18.75,1.2,-13.27],[-21,1.02,-16.34],49.,[-21,0,-16.46],"walk",0.,.24],
		["12_柜廊",[-3.54,10.2,-41.08],[0,9.64,-43],56.,[0,8.8,-43],"idle",1.82,.16],
		["13_足底",[4.33,.29,-3.14],[3.46,.18,-4.51],48.,[3.41,0,-4.51],"plant",0.,.49]]

func prepare_guest()->bool:
	if not ResourceLoader.exists(BODY):return false
	var scene:=load(BODY) as PackedScene
	if scene==null:return false
	var model:=scene.instantiate() as Node3D
	if not model:return false
	var skeletons:=model.find_children("*","Skeleton3D",true,false)
	var bones:=0
	for skeleton in skeletons:bones+=skeleton.get_bone_count()
	for child in model.find_children("*","MeshInstance3D",true,false):
		var part:=child as MeshInstance3D
		if part.mesh and part.mesh.get_surface_count()>0 and part.get_node_or_null(part.skeleton) is Skeleton3D:
			actor_meshes.append(part)
	if bones==0 or actor_meshes.is_empty():
		model.free()
		return false
	var mapping:={}
	if FileAccess.file_exists(CLIPS):
		var supplied: Variant=JSON.parse_string(FileAccess.get_file_as_string(CLIPS))
		if not supplied is Dictionary:
			model.free()
			return false
		for action in ["idle","walk","divide","plant"]:
			if supplied.get(action) is String:mapping[action]=supplied[action]
	demo.attach_guest(model,mapping)
	if demo.pivot_empty:return false
	var n:=0
	for child in actor_meshes:
		if child.is_visible_in_tree():n+=1
	actor_info={"sha256":FileAccess.get_sha256(BODY),"bones":bones,"visible_rigged_meshes":n,
		"animation_map":mapping,"poses_verified_by_human":false}
	return n>0

func pose(row: Array)->void:
	demo.pivot.position=G.ORIGIN+G.vec(row[4])
	demo.pivot.rotation.y=row[6]
	var action: String=row[5]
	var player: AnimationPlayer=demo.actor_player
	var chosen: String=demo.actor_clips.get(action,"")
	var at:=0.
	if player!=null and not chosen.is_empty() and player.has_animation(chosen):
		at=player.get_animation(chosen).length*float(row[7])
		player.play(chosen,0.)
		player.seek(at,true)
		player.pause()
	else:
		chosen=""
		if player!=null:player.stop()
	posture={"requested":action,"clip":chosen,"at_seconds":at,"foot_island":triple(demo.pivot.position),
		"yaw":row[6],"animated_pose":not chosen.is_empty()}

static func operate(zone,kind: String,i: int,action: String) -> bool:
	var item: Dictionary=zone.lookup["27_rootvault.%s.%02d"%[kind,i]]
	var p:=G.ORIGIN+G.vec(item.access)
	zone.set_focus(p)
	return zone.interact_27(item.id,action,p).ok

static func set_table(zone) -> bool:
	# 在测试场景逐步调用真实交互，准备同机位前后对照。没有直接写入背篓或总装记录。
	zone.restore(zone.garden.initial())
	for i in 8:
		if not operate(zone,"stock",[0,1,2,3,4,7,8,10][i],"divide"):return false
		if not operate(zone,"plot",i,"border"):return false
		if i%2==0 and not operate(zone,"plot",i,"border"):return false
		if not operate(zone,"plot",i,"plant"):return false
	if not operate(zone,"mist",0,"use"):return false
	zone.garden.advance(54.)
	for i in [0,2,4,7]:
		if not operate(zone,"plot",i,"reap"):return false
		if not operate(zone,"brew",1,"use"):return false
		if not operate(zone,"share",1,"use"):return false
		if not operate(zone,"store",0,"put") and zone.garden.total()>0:return false
	zone.garden.advance(42.)
	zone.refresh()
	return zone.garden.sum_of("shared")==4

func _ready() -> void:
	run.call_deferred()

func place(row: Array) -> void:
	demo.camera.position=G.ORIGIN+G.vec(row[1])
	demo.camera.fov=row[3]
	demo.camera.look_at(G.ORIGIN+G.vec(row[2]),Vector3.UP)
	demo.zone.set_focus(G.ORIGIN+G.vec(row[2]))
	if row.size()>4:pose(row)

func take(rows: Array,mode: String,prefix: String="") -> void:
	for low in [false,true]:
		demo.apply_detail(low)
		for n in [0.,1.]:
			demo.apply_night(n)
			for row in rows:
				place(row)
				var label: String=prefix+row[0]+("_低" if low else "_高")+("_夜" if n>.5 else "_明")
				if mode=="contact":
					for present in [false,true]:
						demo.guest.visible=present
						for j in 14:await RenderingServer.frame_post_draw
						capture(label+("_人物" if present else "_空景"))
				else:
					for j in 14:await RenderingServer.frame_post_draw
					if mode=="profile":await frame_times(label)
					else:capture(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not graphics_available():
		print("无图形设备，本次不记录画面、显存或帧时。")
		await demo.depart(3)
		return
	var mode:="contact" if "--27-contact" in args else "profile" if "--27-profile" in args else "visual"
	if mode=="contact" and not prepare_guest():
		print("缺少获准的隔离人体、有效蒙皮骨骼或可读的动作映射，未记录人物画面。")
		await demo.depart(4)
		return
	target=ProjectSettings.globalize_path("res://.27_review/"+mode+"_"+str(int(Time.get_unix_time_from_system()))+"_"+str(Time.get_ticks_usec()))
	if DirAccess.make_dir_recursive_absolute(target)!=OK:
		await demo.depart(2)
		return
	demo.zone.suspended=true
	demo.hud.hide()
	var positions: Array=contacts() if mode=="contact" else views(demo.zone.geometry)
	if mode=="profile":RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	await take(positions,mode)
	if mode=="profile":RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),false)
	if mode=="visual":
		if set_table(demo.zone):
			await get_tree().create_timer(1.22).timeout
			await take([positions[0],positions[2],positions[3],positions[8]],mode,"18_归席后_")
		else:
			failed=true
			print("未成功布好八畦和席灯，跳过前后对照。")
		demo.apply_detail(false)
		demo.apply_night(0.)
		demo.zone.set_focus(demo.p)
		demo.camera.fov=69.
		demo.update_camera(.1,true)
		demo.hud.show()
		for touch in [false,true]:
			var prefix:="14_触屏布局_" if touch else "14_键鼠布局_"
			demo.hud.open=false
			demo.hud.touches=touch
			demo.hud.set_map(0)
			for j in range(-1,5):
				if j>=0:demo.hud.show_tab(j)
				for k in 6:await RenderingServer.frame_post_draw
				capture(prefix+"界面_"+str(j+1))
			demo.hud.show_tab(3)
			for i in [1,2]:
				demo.hud.set_map(i)
				for k in 6:await RenderingServer.frame_post_draw
				capture(prefix+"山路图_"+str(i))
	var expected:=positions.size()*4
	if mode=="contact":expected*=2
	if mode=="visual":expected+=32
	if expected!=log_rows.size():failed=true
	var data:={"mode":mode,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"adapter":RenderingServer.get_video_adapter_name(),"rows":log_rows,"failed":failed,"expected":expected,"actor":actor_info}
	var f:=FileAccess.open(target.path_join("27_实绘记录.json"),FileAccess.WRITE)
	if not f:
		await demo.depart(2)
		return
	f.store_string(JSON.stringify(data,"\t"))
	f.close()
	print("27 实绘记录　",log_rows.size(),"　异常 ",failed)
	await demo.depart(2 if failed else 0)

func capture(label: String) -> void:
	var image:=get_viewport().get_texture().get_image()
	if not image or image.is_empty() or image.is_invisible():
		failed=true
		return
	var colors:={}
	for x in range(0,image.get_width(),maxi(1,image.get_width()/28)):
		for y in range(0,image.get_height(),maxi(1,image.get_height()/16)):
			colors[image.get_pixel(x,y).to_rgba32()]=true
	if colors.size()<4:
		print("跳过无有效层次的画面　",label)
		failed=true
		return
	var ok:=image.save_png(target.path_join("27_"+label+".png"))==OK
	if not ok:failed=true
	log_rows.append({"view":label,"width":image.get_width(),"height":image.get_height(),"written":ok,
		"camera":triple(demo.camera.position),"direction":triple(-demo.camera.basis.z),"fov":demo.camera.fov,
		"pose":posture.duplicate(),"guest_present":not demo.pivot_empty and demo.guest.is_visible_in_tree(),
		"night":demo.night,"low_detail":demo.low,"sha256":FileAccess.get_sha256(target.path_join("27_"+label+".png")) if ok else ""})

func frame_times(label: String) -> void:
	var samples:=PackedFloat64Array()
	var cpu:=PackedFloat64Array()
	var gpu:=PackedFloat64Array()
	var measured:=0
	var rid:=get_viewport().get_viewport_rid()
	var mark:=Time.get_ticks_usec()
	for i in 360:
		await RenderingServer.frame_post_draw
		var us:=Time.get_ticks_usec()
		samples.append((us-mark)*.001)
		mark=us
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		if gpu[-1]>0.:measured+=1
	var ordered:=samples.duplicate()
	ordered.sort()
	log_rows.append({"view":label,"ms":Array(samples),"p50":ordered[180],"p95":ordered[341],"p99":ordered[356],"max":ordered[-1],
		"viewport_cpu_raw":Array(cpu),"viewport_gpu_raw":Array(gpu),"positive_gpu_samples":measured,
		"gpu_readback":("设备返回正值" if measured>0 else "该驱动没有返回可用的正值，不能推算 GPU 时长"),
		"memory":OS.get_static_memory_usage(),"video":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)})
