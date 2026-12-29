extends SceneTree

## 不带排期参数或在 headless 下只做站位、层高、视锥和资源检查。绝不写假画面。
const Main=preload("res://demo/38_guest.tscn")
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const O:=Land.ORIGIN
const APPROVED:="res://demo/approved/38_guest.tscn"
const VIEW:=Vector3(.02,0,-1.47)
const AIM:=Vector3(2.12,1.28,-8.26)
const FACE:=Vector3(1.97,1.59,-8.1)
const ROWS:=[
	["01_入谷远望",Vector3(0,0,7),Vector3(-2.,5.13,-56),0,0.,.35,false,false,true],
	["02_晴正光",VIEW,AIM,0,0.,.44,false,false,false],
	["03_晴逆光",VIEW,AIM,0,0.,.44,true,false,false],
	["04_雨正光",VIEW,AIM,0,1.,.44,false,false,false],
	["05_雨逆光",VIEW,AIM,0,1.,.44,true,false,false],
	["06_暮正光",VIEW,AIM,1,0.,.44,false,false,false],
	["07_暮逆光",VIEW,AIM,1,0.,.44,true,false,false],
	["08_夜间墙脚",VIEW,AIM,2,0.,.44,false,false,false],
	["09_落花引路",Vector3(.2,0,-4.63),FACE,0,0.,.36,false,false,true],
	["10_果柄贴近",Vector3(1.63,0,-7.61),FACE,0,0.,.23,false,false,false],
	["11_叶幕静风",Vector3(1.51,0,-6.97),Vector3(2.28,2.11,-7.73),0,0.,0.,true,false,false],
	["12_叶幕强风",Vector3(1.51,0,-6.97),Vector3(2.28,2.11,-7.73),0,0.,1.4,true,false,false],
	["13_叶幕低档",Vector3(1.51,0,-6.97),Vector3(2.28,2.11,-7.73),0,0.,1.4,true,true,false],
	["14_中距交接",Vector3(-13.71,0,.94),Vector3(3.45,2.92,-6.65),0,0.,.45,false,false,false],
	["15_远距交接",Vector3(-37.21,0,.61),Vector3(3.45,3.18,-6.65),0,0.,.45,false,false,false],
	["16_采架转角",Vector3(-7.37,0,-8.94),Vector3(-6.06,2.56,-15.52),1,1.,.66,true,false,true],
	["17_架上梨梗",Vector3(-6.,2.55,-15.65),Vector3(-5.53,4.016,-16.45),0,0.,.34,false,false,true],
	["18_果铺内角",Vector3(1.39,0,-10.94),Vector3(6.31,1.16,-12.51),1,0.,.34,false,false,true],
	["19_窗下案脚",Vector3(5.22,0,-10.66),Vector3(2.59,.76,-12.57),0,1.,.54,false,false,false],
	["20_桥上回望",Vector3(0,4.65,-32),Vector3(-6.,58.,-123.),1,0.,.66,false,false,false],
	["21_桥下净空",Vector3(0,0,-34.1),Vector3(.27,1.66,-26.77),0,0.,.4,false,false,false],
	["22_低档铺面",VIEW,AIM,0,0.,.44,false,true,false],
	["23_手札全图",Vector3.ZERO,Vector3(0,1.5,-6.),0,0.,.44,false,false,true],
	["24_放大地图",Vector3.ZERO,Vector3(0,1.5,-6.),0,0.,.44,false,false,true],
	["25_手柄焦点",Vector3.ZERO,Vector3(0,1.5,-6.),0,0.,.44,false,false,true],
	["26_西口",Vector3(-2029,-36,224),Vector3(-2048,-33,224),0,0.,.38,false,false,true],
	["27_东口",Vector3(2029,-60,-608),Vector3(2048,-57,-608),0,0.,.38,false,false,true],
	["28_南口",Vector3(736,-48,2029),Vector3(736,-45,2048),0,0.,.38,false,false,true],
]
var g
var z
var shots:=[]
var failures:=[]
var target:=""
var live:=false
var has_actor:=false

func _initialize():
	call_deferred("_run")

