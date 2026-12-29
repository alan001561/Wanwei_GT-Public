extends "res://tests/36_long.gd"

## 冻结边口、档案安全、实际物理碰撞、可达室内与连续去回测试。
const SAVE:=preload("res://demo/36_store.gd")
const ASSETS:=preload("res://districts/glass_deep/36_slatequay/36_assets.gd")
const SHOTS:=preload("res://tests/36_samples.gd")
const ORIGIN:=Vector3(-8192,-228,-12288)
const CONTRACT:={
	"D36_37":[Vector3(-6144,-300,-11552),Vector3.RIGHT,Vector3.BACK],
	"D36_41":[Vector3(-7712,-288,-10240),Vector3.BACK,Vector3.RIGHT]}
const RAIL:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const OFFSETS:=[-6,-3,0,3,6]
var source:=ASSETS.new()
var first_bad:=""
var case_count:=0
var notes_read:={}

func _run() -> void:
	print("青砖万阶埠 GT-D1.1-N　引擎 ",Engine.get_version_info().string,"　",ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	area=REGION.instantiate()
	root.add_child(area)
	actor=BODY.new()
	root.add_child(actor)
	actor.start(area,area.BASE)
	await physics_frame
	await physics_frame
	source.install()
	contract()
	var shots:=SHOTS.validate_book(area)
	check(shots.is_empty(),"样本册 "+str(shots))
	var book:Array=JSON.parse_string(FileAccess.get_file_as_string(SHOTS.BOOK))
	print("视点册 ",book.size()," 个，位姿异常 ",shots.size(),"，未调用图形采样。")
	await borders()
	archive_case()
	houses()
	print("九接口、边口、坏档与室内检查结束。累计异常 ",failures)
	# 室内复走已回到出生点。保留独立的长路实际里程。
	actor.odometer=0
	actor.walked_steps=0
	ticks=0
	casts=0
	last_ray_distance=-10.
	worst=0
	tracing.resize(1)
	legs.clear()
	do_long()
	print("总异常 ",failures)
	quit(0 if failures==0 else 1)

func contract() -> void:
	for key in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(area.has_method(key),"缺接口 "+key)
	check(area.position==Vector3.ZERO and area.get_node("Spawn").position==ORIGIN,"岛内原点")
	var r: Vector3=area.get_node("Return").position
	check(r.distance_to(ORIGIN)>=4 and r.distance_to(ORIGIN)<=12 and not area.blocked(r),"返回点")
	var markers:={}
	for a in area.anchors():
		check(a.has("position") and a.has("kind") and not markers.has(a.id),"锚点 "+a.id)
		if a.id not in ["Spawn","Return","D36_37","D36_41"]:
			check(a.id.begins_with("36_slatequay_"),"业务锚点前缀 "+a.id)
		elif a.id in CONTRACT:
			check(a.kind=="gate" and a.position==CONTRACT[a.id][0],"已登记通口 "+a.id)
		markers[a.id]=a
	check(area.find_children("*","Camera3D",true,false).is_empty() and area.find_children("*","WorldEnvironment",true,false).is_empty(),"模块隔离")
	for i in range(72):
		for j in range(9):
			var p:=ORIGIN+Vector3(cos(TAU*i/72.),0,sin(TAU*i/72.))*j*.5
			check(not area.blocked(p) and absf(area.floor_height(p)-ORIGIN.y)<.001,"安全半径")
	# 从归灯桌走回庭心，再到入口灯阶。沿各段法向横跨三米，在两端均保留胶囊余量。
	var access: Array[Vector3]=[r,ORIGIN,ORIGIN+Vector3(0,0,-7.98)]
	var samples:=0
	for k in range(1,access.size()):
		var a:Vector3=access[k-1]
		var b:Vector3=access[k]
		var flank:Vector3=(b-a).normalized().cross(Vector3.UP)
		var span:=ceili(a.distance_to(b)*8.)
		for j in range(span+1):
			for column in range(-12,13):
				var at:Vector3=a.lerp(b,float(j)/span)+flank*column*.125
				check(not area.blocked(at) and absf(area.floor_height(at)-ORIGIN.y)<.001,"三米进出线 "+str(at))
				var ground_hit:=ray(at+Vector3.UP*.15,at-Vector3.UP*.12,1)
				check(not ground_hit.is_empty() and absf(ground_hit.position.y-at.y)<.001,"进出线实坪 "+str(at))
				check(ray(at+Vector3.UP*.02,at+Vector3.UP*1.74,2).is_empty(),"进出线实墙 "+str(at))
				samples+=1
	print("归灯桌至庭心与入口阶顶，净宽 3 米，平面及净空样本 ",samples)
	var addresses:={}
	for x in range(-10240,-6144,256):
		for z in range(-14336,-10240,256):
			var q:=Vector3(x,-228,z)
			area.set_focus(q)
			addresses[area._focus_cell]=true
	check(addresses.size()==256 and addresses.has(Vector2i(24,8)) and addresses.has(Vector2i(39,23)),"寻址")
	for p in [Vector3(-10241,-228,-14335),Vector3(-6144,-300,-11552),Vector3(-7712,-288,-10240),Vector3(-8192,-96,-12288),Vector3(-8192,-681,-12288)]:
		check(area.floor_height(p)==-INF and area.blocked(p),"半开边界 "+str(p))
	area.set_focus(ORIGIN)
	check(area._focus_cell==Vector2i(32,16),"出生地址")
	area.set_focus(ORIGIN+Vector3(-.125,0,-.125))
	check(area._focus_cell==Vector2i(31,15),"负向越格向下取整")
	area.set_focus(ORIGIN)
	for ring in [Vector3(-10240,-680,-14336),Vector3(-6144.125,-96.125,-10240.125)]:
		check(area.ground.in_extent(ring-ORIGIN),"含小不含大 "+str(ring))
	check(area.floor_height(ORIGIN+Vector3(-606,0,-373))==-INF,"未建设岩层无落脚面")
	var top:=ORIGIN+Vector3(80,5,-24)
	var under:=ORIGIN+Vector3(80,-3.2,-24)
	check(absf(area.floor_height(top)-top.y)<.001 and absf(area.floor_height(under)-under.y)<.001,"桥上与桥下")
	check(area.floor_height(ORIGIN+Vector3(80,1,-24))==-INF,"桥下挑空")
	for site in [top,under]:
		var hit:=ray(site+Vector3.UP*.84,site-Vector3.UP*.201,1)
		check(not hit.is_empty() and absf(hit.position.y-site.y)<.001,"桥层碰撞")
	var ceiling:=ray(under+Vector3.UP*.171,top,2)
	check(not ceiling.is_empty() and ceiling.position.y-under.y>6.95,"拱底净空")
	check(area.blocked(ORIGIN+Vector3(103,3.2,-34.1)),"蒸灶实碰")
	check(not area.blocked(ORIGIN+Vector3(103,3.2,-32.5)),"蒸房内落脚")
	for low in [true,false]:
		area.set_low_detail(low)
		area.set_night(.92 if low else .18)
		check(area.low_detail==low and absf(area.floor_height(top)-top.y)<.001,"档位不改桥层")
	check(area.layout.rooms.size()>=6 and area.layout.story.size()>=12 and area.layout.puddles.size()>=4,"空间内容")
	for line in area.layout.story:
		var q: Vector3=area.ground.v(line.q)
		if area.floor_height(ORIGIN+q)!=-INF:
			var hit: Dictionary=area.prompt(ORIGIN+q,true)
			if hit.get("id","")==line.id:notes_read[line.id]=true
	check(notes_read.size()>=12,"叙事可读")
	print("寻址 ",addresses.size(),"，锚点 ",markers.size(),"，出生地坪采样 648，门厅 ",area.layout.rooms.size(),"，近景故事可定位 ",notes_read.size(),"，桥面高差 ",top.y-under.y)

func ray(a: Vector3,b: Vector3,mask: int) -> Dictionary:
	return actor.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask))

