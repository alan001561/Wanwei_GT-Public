extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Tea := preload("res://districts/glass_tide/modules/08_kiln/tea_path.gd")
const Rim := preload("res://districts/glass_tide/modules/08_kiln/rim.gd")
const Festival := preload("res://districts/glass_tide/modules/08_kiln/festival/landmark.gd")
const Views := preload("r5_views.gd")
const ORIGIN := Ring.ORIGIN
const PROBE := 1<<25
const POTTERY := 1<<26
const MASONRY := 1<<27
const ALL_FACES := PROBE|POTTERY|MASONRY
var kiln = Scene.instantiate()
var meal := Festival.new()
var space: PhysicsDirectSpaceState3D
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool,label: String) -> void:
	if ok: return
	if errors<12: print("FAIL ",label)
	errors+=1

func run() -> void:
	root.add_child(kiln)
	root.add_child(meal)
	kiln.set_process(false)
	meal.set_process(false)
	await physics_frame
	await physics_frame
	space=root.world_3d.direct_space_state
	contracts()
	lights()
	walk()
	retry()
	await sight()
	await reload_scene()
	print("R5_PLAY_COMPLETE errors=",errors)
	quit(0 if errors==0 else 1)

func contracts() -> void:
	var tiles := {}
	for x in [-256.0,-0.005,0.0,255.995,256.0]:
		for z in [-256.0,-0.005,0.0,255.995,256.0]:
			var v := ORIGIN+Vector3(x,0,z)
			expect(is_finite(kiln.floor_height(v))==(x<256 and z<256),"半开边界 "+str(v))
	for gate in Ring.GATES.values():
		for j in range(-64,65):
			var v: Vector3 = gate+Vector3.RIGHT*j
			expect(kiln.floor_height(v)==-INF and meal.floor_height(v)==-INF and not kiln.blocked(v)
				and not meal.blocked(v),"水口 "+str(v))
	for mark in kiln.anchors():
		tiles[mark.id]=mark.position
		expect(not meal.blocked(mark.position),mark.id)
	expect(tiles.size()==26 and kiln.position==Vector3.ZERO and meal.position==Vector3.ZERO,"原挂点与偏移")
	print("边界=25 预留水口横切=258 旧挂点=",tiles.size())

func lights() -> void:
	var swaps := 0
	for radius in [194.0,335.0]:
		kiln.set_focus(ORIGIN+Ring.AIM+Vector3.RIGHT*(radius-12))
		var t: int = kiln._tier
		for i in 120:
			kiln.set_focus(ORIGIN+Ring.AIM+Vector3.RIGHT*(radius+0.23*(-1 if i%2 else 1)))
			if t!=kiln._tier: swaps+=1
			t=kiln._tier
	expect(swaps==0,"临界抖动")
	for pair in [[500,0],[5,2],[233,1],[0,2]]:
		kiln.set_focus(ORIGIN+Ring.AIM+Vector3.RIGHT*pair[0])
		expect(kiln._tier==pair[1],"快速转向 "+str(pair))
	var jump := 0.0
	for night in [0.0,0.5,1.0]:
		kiln.set_night(night)
		for j in 420:
			kiln._process(1.0/30)
			var e: float = kiln._lights[0].light_energy
			kiln.set_night(night)
			jump=maxf(jump,absf(e-kiln._lights[0].light_energy))
			expect(e<=0.95 and e>=0.48,"余光限幅")
		for part in kiln._heat:
			expect(part.basis.determinant()>0.9,"火心退化")
		for part in kiln._embers: expect(part.lifetime>=0.2 and part.lifetime<=0.4,"火星时长")
		var fault: MeshInstance3D = kiln._local.get_node("FaultHeat")
		var mat := fault.get_active_material(0) as StandardMaterial3D
		expect(not mat.emission_enabled and mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED,"裂隙直射叠加")
	expect(jump<0.00001,"重复设夜色")
	print("阈值往复=240 误切=",swaps," 30Hz同步1260帧重设跳变=",jump)

