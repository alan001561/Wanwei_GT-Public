extends Node3D
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Slot := preload("27_slot.gd")
const Hud := preload("27_hud.gd")
const Travel := preload("27_travel.gd")
const Sound := preload("27_soundscape.gd")
const Controls := preload("27_input.gd")
const Review := preload("27_review.gd")
@onready var zone := $Garden
@onready var camera: Camera3D=$"27_跟随"
@onready var pivot: Node3D=$"27_脚下"
@onready var guest: Node3D=$"27_脚下/27_来客挂点"
@onready var ambient: Environment=$"27_空气".environment
@onready var light: DirectionalLight3D=$"27_透隙光"
var hud:=Hud.new()
var audio:=Sound.new()
var controls:=Controls.new()
var travel: Travel
var slot:=Slot.new()
var p:=G.ORIGIN
var yaw:=0.
var pitch:=.057
var distance:=5.75
var night:=0.
var low:=false
var near: Dictionary={}
var ready_to_play:=false
var pivot_empty:=true
var actor_clips:={}
var actor_player: AnimationPlayer
var actor_busy:=0.
var velocity:=Vector3.ZERO
var facing:=Vector3.FORWARD
var walked:=0.
var footsteps:=0.
var bob:=0.
var camera_length:=5.75
var lens_exclusions: Array[RID]=[]
var lens_gates:={}
var lens_shades: Array[CollisionShape3D]=[]
var cloth_shapes: Array[ConcavePolygonShape3D]=[]
var eye:=Vector3.ZERO
var since_saved:=0.
var dirty:=false
var off_focus:=false
var test_mode:=false
var test_label:=""
var reviewing:=false
var last_cmd:=""
var last_result: Dictionary={}
var saved_once:=false
var leaving:=false
var turn_until:=0.
var turn_goal:=0.

func _ready() -> void:
	var args:=OS.get_cmdline_user_args()
	reviewing=("--27-visual" in args or "--27-profile" in args or "--27-contact" in args)
	if test_mode or reviewing or "--27-smoke" in args:
		slot=Slot.new(test_label if test_mode and test_label!="" else "visit_"+str(int(Time.get_unix_time_from_system()))+"_"+str(Time.get_ticks_usec()))
	travel=Travel.new(zone.land,zone.geometry.sites)
	controls.demo=self
	Input.joy_connection_changed.connect(_device_changed)
	audio.name="27_声场"
	add_child(audio)
	hud.name="27_来客手札"
	hud.demo=self
	$"27_手札".add_child(hud)
	var info:=slot.load_to(zone)
	p=info.p
	yaw=info.yaw if info.exists else .082
	facing=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	apply_night(info.night)
	apply_detail(info.low)
	audio.silence(info.mute)
	pivot.position=p
	eye=p+Vector3.UP*1.52
	zone.set_focus(p)
	fit_lens_surfaces()
	update_camera(.03,true)
	near=zone.site_at(p,facing)
	ready_to_play=true
	if reviewing:
		var review:=Review.new()
		review.demo=self
		add_child(review)
	elif info.exists:
		hud.toast("手札已接续。" if not slot.repaired else "已恢复手札中可用的记录。")
	if "--27-smoke" in args:
		for i in 18:await get_tree().process_frame
		print("独立启动　入口 ",p,"　手札 ",hud.is_inside_tree(),"　音路 ",audio.players.size(),"　试玩输入 ",ready_to_play)
		depart()

func apply_night(v: float) -> void:
	night=clampf(v,0.,1.)
	zone.set_night(night)
	ambient.ambient_light_color=Color("c3dcd8").lerp(Color("80a8b3"),night)
	ambient.ambient_light_energy=lerpf(.83,.57,night)
	ambient.background_color=Color("18393c").lerp(Color("101f2b"),night)
	ambient.fog_light_color=Color("477579").lerp(Color("203542"),night)
	ambient.fog_density=lerpf(.0029,.0042,night)
	light.light_energy=lerpf(1.16,.48,night)
	light.light_color=Color("ffdfb6").lerp(Color("a2bddb"),night)

func apply_detail(value: bool) -> void:
	low=value
	zone.set_low_detail(low)
	light.shadow_enabled=not low
	camera.far=548. if low else 880.

