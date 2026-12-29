extends SceneTree

## 只读写本次隔离的双槽，错误均注入副本。使用装配后的实体工位坐标提交故障场景。
const Mill := preload("res://districts/glass_deep/43_hearthwheel/43_module.gd")
const Kitchen := preload("res://districts/glass_deep/43_hearthwheel/43_kitchen.gd")
const Store := preload("res://demo43/43_store.gd")
const O := Vector3(0,-228,-8192)
var guest
var m: Mill
var count := 0
var bad := 0
var original: Dictionary
var store: Store
var cutoffs := 0

func _initialize() -> void:
	call_deferred("_run")

func want(v: bool,msg: String) -> void:
	count += 1
	if not v:
		bad += 1
		printerr("43 故障验收失败  ",msg)

func act(key: String,expected:=true) -> void:
	var p: Vector3 = m.road.stops[key][0]
	var result := m.use_near(p,m.kitchen.state.request+1)
	want(result.ok==expected and result.key==key,key+" 动作 "+result.text)
	want(m.kitchen.mass(m.snapshot())==16,key+" 材料")
	var before := m.snapshot()
	want(not m.use_near(p,before.request).ok and m.snapshot()==before,key+" 请求重放")

func tick(seconds: float) -> void:
	m.kitchen.tick(seconds)
	m.works.sync(m.kitchen.state,seconds,true)
	want(m.kitchen.validate(m.snapshot())=="","推进后账本 "+m.kitchen.validate(m.snapshot()))

func _restart() -> void:
	var before := m.snapshot()
	want(store.write(m,O,.1,.19),"隔离写盘 "+store.reason)
	var blob := store.read_best(m)
	want(not blob.is_empty() and blob.seq==store.sequence,"代次未读回")
	m.restore(original)
	want(m.restore(blob.mill),"重载失败 "+m.restore_error)
	var after := m.snapshot()
	for k in ["work","reserve","line","hand","sluice","request","shared","taken","stories"]:
		want(before[k]==after[k],"中断后字段 "+k)
	for k in ["progress","travel"]:
		want(absf(before[k]-after[k])<.000001,"中断后进度 "+k)
	for k in 4:
		want(absf(before.speed[k]-after.speed[k])<.0000001 and absf(before.phase[k]-after.phase[k])<.0000001,"中断后转速相位")
	want(m.kitchen.mass(after)==16,"读盘守恒")

func _transfer(where: String) -> void:
	var twin: String = {"catch":"foot","grind":"stone","steam":"fire"}[where]
	var material: String = Kitchen.PROCESS[where][1]
	for recovery in ["复闸","手作"]:
		m.restore(original)
		for key in ["foot","stone"]:
			if m.kitchen.state.hand==Kitchen.PROCESS[where][0]:
				break
			act(key)
			tick(6)
		act(where,false)
		act("sluice")
		for j in 420:
			m.kitchen.tick(1.0/60)
			if m.kitchen.ready_factor(where)>=.098:
				break
		act(where)
		tick(.143)
		_restart()
		var before := m.snapshot()
		act("sluice")
		tick(.267)
		want(m.kitchen.state.progress>=before.progress,"断流不倒退")
		_restart()
		tick(28.0)
		var coast := m.snapshot()
		want(coast.work==where and coast.progress>0.0 and coast.progress<1.0,"低水头停机应留料 "+where)
		want(coast.speed==[0.0,0.0,0.0,0.0],"断流归零 "+where)
		var belt := m.works.feed.chain[4].transform
		var shut: Transform3D = m.works.gear.g20.transform
		var output: Transform3D = m.works.machines[where].transform
		tick(60.0)
		want(coast==m.snapshot() and m.works.gear.g20.transform==shut and m.works.feed.chain[4].transform==belt and m.works.machines[where].transform==output,"完全停转后仍在做功")
		_restart()
		if recovery=="复闸":
			act("sluice")
		else:
			act(twin)
			want(absf(coast.progress-m.kitchen.state.progress)<.000001,"手作接手保留已完成部分")
		tick(13)
		want(m.kitchen.state.hand==material and m.kitchen.state.work=="" and m.kitchen.state.reserve==7,"恢复后只产出一批 "+where)
		print("43 工位断流  ",where,"  开始 %.5f  停稳 %.5f  静止 60 秒  " % [before.progress,coast.progress],recovery,"  ",material,"  剩谷 ",m.kitchen.state.reserve)
		cutoffs += 1