func walk() -> void:
	var cap := CapsuleShape3D.new()
	cap.height=1.72
	cap.radius=0.32
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=cap
	query.collision_mask=1
	var n := 0
	var step := 0.0
	var path: PackedVector2Array = Ring.paths()[3].points
	for low in [false,true]:
		kiln.set_low_detail(low)
		kiln.set_night(float(low))
		for reverse in 2:
			path.reverse()
			for j in range(1,path.size()):
				var a := path[j-1]
				var b := path[j]
				var m := ceili(a.distance_to(b)/0.149)
				var side := (b-a).normalized().orthogonal()
				for s in [-1.58,0.0,1.58]:
					var last := Ring.height(a+side*s)
					for k in range(m+1):
						var q: Vector2 = a.lerp(b,float(k)/m)+side*s
						var p := ORIGIN+Ring.at(q)
						step=maxf(step,absf(last-p.y))
						last=p.y
						query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*0.96)
						expect(space.intersect_shape(query,1).is_empty(),"支路净空 "+str(q))
						expect(not kiln.blocked(p) and not meal.blocked(p) and kiln.hazard_at(p,2.6).is_empty(),"绕行误伤 "+str(q))
						var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.6,p-Vector3.UP*0.15,1)
						var hit := space.intersect_ray(ray)
						expect(not hit.is_empty() and absf(hit.position.y-p.y)<0.03,"贴地 "+str(q))
						n+=1
	expect(n>7400 and step<0.06,"支路采样或步高")
	var bridge := 0
	var line := meal.trail()
	for i in range(1,line.size()):
		var steps := ceili(line[i-1].distance_to(line[i])/0.15)
		for k in range(steps+1):
			var p := line[i-1].lerp(line[i],float(k)/steps)
			expect(not kiln.blocked(p) and not meal.blocked(p) and absf(p.y-meal.floor_height(p))<0.02,"旧桥 "+str(p))
			bridge+=1
	print("支路正倒行/低配双档三线=",n," 最大步高米=",step," 原食材桥=",bridge)

func retry() -> void:
	var turns := 0
	for h in kiln.hazard_records():
		var hot_at: float = h.warning_seconds+0.01
		for low in [true,false]:
			kiln.set_low_detail(low)
			for i in 16:
				var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16)
				var inside: Vector3 = h.position+axis*3.985
				var outside: Vector3 = h.position+axis*4.015
				expect(not kiln.hazard_at(inside,h.warning_seconds-0.01).hot,"前兆")
				expect(kiln.hazard_at(inside,hot_at).hot and not kiln.hazard_at(outside,hot_at).hot,"临界掉头")
				expect(kiln.hazard_at(h.position+axis*12.04,hot_at).is_empty(),"离开")
				var rescue: Vector3 = kiln.recovery_for(inside-Vector3.UP*28)
				expect(not kiln.blocked(rescue) and kiln.hazard_at(rescue,hot_at).is_empty(),"恢复点")
				expect(kiln.hazard_at(inside,hot_at+7).hot and not kiln.hazard_at(inside,hot_at+1.21).hot,"重试")
				turns+=1
	print("火线/蒸汽边界掉头重试=",turns)

func reload_scene() -> void:
	var anchors: Array = kiln.anchors()
	var roads: Array = kiln.route_records()
	var warned: Array = kiln.hazard_records()
	kiln.queue_free()
	await process_frame
	kiln=Scene.instantiate()
	kiln.set_low_detail(true)
	kiln.set_night(1.0)
	kiln.set_focus(ORIGIN+Ring.EYE)
	root.add_child(kiln)
	kiln.set_process(false)
	await physics_frame
	expect(kiln._tier==0 and not kiln._rice_steam.visible and kiln._night_amount==1.0,"重载预设")
	expect(kiln.anchors()==anchors and kiln.route_records()==roads and kiln.hazard_records()==warned,"重载契约")
	print("释放重建：挂点、路线、警戒与预设已比对")

func sight() -> void:
	kiln.set_low_detail(false)
	kiln.set_focus(ORIGIN+Ring.FORK.x*Vector3.RIGHT)
	var probe_root := Node3D.new()
	root.add_child(probe_root)
	probe_root.position=ORIGIN
	# 临时层只含实际可见实体，避免用粗碰撞包围盒判定遮挡。
	for key in ["CalderaGround","DragonKilnsAndBasalt","Celadon","KilnFire","RaftersAndBrickCourses","RouteInlays","FlagstoneRoad","DistantPaving","FaultHeat"]:
		var mesh: MeshInstance3D = kiln._local.get_node(key)
		var body := StaticBody3D.new()
		body.name=key
		body.collision_layer=POTTERY if key=="Celadon" else MASONRY if key=="DragonKilnsAndBasalt" else PROBE
		body.collision_mask=0
		probe_root.add_child(body)
		var collider := CollisionShape3D.new()
		collider.shape=mesh.mesh.create_trimesh_shape()
		collider.shape.backface_collision=true
		collider.disabled=not mesh.is_visible_in_tree()
		body.add_child(collider)
	await physics_frame
	contacts()
	vent_edges()
	frame_subjects()
	guides(false)
	approach(false)
	clearance()
	kiln.set_low_detail(true)
	for body in probe_root.get_children():
		body.get_child(0).disabled=not kiln._local.get_node(NodePath(body.name)).is_visible_in_tree()
	await physics_frame
	guides(true)
	approach(true)
	clearance()
	probe_root.queue_free()