func seam_report(id: String, section: PackedVector3Array) -> String:
	if section.size()!=5:return id+" 样本不足"
	var a: Array=CONTRACT[id]
	for i in range(5):
		var want: Vector3=a[0]-ORIGIN+a[2]*OFFSETS[i]
		var d: Vector3=section[i]-want
		if d.length()>.00011:
			return "%s 沿边 %d 米，地坪 Y 偏差 %+.3f 毫米"%[id,OFFSETS[i],d.y*1000.]
	return ""

func borders() -> void:
	for id in CONTRACT:
		var point: Vector3=CONTRACT[id][0]
		var out: Vector3=CONTRACT[id][1]
		var along: Vector3=CONTRACT[id][2]
		var c:=point-ORIGIN
		var marker: Marker3D=area.get_node(NodePath(id))
		check(marker.position==point and (-marker.basis.z).distance_to(out)<.000001,"边口中心和朝外轴 "+id)
		var cfg: Dictionary={}
		for entry in area.layout.gates:
			if entry.id==id:cfg=entry
		check(area.ground.v(cfg.center)==c and area.ground.v(cfg.out)==out and area.ground.v(cfg.along)==along,"自然正轴 "+id)
		check(cfg.material=="deep_slate_01" and source.materials[0].key==cfg.material,"板岩标识")
		var section:=PackedVector3Array()
		var actual_planes: Array=[]
		for s in area.ground.surfaces:
			if s[0]!="接应":continue
			var mid: Vector3=(s[3]+s[4])*.5
			if mid.distance_to(c)>23.:continue
			check(s[1]==0 and absf(s[3].y-c.y)<.0001 and absf(s[4].y-c.y)<.0001,"末段坡度归零")
			actual_planes.append(s[2])
		check(actual_planes.size()==8,"平接分段")
		for off in OFFSETS:
			var q: Vector3=c+along*off
			var found:=false
			for plane in actual_planes:
				for p in plane:
					if p.distance_to(q)<.0002:
						section.append(p)
						found=true
						break
				if found:break
		check(seam_report(id,section)=="","初次接缝比对 "+id)
		if section.size()==5:
			var backup:=section[2]
			section[2]=backup+Vector3.UP*.001
			var issue:=seam_report(id,section)
			print("故意偏移　",issue)
			check(issue.begins_with(id+" 沿边 0 米") and issue.contains("毫米"),"一毫米反例未抓到")
			section[2]=backup
			check(seam_report(id,section)=="","接缝恢复")
		# 对照真实网格顶点和法线，不能只验配置中的五个数。
		var found_floor:={}
		var found_vault:={}
		var rings:={}
		for key in source.land:
			if not key.begins_with("body_") and not key.begins_with("arch_"):continue
			var lo: Vector3=area.ground.v(source.land[key][4][0])
			var hi: Vector3=area.ground.v(source.land[key][4][1])
			if c.distance_to(c.clamp(lo,hi))>15:continue
			var part:=source.patch(key)
			var raw:=part.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array=raw[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=raw[Mesh.ARRAY_NORMAL]
			var colors: PackedColorArray=raw[Mesh.ARRAY_COLOR]
			for k in range(verts.size()):
				var rel:=verts[k]-c
				var inset: float=-rel.dot(out)
				var edge:=roundi(inset)
				if edge not in [0,10,16] or absf(inset-edge)>.00011:continue
				var t:=rel.dot(along)
				var v:=rel.y
				if key.begins_with("body_") and absf(v)<.00011 and normals[k].y>.999:
					if roundi(t) in OFFSETS and absf(t-roundi(t))<.00011 and roundi(colors[k].a*255)==6:
						check(roundi(colors[k].r*255)==0,"实际剖面材质编号 "+id)
						rings[Vector2i(edge,roundi(t))]=true
						if edge==0:found_floor[roundi(t)]=true
				elif key.begins_with("arch_"):
					for slot in RAIL:
						if edge==0 and Vector2(t,v).distance_to(slot)<.00011:found_vault[slot]=true
			part.free()
		check(found_floor.size()==5 and found_vault.size()==7 and rings.size()==15,"实际剖面和法线 "+id)
		for t in [0.125,4.,8.,12.,15.999]:
			for off in OFFSETS:
				var p: Vector3=point-out*t+along*off
				check(absf(area.floor_height(p)-point.y)<.0001,"缓接高度 "+id)
			var pt: Vector3=point-out*t
			var f:=ray(pt+Vector3.UP*.43,pt-Vector3.UP*.23,1)
			check(not f.is_empty() and f.normal.y>.999,"缓接碰撞法线")
		check(area.blocked(point-out*9.) and not area.blocked(point-out*11.),"独立终点 "+id)
		check(not ray(point-out*11.+Vector3.UP,point-out*9.+Vector3.UP,2).is_empty(),"终点实碰")
		area.set_gate_open(id,true)
		await physics_frame
		await physics_frame
		check(not area.blocked(point-out*9.),"解除 "+id)
		check(ray(point-out*11.+Vector3.UP,point-out*9.+Vector3.UP,2).is_empty(),"实栅解除")
		for lateral in [-1,1]:
			check(area.blocked(point-out*6.+along*5.834*lateral),"墙体胶囊净距 "+id)
			check(not area.blocked(point-out*6.+along*5.621*lateral),"净距内可行 "+id)
		for lateral in [-5.95,-3.,0.,3.,5.95]:
			var p: Vector3=point-out*4.3+along*lateral
			check(ray(p+Vector3.UP*.03,p+Vector3.UP*6.995,2).is_empty(),"七米净高 "+id)
		var released:=0
		for offset in [-5.65,-3.,0.,3.,5.65]:
			var inner:Vector3=point-out*15.991+along*offset
			var outer:Vector3=point-out*.009+along*offset
			for h in [.16,1.507,6.99]:
				var v:Vector3=Vector3.UP*h
				check(ray(inner+v,outer+v,2).is_empty() and ray(outer+v,inner+v,2).is_empty(),"开口双向实墙 "+id)
			for j in range(65):
				var q:=inner.lerp(outer,j/64.)
				check(not area.blocked(q) and absf(area.floor_height(q)-point.y)<.0001,"开口走廊 "+id)
				released+=1
		check(area.blocked(point) and area.floor_height(point)==-INF,"即使解除也不占用邻侧 "+id)
		area.set_gate_open(id,false)
		await physics_frame
		await physics_frame
		check(area.blocked(point-out*9.) and not ray(point-out*9.+Vector3.UP,point-out*11.+Vector3.UP,2).is_empty(),"再关闭 "+id)
		print(id," 解除后内侧 16 米抽样 ",released,"，五线三高度实墙双向射线，复封实碰。")
		print(id," 地坪样本 ",found_floor.size(),"，实际拱截点 ",found_vault.size(),"，三排高度与材质 ",rings.size(),"，错缝反例已复位，开闭与实体碰撞已检。")

func archive_case() -> void:
	var saves:=SAVE.new()
	saves.attach(area,SAVE.test_name("bad"))
	check(saves.load_latest().is_empty() and area.stage==0,"缺档新建")
	var start: Dictionary=area.snapshot()
	var earlier:=start.duplicate(true)
	earlier.erase("trail")
	area.restore(earlier)
	check(area.restored_error.is_empty() and area.trail=="" and area.snapshot()==start,"早期档未选择目的地仍可读取")
	check(saves.save(ORIGIN,.1),"完好槽 0")
	check(saves.save(ORIGIN,.3),"完好槽 1")
	var good:=saves.load_latest()
	check(good.get("serial",0)==2,"双槽可读")
	var broken: Dictionary=area.snapshot()
	broken.erase("stage")
	area.restore(broken)
	check(area.restored_error.contains("stage") and area.snapshot()==start,"缺字段不得污染活档")
	var file:=FileAccess.open(saves.slot(1),FileAccess.WRITE)
	file.store_string(saves.encode(broken,ORIGIN,.4,2))
	file.close()
	var fallback:=saves.load_latest()
	print("故意缺字段　",saves.last_issue,"，恢复序号 ",fallback.get("serial",0))
	check(saves.last_issue.contains("缺字段 stage") and fallback.get("serial",0)==1,"坏槽回退")
	check(saves.save(ORIGIN,.9),"修补新档")
	var restored:=saves.load_latest()
	check(restored.get("serial",0)==2 and saves.last_issue.is_empty(),"好档重读")
	for pair in [["owner","37"],["stage",9],["steam",-1],["guide",0],["notes",["bad"]],["stage",1.5],["night",INF],["trail",false],["trail","D36_99"]]:
		var candidate:=start.duplicate(true)
		candidate[pair[0]]=pair[1]
		check(not area.validate(candidate).is_empty(),"字段拒收 "+str(pair[0]))
	check(saves.decode(saves.encode(start,ORIGIN+Vector3(78,22,78),0,3)).is_empty(),"悬空档拒收")
	check(saves.decode("{\"owner\":").is_empty(),"截断拒收")
	var temp:=FileAccess.open(saves.slot(0)+".tmp",FileAccess.WRITE)
	temp.store_string(saves.encode(start,ORIGIN,.77,256))
	temp.close()
	check(saves.find_latest().get("serial",0)==2,"未提交临时档不得盖过正式槽")
	var old: String=FileAccess.get_file_as_string(saves.slot(1))
	for bad in [old.replace("\"serial\":2","\"serial\":7"),"断".repeat(24000),"{\"owner\":"]:
		var f:=FileAccess.open(saves.slot(1),FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		var recovered:=saves.load_latest()
		check(recovered.get("serial",0)==1 and saves.last_issue!="","损坏回退")
		print("拒收 ",saves.last_issue,"，恢复序号 ",recovered.get("serial",0))
	check(saves.save(ORIGIN,.47) and saves.load_latest().get("serial",0)==2,"回退后可继续写入")
	var guard:=SAVE.new()
	guard.attach(area,"../other")
	check(guard.folder=="" and not guard.save(ORIGIN,0),"拒绝越出隔离档")
	var take: Vector3=area.spot("take")+Vector3(1.8,0,0)
	check(area.interact(take)=="meal" and area.stage==1,"可拿取")
	for j in range(4):area.interact(take)
	check(area.stage==1,"重复取筐")
	area.restore(start)
	check(area.stage==0 and area.restored_error=="","恢复初始状态")
	print("隔离档字段、重复操作、缺档、双槽、截断、落脚点与回退检查结束。")

func houses() -> void:
	var paths:=["home","oar","home","quay","alley","salt","alley","account","alley","split","reed","split","rise","lamp","rise","landing","steam","landing","share","landing","rise","split","alley","quay","home"]
	check(walk(paths),"七间功能屋实际进出")
	print("室内往返时步 ",ticks,"，实走 ",snappedf(actor.odometer,.001)," 米。")