func _trips() -> void:
	m.restore(original)
	for j in Kitchen.TOTAL:
		for key in ["foot","stone","fire"]:
			act(key)
			tick(.62)
			_restart()
			tick(5.5)
		var n := j%3
		act("send"+str(n))
		act("send"+str((n+1)%3),false)
		tick(2.74)
		var basket: Vector3 = m.works.suspended[n][3].position
		_restart()
		want(basket.distance_to(m.works.suspended[n][3].position)<.001,"在途篮位保持")
		act("inn",false)
		tick(24.0)
		_restart()
		act("inn")
		tick(.56)
		_restart()
		act("inn",false)
		act("return")
		act("return")
		want(m.kitchen.state.taken==j+1 and m.kitchen.state.shared==j+1,"重复结算")
	_restore_at_limit()

func _restore_at_limit() -> void:
	_restart()
	act("foot",false)
	want(m.kitchen.state.reserve==0 and m.kitchen.mass(m.snapshot())==16,"八批耗尽，不能再投")
	print("43 全额结算  谷 ",m.kitchen.state.reserve,"  共席 ",m.kitchen.state.shared,"  带回 ",m.kitchen.state.taken,"  合计 ",m.kitchen.mass(m.snapshot()))

func _corrupt() -> void:
	m.restore(original)
	var before := m.snapshot()
	for field in Kitchen.FIELDS+["rewind"]:
		var missing := before.duplicate(true)
		missing.erase(field)
		want(not m.restore(missing) and field in m.restore_error and m.snapshot()==before,"缺字段 "+field)
	var mutants := {
		"owner":[null,42,[],{}],"schema":[-1,0,3,"2",false],"hand":[42,null,{},"soup"],
		"stories":[[3,3],[2,14],["4"],[1.56],{}],"work":[12,[],"bogus"],"reserve":[.5,9,0,"8"],
		"line":[-2,1,3,"1"],"progress":[.1,1.32,-.3,NAN],"travel":[.2,INF,-.3],
		"speed":[[0,0,0],[1.2,0,0,0],[0,0,"",0]],"phase":[null,[0,0,NAN,0],[0,-1,0,0]],
		"rewind":[null,[1,0],[2,0,0],[.2,0,0]],"request":[-1,2147483647,"1"],"sluice":[0,null],"finished":[[],1]
	}
	var tested := 0
	for field in mutants:
		for value in mutants[field]:
			var corrupted := before.duplicate(true)
			corrupted[field] = value
			want(not m.restore(corrupted) and m.restore_error!="" and m.snapshot()==before,"异常值 "+field+" "+str(value))
			tested += 1
	var legacy := before.duplicate(true)
	legacy.erase("rewind")
	legacy.schema = 1
	want(m.restore(legacy) and m.snapshot()==original,"上版账本向前读取")
	print("43 账本拒收  缺字段 ",Kitchen.FIELDS.size()+1,"  异常值 ",tested,"  上版读取 ",m.snapshot().schema==2)
	store = Store.new(true)
	want(store.read_best(m).is_empty() and store.reason.is_empty(),"新槽")
	want(store.write(m,O,.23,.12),"初代")
	act("sluice")
	want(store.write(m,O,.31,.17),"二代")
	var good := store.read_best(m)
	var bad_eye := good.duplicate(true)
	bad_eye.outlook.route = "D00"
	var bad_feet := good.duplicate(true)
	bad_feet.feet[1] = 24
	var bad_account := good.duplicate(true)
	bad_account.mill.erase("hand")
	var bad_n := good.duplicate(true)
	bad_n.seq = {}
	var wrong := good.duplicate(true)
	wrong.mill = "43"
	for text in ["{","null","[]","true",JSON.stringify(bad_account),JSON.stringify(wrong),JSON.stringify(bad_feet),JSON.stringify(bad_eye),JSON.stringify(bad_n)," ".repeat(65537)]:
		var raw := FileAccess.open(store._path(0),FileAccess.WRITE)
		raw.store_string(text)
		raw.close()
		var chosen := store.read_best(m)
		want(chosen.get("seq",0)==1 and store.recovered and store.reason!="" and m.kitchen.state.sluice,"坏槽回退 "+store.reason)
		print("43 异常盘档  ",store.reason,"  选择代次 ",store.sequence)
	want(store.write(m,O,.11,.17) and store.read_best(m).seq==2 and not store.recovered,"坏槽修复重写")
	m.restore(original)

