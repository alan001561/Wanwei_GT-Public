extends RefCounted

# 这里是总控可重现的取景和真实工序。只是设机位，不产生图片。
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const House=preload("28_house.gd")
var demo
var zone
var views:=[]
var error:=""
var stage:=0
var house
var oven:Dictionary
var worst_arm:=INF
var worst_yaw:=0.
const ACTOR_FRAMES:=["28_01_arrive","28_02_open","28_03_night","28_04_lite","28_08_counter","28_24_roof","28_25_roof_night","28_26_roof_lite"]

func _add(key:String,caption:String,eye:Vector3,look:Vector3,feet:Vector3,fov:=53.,state:=0,dusk:=0.,low:=false,ui:=false) -> void:
	views.append({"key":"28_"+key,"name":caption,"eye":eye,"look":look,"feet":feet,"fov":fov,"stage":state,"night":dusk,"low":low,"hud":ui})

func _init(app) -> void:
	demo=app
	demo.set_physics_process(false)
	zone=app.zone
	zone.clock_enabled=false
	var start:=Routes.START
	var eye:Vector3=app.cam.position
	var focus:Vector3=eye-app.cam.basis.z*12.
	_add("01_arrive","实际开局与中文界面",eye,focus,start,app.cam.fov,0,0.,false,true)
	_add("02_open","晒麦坪望轮 · 昼",eye,focus,start,app.cam.fov)
	_add("03_night","晒麦坪望轮 · 夜",eye,focus,start,app.cam.fov,0,1.)
	_add("04_lite","晒麦坪望轮 · 轻量",eye,focus,start,app.cam.fov,0,0.,true)
	_add("05_cart","中景 · 谷车与试火窑",start+Vector3(.156,1.775,-1.413),start+Vector3(5.1,1.071,-5.79),start,55.)
	_add("06_fold","近景 · 焦边和折痕",start+Vector3(5.843,1.672,-2.205),start+Vector3(6.48,.964,-3.177),Routes.local(5.68,-2.07),34.)
	_add("07_fold_dusk","近景 · 夜火照桌",start+Vector3(5.843,1.672,-2.205),start+Vector3(6.48,.964,-3.177),Routes.local(5.68,-2.07),34.,0,1.)
	_add("08_counter","逆光方向 · 归窑门",start+Vector3(1.93,1.588,-2.787),start+Vector3(0,1.166,0),start,59.)
	_add("09_below","谷桥下过车道",start+Vector3(49.6,1.462,-3.253),start+Vector3(62.,3.715,.271),Routes.local(49.6,-3.253),58.)
	_add("10_above","谷桥回望窑乡",start+Vector3(63.7,8.736,3.614),start+Vector3(5.452,4.787,-14.895),Routes.local(63.7,3.614,-220.78),47.)
	for i in Routes.IDS.size():
		var gate:String=Routes.IDS[i]
		var front:=Routes.guide(gate,18.)
		_add("%d_%s"%[11+i,gate],"本侧终点 · "+gate,front+Vector3.UP*1.71,Routes.guide(gate,10.)+Vector3.UP*2.53,front,64.)
	for id in ["W0","E0","N0","S0","ridge"]:
		for c in zone.map.camps:
			if c.edge!=id:continue
			var section:Dictionary=zone.map.routes[id]
			var i:int=section.pts.find(c.path)
			var a:Vector3=section.pts[i-1]
			_add("15_"+id,"驮麦道 · "+c.title,a+Vector3.UP*1.629,c.path+Vector3.UP*3.656,a,64.)
			break
	_add("16_grain","麦沟细粉与转动石磨",start+Vector3(-4.516,1.77,-11.312),start+Vector3(-3.08,.927,-12.51),Routes.local(-4.46,-12.54),42.,1)
	_add("17_proof","醒面架半程",start+Vector3(-5.318,2.152,-21.775),start+Vector3(-3.219,1.565,-22.611),Routes.local(-4.46,-22.61),37.,2)
	_add("18_cut","麦叶形刀痕",start+Vector3(-4.116,1.713,-17.492),start+Vector3(-3.124,1.025,-17.734),Routes.local(-4.46,-17.734),40.,3)
	_add("19_oven","自建炉膛 · 烧成中",start+Vector3(-10.617,1.637,-12.494),start+Vector3(-10.84,1.397,-14.297),Routes.local(-10.429,-13.21,-227.723),41.,4)
	_add("20_baked","自建炉膛 · 出炉前",start+Vector3(-10.617,1.637,-12.494),start+Vector3(-10.84,1.397,-14.297),Routes.local(-10.429,-13.21,-227.723),41.,5)
	_add("21_table","邻灶圆桌 · 添席之前",start+Vector3(9.472,1.781,-12.662),start+Vector3(8.32,1.062,-15.645),Routes.local(9.,-13.683),55.,5)
	_add("22_table","邻灶圆桌 · 分食之后",start+Vector3(9.472,1.781,-12.662),start+Vector3(8.32,1.062,-15.645),Routes.local(9.,-13.683),55.,6)
	_add("23_return","归门凳上的折饼",start+Vector3(-2.336,1.509,6.14),start+Vector3(-3.72,.561,7.616),Routes.BACK,43.,7)
	_add("24_roof","二楼屋顶 · 最短相机臂",start,start,start,61.5,8)
	_add("25_roof_night","二楼屋顶 · 夜",start,start,start,61.5,8,1.)
	_add("26_roof_lite","二楼屋顶 · 轻量",start,start,start,61.5,8,0.,true)
	# 独立的空景与演员对照。这里记录足底锚点、相机和朝向，不生成任何人物。
	var front:=start+Vector3(-1.152,1.537,1.694)
	var reverse:=start+Vector3(1.152,1.537,-1.694)
	var face:=start+Vector3.UP*1.513
	_add("27_face","晒麦坪 · 顺光近脸",front,face,start,32.,9)
	_add("28_face_night","晒麦坪 · 夜间近脸",front,face,start,32.,9,1.)
	_add("29_face_back","晒麦坪 · 逆光近脸",reverse,face,start,32.,9)
	_add("30_sill","开启木门 · 入户脚下",start,start,start,48.,9)
	for n in [1,8,16]:
		var code:=str({1:31,8:32,16:33}[n])
		_add(code+"_tread","直梯 · 第 %d 级脚下"%n,start,start,start,36.,9)
		views[-1]["step"]=n
	_add("34_window","菱窗旁 · 身体与窗台",start,start,start,48.,9)
	for shot in views:shot["actor_view"]=shot.stage==9 or shot.key in ACTOR_FRAMES

