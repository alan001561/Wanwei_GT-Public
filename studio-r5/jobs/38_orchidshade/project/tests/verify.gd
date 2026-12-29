extends SceneTree

const Main=preload("res://demo/38_guest.tscn")
const Walk=preload("38_walk.gd")
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const Harvest=preload("res://districts/glass_deep/38_orchidshade/38_harvest.gd")
const Progress=preload("res://demo/38_progress.gd")
const O:=Land.ORIGIN
const NS:=Harvest.NS
const IDS:=["D37_38","D38_39","D38_43"]
const POS:=[Vector3(-2048,-264,-12064),Vector3(2048,-288,-12896),Vector3(736,-276,-10240)]
const OUT:=[Vector3.LEFT,Vector3.RIGHT,Vector3.BACK]
const PROFILE:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
var guest
var z
var walk
var results:=[]
var bad:=[]
var visits:=[]
var samples:=[]
var cells:={}
var unique:=0.
var crossings:=0
var start_time:=0
var peak_bytes:=0
var replay:=false
var bundle:={}
var counted_parts:=[]
var reverse_parts:=[]

func _initialize():
	call_deferred("_run")

func assert_case(condition:bool,name:String,details:String=""):
	results.append({"通过":condition,"项":name,"证据":details})
	print("通过  " if condition else "失败  ",name,"　",details)
	if not condition:
		bad.append(name)

func _run():
	start_time=Time.get_ticks_msec()
	guest=Main.instantiate()
	guest.test_mode=true
	root.add_child(guest)
	await physics_frame
	await physics_frame
	z=guest.zone
	walk=Walk.new(guest,root)
	print("花阴百果园　GT-D1.1-N　",Engine.get_version_info().string,"　显示驱动 ",DisplayServer.get_name())
	_contract()
	_seam_cases()
	await _physical()
	_inputs()
	_play()
	if walk.fail.is_empty():
		_saves()
		_cross()
	if walk.fail.is_empty():
		await _journey()
	if walk.fail.is_empty():
		_exit_case()
	if walk.fail!="":
		assert_case(false,"实走断点",walk.fail)
	peak_bytes=maxi(peak_bytes,OS.get_static_memory_usage())
	print("判定 ",results.size(),"　失败 ",bad.size(),"　逐步行走 ",snappedf(walk.distance,.001)," 米　模拟步数 ",walk.frames)
	print("方向轴输入事件 ",walk.move_events,"　无窗口进程静态内存峰值 ",OS.get_static_memory_peak_usage()," 字节")
	if not walk.timed.is_empty():
		print("控制步耗时抽样，不含真实图形帧　",walk.timing())
	_flush()
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if bad.is_empty() else 1)