func attach_guest(actor: Node3D,clips: Dictionary={}) -> void:
	if not actor or actor.get_parent()!=null or not pivot_empty:return
	guest.add_child(actor)
	actor_clips=clips.duplicate()
	var players:=actor.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():actor_player=players[0]
	pivot_empty=false
	motion_clip("idle")

func motion_clip(label: String) -> void:
	if not actor_player or not actor_clips.has(label):return
	var clip: String=actor_clips[label]
	if actor_player.has_animation(clip) and actor_player.current_animation!=clip:actor_player.play(clip,.146)

func save_local(show: bool=true) -> bool:
	var yes:=slot.store(zone,p,yaw,night,low,audio.muted)
	if yes:
		dirty=false
		since_saved=0.
		saved_once=true
	if show:hud.toast("手札已记下，下一次从这里继续。" if yes else "当前无法写入本地记录，请走到平地再试。",yes)
	return yes

func clear_controls() -> void:
	controls.clear()
	velocity=Vector3.ZERO
	turn_until=0.

func _device_changed(_id: int,_connected: bool) -> void:
	clear_controls()

func depart(code: int=0) -> void:
	if leaving:return
	leaving=true
	ready_to_play=false
	clear_controls()
	await audio.drain()
	get_tree().quit(code)

func _notification(what: int) -> void:
	if not ready_to_play:return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		off_focus=true
		clear_controls()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		travel.halt()
		if not test_mode and not reviewing and dirty:save_local(false)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		off_focus=false
		clear_controls()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:
		if not test_mode and not reviewing:save_local(false)
		depart()

func _input(event: InputEvent) -> void:
	if ready_to_play and not reviewing:controls.accept(event)

func lens_surface(mesh: ArrayMesh) -> ConcavePolygonShape3D:
	# 直接展开原索引，避免为只做背面回缩的布景再常驻一份拾取用三角树。
	var arrays:=mesh.surface_get_arrays(0)
	var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var expanded:=PackedVector3Array()
	expanded.resize(index.size())
	for i in index.size():expanded[i]=points[index[i]]
	var surface:=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(expanded)
	return surface

func fit_lens_surfaces() -> void:
	# 仅用于镜头的背面检测。屋瓦、悬梁与主根直接复用三角面，不用缩小柜体避让。
	var shells:=StaticBody3D.new()
	shells.name="27_外檐和根背"
	shells.position=G.ORIGIN
	shells.collision_layer=4
	shells.collision_mask=0
	add_child(shells)
	var selected:={}
	for entry in zone.geometry.pieces:
		var key: String=entry[0]
		var stone:=key.begins_with("valley_") or key.begins_with("bowl_")
		var road:=key.begins_with("arbor_") or key.begins_with("tale_") or key.begins_with("halt_")
		var room:=key.begins_with("house_") and (key.ends_with("_tiles") or key.ends_with("_frame") or key.ends_with("_windows"))
		if not (stone or road or room or key in ["heartwood","gallery","wheel","welcome","drawers","working_cabinet","bed_frame","guide","tea_fire"]):continue
		if not selected.has(key):
			selected[key]=lens_surface(zone.art.asset(key))
		var part:=CollisionShape3D.new()
		part.shape=selected[key]
		part.name="27_"+key+"_"+str(shells.get_child_count())
		part.position=G.vec(entry[1])
		part.rotation.y=entry[2]
		part.scale=Vector3.ONE*float(entry[3])
		shells.add_child(part)
	# 止步线是脚下的交互界限。镜头受后方实木收束门约束，开口时连同该门撤掉。
	var gate_mesh:=lens_surface(zone.art.asset("terminus"))
	for id in zone.art.gates:
		var door: Node3D=zone.art.gates[id][0]
		var wall: StaticBody3D=zone.art.gates[id][1].get_parent()
		lens_exclusions.append(wall.get_rid())
		var part:=CollisionShape3D.new()
		part.name="27_收束门_"+id
		part.shape=gate_mesh
		part.transform=door.transform*Transform3D(Basis.IDENTITY,Vector3(0,0,-1.32))
		part.disabled=zone.land.enabled[id]
		shells.add_child(part)
		lens_gates[id]=part
	for i in 3:
		cloth_shapes.append(lens_surface(zone.art.asset("shade_"+str(i))))
	for i in 8:
		var part:=CollisionShape3D.new()
		part.name="27_帘面_"+str(i)
		part.position=G.vec(site("plot",i).p)
		part.shape=cloth_shapes[zone.garden.state.plots[i].shade]
		shells.add_child(part)
		lens_shades.append(part)

