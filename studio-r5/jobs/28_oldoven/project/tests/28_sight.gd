extends SceneTree

const Scene=preload("res://demo/28_walk.tscn")
const Shots=preload("28_shots.gd")
var demo
var rig
var errors:=[]
var checks:=0
var actor_frames:=0
var contacts:=0

func _initialize() -> void:
	_run.call_deferred()

func ck(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		printerr("28 机位失败 · ",label)
		errors.append(label)

func _entry() -> void:
	var block:=Rect2(.012,.012,.976,.976)
	var wheel:Vector3=demo.zone.village.rotor.position
	var min_y:=1.
	var max_y:=0.
	var visible:=0
	for i in 72:
		var point:=wheel+Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/72.)*18.11
		for aspect in [4./3.,16./9.,19.5/9.]:
			var p:Vector2=rig.projected(point,aspect)
			min_y=minf(min_y,p.y)
			max_y=maxf(max_y,p.y)
			ck(block.has_point(p),"轮帆视锥外 "+str(p))
		if rig.visible_to(point):visible+=1
	var cart:Vector3=demo.zone.sites["28_oldoven_cart"].position+Vector3.UP*1.61
	var oven:Vector3=demo.zone.village.first_fire.position
	ck(visible>=45 and rig.visible_to(wheel),"入口对轮心或轮帆过度遮挡")
	ck(block.has_point(rig.projected(cart)) and rig.visible_to(cart,1.58),"谷车视线")
	ck(block.has_point(rig.projected(oven)) and rig.visible_to(oven,.68),"试火窑视线")
	print("28 入口轮缘投影纵向 %.2f%% ～ %.2f%%，直视射线 %d/72，谷车 %s，窑口 %s"%[min_y*100.,max_y*100.,visible,rig.projected(cart),rig.projected(oven)])

func _contact(view:Dictionary) -> void:
	var mark:Marker3D=demo.zone.contact_marker
	var p:Vector3=mark.position
	ck(mark.get_child_count()==0 and p.distance_to(view.feet)<.0004,view.name+" 空挂点必须与地面一致")
	ck(absf(mark.rotation.y-view.actor_yaw)<.0001,view.name+" 朝向记录")
	var hit:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.117,p-Vector3.UP*.117)
	var floor_hit:Dictionary=demo.zone.get_world_3d().direct_space_state.intersect_ray(hit)
	ck(not floor_hit.is_empty() and floor_hit.position.distance_to(p)<.001,view.name+" 实体接触面")
	var face:bool=view.key.contains("_face")
	var lo:=1.323 if face else .032
	var hi:=.489 if view.has("step") else 1.746
	for h in [lo,(lo+hi)*.5,hi]:
		var q:Vector3=p+Vector3.UP*h
		ck(rig.visible_to(q,.021),view.name+" 视线受阻 "+str(q))
		for aspect in [4./3.,16./9.,19.5/9.]:
			ck(Rect2(.023,.023,.954,.954).has_point(rig.projected(q,aspect)),view.name+" 接触位出画 "+str(h))
	if face:
		var toward:Vector3=(demo.cam.position-p)*Vector3(1,0,1)
		ck((-mark.basis.z).dot(toward.normalized())>.999,view.name+" 朝向镜头")
	elif view.has("step"):
		ck(absf(p.y-rig.house.landing.at.y-.2*view.step)<.001,view.name+" 阶面高度")
	contacts+=1

func _run() -> void:
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	rig=Shots.new(demo)
	var matrices:={}
	var done:=0
	for shot in rig.views:
		if not await rig.prepare(shot,self):
			ck(false,shot.key+" "+rig.error)
			break
		var t:Transform3D=demo.cam.transform
		matrices[shot.key]=t
		ck(t.origin.is_finite() and not t.origin.is_equal_approx(demo.feet),shot.name+" 镜头位置")
		var barrier:String=demo.zone.contact.obstacle(t.origin-Vector3.UP*.071,.071,.142)
		ck(barrier=="",shot.name+" 镜头在物内 "+barrier)
		ck(rig.projected(shot.look).distance_to(Vector2(.5,.5))<.001,shot.name+" 光心")
		if shot.key=="28_01_arrive":_entry()
		if shot.key=="28_06_fold":ck(rig.visible_to(shot.look,.155),"近景折饼遮挡")
		if shot.key=="28_16_grain":ck(demo.zone.village.dust.emitting,"磨盘粉尘")
		if shot.key=="28_19_oven":ck(demo.zone.construct.bread_skin.get_shader_parameter("browning")<.73,"在炉烤色")
		if shot.key=="28_20_baked":ck(demo.zone.construct.bread_skin.get_shader_parameter("browning")==1.,"出炉烤色")
		if shot.key=="28_21_table":ck(not demo.zone.village.served.visible,"分食之前")
		if shot.key=="28_22_table":ck(demo.zone.village.served.visible,"分食之后")
		if shot.actor_view:actor_frames+=1
		if shot.stage==9:_contact(shot)
		print("28 机位 ",JSON.stringify(rig.receipt(shot),"",true,true))
		done+=1
	for group in [["01_arrive","02_open","03_night","04_lite"],["06_fold","07_fold_dusk"],["19_oven","20_baked"],["21_table","22_table"],["24_roof","25_roof_night","26_roof_lite"],["27_face","28_face_night"]]:
		for key in group:
			ck(matrices.has("28_"+key) and matrices["28_"+key].is_equal_approx(matrices["28_"+group[0]]),"同机位 "+key)
	ck(done==rig.views.size() and done==38 and demo.zone.recipe.homecoming,"全部机位工序完成")
	ck(contacts==8 and actor_frames==16,"预留演员对照和专门脚位")
	print("28 预留演员对照 ",actor_frames," 个，专门脸部、门口、阶面与窗边空挂点 ",contacts," 个。本轮无人物。")
	print("28 无窗口机位 ",done,"，最短臂 ",rig.worst_arm," 米，断言 ",checks,"，失败 ",errors.size(),"。仅投影、碰撞与场景状态，无像素输出。")
	demo.free()
	quit(0 if errors.is_empty() else 1)