func _contract():
	var missing:=[]
	for method in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		if not z.has_method(method):
			missing.append(method)
	assert_case(missing.is_empty(),"九个接口",str(missing))
	var tags:={}
	for p in z.anchors():
		if p.has("kind") and p.has("id") and p.has("position"):
			tags[p.id]=p.position
	var gates_ok:=true
	for i in 3:
		gates_ok=gates_ok and tags.get(IDS[i])==POS[i] and (z.get_node(IDS[i]).basis.z+OUT[i]).length()<.0001 and not z.gates[IDS[i]]
	assert_case(z.position==Vector3.ZERO and tags[NS+"spawn"]==O and tags[NS+"return"].distance_to(O)==7. and gates_ok,"岛内原点、三通口方向、出生与返回点","锚点 %d"%tags.size())
	var count:=0
	var addr_ok:=true
	for ix in range(56,72):
		for iz in range(8,24):
			var p:=Vector3(ix*256.-16384.,-228,iz*256.-16384.)
			addr_ok=addr_ok and Land.address(p)==Vector2i(ix,iz) and Land.inside(p-O)
			count+=1
	assert_case(addr_ok and count==256 and Land.address(Vector3(-.125,-228,-12288.25))==Vector2i(63,15) and not Land.inside(Vector3(2048,0,0)) and not Land.inside(Vector3(0,0,2048)) and Land.inside(Vector3(-2048,-452,-2048)) and not Land.inside(Vector3(0,132,0)),"寻址及半开地下边界","256 地址，未按面积充数")
	var free:=true
	for i in range(11):
		for j in range(48):
			var p:=O+Vector3(cos(j*TAU/48.),0,sin(j*TAU/48.))*(i*.4)
			if z.blocked(p) or not is_equal_approx(z.floor_height(p),O.y):
				free=false
	for i in range(21):
		for j in [-1.5,0.,1.5]:
			free=free and not z.blocked(O+Vector3(j,0,i*.4))
	assert_case(free,"四米安全盘及三米进出线","528 个圆盘样本、63 个通线样本")
	assert_case(z.floor_height(O+Vector3(1557,0,1207))==-INF and z.blocked(O+Vector3(1557,0,1207)) and z.floor_height(Vector3.INF)==-INF,"无可达面、非有限坐标")
	var check:bool=z.floor_height(O+z.land.bridge_over)==O.y+z.land.bridge_over.y and z.floor_height(O+z.land.bridge_under)==O.y
	assert_case(check and not z.blocked(O+z.land.bridge_over) and not z.blocked(O+z.land.bridge_under),"相同 XZ 的桥与桥下","上 %.4f，下 %.4f"%[z.floor_height(O+z.land.bridge_over),z.floor_height(O+z.land.bridge_under)])
	assert_case(z.blocked(O+Land.PEACH) and z.blocked(O+Vector3(4.99,0,-12.73)) and z.blocked(O+Vector3(9.26,0,-9.3)) and not z.blocked(O+Vector3(5,0,-7.5)),"干身、桌案、窗墙与敞门")
	assert_case(z.find_children("*","Camera3D",true,false).is_empty() and z.find_children("*","WorldEnvironment",true,false).is_empty(),"模块无相机和环境所有权")
	var checks:=0
	var botany:=true
	for ix in 8:
		for age in 3:
			var keys:="tree%d%d_"%[ix,age]
			var hook:Vector3=z.forms.hook(keys+"0","采摘接枝")
			for level in 3:
				var name:="%d%d_%d"%[ix,age,level]
				var trunk:Dictionary=z.forms.catalog["tree"+name]
				var fruit:Dictionary=z.forms.catalog["crop"+name]
				botany=botany and z.forms.hook("tree"+name,"采摘接枝")==hook and z.forms.catalog.has("bloom"+name)
				for stem in fruit.mounts:
					checks+=1
					botany=botany and trunk.mounts.get("结果枝"+stem.substr(1))==fruit.mounts[stem]
	assert_case(botany,"八种树、三树形、分档接枝与花果状态","逐梗核对 %d 次"%checks)
	assert_case(z.gallery.changes.peach.position==Land.PEACH+z.forms.hook("tree02_0","采摘接枝") and z.gallery.changes.pear.position==Land.PEAR+z.forms.hook("tree11_0","采摘接枝"),"手采果柄与实物分枝同位")