func sync_lens() -> void:
	for id in lens_gates:
		var seal: CollisionShape3D=lens_gates[id]
		if seal.disabled!=zone.land.enabled[id]:seal.disabled=zone.land.enabled[id]
	if p.distance_squared_to(G.ORIGIN)>55.*55.:return
	for i in lens_shades.size():
		var cloth:=cloth_shapes[zone.garden.state.plots[i].shade]
		if lens_shades[i].shape!=cloth:lens_shades[i].shape=cloth

func update_camera(dt: float,snap: bool=false) -> void:
	sync_lens()
	pitch=clampf(pitch,-.5,.99)
	var ahead:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var boom:=(-ahead*cos(pitch)+Vector3.UP*sin(pitch)).normalized()
	var at:=p+Vector3.UP*(1.55+.022*bob)
	if snap or at.distance_to(eye)>2.2:eye=at
	else:eye=eye.lerp(at,1.-exp(-dt*21.))
	var desired:=distance
	var space:=get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(eye,eye+boom*distance,7,lens_exclusions)
	query.hit_back_faces=true
	query.hit_from_inside=true
	for offset in [Vector3.ZERO,right*.196,-right*.196,Vector3.UP*.183,Vector3.DOWN*.13]:
		var start: Vector3=eye+offset
		query.from=start
		query.to=start+boom*distance
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():desired=minf(desired,maxf(.12,start.distance_to(hit.position)-.204))
	# 五条平行射线之外，核对眼位到近裁面四角的收口视锥，防止细竿、帘缘从斜角切入。
	var viewport:=get_viewport().get_visible_rect().size
	var half_y:=camera.near*tan(deg_to_rad(camera.fov*.5))
	var half_x:=half_y*maxf(19.5/9.,viewport.x/maxf(1.,viewport.y))
	var edge_x:=right*half_x
	var edge_y:=boom.cross(right)*half_y
	query.from=eye
	for corner in [edge_x+edge_y,edge_x-edge_y,-edge_x+edge_y,-edge_x-edge_y]:
		query.to=eye+boom*(desired-camera.near)+corner
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():desired=minf(desired,maxf(.12,boom.dot(hit.position-eye)-.155))
	if desired<camera_length or snap:camera_length=desired
	else:camera_length=lerpf(camera_length,desired,1.-exp(-dt*7.8))
	camera.position=eye+boom*camera_length
	camera.look_at(eye-boom*.2,Vector3.UP)
	if not pivot_empty:guest.visible=camera_length>.64

func site(kind: String,index: int=0) -> Dictionary:
	return zone.lookup.get("27_rootvault.%s.%02d"%[kind,index],{})

func suggestion() -> Dictionary:
	var f=zone.garden
	if not f.state.held.is_empty():
		var origin: int=f.state.held.get("from_bed",-1)
		if origin>=0 and f.state.plots[origin^1].herb<0:return site("plot",origin^1)
		for k in 8:
			if k!=origin and f.state.plots[k].herb==-1:return site("plot",k)
		if origin>=0 and f.state.plots[origin].herb<0:return site("plot",origin)
	if f.sum_of("shared")>0 and f.state.endings==0:return site("return")
	if f.sum_of("tea")>0:return site("share",1)
	if f.sum_of("leaf")>0:return site("brew",1)
	if f.total()>=f.CAP:return site("store")
	for k in 8:
		var bed: Dictionary=f.state.plots[k]
		if bed.herb!=-1 and bed.age>=1.:
			if f.total()+f.estimate(bed)>f.CAP:return site("store")
			return site("plot",k)
	var selected: int=f.state.selected
	if f.state.bag.cuts[selected]+f.state.bag.seeds[selected]>0:
		for k in 8:
			if f.state.plots[k].herb==-1:return site("plot",k)
	elif f.sum_of("cuts")+f.sum_of("seeds")>0:
		return site("stock",selected)
	for k in 8:
		if f.state.plots[k].herb!=-1:return site("plot",k)
	return site("stock",f.state.selected)