func contacts() -> void:
	var markers := PackedVector2Array(Tea.ENDS)
	for m in Tea.STATIONS: markers.append(Tea.station(m))
	for q in markers:
		var foot := Ring.at(q)
		for h in [-0.08,0.08]:
			cross_section(foot+Vector3.UP*h,MASONRY,0.45,0.58 if q in Tea.ENDS else 0.53)
		expect(kiln.blocked(ORIGIN+foot),"灯座缺阻挡")
	var tray: Vector3 = kiln._rice_steam.position
	for x in [-1.12,1.12]:
		for z in [-0.42,0.42]:
			var leg := Ring.at(Tea.TABLE+Vector2(x,z))
			for h in [-0.08,0.08]:
				cross_section(leg+Vector3.UP*h,POTTERY,0.121,0.174)
			var joint := Vector3(leg.x,tray.y-0.155,leg.z)
			cross_section(joint,MASONRY,0.07,0.11)
	for s in [-1,1]:
		var bowl: Vector3 = tray+Vector3(s*0.72,0,-0.045)
		cross_section(bowl+Vector3.UP*0.005,MASONRY if s<0 else POTTERY,0.089,0.112)
		# 粗陶与桌面同批次，从板材内部向上，避免将先碰到的圈足斜壁当作板面。
		for side in [-1,1]:
			var p: Vector3 = ORIGIN+bowl+Vector3.RIGHT*0.1*side
			var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(p-Vector3.UP*0.04,p+Vector3.UP*0.018,MASONRY))
			expect(not deck.is_empty() and absf(deck.position.y-p.y)<0.005,"器足下无桌面 "+str(p)+" "+str(deck.get("position")))
	for spec in Rim.FINS:
		var p := ORIGIN+Ring.at(spec[0])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*34,p,MASONRY))
		expect(not hit.is_empty() and hit.position.y>p.y+spec[2]*0.65 and kiln.blocked(p),"断岩缺顶或无阻挡 "+str(spec[0]))
	print("实体网格剖检：7灯座、2矮盏、4桌脚地上地下及上榫、2碗脚桌面、11岩冠")

func cross_section(p: Vector3,mask: int,minimum: float,maximum: float) -> void:
	var start := ORIGIN+p
	for signum in [-1,1]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+Vector3.RIGHT*signum*(maximum+0.01),mask))
		var distance := -1.0 if hit.is_empty() else start.distance_to(hit.position)
		expect(distance>=minimum and distance<=maximum,"剖面半径 "+str(p)+" "+str(distance))

func vent_edges() -> void:
	var rim := Rim.new()
	var n := 0
	for i in 28:
		var a := rim._lip(i)
		var b := rim._lip(i+1)
		var sides := [[a[0],b[0]],[b[2],a[2]]]
		if i==0: sides.append_array([[a[1],a[0]],[a[2],a[1]]])
		if i==27: sides.append_array([[b[0],b[1]],[b[1],b[2]]])
		for edge in sides:
			var mid: Vector3 = (edge[0]+edge[1])*0.5
			mid.y=Ring.height(Vector2(mid.x,mid.z))+0.05
			var offset: Vector3 = (edge[0]-edge[1]).cross(Vector3.UP).normalized()*0.06
			var result := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				ORIGIN+mid-offset,ORIGIN+mid+offset,MASONRY))
			expect(not result.is_empty(),"火口低视角露底 "+str(mid))
			n+=1
	print("火口离地5cm内外侧和断端横剖=",n)

func guides(low: bool) -> void:
	for key in ["fork","return"]:
		var eye: Vector3 = Views.VIEWS[key][0]
		var aim := Ring.at(Tea.station(Tea.STATIONS[0 if key=="fork" else -1]),3.07)
		var pixel := Views.pixel(aim,key)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+eye,ORIGIN+aim,ALL_FACES))
		var label: String = "未命中" if hit.is_empty() else hit.collider.name
		print("小屏投影 ",key," 低配=",low," ",pixel," 首个表面=",label)
		expect(Rect2(6,6,308,168).has_point(pixel) and label=="KilnFire","青盏首视线 "+key)