func _seam_error() -> String:
	var collision:ConcavePolygonShape3D=z.get_node("38_谷地/38_行走层").get_child(0).shape
	var actual:=collision.get_faces()
	var visible:Mesh=z.get_node("38_谷地/38_层理_deep_slate_01").mesh
	var arrays:=visible.surface_get_arrays(0)
	for i in 3:
		var id:String=IDS[i]
		var data=z.land.seams[id]
		var center:Vector3=POS[i]-O
		var along:=Vector3.RIGHT if i==2 else Vector3.BACK
		if z.get_node(id).position.distance_to(POS[i])>.00016:
			return id+" /锚点"
		for k in 5:
			var expected:=center+along*float(-6+3*k)
			if data.edge[k].p.distance_to(expected)>.00016 or data.edge[k].n!=Vector3.UP or data.edge[k].m!="deep_slate_01":
				return "%s /边口采样[%d]"%[id,k]
			for inward in [0.,16.]:
				var v:Vector3=expected-OUT[i]*inward
				var hit:=false
				var surface:=false
				var copy:=false
				for j in range(data.from,data.from+24):
					if z.land.triangles[j].distance_to(v)<.00016:
						hit=true
					if actual[j].distance_to(v)<.00016:
						copy=true
				for j in range(i*24,i*24+24):
					if arrays[Mesh.ARRAY_VERTEX][j].distance_to(v)<.00016 and arrays[Mesh.ARRAY_NORMAL][j].dot(Vector3.UP)>.99997:
						surface=true
				if not hit or not surface or not copy:
					return "%s /网格[%d] /内移%.0f 米"%[id,k,inward]
		for k in 7:
			var goal:Vector3=center+along*PROFILE[k].x+Vector3.UP*PROFILE[k].y
			if data.arch[k].distance_to(goal)>.00016:
				return "%s /顶拱[%d]"%[id,k]
		for j in range(1,17):
			var y:float=z.floor_height(POS[i]-OUT[i]*j)
			if absf(y-POS[i].y)>.00018:
				return "%s /内移%d 米 /路心坡度"%[id,j]
	return ""

func _seam_cases():
	var error:=_seam_error()
	assert_case(error.is_empty(),"三口地面网格、物理剖分、法线、顶拱和十六米路心",error)
	var id:="D38_39"
	var node:Marker3D=z.get_node(id)
	var old:=node.position
	node.position.y+=.001
	error=_seam_error()
	assert_case(error==id+" /锚点","接缝反例一　真实标记错一毫米",error+"　实际偏差 %.7f 米"%(node.position.y-old.y))
	node.position=old
	var shape:ConcavePolygonShape3D=z.get_node("38_谷地/38_行走层").get_child(0).shape
	var base:=shape.get_faces()
	var mutated:=base.duplicate()
	var idx:int=z.land.seams.D37_38.from
	for j in range(idx,idx+24):
		if mutated[j].distance_to(POS[0]-O)<.0001:
			mutated[j].y+=.001
	shape.set_faces(mutated)
	error=_seam_error()
	assert_case(error.begins_with("D37_38 /网格[2]"),"接缝反例二　物理地坪错一毫米",error)
	shape.set_faces(base)
	assert_case(_seam_error()=="","恢复接缝并重查三口")
	for i in 3:
		var p:Vector3=POS[i]-OUT[i]*9.9
		var ok:bool=z.blocked(p) and not z.blocked(POS[i]-OUT[i]*10.6)
		z.set_gate_open(IDS[i],true)
		ok=ok and not z.blocked(p) and not z.gates_visual[IDS[i]].visible
		z.set_gate_open(IDS[i],false)
		assert_case(ok and z.blocked(p) and z.gates_visual[IDS[i]].visible,IDS[i]+" 十米终点开闭还原")

func _ray(p:Vector3,mask:int,d:float=1.45) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*d,p-Vector3.UP*.54,mask)
	query.hit_back_faces=true
	return z.get_world_3d().direct_space_state.intersect_ray(query)

func _physical():
	await physics_frame
	var ok:=true
	var num:=0
	for p in [O,O+z.land.bridge_over,O+z.land.bridge_under,O+Land.RACK+Vector3.UP*2.55,POS[0]-OUT[0]*8.,POS[1]-OUT[1]*8.,POS[2]-OUT[2]*8.]:
		var ray:=_ray(p,1)
		if ray.is_empty() or absf(ray.position.y-p.y)>.003:
			print("射线偏差 ",p," ",ray)
			ok=false
		num+=1
	for p in [O+Land.PEACH,O+Vector3(2.52,0,-12.77),POS[2]-OUT[2]*10.]:
		ok=ok and not _ray(p,2,8.).is_empty()
		num+=1
	assert_case(ok,"物理空间分层射线","%d 个落点和实物"%num)
	z.set_gate_open("D38_43",true)
	await physics_frame
	await physics_frame
	assert_case(_ray(POS[2]-OUT[2]*10.,2,8.).is_empty(),"解除终点同步移除物理阻挡")
	z.set_gate_open("D38_43",false)
	await physics_frame
	await physics_frame

