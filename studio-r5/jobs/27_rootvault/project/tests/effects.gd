extends SceneTree
## 采样真实节点和补间。材质参数、蜕变时机可以无窗口核对，画面交给实绘步骤。
const Zone:=preload("res://districts/glass_deep/27_rootvault/module.tscn")
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Review:=preload("res://demo/27_review.gd")
var world
var art
var farm
var checks:=0
var failures:=0
var observations:=[]
var changes:=[]
var flavor:=[]
var curves:={}
var plant_classes:={}

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,what: String) -> void:
	checks+=1
	if value:return
	failures+=1
	if failures<25:print("失败　",what)

func site(k: String,i: int=0) -> Dictionary:
	return world.lookup["27_rootvault.%s.%02d"%[k,i]]

func act(s: Dictionary,cmd: String) -> Dictionary:
	var at:=G.ORIGIN+G.vec(s.access)
	world.set_focus(at)
	var result: Dictionary=world.interact_27(s.id,cmd,at)
	check(result.ok,"动作 "+s.id+" "+cmd+" "+result.line)
	return result

func has_mesh(parent: Node,key: String) -> bool:
	for n in parent.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.mesh==art.asset(key):return true
	return false

func observe_move(s: Dictionary,kind: String,expected: String) -> void:
	if not art.transfers.has(s.id):
		check(false,"未见运动 "+kind)
		return
	var obj: Node3D=art.transfers[s.id].mover
	var tween: Tween=art.transfers[s.id].tween
	tween.pause()
	var y0:=obj.position.y
	check(has_mesh(obj,expected),kind+" 形态 "+expected)
	if expected!="grain":check(has_mesh(obj,"root_ball"),kind+" 须根与土")
	check(not art.garden_nodes[s.id].visible,"在途时畦内不重影 "+kind)
	tween.custom_step(.184)
	var y1:=obj.position.y
	check(y1>y0+.12,"途经托起点 "+kind)
	world.set_low_detail(not world.low_detail)
	check(not art.garden_nodes[s.id].visible and obj.is_inside_tree(),"换档不复制根团 "+kind)
	tween.custom_step(.157)
	var y2:=obj.position.y
	check(y2<y1 and (y2>y0 if kind=="托起" else y2<y0),"回落高度 "+kind)
	tween.custom_step(.1)
	await process_frame
	await process_frame
	check(not art.transfers.has(s.id) and not is_instance_valid(obj),"运动收尾 "+kind)
	check(art.garden_nodes[s.id].visible==(kind!="托起"),"落地后实株 "+kind)
	print(kind,"　",expected,"　起／中／落 y %.4f / %.4f / %.4f 米"%[y0,y1,y2])
	observations.append({"action":kind,"mesh":expected,"height":[y0,y1,y2]})

func plants() -> void:
	var b:=site("plot",0)
	var c:=site("plot",1)
	act(site("stock",10),"pick")
	act(b,"plant")
	await observe_move(b,"播种","grain")
	for _n in 2:act(b,"shade")
	act(b,"water")
	check(art.garden_nodes[b.id+"_wet"].visible,"湿痕出现")
	farm.advance(36.)
	world.refresh()
	check(farm.stage(farm.state.plots[0])==2,"白穗荻成株")
	act(b,"lift")
	await observe_move(b,"托起","herb_10_2")
	var held: Dictionary=world.snapshot()
	act(c,"plant")
	await observe_move(c,"移栽","herb_10_2")
	check(farm.stage(farm.state.plots[1])==2 and farm.state.moved==1,"移栽不重置生长期")
	act(c,"lift")
	var first: Node3D=art.transfers[c.id].mover
	act(b,"plant")
	check(art.transfers.size()==1 and art.transfers.has(b.id) and not first.visible and first.is_queued_for_deletion(),"快速换畦不重影")
	world.restore(held)
	await process_frame
	check(art.transfers.is_empty() and world.snapshot()==held,"在途恢复后清理旧动作")
	act(c,"plant")
	await create_timer(.455).timeout
	check(art.transfers.is_empty() and art.garden_nodes[c.id].visible,"实时时钟驱动落地")
	act(c,"reap")
	act(site("brew",1),"use")
	check(has_mesh(art.eff,"leaf_chip"),"入釜的叶片")
	act(site("share",0),"use")
	check(world.low_detail and not art.shared_steam.visible and art.shared_lamp.visible,"轻量档留灯无雾")
	world.set_low_detail(false)
	check(art.shared_steam.visible and art.table_steam.visible and art.shared_lamp.visible,"两席茶汽和等客灯")
	check(art.wheel_leaves[10].visible and art.shared_cup.mesh==art.table_cup.mesh,"同一味的叶灯和茶盏")
	await create_timer(.51).timeout
	check(art.eff.get_child_count()==0,"手边微粒均已散尽")
	check(changes.has([0,2]) and changes.has([0,-1]) and changes.has([1,2]),"阶段信号")