func _pose(row:Array):
	var p:Vector3=O+row[1]
	var goal:Vector3=O+row[2]
	if z.blocked(p) or absf(z.floor_height(p)-p.y)>.028:
		failures.append(row[0]+" 站位不可达")
	g.foot=p
	g.arm=0.
	g.shoulder=0.
	g.set_conditions(row[3],row[4],row[5])
	g._sun_back=row[6]
	g.set_conditions(row[3],row[4],row[5])
	z.set_low_detail(row[7])
	g.sun.shadow_enabled=not row[7]
	g.overlay=""
	g.show_hud=row[8]
	g.use_pad=false
	g.remain=0.
	g.refresh(true)
	g.eye.position=p+Vector3.UP*1.5
	g.eye.look_at(goal)
	g.yaw=atan2(goal.x-p.x,p.z-goal.z)
	if row[0].begins_with("23_") or row[0].begins_with("24_"):
		g.toggle("map")
		g.map_scale=.142 if row[0].begins_with("23_") else 13.6
		g.map_center=Vector2(0.,-8.)
	if row[0].begins_with("25_"):
		g.toggle("menu")
		g.use_pad=true
		g.menu_index=5
	g.hud.queue_redraw()
	if g.eye.is_position_behind(goal) or absf(g.eye.position.y-p.y-1.5)>.001:
		failures.append(row[0]+" 取景高度或朝向")
	if row[0].begins_with("10_") and g.hand.get("id","")!="38_orchidshade/peach":
		failures.append(row[0]+" 未命中近果")
	if row[0].begins_with("17_") and g.hand.get("id","")!="38_orchidshade/pear":
		failures.append(row[0]+" 未命中高枝")
	var entry:={"name":row[0],"foot":Array([p.x,p.y,p.z]),"eye":str(g.eye.position),"aim":str(goal),"height":1.5,
		"light":row[3],"rain":row[4],"wind":row[5],"reverse":row[6],"low":row[7],"hud":row[8],"shutter":false}
	shots.append(entry)
	print("机位 ",row[0],"　",p,"　离地 ",snappedf(g.eye.position.y-p.y,.01)," 米")

func _run():
	var asked:=OS.get_cmdline_user_args().has("--scheduled-38")
	live=asked and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility"
	if asked and not live:
		printerr("排期取景须由总控在 Compatibility 图形会话执行。没有写入图像。")
		quit(2)
		return
	print("花阴取景　","已排期的实际图形会话" if live else "无窗口站位检查 · 不取图")
	if live:
		target="res://.38_review/"+Time.get_datetime_string_from_system().replace(":","-")+"/"
		var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target))
		if err!=OK:
			printerr("本组取景输出不可写")
			quit(2)
			return
	g=Main.instantiate()
	g.test_mode=true
	root.add_child(g)
	z=g.zone
	await physics_frame
	if live and ResourceLoader.exists(APPROVED):
		var model=load(APPROVED).instantiate()
		if model is Node3D and not model.find_children("*","Skeleton3D",true,false).is_empty():
			g.attach_guest(model)
			has_actor=true
		else:
			model.free()
	for row in ROWS:
		_pose(row)
		if live:
			await _capture(row[0])
		else:
			await process_frame
			await process_frame
	if live:
		if has_actor:
			for j in [1,4,7,16]:
				var row:Array=ROWS[j].duplicate()
				row[0]+="_角色接触"
				_pose(row)
				g.arm=2.76
				g.tilt=-.21
				g._camera(1.)
				shots[-1].eye=str(g.eye.position)
				shots[-1].height=g.eye.position.y-g.foot.y
				await _capture(row[0])
		var timings:={}
		for low in [false,true]:
			timings["low" if low else "high"]=await _bench(low)
		var output:={"驱动":RenderingServer.get_current_rendering_driver_name(),"版本":Engine.get_version_info().string,
			"方法":RenderingServer.get_current_rendering_method(),"分辨率":str(root.get_visible_rect().size),"相机":shots,
			"角色":has_actor,"帧间隔":timings,"失败":failures,"说明":"只记录本轮实取的文件，角色缺席时不得据此验收接触。"}
		_write(target+"38_capture.json",output)
	else:
		_write("res://.38_isolated/38_last_views.json",{"仅机位核验":true,"无图形取证":true,"机位":shots,"失败":failures})
	print("取景核对 ",shots.size(),"　异常 ",failures,"　人物 ",has_actor,"　实际取图 ",live)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _capture(label:String):
	for i in 17:
		z._process(1./60.)
		g.weather.update(1./60.,g.foot)
		await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty():
		failures.append(label+" 帧缓冲不可读")
		return
	var path:String=target+"38_"+label+".png"
	if img.save_png(path)!=OK:
		failures.append(label+" 写入失败")
		return
	shots[-1].shutter=true
	shots[-1].file=path.get_file()
	shots[-1].sha256=FileAccess.get_sha256(path)

func _bench(low:bool) -> Dictionary:
	g.overlay=""
	g.show_hud=true
	g.foot=O+Vector3(1.35,0,-5.61)
	g.arm=3.52 if has_actor else .0
	g.refresh(true)
	z.set_low_detail(low)
	g.set_conditions(1,1.,1.39)
	g.tilt=-.081
	var list:=PackedFloat64Array()
	var prior:=Time.get_ticks_usec()
	for i in 780:
		g.yaw=sin(i*.027)*PI
		g._camera(1./60.)
		g.weather.update(1./60.,g.foot)
		z._process(1./60.)
		g.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		if i>=60:
			list.append((now-prior)/1000.)
		prior=now
	var raw:=Array(list)
	list.sort()
	return {"总帧数":780,"预热":60,"中位毫秒":list[360],"95分位毫秒":list[684],"99分位毫秒":list[712],
		"最慢毫秒":list[-1],"静态内存峰值":OS.get_static_memory_peak_usage(),"原始毫秒":raw}

func _write(path:String,data:Dictionary):
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"\t"))
	file.close()