func _inputs():
	assert_case(guest.saved.read(z).is_empty() and "缺档" in guest.saved.error,"首次新档","不改用户档")
	walk.key(KEY_W,true)
	for j in 9:
		walk.advance(true)
	walk.key(KEY_W,false)
	walk.wait(.19)
	assert_case(guest.foot.z<O.z-.63,"窗口键盘输入驱动位移",str(guest.foot-O))
	walk.key(KEY_W,true)
	walk.axis(JOY_AXIS_LEFT_X,.99)
	var pt:=InputEventScreenTouch.new()
	pt.index=1
	pt.position=Vector2(103,529)
	pt.pressed=true
	root.push_input(pt,true)
	pt.index=2
	pt.position=Vector2(895,593)
	root.push_input(pt,true)
	var multi:bool=guest.fingers.size()==2
	guest.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_case(multi and guest.fingers.is_empty() and guest.held.is_empty() and guest.axes.is_empty() and guest.speed==Vector3.ZERO,"双指、按键、手柄失焦清理")
	guest.touch=false
	walk.button(JOY_BUTTON_X)
	var old:float=guest.map_scale
	walk.button(JOY_BUTTON_RIGHT_SHOULDER)
	var map_ok:bool=guest.overlay=="map" and guest.map_scale>old
	walk.button(JOY_BUTTON_B)
	walk.tap(KEY_F1)
	walk.button(JOY_BUTTON_DPAD_DOWN)
	var grid_ok:bool=guest.menu_index==3
	walk.button(JOY_BUTTON_DPAD_RIGHT)
	grid_ok=grid_ok and guest.menu_index==4
	walk.button(JOY_BUTTON_DPAD_UP)
	assert_case(map_ok and grid_ok and guest.menu_index==1 and guest.overlay=="menu","地图缩放及手柄焦点","下、右、上分别为 3、4、1")
	walk.tap(KEY_ESCAPE)
	walk.tap(KEY_L)
	var lite:bool=z.low_detail and z.gallery.trees[0][3]>=1 and not z.gallery.local_detail.visible
	walk.tap(KEY_L)
	assert_case(lite and not z.low_detail and z.gallery.trees[0][3]==0 and z.gallery.changes.peach.visible,"高低档来回切换及果实保留")
	for key in [KEY_T,KEY_B,KEY_Y,KEY_I]:
		walk.tap(key)
	guest.weather.update(.15,guest.foot)
	assert_case(z.night>.4 and z.rain==1. and z.wind>1. and guest.weather.shower.visible and z.forms.materials.leaf.get_shader_parameter("draft")>1.,"昼夜、雨幕与风变参数")
	walk.tap(KEY_I)
	guest.set_conditions(0,0.,.44)
	var sound_ok:bool=guest.audio.channels.size()==15
	for name in [&"38_手艺",&"38_山声",&"38_弦歌"]:
		sound_ok=sound_ok and AudioServer.get_bus_index(name)>0
	for key in guest.audio.channels:
		var stream:AudioStreamWAV=guest.audio.channels[key].stream
		sound_ok=sound_ok and not stream.stereo and stream.data.size()>1200
	walk.tap(KEY_R)
	sound_ok=sound_ok and AudioServer.is_bus_mute(AudioServer.get_bus_index("38_山声"))
	walk.tap(KEY_R)
	assert_case(sound_ok and not guest.audio.quiet,"十五段单声道数据、三路音频和静音切换","无窗口未播音")
	walk.leg("重回开场",[Vector3.ZERO])