func measure_transfers() -> void:
	# 取引擎生成的轨迹，作者侧独立展开各形态的真实顶点，复核阴帘和畦框。
	world.restore(farm.initial())
	var plot:=site("plot")
	var center:=G.vec(plot.p)
	var feet:=G.vec(plot.access)
	for herb in 12:
		for stage in 3:
			var crop:={"herb":herb,"grain":false,"stage":stage,"factor":[1.1272,1.1632,1.][stage]}
			var key:="herb_%02d_%d"%[herb,stage]
			var angle: float=art.transfer_tilt(crop)
			var group:="%.2f"%angle
			plant_classes[key]=group
			if curves.has(group):continue
			art.plant_motion(plot,crop,feet,false)
			var mover: Node3D=art.transfers[plot.id].mover
			var motion: Tween=art.transfers[plot.id].tween
			motion.pause()
			var path:=[]
			var peak:=0.
			var previous:=-.001
			var valid:=true
			for i in 241:
				if i>0:motion.custom_step(.368/240.)
				var distance: float=(mover.position.z-center.z)/(feet.z-center.z-.32)
				var tilt:=mover.basis.y.angle_to(Vector3.UP)
				valid=valid and distance>=previous-.00001 and absf(mover.position.x-center.x)<.00001 and mover.basis.y.z<=.00001
				path.append([distance,mover.position.y,tilt])
				peak=maxf(peak,tilt)
				previous=distance
			check(valid and absf(peak-angle)<.00001,"轨迹保持向畦内侧倾 "+group)
			check(absf(path[0][1]-.37)<.00001 and absf(path.back()[1]-.88)<.00001 and absf(previous-1.)<.00001,"根颈起止点 "+group)
			curves[group]=path
			art.cancel_transfer(plot.id)
			await process_frame
	check(plant_classes.size()==36 and curves.size()==3,"十二味三种可移栽长势")
	print("移栽动作　",plant_classes.size()," 种可移动形态　",curves.size()," 类实测补间各 241 点")

func drawers() -> void:
	for s in world.geometry.sites:
		if s.kind not in ["store","seedbank"]:continue
		var pos:=G.vec(s.p)
		world.set_focus(G.ORIGIN+G.vec(s.access))
		if s.kind=="store":
			farm.advance(8.)
			act(site("stock",0),"pick")
			act(s,"put")
		else:act(s,"use")
		var node: MeshInstance3D
		for entry in art.bins:
			if entry[0][0]=="seed_drawer" and G.vec(entry[0][1]).distance_to(pos)<1.:node=entry[3]
		check(node!=null and art.drawer_tweens.has(s.id),"可动药屉 "+s.id)
		if not node or not art.drawer_tweens.has(s.id):continue
		var tween: Tween=art.drawer_tweens[s.id]
		var start:=node.position
		tween.pause()
		tween.custom_step(.27)
		var diff:=node.position-start
		var expected:=node.basis.z*.47
		check(diff.distance_to(expected)<.001,"药屉沿柜面探出 "+s.id)
		tween.custom_step(.92)
		check(node.position.distance_to(start)<.001,"复位 "+s.id)
		observations.append({"action":"药屉","site":s.id,"extension":diff.length(),"expected":expected.length(),"closure":node.position.distance_to(start)})
		await process_frame
	print("实际柜屉　抽出与复位 ",observations.size()-3," 处")

