extends "45_pilot.gd"
## 在同一个独立试玩档中顺着街道做完六灶二十四道菜。存档回读与步行独立计数。
var methods:={}
var vessels:={}
var spots:={}
var narrated:={}
var visited:={}
var baseline:={}
var seconds_per_step:=.04
var kitchen_route:=["A","B","E","D","F","C"]
var touch_samples:=0
var farthest:=0.
var view_samples:=0
var view_edge:=0.
var nearest_end:=INF
var view_records:=0

func framing(i:int):
	# 用当前引擎相机与未入口分层逐顶点验算透视。没有离屏渲染，不代表光照与画面通过。
	var eye:Camera3D=guest.eye
	var inv:=eye.global_transform.affine_inverse()
	var fit:=tan(deg_to_rad(eye.fov*.5))
	var shape:=eye.get_viewport().get_visible_rect().size
	var aspect:=shape.x/shape.y
	var edge:=0.
	var front:=INF
	var targets:Array=service.pieces.values()
	targets.append(service.bowl.get_child(0))
	for node:MeshInstance3D in targets:
		var local:Transform3D=inv*node.global_transform
		for surf in node.mesh.get_surface_count():
			var v:PackedVector3Array=node.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]
			for pt in v:
				var q:=local*pt
				front=minf(front,-q.z)
				var size:=maxf(absf(q.y),absf(q.x)/aspect)
				edge=maxf(edge,size/maxf(.00001,-q.z*fit))
			view_samples+=v.size()
	view_records+=1
	check(front>eye.near and edge<.98,"默认镜位裁切 %d 档 %d 占幅 %.4f 最近 %.4f 米"%[i,int(mod.low),edge,front])
	nearest_end=minf(nearest_end,front)
	view_edge=maxf(view_edge,edge)

func triangle_gap(q:Vector3,a:Vector3,b:Vector3,c:Vector3) -> float:
	var n:Vector3=(b-a).cross(c-a)
	var len2:=n.length_squared()
	if len2>1.e-22 and n.dot((b-a).cross(q-a))>=0. and n.dot((c-b).cross(q-b))>=0. and n.dot((a-c).cross(q-c))>=0.:
		return absf(n.dot(q-a))/sqrt(len2)
	return minf(q.distance_to(Geometry3D.get_closest_point_to_segment(q,a,b)),
		minf(q.distance_to(Geometry3D.get_closest_point_to_segment(q,b,c)),q.distance_to(Geometry3D.get_closest_point_to_segment(q,c,a))))

func contact(i:int):
	# 在引擎已定位的握箸对象与实际夹取层间测距，覆盖所有材质表面。
	var tips:PackedVector3Array=service.grip.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bite:MeshInstance3D=service.pieces.bite
	var transform:Transform3D=bite.transform.affine_inverse()*service.grip.transform
	var faces:PackedVector3Array=bite.mesh.get_faces()
	for s in [-1,1]:
		var gap:=INF
		for p in tips:
			if p.y>=.0012 or p.x*s<=0.:continue
			var tip:=transform*p
			for j in range(0,faces.size(),3):
				var a:=faces[j]
				var b:=faces[j+1]
				var c:=faces[j+2]
				var low:=a.min(b).min(c)
				var high:=a.max(b).max(c)
				if tip.distance_squared_to(tip.clamp(low,high))>minf(.000025,gap*gap):continue
				gap=minf(gap,triangle_gap(tip,a,b,c))
		farthest=maxf(gap,farthest)
		touch_samples+=1
		check(gap<.001,"夹取距离 %02d 档 %d 侧 %d 为 %.5f 毫米"%[i,int(mod.low),s,gap*1000.])

func settle():
	var n:=0
	while not service.action.is_empty() and n<115:
		await wait(1)
		n+=1
	await wait(3)
	check(service.action.is_empty(),"动作超时 "+str(service.action))

func current()->Array:
	return mod.point_info(guest.walker.position)