func target_point() -> Vector3:
	if travel.travelling:return travel.goal
	return G.ORIGIN+G.vec(suggestion().access)

func waymark() -> Vector3:
	if travel.travelling and travel.next<travel.follow.size():
		return travel.follow[travel.next]
	return target_point()

func target_name() -> String:
	if travel.travelling:return "循灯 · "+travel.title
	var target:=suggestion()
	match target.kind:
		"stock":return "采种或分株 · "+zone.garden.label(target.i)
		"brew":return "去石坪小灶煎一盏茶"
		"share":return "把茶带回空席"
		"return":return "灯已点亮 · 自由游圃或归程"
		"store":return "背篓余位不足 · 去阴干楼寄存"
		"plot":
			var bed: Dictionary=zone.garden.state.plots[target.i]
			if not zone.garden.state.held.is_empty() and bed.herb<0:
				return "移栽"+zone.garden.label(zone.garden.state.held.herb)+" · "+target.title
			if bed.herb<0:return "配土栽苗 · "+target.title
			if bed.dry:return "收回干叶留种 · "+target.title
			return ("采收新叶" if bed.age>=1. else "调帘引泉，等叶舒展")+" · "+target.title
	return target.title

func place_name() -> String:
	for room in zone.geometry.rooms:
		var q: Vector3=(p-G.ORIGIN-G.vec(room.center)).rotated(Vector3.UP,-room.rot)
		if absf(q.x)<room.width*.5 and absf(q.z)<room.depth*.5 and absf(q.y)<2.:return room.name
	if p.distance_to(G.ORIGIN)<59.:return "盘根药圃" if p.y<G.ORIGIN.y+1 else "穿柜廊"
	for k in zone.geometry.pads:
		if p.distance_to(G.ORIGIN+G.vec(zone.geometry.pads[k][0]))<45.:return zone.geometry.pads[k][2]
	var center:=p-G.ORIGIN
	if absf(center.x)>absf(center.z):return "濛苔西道" if center.x<0. else "听铃东栈"
	return "垂须北岭" if center.z<0. else "向暖南坡"

var aim_after:=Vector3.INF
func start_walk(target: Dictionary) -> void:
	hud.open=false
	clear_controls()
	if target.is_empty():return
	var caption: String=target.title if target.kind!="stock" else zone.garden.label(target.i)
	if target.kind=="wild":caption=target.title.trim_suffix("母株")+zone.garden.label(target.herb)
	aim_after=G.ORIGIN+G.vec(target.p)
	travel.lead_to(p,target,caption)
	if not travel.travelling:face_target()

func find_wild_herb(index: int) -> void:
	var best:={}
	var cost:=INF
	for target in zone.geometry.sites:
		if target.kind!="wild" or target.herb!=index:continue
		var d:=p.distance_to(G.ORIGIN+G.vec(target.access))
		if zone.garden.state.wait.get(target.id,0.)>zone.garden.state.clock:d+=9000.
		if d<cost:
			cost=d
			best=target
	start_walk(best)

func face_target() -> void:
	if aim_after.is_finite():
		var forward:=aim_after-p
		forward.y=0.
		if forward.length()>.025:
			facing=forward.normalized()
			turn_goal=atan2(-facing.x,-facing.z)
			turn_until=.68
		aim_after=Vector3.INF
	near=zone.site_at(p,facing)