func dishes() -> void:
	world.restore(farm.initial())
	world.set_low_detail(false)
	for i in 12:
		var n:=i%8
		var bed:=site("plot",n)
		if farm.state.plots[n].herb>=0:
			# 逐轮真实采尽，不能覆种已经扎根的植株。
			for k in 2:
				farm.advance(50.)
				act(bed,"reap")
				act(site("store"),"put")
			act(bed,"reap")
		act(site("stock",i),"divide")
		act(bed,"plant")
		farm.advance(46.)
		act(bed,"reap")
		var brew:=act(site("brew"),"use")
		check(farm.AROMAS[i] in brew.line and farm.species[i].voice in brew.line,"茶语 "+farm.label(i))
		act(site("share",1),"use")
		if farm.total()>0:act(site("store"),"put")
		var hue: Vector3=art.materials.offering.get_shader_parameter("fragrance")
		var tint:=Color(farm.species[i].colors[2])
		check(hue.is_equal_approx(Vector3(tint.r,tint.g,tint.b)),"茶汽取花色 "+farm.label(i))
		flavor.append([farm.label(i),farm.AROMAS[i],str(hue)])
		for j in 12:check(art.wheel_leaves[j].visible==(j<=i),"留席轮叶 "+str(j))
		await process_frame
	var saved: Dictionary=world.snapshot()
	world.restore(farm.initial())
	check(not art.shared_lamp.visible and not art.table_steam.visible,"新档清席")
	world.restore(saved)
	world.set_night(1.)
	check(art.shared_lamp.visible and farm.sum_of("shared")==12 and farm.state.served_tea==11,"重进还原十二味席灯")
	for n in art.wheel_leaves:check(n.visible,"十二叶重现")
	world.set_low_detail(true)
	check(not art.shared_steam.visible and art.shared_lamp.visible,"低配卸雾不卸席灯")
	world.set_focus(G.ORIGIN+Vector3(2048-12,-96,672))
	check(not art.shared_cup.visible and not art.table_cup.visible,"远行卸下席面")
	world.set_focus(G.ORIGIN)
	world.set_low_detail(false)
	check(art.table_cup.visible and art.shared_steam.visible,"回家茶仍温热")
	print("留席　",farm.sum_of("shared")," 味，归灯、双席、十二叶和茶汽着色")

func run() -> void:
	world=Zone.instantiate()
	root.add_child(world)
	world.suspended=true
	farm=world.garden
	art=world.art
	world.plant_27.connect(func(i: int,s: int):changes.append([i,s]))
	await physics_frame
	await physics_frame
	if DisplayServer.get_name()=="headless":
		check(not Review.graphics_available(),"无图形设备时不得生成实绘记录")
		check(RenderingServer.has_method("viewport_set_measure_render_time")
			and RenderingServer.has_method("viewport_get_measured_render_time_gpu")
			and RenderingServer.has_method("viewport_get_measured_render_time_cpu"),"本机提供视口计时入口，仅核验接口")
		print("无窗口设备实绘入口已关闭　仅检查视口计时方法存在")
	await plants()
	await measure_transfers()
	await drawers()
	await dishes()
	check(Review.set_table(world),"排期机前后对照布置")
	await create_timer(.42).timeout
	for i in 8:
		check(farm.stage(farm.state.plots[i])==2 and art.garden_nodes[site("plot",i).id].visible,"排期机八畦 "+str(i))
	check(art.shared_lamp.visible and farm.sum_of("shared")==4,"排期机同席灯火")
	await process_frame
	var report:={"checks":checks,"failures":failures,"transforms":observations,"flavor":flavor,"stage_signals":changes.size(),
		"transfer_columns":["horizontal_fraction","height_m","tilt_radians"],"transfer_classes":plant_classes,"transfer_curves":curves}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var result:=FileAccess.open("res://.27_test/27_effects.json",FileAccess.WRITE)
	result.store_string(JSON.stringify(report,"\t"))
	result.close()
	print("节点与动作　检查 ",checks,"　失败 ",failures)
	world.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