func _action(id:String,p:Vector3) -> bool:
	if zone.blocked(p):
		error=id+" 没有落脚点"
		return false
	var answer:Dictionary=zone.use(id,p)
	if not answer.ok:error=id+" "+answer.message
	return answer.ok

func progress(to:int) -> bool:
	if to<stage:
		error="取景请按工序正序重放"
		return false
	while stage<to:
		stage+=1
		match stage:
			1:
				if not _action("28_oldoven_cart",Routes.local(1.618,-6.14)):return false
				var point:=Routes.local(-4.461,-14.31)
				for i in 4:
					var plan:Dictionary=zone.frame.guided(Routes.local(-10,-14),point)
					var r:Dictionary=zone.build_plan(plan,point)
					if not r.ok:
						error=r.message
						return false
				oven=zone.frame.ready_oven()
				if not _action("28_oldoven_mill",Routes.local(-4.461,-12.54)):return false
				zone.advance(.686)
			2:
				zone.advance(2.)
				if not _action("28_oldoven_knead",Routes.local(-4.461,-17.734)):return false
				zone.advance(.424)
				if not _action("28_oldoven_proof",Routes.local(-4.461,-22.61)):return false
				zone.advance(7.)
			3:
				zone.advance(7.1)
				if not _action("28_oldoven_knead",Routes.local(-4.461,-17.734)):return false
			4,5,6:
				var p:=Routes.local(-10.429,-13.21,-227.723)
				p.y=zone.floor_height(p)
				if stage==5:zone.advance(6.76)
				else:
					zone.advance(.46)
					if not _action("28_oldoven_frame_"+str(oven.uid),p):return false
					if stage==4:zone.advance(11.46)
					elif not _action("28_oldoven_room_0",Routes.local(9.,-13.683)):return false
			7:
				if not _action("28_oldoven_return",Routes.BACK):return false
			8:
				house=House.new(demo)
				if not house.build():
					error=str(house.errors)
					return false
			9:
				if not _action(zone.construct.tag(house.door.uid),house.approach):return false
				# 摆到已开门的终态，避免采集的帧率改变门扇在同一张图里的角度。
				zone.construct.rebuild(zone.frame)
				zone._refresh_presentation()
	return true