func _act(key:String,phase:int=-1,pad:bool=false) -> bool:
	guest.refresh(false)
	var before:String=guest.hand.get("id","")
	if pad:
		walk.button(JOY_BUTTON_A)
	else:
		walk.tap(KEY_E)
	walk.wait(.24)
	var ok:bool=before==NS+key and (phase<0 or z.harvest.data.phase==phase)
	assert_case(ok,"近身操作 "+key,"指向 "+before+"　工序 "+str(z.harvest.data.phase))
	return ok

func _play():
	if not walk.leg("谷口入园",[Vector3(.34,0,-4.15),Vector3(1.51,0,-6.93)]):return
	_act("peach",0)
	var before:Dictionary=z.snapshot()
	walk.tap(KEY_E)
	walk.wait(.3)
	assert_case(before==z.snapshot() and not z.gallery.changes.peach.visible and z.harvest.data.picked==[Harvest.LOW],"低枝采后消失、重复输入无收益")
	walk.tap(KEY_F5)
	walk.tap(KEY_L)
	walk.tap(KEY_L)
	walk.tap(KEY_F9)
	assert_case(not z.gallery.changes.peach.visible and z.snapshot()==before and z.gallery.changes.pear.visible,"低枝采后存退回读及跨档不重生")
	if not walk.leg("由铺檐到梯脚",[Vector3(.06,0,-5.78),Vector3(-5.98,0,-8.86)]):return
	if not walk.leg("十五阶采架",[Vector3(-6,2.55,-16.49)]):return
	_act("pear",1,true)
	assert_case(not z.gallery.changes.pear.visible and z.snapshot().picked.size()==2,"高枝实物采后消失")
	if not walk.leg("逆下原梯",[Vector3(-6,0,-8.88),Vector3(-2.56,0,-6.12),Vector3(1.64,0,-6.12),Vector3(1.83,0,-10.61),Vector3(5,0,-11.59)]):return
	_act("cut",1)
	if not walk.leg("折回洗果桶",[Vector3(2.52,0,-11.59)]):return
	_act("wash",2)
	assert_case(z.gallery.changes.wet_p.visible and z.gallery.changes.wet_y.visible,"洗果桶出现两果")
	_act("wash",2)
	if not walk.leg("切片",[Vector3(5,0,-11.59)]):return
	_act("cut",3)
	assert_case(z.gallery.changes.board.visible and not z.gallery.changes.wet_p.visible,"砧板切片代替桶内果实")
	if not walk.leg("双屉",[Vector3(7.48,0,-11.59)]):return
	_act("sun",4)
	_act("sun",4)
	assert_case(z.gallery.changes.tray_l.visible and not z.gallery.changes.board.visible and z.harvest.data.pouch==0,"晒时未到不能提前取得")
	walk.tap(KEY_F5)
	walk.wait(.55)
	walk.tap(KEY_F9)
	var dry:float=z.harvest.data.dry
	var syrup_before:float=z.gallery.honey.get_shader_parameter("curing")
	var before_size:float=z.gallery.changes.tray_l.scale.y
	walk.wait(4.9)
	var syrup_after:float=z.gallery.honey.get_shader_parameter("curing")
	var skin:ShaderMaterial=z.forms.materials.skin
	assert_case(syrup_before>0. and syrup_before<.5 and is_equal_approx(syrup_after,1.) and z.gallery.changes.tray_l.scale.y<before_size and z.gallery.changes.tray_r.get_surface_override_material(0)!=skin,"晒制糖色与收缩随存档计时恢复，不改树上果皮","%.4f → %.4f"%[syrup_before,syrup_after])
	_act("sun",5)
	_act("sun",5)
	assert_case(dry>.05 and dry<1. and z.gallery.changes.shared.visible and z.gallery.changes.gift.visible and z.snapshot().pouch==1,"回读晒时、只收一包、食案留客")
	walk.tap(KEY_F5)
	walk.tap(KEY_F5)
	walk.tap(KEY_F9)
	assert_case(z.snapshot().shared and not z.gallery.changes.peach.visible and not z.gallery.changes.pear.visible and z.gallery.changes.shared.visible,"成品留档重进，环境变化仍在")
	var before_bag:Dictionary=z.snapshot()
	walk.tap(KEY_L)
	walk.button(JOY_BUTTON_DPAD_UP)
	var holding:bool=guest.overlay=="pouch" and guest.keepsake.item.mesh.resource_name=="38_pouch_1"
	var original_angle:float=guest.keepsake.angle
	walk.button(JOY_BUTTON_DPAD_LEFT)
	walk.button(JOY_BUTTON_B)
	holding=holding and guest.overlay=="" and absf(guest.keepsake.angle-original_angle)>.4 and guest.keepsake.render_target_update_mode==SubViewport.UPDATE_DISABLED
	walk.tap(KEY_L)
	walk.tap(KEY_G)
	holding=holding and guest.keepsake.item.mesh.resource_name=="38_pouch_0" and guest.keepsake.get_world_3d()!=z.get_world_3d()
	walk.tap(KEY_ESCAPE)
	assert_case(holding and guest.overlay=="" and z.snapshot()==before_bag,"高低档随身蜜脯包，键盘与手柄翻看、收起、未重复入账")
	if not walk.leg("回谷口",[Vector3(6.32,0,-6.47),Vector3(4.8,0,-3.48),Vector3.ZERO]):return