func at_station(id:String,k:int,slot:=-1):
	var dest: String=mod.yard.kitchens[k].hub+"_"+id if slot<0 else "table_"+str(slot)
	await navigate(dest)
	if failed:return
	var info:=current()
	check(not info.is_empty() and info[0]==id and info[2]==k and (slot<0 or info[3]==slot),
		"输入落点不符 "+dest+" 实际 "+str(info))

func interact(n:int):
	match n%3:
		0: tap(KEY_E)
		1: pad(JOY_BUTTON_A)
		2: touch("act")

func inspect(n:int):
	match n%3:
		0: tap(KEY_F)
		1: pad(JOY_BUTTON_Y)
		2: touch("inspect")

func chart_check():
	mark="舆图和输入清理"
	check(guest.hud.story_count()==0 and service.index==0 and guest.slots.revision==0,"全新独立档")
	tap(KEY_J)
	await wait(3)
	check(guest.map_open and guest.hud.map_open and guest.hud.chart.kitchens.size()==6,"按键舆图")
	tap(KEY_LEFT)
	check(guest.compass.goal()=="return","向左选归处")
	for i in 4:
		tap(KEY_F)
		check(guest.hud.zoom==(i+1)%4,"缩放等级")
	tap(KEY_R)
	check(guest.compass.goal()=="story_0","未读引导")
	tap(KEY_ESCAPE)
	check(not guest.map_open and guest.controls.is_empty(),"收图")
	pad(JOY_BUTTON_BACK)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_Y)
	check(guest.map_open and guest.map_zoom==1 and guest.compass.choice==1,"手柄方向与缩放")
	pad(JOY_BUTTON_B)
	touch("map")
	var size:Vector2=guest.hud.size
	var where:=Vector2(131.,74.+12.5*(size.y-167.)/15.)
	touch_at(5,where,true)
	touch_at(5,where,false)
	check(guest.compass.goal()=="D44_45_turn" and guest.compass.remaining>2000.,"触屏选西口")
	touch_at(5,size-Vector2(107,54),true)
	touch_at(5,size-Vector2(107,54),false)
	check(not guest.map_open and guest.compass.trail.size()>90,"选择目的地后没有指路线")
	tap(KEY_J)
	tap(KEY_RIGHT)
	check(guest.compass.goal()=="D40_45_turn" and guest.compass.remaining>2000.,"选北口")
	tap(KEY_ENTER)
	tap(KEY_HOME)
	check(guest.compass.goal()=="return","归处快捷键")
	tap(KEY_J)
	tap(KEY_RIGHT)
	tap(KEY_E)
	check(guest.compass.goal()=="A_board" and not guest.map_open,"回到备料")
	touch("menu")
	check(service.index==1,"触屏换菜")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(service.index==2,"手柄换菜")
	tap(KEY_Q)
	check(service.index==3,"键盘换菜")
	tap(KEY_1)
	check(service.index==0,"首席恢复选择")
	for k in 4:
		drag(Vector2(1051.77,-.33))
		await wait(4)
		check(guest.eye.global_transform.is_finite() and here().length()<.1,"急转与机位")
	tap(KEY_G)
	tap(KEY_N)
	await wait(5)
	check(guest.drizzle.active and guest.drizzle.count>0 and guest.drizzle.count<=192,"实际落水实例")
	check(mod.rainline.visible and mod.art.material("slate").roughness<.58,"湿地粗糙度")
	check(mod.stream.lamps.any(func(x):return x[0].visible and x[0].light_energy>.3),"局部灯")
	tap(KEY_L)
	await wait(4)
	check(guest.drizzle.count<=64 and mod.low,"轻量雨滴")
	tap(KEY_L)
	tap(KEY_G)
	tap(KEY_N)
	await wait(4)
	check(not guest.drizzle.active and not mod.rainline.visible,"晴回切")
	check(guest.sound.ambience.size()==4 and guest.sound.clips.size()==12 and guest.sound.actions.size()==3,"环境、动作、音乐独立")
	for item in guest.sound.ambience.values():
		var snd:AudioStreamWAV=item.stream
		check(snd.loop_mode==AudioStreamWAV.LOOP_FORWARD and not snd.stereo and
			snd.data.decode_s16(0)==0 and snd.data.decode_s16(snd.data.size()-2)==0,"单声道循环首尾")
		var power:=0
		for j in range(0,snd.data.size(),86):
			power+=abs(snd.data.decode_s16(j))
		check(power>14000,"音轨能量")
	tap(KEY_M)
	check(guest.sound.muted,"环境及动作静音")
	tap(KEY_M)
	print("45_CHART | 键鼠、手柄与多指事件，四级舆图，西口、北口、归处、未读物与六灶选菜")
	print("45_WEATHER | 雨线、屋檐、昼夜、局部灯、轻量层、单声道四种环境循环与十二种短音 | 未验真绘及外放")

