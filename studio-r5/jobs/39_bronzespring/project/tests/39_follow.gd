extends RefCounted

# 只把 HUD 的指针角、是否显示和动作提示交给左摇杆。这里不取通行点坐标、预录路径或存档。
const Play=preload("39_guest.gd")
var user:Play
var last_axis:=Vector2.ZERO
var visited:Array[String]=[]
var bends:=0
var guide_steps:=0
const SEQUENCE:=["mix","flow","shelf","pour","cook0","cook1","cook2","cook3","cook4","cook5","cook6","cook7","cook8","seat","home"]

func _init(player:Play) -> void:
	user=player

func pad(v:Vector2) -> void:
	if (v-last_axis).length()<.0004:return
	user.analog(JOY_AXIS_LEFT_X,v.x)
	user.analog(JOY_AXIS_LEFT_Y,v.y)
	last_axis=v

func arrive(id:String) -> bool:
	var app=user.app
	var g=app.guide
	var still:=0
	var bent:=false
	for step in 1650:
		if g.goal!=id:
			return user.expect(false,"任务提示未指向 "+id+"，实际 "+g.goal)
		if not g.has_target:
			pad(Vector2.ZERO)
			user.tick(9)
			if app.hud.interaction==id:return true
			if g.has_target:continue
			print("指针提前收起 · 期待 ",id,"，实际提示 ",app.hud.interaction,"，位置 ",app.walk.position)
			return user.expect(false,"未到可交互处就失去指引 "+id)
		if g.caption.begins_with("绕池") and not bent:
			bends+=1
			bent=true
		pad(Vector2.UP.rotated(g.angle)*.764)
		var prior:Vector3=app.walk.position
		user.tick(1,1./30.)
		guide_steps+=1
		still=still+1 if prior.distance_to(app.walk.position)<.001 else 0
		if still>18 or step==1649:
			pad(Vector2.ZERO)
			print("引路停滞 · ",id,"，位置 ",app.walk.position,"，方向 ",g.angle,"，目标 ",g.caption,"，提示 ",app.hud.interaction,"，剩余 ",g.remaining)
			var links:Array=[]
			var legs:Array=[]
			for point in g._posts:
				if g._path_clear(app.walk.position,point,.345):links.append(point)
				if g._path_clear(point,g._stance(id)):legs.append(point)
			print("有路径 ",g._planned,"，当前可达 ",links,"，指示点可达 ",legs)
			break
	return user.expect(false,"只按指针行进未到达 "+id)

func check_paths() -> void:
	# 另验换序、逆向与离席后的可达性。只计算净空，不并入实走统计。
	var g=user.app.guide
	var topology=user.app.part.topology
	var tests:=0
	var wrong:=0
	var samples:=0
	for src in SEQUENCE:
		var start:Vector3=g._stance(src)
		user.expect(user.app.part.palace.nearest(start)==src and topology.can_step(start),"落脚点动作 "+src)
		for dst in SEQUENCE:
			if src==dst:continue
			var finish:Vector3=g._stance(dst)
			g._route_around_pool(start,finish)
			var pass_ok:bool=g._planned
			var at:=start
			var check:Array[Vector3]=g._hub_pass.duplicate()
			check.append(finish)
			for endpoint in check:
				var steps:=maxi(1,ceili(at.distance_to(endpoint)/.18))
				for j in range(1,steps+1):
					var point:Vector3=at.lerp(endpoint,float(j)/steps)
					if topology.is_blocked(point):pass_ok=false
					samples+=1
				at=endpoint
			tests+=1
			if not pass_ok:wrong+=1
			user.expect(pass_ok,"前庭通路 %s → %s"%[src,dst])
	g.stop()
	g.refresh(user.app.walk.position,user.app.walk.yaw)
	print("前庭导向 · %d 组有向组合，%d 个净空采样，异常 %d，不计入实走里程"%[tests,samples,wrong])

func _break_at_stove() -> void:
	var app=user.app
	var k=app.part.kitchen
	user.tick(24)
	var heat:float=k.state.fires[2]
	user.tap(KEY_L)
	user.tap(KEY_F5)
	user.expect(k.hot_index==2 and k.taste_count()==2 and app.store.generation==1,"加热中存档只记温度和已结算食材")
	user.tick(91)
	user.expect(k.taste_count()==3,"等本灶煨好")
	user.tap(KEY_L)
	user.tap(KEY_F9)
	user.expect(app.part.simple and not app.sky.sun.shadow_enabled,"重读时精简网格和光照同档")
	user.expect(k.active=="" and k.taste_count()==2 and absf(float(k.state.fires[2])-heat)<.0002,"半途重读不发放未完成的一味")
	user.expect(app.part.palace.holder.visible and not app.part.palace.cookers[2].taken.visible,"重读后捧盏、食材待取")
	user.tick(2)
	user.expect(app.hud.interaction=="cook2","重进后仍可直接操作相同灶")
	user.joy(JOY_BUTTON_A)
	print("中途重进 · 松仁灶 %.2f ℃ 存下，结算前 2 味，读档后 %d 味，可从原地继续，精简档 %s，投影开启 %s"%[heat,k.taste_count(),app.part.simple,app.sky.sun.shadow_enabled])

func run() -> bool:
	var app=user.app
	check_paths()
	var before:int=user.events
	# 旋转镜头后沿相对箭头行进，避免测试依赖初始正北视角。
	user.analog(JOY_AXIS_RIGHT_X,.725)
	user.tick(23)
	user.analog(JOY_AXIS_RIGHT_X,0.)
	for id in SEQUENCE:
		if not arrive(id):return false
		user.joy(JOY_BUTTON_A)
		if id=="cook2":_break_at_stove()
		user.tick(159 if id=="pour" else (93 if id.begins_with("cook") else 8))
		visited.append(id)
		if id=="cook4":
			user.analog(JOY_AXIS_RIGHT_X,-.86)
			user.tick(41)
			user.analog(JOY_AXIS_RIGHT_X,0.)
		if id=="cook7":
			user.joy(JOY_BUTTON_BACK)
			user.joy(JOY_BUTTON_B)
			user.tick(3)
	var ok:bool=app.hud.mode=="return" and app.part.kitchen.state.servings==1 and app.part.kitchen.taste_count()==9 and bends>0
	user.expect(ok,"只依箭头和动作提示完成送汤与归灯")
	print("引路回放 · ",visited.size()," 处，绕池 ",bends," 次，左摇杆行进 ",guide_steps," 步，输入 ",user.events-before," 件，实走 %.2f 米，交付 %d 次，归灯菜单 %s"%[app.walk.total,app.part.kitchen.state.servings,app.hud.mode])
	return ok
