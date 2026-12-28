extends SceneTree
## 默认只做几何视线和机位检查。仅总控排期时以 --scheduled 配合真实 OpenGL3 驱动采集。
const Stage=preload("res://tests/26_sight_stage.gd")
const WARMUP:=24
const SAMPLES:=90
const RAYS:=[Vector2(.5,.5),Vector2(.47,.5),Vector2(.53,.5),Vector2(.5,.46),Vector2(.5,.54)]
const EXPECTED:={"入口接卤":"26_mother_seam","高桥回望":"26_bell_moon","钟下靛河":"26_bell_moon",
	"盐钟远眺":"26_bell_moon","燕尾湿线":"26_delta","燕尾积液":"26_leach_0","燕尾蒸发":"26_leach_0",
	"燕尾结晶":"26_rime_0","近看盐花":"26_rime_0","九池全貌":"26_leach_4","桥上脚下":"26_stone_span",
	"桥下脚下":"26_lane_low_","路口一碗":"26_dish1","摆摊之前":"26_house3","窄檐转角":"26_house2",
	"东口封缆":"26_endline0","北口封缆":"26_endline1","南口封缆":"26_endline2",
	"文火比照":"26_pan_salt","听火檐下":"26_pan_salt"}
var stage:=Stage.new()
var triangles:={}
var record:=[]
var scheduled:=false
var directory:=""
var driver:=""
var checked:=0
var hashes:={}
var sizes:=[]

func _init() -> void:
	call_deferred("check_views")

func first_hit(p: Vector2) -> Array:
	var camera: Camera3D=stage.demo.camera
	var origin:=camera.global_position
	var screen:=p*root.get_visible_rect().size
	var direction:=camera.project_ray_normal(screen)
	var nearest:=camera.far
	var name:=""
	var art: RefCounted=stage.world.art
	for id in art.active:
		var obj: MeshInstance3D=art.active[id]
		if not obj.is_visible_in_tree(): continue
		var xf:=obj.global_transform.affine_inverse()
		var start:=xf*origin
		var ray:=xf.basis*direction
		var box:=obj.get_aabb()
		if not box.has_point(start) and box.intersects_segment(start,start+ray*nearest)==null: continue
		var key: String=art.objects[id][0]
		if not triangles.has(key):
			var shape: TriangleMesh=obj.mesh.generate_triangle_mesh()
			if not stage.check(shape!=null,"无三角网 "+key): continue
			triangles[key]=shape
		var solid: TriangleMesh=triangles[key]
		var hit:=solid.intersect_segment(start,start+ray*nearest)
		if not hit.is_empty():
			var q: Vector3=obj.global_transform*hit.position
			var distance:=q.distance_to(origin)
			if distance<nearest:
				nearest=distance
				name=key
	return [name,snappedf(nearest,.001)]

func geometry(i: int, low: bool, night: bool) -> Dictionary:
	var v: Array=stage.shots[i]
	var expected: Vector3=stage.world.HOME+v[2]
	var camera: Camera3D=stage.demo.camera
	var actual:=camera.unproject_position(expected)
	stage.check(not camera.is_position_behind(expected) and actual.distance_to(root.get_visible_rect().size*.5)<1.1,v[0]+" 目标未居中")
	var data:={"机位":v[0],"工序":v[3],"眼点":str(camera.position),"朝向目标":str(expected),
		"低档":low,"夜":night,"视野角":camera.fov,"活跃实例":stage.world.art.active.size(),
		"静态内存字节":OS.get_static_memory_usage(),"目标距离米":snappedf(camera.position.distance_to(expected),.001)}
	if not scheduled and not night:
		var hits:=[]
		for p in RAYS:
			hits.append(first_hit(p))
			checked+=1
		data["中央五线首交"]=hits
		stage.check(hits[0][0]!="" and hits[0][1]>.12,v[0]+" 中央视线空或贴面 "+str(hits[0]))
		if EXPECTED.has(v[0]):
			stage.check(hits[0][0].begins_with(EXPECTED[v[0]]),v[0]+" 目标被遮住 "+str(hits[0]))
		if v[0].ends_with("封缆"):
			for h in hits: stage.check(h[0].begins_with("26_endline"),"闭口视线穿空 "+v[0]+str(h))
		if v[0]=="初到盐渡":
			var opening:=[]
			for prop in [["滴雪泉",Vector3(-8.46,1.12,-.043),"26_mother_seam"],["悬钟",Vector3(-20.,24.6,-138.5),"26_bell_moon"]]:
				var actual_point: Vector3=stage.world.HOME+prop[1]
				var uv:=camera.unproject_position(actual_point)/root.get_visible_rect().size
				var hit:=first_hit(uv)
				var ref:=uv*Vector2(1440.,810.)
				var covered:=Rect2(28.,26.,300.,140.).has_point(ref) or Rect2(504.,27.,432.,72.).has_point(ref) or Rect2(1102.,29.,306.,53.).has_point(ref) or Rect2(261.,751.,918.,41.).has_point(ref) or Rect2(391.,500.,658.,91.).has_point(ref)
				opening.append([prop[0],str(ref),hit,covered])
				stage.check(Rect2(.024,.024,.952,.952).has_point(uv) and not covered and not camera.is_position_behind(actual_point) and hit[0]==prop[2],"初到盐渡目标 "+str(opening[-1]))
				checked+=1
			data["开场目标与界面占用"]=opening
			print("开场视线 · 1440×810 布局 · 目标、投影点、首交、界面占用 ",opening)
		print("机位 ",v[0]," · ",("轻" if low else "全")," · 中央首交 ",hits[0]," · 对焦 ",data["目标距离米"]," m")
	return data