func read_pair(k:int):
	for id in range(2*k,2*k+2):
		if failed:return
		mark="旧物 %d"%id
		await navigate("story_"+str(id))
		if failed:return
		check(guest.current_point=="story_"+str(id),"读物距离 "+str(id))
		var count:int=guest.hud.story_count()
		interact(id)
		interact(id)
		var name:String=mod.yard.stories[id].title
		check(guest.hud.note.begins_with(name) and guest.hud.story_count()==count+1 and
			(service.read_bits&(1<<id))!=0,"叙事重复或读错 "+name)
		narrated[name]=id
		print("45_STORY | ",id," ",name," | ",here().snapped(Vector3.ONE*.001))

func choose_course(i:int):
	var k:=i>>2
	if i%4==0 or service.kitchen_index!=k:
		tap(KEY_1+i%4)
	else:
		match i%4:
			1: pad(JOY_BUTTON_LEFT_SHOULDER)
			2: touch("menu")
			3: tap(KEY_Q)
	check(service.index==i and service.stage==0 and service.action=="" and not service.eaten,
		"点菜失败 "+str(i)+" 当前 "+str(service.index))
	check(service.stands.board.distance_to(mod.routes.coords[mod.yard.kitchens[k].hub+"_board"])<.001,"错灶")
	check(service.bowl.find_children("45_v*","MeshInstance3D",false,false).size()==1,"食器数量")

func taste(i:int,served:bool):
	if failed:return
	inspect(i)
	await wait(12)
	check(guest.inspect and service.can_view(current()),"近看未激活")
	check(guest.eye.global_position.distance_to(service.bowl.global_position)<.759,"近摄距离")
	var prior:Transform3D=guest.eye.global_transform
	var bite:MeshInstance3D=service.pieces.bite
	check(bite.visible and service.hot(),"可夹取层或温度")
	framing(i)
	tap(KEY_L)
	framing(i)
	tap(KEY_L)
	interact(i+1)
	await wait(13)
	check(service.action=="taste" and service.grip.visible and service.grip.position.distance_to(service.tip)<.034,
		"夹取没有经过插槽 "+str(service.grip.position.distance_to(service.tip)))
	contact(i)
	tap(KEY_L)
	contact(i)
	tap(KEY_L)
	await settle()
	check(not bite.visible and service.eaten and not service.grip.visible and service.pieces.heart.visible,"入口分层")
	check(prior.is_equal_approx(guest.eye.global_transform),"入口前后机位漂移")
	if served:
		check(service.banquet[service.course_id(i)].eaten,"合席试吃未写入本席")
	var played:int=guest.sound.played.get("taste",0)
	interact(i+2)
	check(service.action=="" and guest.sound.played.get("taste",0)==played,"重复入口")
	inspect(i+1)
	await wait(9)
	check(not guest.inspect,"没有退出近看")