func _weather() -> void:
	m.set_focus(O)
	m.set_night(.7)
	m.set_rain(1.0)
	m.weather.sync(m,2.8)
	want(m.weather.rain.visible and m.weather.dry==1.0,"天井落雨")
	m.set_focus(m.road.stops.steam[0])
	m.weather.sync(m,.2)
	want(not m.weather.rain.visible,"屋内遮雨")
	m.set_rain(.0)
	m.weather.sync(m,1.15)
	want(m.weather.dry>.1 and m.weather.dry<1,"雨歇地面缓干")
	m.weather.sync(m,10)
	want(m.weather.dry==.0,"地面干透")
	m.set_night(0)
	m.set_focus(O)
	m.set_low_detail(true)
	for node in m.weather.detail:
		want(not node.visible,"卸下飘尘")
	m.set_low_detail(false)
	act("sluice")
	tick(7)
	m.weather.sync(m,.016)
	want(m.weather.spray.visible,"溅水")
	act("catch")
	want(m.weather.crumbs.visible,"接米粉屑")
	m.weather.sync(m,.34)
	want(not m.weather.crumbs.visible,"粉屑应在 0.34 秒内消散")
	tick(4)
	act("grind")
	tick(4)
	act("steam")
	m.weather.sync(m,.016)
	want(m.weather.kettles.steam.visible,"蒸气在工作中出现")
	tick(6)
	m.weather.sync(m,1.6)
	want(not m.weather.kettles.steam.visible,"出锅收汽")
	print("43 环境联动  井光 ",m.weather.lanterns.size(),"  气流实例 ",m.weather.patterns,"  低档撤细节、屋内避雨、湿痕、溅水、灶汽")

func _ingredients() -> void:
	var food := m.works.ingredients
	var examined := 0
	for powered in [false,true]:
		m.restore(original)
		if powered:
			act("sluice")
			tick(20)
		for k in (["catch","grind","steam"] if powered else ["foot","stone","fire"]):
			act(k)
			var t: float = Kitchen.PROCESS[k][3]
			tick(.14*t)
			var sample: Node3D = food.stations[k]
			var first := sample.scale
			tick(.78*t)
			var late := sample.transform
			for other in food.stations:
				want(food.stations[other].visible==(other==k),"在制食材只能出现在当前工位 "+other)
			if k in ["catch","foot"]:
				var rim := m.works.machines[k] as MeshInstance3D
				want(absf(rim.position.x-sample.position.x)<.001 and absf(rim.position.z-sample.position.z)<.001,k+" 杵与谷心")
			elif k in ["grind","stone"]:
				want(first.x<sample.scale.x and first.y<sample.scale.y and sample.scale.x<=1,"筛上渐满 "+k)
			else:
				var entry: Array = food.lids[k]
				var cover: Node3D = entry[0]
				var base: Transform3D = entry[1]
				var pivot: Vector3 = entry[2]
				var hinge := base.origin+pivot
				var local := base.affine_inverse()*hinge
				want((cover.transform*local).distance_to(hinge)<.002 and cover.position.y>base.origin.y+.42,"笼盖抬起且合页贴合 "+k)
				want(sample.get_child_count()==2 and sample.scale.y==1.0,"两份糕成形")
			var saved := m.snapshot()
			m.restore(original)
			want(not sample.visible,k+" 重入不留上一批物件")
			want(m.restore(saved) and sample.visible and sample.transform.is_equal_approx(late),k+" 恢复工位同一姿态")
			_restart()
			want(sample.visible and sample.transform.is_equal_approx(late),k+" 隔离盘档还原实际食材")
			m.set_low_detail(true)
			want(sample.visible and sample.transform.is_equal_approx(late),k+" 低档不丢在制品")
			m.set_low_detail(false)
			tick(3.0)
			want(not sample.visible and m.kitchen.state.hand==Kitchen.PROCESS[k][1],k+" 出料不重影")
			if food.lids.has(k):
				want(food.lids[k][0].transform.is_equal_approx(food.lids[k][1]),k+" 空屉合盖")
			examined += 1
	print("43 食材实物  工位 ",examined,"  臼底、筛心、双糕、笼盖转轴、低档与读盘状态还原")
	m.restore(original)

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	guest = load("res://demo43/43_guest.tscn").instantiate()
	root.add_child(guest)
	await physics_frame
	await physics_frame
	m = guest.mill
	original = m.snapshot()
	store = Store.new(true)
	for k in ["catch","grind","steam"]:
		_transfer(k)
	_trips()
	_corrupt()
	_ingredients()
	_weather()
	want(cutoffs==6,"六个停水恢复情形")
	print("43 故障完成  断言 ",count,"  失败 ",bad)
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