func sample_image(image: Image) -> Dictionary:
	var light:=PackedFloat32Array()
	var white:=0
	var black:=0
	for y in range(1,image.get_height(),4):
		for x in range(1,image.get_width(),4):
			var c:=image.get_pixel(x,y)
			var v:=c.get_luminance()
			light.append(v)
			if minf(c.r,minf(c.g,c.b))>=.984: white+=1
			if v<.018: black+=1
	light.sort()
	var size:=light.size()
	return {"抽样像素":size,"白端比例":float(white)/size,"暗端比例":float(black)/size,
		"亮度P05":light[floori(size*.05)],"亮度中位":light[size/2],"亮度P95":light[floori(size*.95)]}

func verify_widths() -> void:
	var idx:=stage.shots.find_custom(func(view): return view[0]=="初到盐渡")
	stage.set_view(idx,true,false)
	var hud: Control=stage.demo.hud
	stage.demo.touch_mode=true
	stage.demo.player.feet_at(stage.world.HOME)
	hud.show()
	stage.demo.refresh()
	for dims in [Vector2i(800,450),Vector2i(960,720),Vector2i(2340,1080)]:
		root.size=dims
		await process_frame
		hud.queue_redraw()
		await process_frame
		await process_frame
		var viewport:=root.get_visible_rect().size
		var scale:=minf(viewport.x/1440.,viewport.y/810.)
		var pad:=(viewport-Vector2(1440,810)*scale)*.5
		var details:={"目标尺寸":str(dims),"实际逻辑视口":str(viewport)}
		var touch_hits: Array=[]
		for control in [["map",Vector2(1151.,55.)],["book",Vector2(1255.,55.)],["help",Vector2(1359.,55.)],["sprint",Vector2(1315.,678.+pad.y*2./scale)]]:
			var at: Vector2=Vector2(pad.x,0.)+control[1]*scale
			var verb: String=hud.button_at(at)
			stage.check(verb==control[0],"触点 "+str(dims)+" "+control[0]+" 命中 "+verb)
			touch_hits.append(verb)
		details["控件命中"]=touch_hits
		for prop in [["滴雪泉",Vector3(-8.46,1.12,-.043),"26_mother_seam"],["悬钟",Vector3(-20.,24.6,-138.5),"26_bell_moon"]]:
			var actual_point: Vector3=stage.world.HOME+prop[1]
			var screen: Vector2=stage.demo.camera.unproject_position(actual_point)
			var uv:=screen/viewport
			var ref:=(screen-pad)/scale
			var hit:=first_hit(uv)
			var top:=ref+Vector2.DOWN*pad.y/scale
			var bottom:=ref-Vector2.DOWN*pad.y/scale
			var covered:=Rect2(28.,26.,300.,140.).has_point(top) or Rect2(504.,27.,432.,72.).has_point(top) or Rect2(1102.,29.,306.,53.).has_point(top) or Rect2(1243.,535.,145.,184.).has_point(bottom) or Rect2(80.,555.,184.,184.).has_point(bottom)
			covered=covered or hud.button_at(screen)!=""
			details[prop[0]]=[str(uv),hit,covered]
			stage.check(Rect2(.02,.02,.96,.96).has_point(uv) and not covered and hit[0]==prop[2],"横屏 "+str(dims)+" "+prop[0]+" "+str(details[prop[0]]))
			checked+=1
		sizes.append(details)
		print("横屏投影抽查 · ",details)
	hud.hide()
	root.size=Vector2i(1440,810)
	await process_frame