func cook(i:int):
	var k:=i>>2
	mark="备料 "+str(i)
	await at_station("board",k)
	if failed:return
	choose_course(i)
	if failed:return
	if i==4:
		# 上一灶的完成品必须留在原桌。切刀尚未落完时保存，只提交动作前状态。
		interact(i)
		await wait(6)
		tap(KEY_F5)
		tap(KEY_F9)
		await wait(2)
		check(service.action=="" and service.stage==0 and service.index==i and not service.is_seated(i),"动作中存档恢复边界")
	if i==12:
		tap(KEY_G)
		await wait(4)
		check(guest.drizzle.covered and guest.drizzle.drips.multimesh.visible_instance_count>0,
			"照炭灶檐下避雨")
		tap(KEY_G)
	interact(i)
	interact(i)
	await wait(8)
	check(service.action=="chop" and service.stage==0 and service.knife.position!=service.blade,"备料动刀")
	await settle()
	tap(KEY_Q)
	check(service.stage==1 and service.index==i and service.slices.visible,"加工中不可串菜")
	if failed:return
	mark="起锅 "+str(i)
	await at_station("hearth",k)
	if failed:return
	interact(i+1)
	await wait(20)
	var blend: float=service.dough.get_blend_shape_value(0)
	check(service.action=="boil" and blend>.10 and blend<.91 and service.dough.visible,
		"形态中段 "+str(blend))
	check(service.dough.mesh.resource_name=="45_morph_%d_0"%service.method and
		service.fireflies[0].visible,"不同烹饪过程没有实物")
	methods[service.method]=true
	await settle()
	check(service.stage==2 and service.hot() and service.dough.get_blend_shape_value(0)>.999,"没有起锅")
	check(absf(service.dough.rotation.x)<.0001 and absf(service.dough.rotation.z)<.0001,"出锅残余旋转")
	if failed:return
	mark="装盘 "+str(i)
	await at_station("plate",k)
	if failed:return
	interact(i+2)
	await settle()
	check(service.stage==3 and service.pieces.size()==service.dish().layers.size() and
		service.bowl.position.distance_to(service.placement)<.0001,"装盘层或位置")
	for low in [true,false]:
		if low!=mod.low:tap(KEY_L)
		for part in service.dish().layers:
			var obj: MeshInstance3D=service.pieces[part]
			check(obj.visible and obj.mesh.resource_name=="45_d%02d_%s_%d"%[i,part,int(low)],
				"食材层或档位 "+str(part))
		var stem:="45_v%02d_%d"%[service.dish().vessel,int(low)]
		check(service.bowl.get_child(0).mesh.resource_name==stem,"器皿档位")
		vessels[int(service.dish().vessel)]=true
	if i%2==0:
		await taste(i,false)
	if failed:return
	mark="端菜 "+str(i)
	interact(i)
	await wait(4)
	check(service.stage==4 and service.tray.visible and service.bowl.position.distance_to(here())<1.63,
		"没有真实端盘")
	if i==12:
		tap(KEY_F5)
		tap(KEY_F9)
		await wait(4)
		check(service.stage==4 and service.tray.visible and service.eaten and service.bowl.position.distance_to(here())<1.61,
			"端盘重载")
	if i%4==0:
		# 同桌空位也不能抢占，须走到菜品自己的挂点。
		await at_station("table",k,i+1)
		interact(i+1)
		check(service.stage==4 and not service.is_seated(i),"错席重复记账")
	if failed:return
	mark="入席 "+str(i)
	await at_station("table",k,i)
	if failed:return
	var previous:int=guest.sound.played.get("table",0)
	interact(i+1)
	interact(i+2)
	await wait(5)
	check(service.stage==5 and service.is_seated(i) and service.wick.visible and mod.bell.visible and
		guest.sound.played.get("table",0)==previous+1,"重复结算或席铃")
	check(service.seat.distance_to(mod.art.vec(mod.yard.plates[i].pos))<.0003 and
		service.bowl.position.distance_to(service.seat)<.0001 and not spots.has(service.seat),"独立插槽重合")
	spots[service.seat]=i
	if i%2:
		await taste(i,true)
	if failed:return
	check(service.banquet[service.course_id(i)].eaten and not service.pieces.bite.visible,"入口不一致")
	check(service.dishes.size()==i%4,"本桌其他菜品缺失 "+str(service.dishes.keys()))
	for other in service.dishes:
		var parts:Dictionary=service.dishes[other][1]
		if not parts.has("liquid"):
			check(is_zero_approx(parts.heart.position.y),"留席干菜不能随汤沉降")
	print("45_DISH_IN | %02d %s · %s · %s · %s | 形态 %.3f | %s | %s"%[
		i,service.kitchen().full_name,service.dish().name,service.vessel(),service.FIRE[service.method],blend,
		"席上试吃" if i%2 else "出锅试吃",service.seat.snapped(Vector3.ONE*.001)])