func do_action(key: String) -> void:
	if near.is_empty():
		hud.toast("靠近植株、栽培畦或案台再动手。")
		return
	travel.halt()
	var action: String=zone.garden.primary(near)
	if key=="secondary":
		action={"wild":"divide","stock":"divide","plot":"shade","return":"share","store":"fetch","soil":"mix"}.get(near.kind,"")
	if key=="tertiary":
		action={"wild":"inspect","stock":"inspect","plot":"water","store":"fetch_leaf"}.get(near.kind,"")
	if key in ["lift","soil","border"]:action=key if near.kind=="plot" else ""
	if not action:return
	var ticket: String=zone.garden.LOCAL_TICKET+str(zone.garden.state.visit_serial+1)
	var prior: Dictionary=zone.snapshot() if action=="finish" else {}
	var result: Dictionary=zone.interact_27(near.id,action,p,ticket)
	if action=="finish" and result.ok and not save_local(false):
		zone.restore(prior)
		result=zone.garden.reply(false,"手札未写入，暂留圃中。可在归程门重试。")
	last_result=result
	audio.play(result.fx)
	hud.toast(result.line,result.ok,5.7 if near.kind=="story" else 3.2)
	if result.ok:
		dirty=true
		actor_busy=.55
		motion_clip(action)
		if action=="back":
			aim_after=Vector3.INF
			travel.plan(p,"A","迎香坪")
		elif action=="finish":
			dirty=false
			hud.summary=true
			clear_controls()
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		elif result.fx in ["tea","share","plant","harvest","lift","drawer"]:save_local(false)

func cycle() -> void:
	var s: Dictionary=zone.garden.state
	for i in range(1,13):
		var k: int=(s.selected+i)%12
		if s.bag.seeds[k]+s.bag.cuts[k]>0:
			s.selected=k
			s.use_cut=s.bag.cuts[k]>0
			dirty=true
			hud.toast("选中"+zone.garden.label(k)+("的分苗" if s.use_cut else "的种子"))
			return
	hud.toast("背篓里还没有种苗。")

func command(cmd: String) -> void:
	if not ready_to_play or cmd=="":return
	last_cmd=cmd
	if hud.summary:
		if cmd in ["continue","back","primary"]:
			hud.summary=false
			clear_controls()
		if cmd=="quit" and not test_mode:depart()
		return
	if cmd.begins_with("tab_"):
		hud.show_tab(int(cmd.right(1)))
		return
	if cmd.begins_with("row_"):
		hud.row=clampi(int(cmd.trim_prefix("row_")),0,hud.row_count()-1)
		return
	if cmd.begins_with("room_"):
		var index:=int(cmd.trim_prefix("room_"))
		if index>=0 and index<zone.geometry.rooms.size():start_walk(site(zone.geometry.rooms[index].action))
		return
	if cmd.begins_with("stop_"):
		var index:=int(cmd.trim_prefix("stop_"))
		if travel.stops.has(index):start_walk(travel.stops[index])
		return
	if cmd.begins_with("route_"):
		var key:=cmd.right(1)
		hud.open=false
		clear_controls()
		aim_after=Vector3.INF
		travel.plan(p,key,"迎香坪" if key=="A" else hud.NAMES["WENS".find(key)])
		return
	match cmd:
		"back","exit_book":
			if hud.open:hud.open=false
			elif travel.travelling:travel.halt()
			elif Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			elif cmd=="back":hud.show_tab(4)
			clear_controls()
		"book","map","help":
			if hud.open and (cmd=="book" or (cmd=="map" and hud.tab==3) or (cmd=="help" and hud.tab==4)):
				hud.open=false
				clear_controls()
			else:
				hud.show_tab({"book":0,"map":3,"help":4}[cmd])
				audio.play("paper")
		"select_seed","select_cut":
			zone.garden.state.selected=hud.row
			zone.garden.state.use_cut=cmd=="select_cut"
			dirty=true
			hud.open=false
			hud.toast("已选"+zone.garden.label(hud.row))
		"map_zoom":hud.set_map(0 if hud.map_mode==1 else 1)
		"map_world":hud.set_map(0)
		"map_stops":hud.set_map(0 if hud.map_mode==2 else 2)
		"map_next":hud.set_map((hud.map_mode+1)%3)
		"page_up","page_down":
			hud.row=posmod(hud.row+(-4 if cmd=="page_up" else 4),hud.row_count())
		"column_prev","column_next":
			var offset:=4 if hud.tab==1 else 6
			hud.row=posmod(hud.row+(-offset if cmd=="column_prev" else offset),hud.row_count())
		"find_herb":start_walk(site("stock",hud.row))
		"find_wild":find_wild_herb(hud.row)
		"find_story":start_walk(site("story",hud.row))
		"find_bed":start_walk(site("plot",hud.row))
		"home":start_walk(site("return"))
		"guide":
			if travel.travelling:
				travel.halt()
				hud.toast("已停下。")
			else:start_walk(suggestion())
		"night":apply_night(0. if night>.5 else 1.);dirty=true
		"low":apply_detail(not low);dirty=true;hud.toast("轻量布景" if low else "精细布景")
		"tips":hud.guidance=not hud.guidance
		"mute":audio.silence(not audio.muted);dirty=true;hud.toast("已静音" if audio.muted else "已开声")
		"save":save_local()
		"cycle":cycle()
		"fast":controls.fast=not controls.fast
		"primary","secondary","tertiary","soil","lift","border":
			if not hud.open:do_action(cmd)

