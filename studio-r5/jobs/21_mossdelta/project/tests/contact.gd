extends SceneTree
## 本组只跑无窗口空间检查。需总控另行排期并手动传 --r5-capture 才会写图。
const Main = preload("res://demo/21_guest.tscn")
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const O := Land.O
const POS := [
	["01_入口远景",Vector3(.24,2.78,4.3),Vector3(0.,2.73,-56.)],
	["02_下笼近景",Vector3(-2.8,-.18,-18.56),Vector3(-.9,-1.69,-21.8)],
	["03_回水中景",Vector3(8.,1.1,-45.3),Vector3(1.05,-1.73,-51.4)],
	["04_滩水分界",Vector3(-2.2,1.13,-33.5),Vector3(2.9,-1.58,-40.2)],
	["05_蒸棚门口",Vector3(23.24,2.62,-51.1),Vector3(23.,1.63,-58.75)],
	["06_最差转角",Vector3(25.72,2.04,-60.37),Vector3(22.04,1.65,-58.7)],
	["07_桥上回望",Vector3(-2.9,5.28,-76.82),Vector3(-1.,8.,-130.)],
	["08_桥下分层",Vector3(9.,-1.61,35.),Vector3(9.,-.71,40.)],
	["09_归席",Vector3(-.23,1.72,5.5),Vector3(-3.34,1.04,7.73)],
	["10_食材细节",Vector3(23.45,2.28,-57.93),Vector3(23.,1.53,-59.26)]
]
var guest
var shots:=0
var errors:=0
var tested:=0
var falls_sight:=0
var where:=""
var capture:=false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	capture="--r5-capture" in OS.get_cmdline_user_args()
	if capture and DisplayServer.get_name()=="headless":
		print("无图形后端，取消截图。不会写入空图。")
		quit(2)
		return
	if capture:
		where="res://tests/.21takes/take_%s_%d/"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
		if DirAccess.make_dir_recursive_absolute(where)!=OK:quit(2);return
	guest=Main.instantiate()
	guest.test_mode=true
	guest.get_node("Audio").voices_enabled=false
	root.add_child(guest)
	guest.set_physics_process(false)
	guest.zone.set_physics_process(false)
	guest.audio.quiet(true)
	guest.hud.visible=false
	await physics_frame
	await physics_frame
	# 保持演示的实际开局镜位，先检查三支落水的中腰是否被接入口实体挡住。
	for j in range(guest.zone.water.fall_positions.size()):
		var p:Vector3=O+guest.zone.water.fall_positions[j]+Vector3.UP*float([17.,24.,19.5][j])
		var query:=PhysicsRayQueryParameters3D.create(guest.view.position,p,1)
		var in_view:bool=guest.view.is_position_in_frustum(p)
		var clear:bool=guest.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		print("渡口实际镜位 | 第 ",j+1," 瀑，目标 ",p,"，视锥 ",in_view,"，无实体遮挡 ",clear)
		if in_view and clear:falls_sight+=1
	if falls_sight!=3:errors+=1
	for item in POS:
		var origin:Vector3=O+item[1]
		var point:Vector3=O+item[2]
		guest.zone.set_focus(origin)
		guest.view.position=origin
		guest.view.look_at(point,Vector3.UP)
		var visible:=0
		var farthest:=0.
		for t in [[false,0.,false,"甲_明"],[false,1.,false,"乙_暗"],[true,.32,false,"丙_轻"],[true,.32,true,"丁_丰"]]:
			guest.low_detail(t[0])
			guest.daylight(t[1])
			var v:Dictionary=guest.zone.snapshot()
			v.wet=t[2]
			# 仅限定机位的陈设对照，任务结算另由 verify 和 game 的实走检查证明。
			v.stage=6 if item[0].begins_with("09") else (5 if item[0].begins_with("10") else 1)
			v.packed=v.stage==6
			v.harvests=1 if v.stage>=3 else 0
			v.plates=1 if v.stage==6 else 0
			v.steam=3.6 if v.stage>=5 else 0.
			v.revision=v.stage
			if not guest.zone.restore(v): errors+=1
			guest.zone.court.animate(2.4,v.stage)
			var query:=PhysicsRayQueryParameters3D.create(origin,point,1)
			var hit:Dictionary=guest.get_world_3d().direct_space_state.intersect_ray(query)
			var obstruction:float=hit.position.distance_to(point) if not hit.is_empty() else 0.
			farthest=maxf(farthest,obstruction)
			tested+=1
			if not guest.view.is_position_in_frustum(point) or obstruction>1.01:
				errors+=1
				print("射线受阻 ",item[0]," ",t[3]," ",hit.collider.get_parent().name if not hit.is_empty() else "超出视锥")
			else:visible+=1
			if guest.zone.low!=t[0] or not is_equal_approx(guest.zone.catch.night,t[1]) or guest.zone.land.wet!=t[2]:
				errors+=1
				print("实际条件不匹配 ",item[0]," ",t[3])
			if capture:await still("21_"+str(item[0])+"_"+str(t[3]))
		print(item[0]," | 通过 ",visible," / 4，中心射线前景离目标最远 %.3f m"%farthest)
	if tested!=POS.size()*4:errors+=1
	print("机位 ",POS.size()," × 四组条件，实测 ",tested,"，实际截图 ",shots,"，异常 ",errors,"。角色外观与接触须待指定角色接入。")
	guest.audio.release_voices()
	guest.queue_free()
	await process_frame
	await create_timer(.11,true,false,true).timeout
	quit(0 if errors==0 and (not capture or shots==POS.size()*4) else 1)

func still(key:String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var pixels:Image=root.get_texture().get_image()
	if pixels==null or pixels.is_empty():errors+=1;return
	var lo:=1.
	var hi:=0.
	for y in range(2,pixels.get_height(),31):
		for x in range(2,pixels.get_width(),31):
			var light:=pixels.get_pixel(x,y).get_luminance()
			lo=minf(lo,light)
			hi=maxf(hi,light)
	if hi-lo<.022:
		print("疑似空帧，拒绝写入 ",key)
		errors+=1
		return
	if pixels.save_png(where+key+".png")!=OK:errors+=1;return
	shots+=1