func _contact_view(view:Dictionary) -> void:
	if view.key=="28_30_sill":
		view.feet=house.entrance.at+Vector3.BACK*1.85
		view.eye=view.feet+Vector3(.26,1.28,2.77)
		view.look=view.feet+Vector3.UP*.797
	elif view.has("step"):
		var n:int=view.step
		view.feet=house.landing.at+Vector3(0,.2*n,2.-.25*(n-.5))
		view.eye=view.feet+Vector3(.31,.771,1.74)
		view.look=view.feet+Vector3.UP*.242
	elif view.key=="28_34_window":
		view.feet=house.upper.at+Vector3(-1.132,0,-.43)
		view.eye=house.upper.at+Vector3(.97,1.18,1.27)
		view.look=view.feet+Vector3.UP*.878

func prepare(view:Dictionary,tree:SceneTree) -> bool:
	if not progress(view.stage):return false
	if view.stage==9:_contact_view(view)
	demo.feet=view.feet if view.stage!=8 else house.upper.at
	demo.feet.y=zone.floor_height(demo.feet)
	view.feet=demo.feet
	if zone.blocked(demo.feet):
		error=view.name+" 脚下不可达"
		return false
	zone.set_focus(demo.feet)
	zone.set_low_detail(view.low)
	zone.set_night(view.night)
	demo._lighting(true)
	demo._update_targets()
	demo.hud.visible=view.hud
	demo.hud.queue_redraw()
	demo.carrier.visible=false
	await tree.physics_frame
	await tree.physics_frame
	if view.stage==8:
		demo.inspect_until=0.
		demo.pitch=-.91
		demo.zoom=8.9
		if not is_finite(worst_arm):
			for i in 72:
				demo.yaw=TAU*i/72.
				demo._camera(.016,true)
				if demo.arm<worst_arm:
					worst_arm=demo.arm
					worst_yaw=demo.yaw
		demo.yaw=worst_yaw
		demo._camera(.016,true)
		view.eye=demo.cam.position
		view.look=demo.cam.position-demo.cam.basis.z*2.
		view.feet=demo.feet
	else:
		demo.cam.position=view.eye
		demo.cam.look_at(view.look,Vector3.UP)
	demo.cam.fov=view.fov
	var marker:Marker3D=zone.contact_marker
	var front:Vector3=marker.position-demo.cam.position
	if view.key.contains("_face") or view.key=="28_08_counter":front=-front
	if view.has("step") or view.key=="28_30_sill":front=Vector3.FORWARD
	if view.key=="28_34_window":front=Vector3.LEFT
	marker.rotation.y=atan2(-front.x,-front.z) if front.x*front.x+front.z*front.z>.03 else 0.
	view["actor_yaw"]=marker.rotation.y
	return demo.cam.transform.is_finite()

static func _xyz(p:Vector3) -> Array:
	return [p.x,p.y,p.z]

func receipt(view:Dictionary) -> Dictionary:
	var row:=view.duplicate(true)
	row["eye"]=_xyz(demo.cam.position)
	row["look"]=_xyz(view.look)
	row["up"]=_xyz(demo.cam.basis.y)
	row["feet"]=_xyz(zone.contact_marker.position)
	row["phase"]=zone.recipe.phase
	row["fov"]=demo.cam.fov
	return row

func projected(p:Vector3,aspect:=16./9.) -> Vector2:
	var q:Vector3=demo.cam.to_local(p)
	if q.z>=-demo.cam.near:return Vector2.INF
	var y:float=-q.z*tan(deg_to_rad(demo.cam.fov)*.5)
	return Vector2(.5+q.x/(2.*y*aspect),.5-q.y/(2.*y))

func visible_to(p:Vector3,margin:=.025) -> bool:
	var from:Vector3=demo.cam.position
	var query:=PhysicsRayQueryParameters3D.create(from,p)
	var hit:Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.position.distance_to(p)<margin