func _physics_process(delta: float) -> void:
	if not ready_to_play or reviewing:return
	zone.suspended=off_focus or hud.summary
	if off_focus or hud.open or hud.summary:return
	update_walk(minf(delta,.08))
	update_camera(delta)

func update_walk(dt: float) -> void:
	var manual:=controls.movement()
	var look:=controls.look()
	if not manual.is_zero_approx() or not look.is_zero_approx():turn_until=0.
	if turn_until>0:
		turn_until-=dt
		yaw=lerp_angle(yaw,turn_goal,1.-exp(-dt*7.78))
		pitch=lerpf(pitch,.205,1.-exp(-dt*6.77))
	yaw-=look.x*dt*2.4
	pitch+=look.y*dt*1.73
	if manual.length()>.09 and travel.travelling:travel.halt()
	var dir:=Vector3(manual.x,0,manual.y).rotated(Vector3.UP,yaw)
	var fast:=controls.running()
	var target_speed:=8.7 if fast else 4.34
	var auto:=travel.travelling
	if auto:
		dir=travel.steer(p,dt)
		if travel.travelling:
			var outside:=p.distance_to(G.ORIGIN)>56.
			target_speed=13.8 if outside else 4.78
			yaw=lerp_angle(yaw,atan2(-dir.x,-dir.z),1.-exp(-dt*4.2))
			if absf(pitch-.17)>.074:pitch=lerpf(pitch,.17,dt*2.)
		else:
			dir=Vector3.ZERO
			velocity=Vector3.ZERO
			face_target()
			if travel.note!="":hud.toast(travel.note)
	var prev:=p
	var control:=1.-exp(-dt*(17.8 if dir.length()>.06 else 23.))
	velocity=velocity.lerp(dir*target_speed,control)
	if velocity.length()<.025:velocity=Vector3.ZERO
	if auto and travel.travelling:
		var remain: Vector3=travel.follow[travel.next]-p
		remain.y=0.
		velocity=dir*minf(target_speed,minf(remain.length()/maxf(.0001,dt),maxf(velocity.length(),.82)))
	if velocity!=Vector3.ZERO:p=zone.land.move(p,velocity*dt)
	var dist:=p.distance_to(prev)
	if dist>.0001:
		walked+=dist
		footsteps+=dist
		dirty=true
		facing=(p-prev).normalized()
		facing.y=0.
		facing=facing.normalized()
		bob=sin(walked*3.64)
		if footsteps>(1.45 if velocity.length()>6. else .91):
			footsteps=0.
			audio.step(p.y>G.ORIGIN.y+.34 and p.distance_to(G.ORIGIN)<65.)
	else:
		bob=lerpf(bob,0.,control)
		if not auto and turn_until<=0.:
			facing=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	pivot.position=p
	pivot.rotation.y=lerp_angle(pivot.rotation.y,atan2(-facing.x,-facing.z),1.-exp(-dt*14.))
	actor_busy-=dt
	if actor_busy<=0.:motion_clip("idle" if dist<.0001 else "run" if velocity.length()>6. else "walk")
	zone.set_focus(p)
	near=zone.site_at(p,facing)
	audio.move(p-G.ORIGIN)
	since_saved+=dt
	if dirty and since_saved>45. and not test_mode:save_local(false)