func approach(low: bool) -> void:
	var path: PackedVector2Array = Ring.paths()[3].points
	var lamps := PackedVector3Array()
	for i in Tea.STATIONS.size():
		var h := 2.46 if i in Tea.TURNS else 1.75
		lamps.append(Ring.at(Tea.station(Tea.STATIONS[i]),h+0.61))
	for q in Tea.ENDS: lamps.append(Ring.at(q,1.55))
	for direction in [1,-1]:
		if direction<0: path.reverse()
		var readable := 0
		var count := 0
		var cut := 0
		var missing := PackedVector2Array()
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			var tangent := (b-a).normalized()
			var steps := ceili(a.distance_to(b))
			for j in steps:
				var q := a.lerp(b,float(j)/steps)
				var actor := Ring.at(q,1.55)
				var eye := Ring.at(q,3.2)-Vector3(tangent.x,0,tangent.y)*4.6
				var aim := Ring.at(q+tangent*5.4,1.35)
				var blocker := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+eye,ORIGIN+actor,ALL_FACES))
				if not blocker.is_empty(): cut+=1
				var found := false
				for lamp in lamps:
					if lamp.distance_to(actor)>24.0: continue
					if not Rect2(5,5,310,170).has_point(Views.project(lamp,eye,aim)): continue
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+eye,ORIGIN+lamp,ALL_FACES))
					if not hit.is_empty() and hit.collider.name=="KilnFire" and hit.position.distance_to(ORIGIN+lamp)<0.63:
						found=true
						break
				if found: readable+=1
				else:
					if missing.is_empty():
						var end := lamps[-1 if direction>0 else -2]
						var stop := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+eye,ORIGIN+end,ALL_FACES))
						print("首盲点=",q," 相机=",eye," 目标=",end," 像位=",Views.project(end,eye,aim),
							" 表面=",stop.collider.name if not stop.is_empty() else "无"," 坐标=",stop.get("position",ORIGIN)-ORIGIN)
					missing.append(q)
				count+=1
		print("跟随镜头低配=",low," 方向=",direction," 24m盏芯可见=",readable,"/",count," 角色遮挡=",cut,
			" 未见处=",missing)
		expect(cut==0 and readable==count,"跟随镜头灯标或人物净空")

func frame_subjects() -> void:
	var tray: Vector3 = kiln._rice_steam.position
	var food_camera: Vector3 = Views.VIEWS.meal[0]
	for signum in [-1,1]:
		var p: Vector3 = tray+Vector3(signum*0.72,0.38,-0.045)
		var point := Views.pixel(p,"meal")
		var contact := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+food_camera,ORIGIN+p,ALL_FACES))
		var delta := -1.0 if contact.is_empty() else p.distance_to(contact.position-ORIGIN)
		print("分饭近景投影=",point," 目标米=",p," 遮挡偏差米=",delta)
		expect(delta>=0 and delta<0.13 and Rect2(18,18,284,144).has_point(point),"分饭桌遮挡")
	var camera: Vector3 = Views.VIEWS.flow[0]
	var flow: MeshInstance3D = kiln._local.get_node("FaultHeat")
	var data := flow.mesh.surface_get_arrays(0)
	var coords: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var hits := 0
	var samples := 0
	var central := 0
	var center := Vector2.ZERO
	var target := Vector3.ZERO
	for j in range(0,coords.size(),4):
		if coords[j].z> -95 or maxf(colors[j].r,colors[j+2].r)<0.65: continue
		var p := (coords[j]+coords[j+1]+coords[j+2])/3.0
		var point := Views.pixel(p,"flow")
		samples+=1
		if not Rect2(2,2,316,176).has_point(point): continue
		var q := p+(p-camera).normalized()*0.02
		var contact := space.intersect_ray(PhysicsRayQueryParameters3D.create(ORIGIN+camera,ORIGIN+q,ALL_FACES))
		if contact.is_empty() or contact.collider.name!="FaultHeat": continue
		if p.distance_to(contact.position-ORIGIN)>0.06: continue
		center+=point
		target+=p
		hits+=1
		if Rect2(112,63,96,54).has_point(point): central+=1
	print("熔流热缝三角中心可见=",hits,"/",samples," 中央区=",central,
		" 投影均点=",center/maxi(1,hits)," 平均目标米=",target/maxi(1,hits))
	expect(hits>=25 and central>=8,"熔流被岸岩遮蔽")

func clearance() -> void:
	var probes := 0
	var path: PackedVector2Array = Ring.paths()[3].points
	for j in range(1,path.size()):
		var a := path[j-1]
		var b := path[j]
		var steps := ceili(a.distance_to(b)/0.25)
		for k in range(steps+1):
			for offset in [-1.58,0.0,1.58]:
				var q: Vector2 = a.lerp(b,float(k)/steps)+(b-a).normalized().orthogonal()*offset
				var p := ORIGIN+Ring.at(q)
				var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.19,p+Vector3.UP*2.35,ALL_FACES)
				var hit := space.intersect_ray(ray)
				expect(hit.is_empty(),"视觉净空 "+str(q)+" "+str(hit.get("position")))
				probes+=1
	print("支路可见面净空射线=",probes)