func check_ledger():
	var save:Dictionary=mod.snapshot()
	for case0 in ["seconds","eaten","foreign","seat","stories"]:
		var wrong:=save.duplicate(true)
		match case0:
			"seconds":wrong.banquet[service.course_id(0)].seconds=73.
			"eaten":wrong.banquet[service.course_id(13)].erase("eaten")
			"foreign":wrong.banquet["unknown"]={"seconds":0.,"eaten":true}
			"seat":wrong.seat="45_seat_04"
			"stories":wrong.stories=4096
		mod.restore(wrong)
		check(not mod.last_issue.is_empty() and mod.snapshot()==save,"非法合席簿未被无损拒绝 "+case0)
		print("45_BAD_BOOK | ",case0," | ",mod.last_issue)
	mod.restore(save)
	check(mod.last_issue.is_empty() and mod.snapshot()==save,"原状态恢复")

func revisit_after_reading():
	# 在同一趟真实读完十二件旧物后，从归处路标改选已读物，不能留下相互排斥的两个目标。
	mark="全读后回看旧物和快存"
	tap(KEY_HOME)
	tap(KEY_R)
	var revision:int=guest.slots.revision
	tap(KEY_F5)
	check(guest.slots.revision==revision+1 and guest.save_error.is_empty(),
		"全读回看无法保存 "+guest.save_error)
	if failed:return
	check(guest.compass.choice==0 and guest.compass.goal()=="story_0","回看没有撤下旧目的地")
	tap(KEY_J)
	for j in range(1,13):
		pad(JOY_BUTTON_X)
		check(guest.compass.choice==0 and guest.compass.story==j%12,"手柄回看循环 "+str(j))
	pad(JOY_BUTTON_A)
	tap(KEY_HOME)
	tap(KEY_F9)
	check(guest.compass.choice==0 and guest.compass.goal()=="story_0" and
		service.read_bits==4095 and service.banquet.size()==24,"读档没有恢复全席和回看目标")
	var wrong:Dictionary=guest.slots.read(mod).duplicate(true)
	wrong.options.choice=14
	check(guest.slots.validate(wrong,mod).contains("options.story"),"两个相斥目的地未拦截")
	if not failed:
		print("45_REVISIT | 全读后从归处改选旧物，手柄回看循环 12 次，快存重载保留 24 席和单一路标，冲突目标拒绝")