func capture(index: int, data: Dictionary) -> void:
	var mode:=("轻" if data["低档"] else "全")+("夜" if data["夜"] else "昼")
	var name:="26_%02d_%s_%s.png"%[index,data["机位"],mode]
	for j in WARMUP: await RenderingServer.frame_post_draw
	var values:=PackedFloat64Array()
	var last:=Time.get_ticks_usec()
	for j in SAMPLES:
		await RenderingServer.frame_post_draw
		var t:=Time.get_ticks_usec()
		values.append((t-last)*.001)
		last=t
	var image:=root.get_texture().get_image()
	if not stage.check(image!=null and not image.is_empty(),name+" 空帧"): return
	if not stage.check(image.save_png(directory+name)==OK,name+" 写入失败"): return
	var sha:=FileAccess.get_sha256(directory+name)
	stage.check(not sha.is_empty() and not hashes.has(sha),name+" 重复或未能读回")
	hashes[sha]=name
	var photo:=sample_image(image)
	stage.check(photo["亮度P95"]-photo["亮度P05"]>.012,name+" 画面无明暗层次，需复核")
	data["文件"]=name
	data["SHA256"]=sha
	data["尺寸"]=str(image.get_size())
	data["曝光抽查"]=photo
	data["原帧间隔毫秒"]=Array(values)
	values.sort()
	data["帧间隔毫秒"]={"中位":values[SAMPLES/2],"P95":values[floori(.95*SAMPLES)],"最大":values[-1]}
	data["绘制调用"]=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	data["本帧图元"]=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	data["引擎报告显存字节"]=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	print(name," · ",data["帧间隔毫秒"]," · ",photo)

func check_views() -> void:
	scheduled="--scheduled" in OS.get_cmdline_user_args()
	var dummy:=DisplayServer.get_name()=="headless"
	driver=RenderingServer.get_current_rendering_driver_name()
	if scheduled and (dummy or not driver.begins_with("opengl3")):
		printerr("真实采集需要总控排期的 OpenGL3 环境，本次未采集。")
		quit(2)
		return
	if not scheduled and not dummy:
		printerr("几何核对只使用 --headless。")
		quit(2)
		return
	if dummy:
		root.size=Vector2i(1440,810)
		await process_frame
	print("核对视口 ",root.get_visible_rect().size," · 窗口尺寸 ",root.size)
	await stage.setup(root)
	var prefix:="26_photos_" if scheduled else "26_views_"
	directory="res://.salt26_tests/"+prefix+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"/"
	stage.check(DirAccess.make_dir_recursive_absolute(directory)==OK,"本组记录目录不可写")
	for low in [false,true]:
		for i in stage.shots.size():
			for night in [false,true]:
				stage.set_view(i,low,night)
				await physics_frame
				await process_frame
				var data:=geometry(i,low,night)
				if scheduled: await capture(i,data)
				record.append(data)
	if not scheduled:
		for index in 3:
			var gate: Dictionary=stage.world.layout.gates[index]
			var slot: int=stage.shots.find_custom(func(v): return v[0].ends_with("封缆") and EXPECTED.get(v[0],"")=="26_endline"+str(index))
			if not stage.check(slot>=0,"缺封缆机位"): continue
			stage.set_view(slot,false,false)
			stage.world.set_gate_open(gate.id,true)
			await physics_frame
			var revealed:=first_hit(Vector2(.5,.5))
			stage.check(revealed[0].is_empty(),gate.id+" 解除后仍有遮挡 "+str(revealed))
			stage.world.set_gate_open(gate.id,false)
			await physics_frame
			stage.check(first_hit(Vector2(.5,.5))[0]=="26_endline"+str(index),gate.id+" 复闭后帘未落")
			print("实物开合 · ",gate.id," 解除视线 ",revealed," · 复闭完成")
			checked+=2
		await verify_widths()
	var out:={"版本":Engine.get_version_info().string,"显示":DisplayServer.get_name(),"驱动":driver,
		"实际采集":scheduled,"场景数":stage.shots.size(),"照片数":hashes.size(),"接地机位":stage.contacts,
		"已接入获准角色":stage.actor_available,"几何视线":checked,"横屏模拟":sizes,"记录":record,"失败":stage.failed}
	var file:=FileAccess.open(directory+"26_views.json",FileAccess.WRITE)
	if stage.check(file!=null,"取景记录不可写"):
		file.store_string(JSON.stringify(out,"\t",true,true))
		file.close()
	print("26_views · ",directory,"26_views.json")
	print("同机位核对 · ",record.size()," 组 · 几何视线 ",checked," · 照片 ",hashes.size()," · 角色接地机位 ",stage.contacts," · 失败 ",stage.failed.size())
	triangles.clear()
	await stage.close()
	await process_frame
	await process_frame
	quit(0 if stage.failed.is_empty() else 1)