func _saves():
	var s:Dictionary=z.snapshot()
	var copy:=s.duplicate(true)
	copy.erase("picked")
	assert_case(not z.restore(copy) and z.last_error.contains("/picked") and z.snapshot()==s,"坏档反例　缺字段且不污染活档",z.last_error)
	var original:Dictionary=guest.saved.read(z)
	var latest:String=guest.saved.slot
	var payload:=JSON.stringify({"seq":original.seq,"foot":[original.foot.x,original.foot.y,original.foot.z],"state":copy})
	var badfile:=FileAccess.open(latest,FileAccess.WRITE)
	badfile.store_string(JSON.stringify({"body":payload,"hash":payload.sha256_text()}))
	badfile.close()
	var restored:Dictionary=guest.saved.read(z)
	var detail:="　".join(guest.saved.diagnostics)
	assert_case(detail.contains("/picked") and not restored.is_empty() and restored.seq<original.seq,"磁盘坏档　缺字段回退上一代",detail)
	var ok:bool=guest.saved.store(z,guest.foot)
	restored=guest.saved.read(z)
	assert_case(ok and guest.saved.diagnostics.is_empty() and restored.state==s,"覆盖坏代后双档回读","代序 %d，异常 %s"%[restored.get("seq",0),str(guest.saved.diagnostics)])
	var invalid:=s.duplicate(true)
	invalid.pouch=2
	var duplicate_rejected:bool=not z.restore(invalid) and z.snapshot()==s
	assert_case(duplicate_rejected and z.last_error.contains("/pouch"),"重复结算异常拒收",z.last_error)
	var rejected:=[]
	for sample in [["format",{}],["phase",2.5],["season",2],["dry",INF],["picked",[Harvest.LOW,Harvest.LOW]],["letters",[NS+"note12"]],["tasted",[NS+"tea",NS+"tea"]],["shared",1]]:
		var malformed:=s.duplicate(true)
		malformed[sample[0]]=sample[1]
		if not z.restore(malformed) and z.last_error.contains("/"+sample[0]) and z.snapshot()==s:
			rejected.append(z.last_error)
	assert_case(rejected.size()==8,"异常类型、非有限晒时、重复和越界来源逐字段拒收","、".join(rejected))
	badfile=FileAccess.open(guest.saved.slot,FileAccess.WRITE)
	badfile.store_string("{\"body\":\"半页\",\"hash\":\"0\"}")
	badfile.close()
	restored=guest.saved.read(z)
	detail="　".join(guest.saved.diagnostics)
	assert_case(detail.contains("摘要不符") and not restored.is_empty(),"半页截断回退",detail)
	guest.saved.store(z,guest.foot)
	assert_case(not guest.saved.store(z,O+Land.PEACH) and not guest.saved.read(z).is_empty(),"拒绝将树干内位置留档")
	# 销毁状态容器，按磁盘果笺恢复到全新的业务对象。
	z.harvest=Harvest.new()
	walk.tap(KEY_F9)
	assert_case(z.snapshot()==s and z.gallery.changes.shared.visible and guest.foot.distance_to(O)<.2,"重建业务容器再读果笺")