func endings():
	mark="整区存退"
	await navigate("return")
	if failed:return
	check(guest.current_point=="return" and service.banquet.size()==24 and service.read_bits==4095,"全席归处")
	tap(KEY_N)
	tap(KEY_G)
	tap(KEY_L)
	await wait(4)
	tap(KEY_E)
	await wait(3)
	check(guest.finished and guest.slots.revision>=3 and not mod.is_processing(),"归处存档结束")
	var slots=guest.slots
	var expected:Dictionary=mod.snapshot()
	await release()
	await start(slots)
	check(expected==at_load and mod.low and mod.rain==1. and mod.night==1.,"全席新实例恢复")
	var after: Dictionary=mod.snapshot()
	var elapsed_since_load: float=service.time
	check(elapsed_since_load>0. and absf(after.seconds-minf(72.,expected.seconds+elapsed_since_load))<.00001,"新实例热度时钟")
	for id in expected.banquet:
		var saved: Dictionary=expected.banquet[id]
		var meal: Dictionary=after.banquet[id]
		check(saved.eaten==meal.eaten and absf(meal.seconds-minf(72.,saved.seconds+elapsed_since_load))<.00001,
			"重进后的逐席冷却 "+id)
	print("45_RELOAD_CLOCK | 存下 %.4f 秒，首帧前 %.4f 秒，运行 %.4f 秒后 %.4f 秒"%[
		expected.seconds,at_load.seconds,elapsed_since_load,after.seconds])
	check(guest.current_point=="return" and service.banquet.size()==24 and service.read_bits==4095,
		"重进内容与落点")
	check(service.dishes.size()==4,"首桌四席没有在回程时复现")
	for i in service.dishes:
		var table:Array=service.dishes[i]
		check(not table[1].has("bite") and table[2].visible and not table[3][0].visible,"首桌灯芯与凉透")
	tap(KEY_G)
	tap(KEY_N)
	tap(KEY_L)
	await navigate("table_0")
	if failed:return
	inspect(0)
	await wait(11)
	check(guest.inspect and service.index==0 and service.eaten and not service.hot() and not service.pieces.bite.visible,
		"新实例复查第一道")
	tap(KEY_ESCAPE)
	await wait(9)
	check_ledger()
	revisit_after_reading()
	if failed:return
	print("45_FULL_SAVE | 两槽、新实例、24 个席位、12 件旧事、夹取、温度、昼夜、晴雨、档位、归处再出发")

func prove():
	await start()
	var prior:=Engine.time_scale
	Engine.time_scale=2.4
	max_delta=.04
	await wait(3)
	await chart_check()
	for tag in kitchen_route:
		if failed:break
		var k: int="ABCDEF".find(tag)
		mark="进灶 "+tag
		await navigate(tag)
		if failed:break
		check(guest.local_kitchen()==k,"未到院中")
		await read_pair(k)
		for j in 4:
			if failed:break
			await cook(k*4+j)
		if failed:break
		await navigate(tag)
		visited[tag]=true
		print("45_KITCHEN | ",tag," · ",mod.yard.kitchens[k].full_name," 已离案回院，累计 ",service.banquet.size()," 席")
	if not failed:
		check(visited.size()==6 and narrated.size()==12 and methods.size()==8 and vessels.size()==12 and spots.size()==24,"全数落地")
		check(guest.sound.played.get("table",0)==24 and guest.sound.played.get("taste",0)==24,
			"声效与操作次数 "+str(guest.sound.played))
		print("45_FOOD_COUNT | 六灶 ",visited.size()," | 叙事 ",narrated.size()," | 形态 ",methods.size(),
			" | 食器 ",vessels.size()," | 独立席位 ",spots.size()," | 按输入试吃 ",guest.sound.played.get("taste",0))
		check(touch_samples==96 and farthest<.001,"运行时双档夹取覆盖数")
		print("45_BITE_CONTACT | 真实动作时刻的运行网格 ",touch_samples," 个筷尖样本 | 最大 %.5f 毫米"%(farthest*1000.))
		check(view_records==48 and view_samples>10000,"镜位抽样不足")
		print("45_FRAMING | 24 道未入口近摄双档，",view_samples," 个模型顶点，距相机最近 %.5f 米，最大半幅系数 %.5f"%[
			nearest_end,view_edge]," | 只作几何透视核验")
		print("45_EFFECTS | ",guest.sound.played)
		stats()
		await endings()
	Engine.time_scale=prior
	await release()
	return not failed