func _cross():
	if not walk.leg("茶房",[Vector3(-12.84,0,.17),Vector3(-14.07,0,-9.48),Vector3(-16.93,0,-15.),Vector3(-20.36,0,-13.38)]):return
	_act("tea")
	if not walk.leg("翻花历",[Vector3(-20.36,0,-16.62)]):return
	_act("calendar")
	assert_case(z.harvest.data.season==1 and z.gallery.trees[0][1].mesh.resource_name.begins_with("38_bloom") and z.snapshot().pouch==1,"换季赏花保留收成")
	_act("calendar")
	if not walk.leg("桥下听泉",[Vector3(-15.21,0,-15.86),Vector3(-11.88,0,-21.62),Vector3(-1.1,0,-24.7),Vector3(0,0,-32),Vector3(0,0,-34.1)]):return
	_act("springwell")
	if not walk.leg("渡桥环路",[Vector3(0,0,-36.2),Vector3(-28.,0,-36.22),Vector3(-37.46,0,-32),Vector3(-35.72,0,-32),Vector3(-.1,4.65,-32)]):return
	assert_case(guest.foot.y>O.y+4.6,"从下穿到上跨，未跳层",str(guest.foot-O))
	if not walk.leg("原桥倒走",[Vector3(-35.8,0,-32),Vector3(-37.46,0,-32),Vector3(-36.97,0,-36.4),Vector3(-31.,0,-36.4),Vector3(0,0,-36.4),Vector3(0,0,-25),Vector3(0,0,-7),Vector3.ZERO]):return

func _count_trace(from:int,label:String) -> float:
	var length:=0.
	for j in range(maxi(1,from),walk.trace.size()):
		var a:Vector3=walk.trace[j-1]
		var b:Vector3=walk.trace[j]
		var p:=a.lerp(b,.5)
		var key:=Vector2i(floori(p.x),floori(p.z))
		var dist:=a.distance_to(b)
		var allowed:=minf(dist,maxf(0.,1.-float(cells.get(key,0.))))
		cells[key]=float(cells.get(key,0.))+allowed
		length+=allowed
		if j%20==0:
			samples.append([snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001)])
	unique+=length
	counted_parts.append({"路线":label,"首点":maxi(0,from-1),"末点":walk.trace.size()-1,"限额米":length})
	return length

func _journey():
	# 所有往程均起于谷口。回程与歇脚走动不参与里程，重复的一米投影格最多计一米。
	for k in 3:
		var path:PackedVector3Array=z.land.paths[k]
		var start:int=walk.trace.size()
		var length:float=walk.distance
		var frames:int=walk.frames
		if not walk.route(path,false):
			return
		var measured:float=walk.distance-length
		var counted:=_count_trace(start,IDS[k])
		var end_foot:Vector3=guest.foot
		_act("end/"+IDS[k])
		var gate_ok:bool=guest.returning==IDS[k] and absf((POS[k]-guest.foot).length()-12.)<.26
		if not walk.aim(path[-1]-OUT[k]*1.12):
			return
		if not walk.aim(path[-1]):
			return
		assert_case(gate_ok and z.blocked(POS[k]-OUT[k]*10.),"终点临界掉头 "+IDS[k],str(end_foot))
		length=walk.distance
		var reverse_start:int=walk.trace.size()-1
		if not walk.route(path,true):
			return
		var back:float=walk.distance-length
		reverse_parts.append({"路线":IDS[k],"首点":reverse_start,"末点":walk.trace.size()-1,"实走米":back})
		peak_bytes=maxi(peak_bytes,OS.get_static_memory_usage())
		assert_case(guest.foot.distance_to(O)<.22 and back>2000. and measured>2000.,"主路实走与逆向回程 "+IDS[k],"去 %.2f 米，返 %.2f 米，单向限额去重 %.2f 米"%[measured,back,counted])
		visits.append({"gate":IDS[k],"out":measured,"back":back,"unique":counted,"ticks":walk.frames-frames})
		await process_frame
	# 从西线接北廊到东线，再回园。西线接梅根栈、南线接梨阴渠均作连续闭环。
	for k in range(3,6):
		var p:PackedVector3Array=z.land.paths[k]
		var in_idx:int=[0,0,2][k-3]
		var out_idx:int=[1,2,1][k-3]
		var a:PackedVector3Array=z.land.paths[in_idx]
		var b:PackedVector3Array=z.land.paths[out_idx]
		if not walk.route(a,false,0,a.find(p[0])):
			return
		var start:int=walk.trace.size()
		var length:float=walk.distance
		if not walk.route(p,false):
			return
		var measured:float=walk.distance-length
		var counted:=_count_trace(start,Land.ROUTE_NAMES[k])
		if not walk.route(b,true,0,b.find(p[-1])):
			return
		assert_case(guest.foot.distance_to(O)<.22,"跨线回环 "+Land.ROUTE_NAMES[k],"支路 %.2f 米，限额去重 %.2f 米"%[measured,counted])
		visits.append({"link":Land.ROUTE_NAMES[k],"out":measured,"unique":counted})
		await process_frame
	assert_case(unique>=6000.,"去重实走至少六公里","合计 %.3f 米，%d 个投影格，返程与进出支路接送段均不计"%[unique,cells.size()])

func _exit_case():
	if not walk.leg("返回留档",[Vector3(0,0,7)]):return
	_act("return")
	walk.button(JOY_BUTTON_B)
	var back:bool=guest.overlay==""
	_act("return")
	walk.button(JOY_BUTTON_A)
	assert_case(back and guest.exit_requested and guest.saved.read(z).state.shared,"结束页撤销、再保存、手柄确认退出")

func _flush():
	var data:={"版本":Engine.get_version_info().string,"驱动":DisplayServer.get_name(),"运行耗时毫秒":Time.get_ticks_msec()-start_time,
		"步长秒":walk.dt,"步数":walk.frames,"方向轴事件数":walk.move_events,"测试":results,"失败":bad,"路程":visits,
		"单向去重米":unique,"实际累计米含往返":walk.distance,"总内存峰值字节":OS.get_static_memory_peak_usage(),
		"采样内存峰值字节":peak_bytes,"控制器计时":walk.timing() if not walk.timed.is_empty() else {},"节点":walk.waypoints,
		"实例化键":z.forms.used.keys(),"轨迹说明":"谷口局部米，单向主线和支路每二十步抽一点，回程不计","单向抽样":samples}
	var path:="res://.38_isolated/38_last_verify.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var trace_path:="res://.38_isolated/38_walk_trace.f32"
	var trace_file:=FileAccess.open(trace_path,FileAccess.WRITE)
	trace_file.store_buffer(walk.trace.to_byte_array())
	trace_file.close()
	data["原始轨迹"]={"格式":"小端 float32，每个移动步按局部 X Y Z 米连续存放，静止步省略，索引从 0 开始且含末点",
		"文件":"38_walk_trace.f32","摘要":FileAccess.get_sha256(trace_path),"移动点数":walk.trace.size(),
		"单向计量区间":counted_parts,"主线逆向区间":reverse_parts}
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data," ",true))
	file.close()
