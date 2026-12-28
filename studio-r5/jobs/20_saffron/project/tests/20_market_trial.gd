extends RefCounted
## 不挪动行走体，沿实际行图到铺。每次走访都比较桌案网格、服务、票号和读回内容。
const P := "20_saffron_"
var t
var demo
var area
var impressions := {}
var counters := {}
var trades := {}
var visits := []
var materials := {}
var services := {}

func _open() -> bool:
	if not await t._open():
		return false
	demo = t.demo
	area = t.area
	return true

func _act(key: Key=KEY_E) -> void:
	t.tap(key)

func _travel(suffix: String) -> bool:
	var id := P+suffix
	var guide = demo.nav
	var here: Vector3 = demo.feet.position
	var path := [here]
	for pos in guide.graph.get_point_path(guide.graph.get_closest_point(here),guide.pins[id]):
		if pos.distance_to(path[-1])>.001:
			path.append(pos)
	if path.size()>1 and not t._drive("行图至 "+suffix,path):
		return false
	t._near()
	t.stand_count += 1
	return t.check(demo.nearby.get("id","")==id,"沿路到实物 "+id)

func _choose(shop: int) -> bool:
	_act(KEY_B)
	_act(KEY_F)
	if not t.check(demo.menu=="journal" and demo.shop_book,"香簿实键翻到百工页"):
		return false
	for k in posmod(shop-demo.shop_index,24):
		_act(KEY_RIGHT)
	_act()
	var id := P+"story_"+str(shop)
	if not t.check(demo.menu=="" and demo.nav.target==id and not demo.nav.path.is_empty(),"香簿选中店号 "+str(shop)):
		return false
	if demo.feet.position.distance_to(area.sites[id].stand)>.01 and not t._guide_walk("走访 "+str(shop)):
		return false
	t._near()
	t.stand_count += 1
	return t.check(demo.nearby.get("id","")==id and demo.feet.position.distance_to(area.sites[id].stand)<.02,"进入真实门洞到案前 "+id)

func _model(tag: String) -> String:
	for k in area._visual:
		var g: Dictionary = area.index.groups[k]
		if g.state!=tag:
			continue
		var ob: MeshInstance3D = area._visual[k]
		if not ob.is_visible_in_tree() or ob.mesh.surface_get_material(0)!=area._rock or ob.mesh.get_surface_count()!=1:
			return ""
		var arrays := ob.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if vertices.size()<18 or vertices.size()!=int(g.v):
			return ""
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for a in uv:
			materials[int(a.x)] = true
		var bytes := vertices.to_byte_array()
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(bytes)
		digest.update(uv.to_byte_array())
		digest.update(arrays[Mesh.ARRAY_COLOR].to_byte_array())
		return digest.finish().hex_encode()
	return ""

func _visit(shop: int) -> bool:
	if not _choose(shop):
		return false
	var before: Dictionary = area.snapshot()
	var f: Dictionary = demo.nearby
	var from := _model("before_"+str(shop))
	var after_tag := "visit_"+str(shop)
	t.check(not from.is_empty() and _model(after_tag).is_empty(),"案上未动手 "+f.title)
	t.check(f.body.length()>16 and not impressions.has(f.body) and not trades.has(f.action),"各户来由与动作不同 "+f.title)
	impressions[f.body] = true
	trades[f.action] = true
	if shop<16:
		var other := P+"story_"+str((shop+8)%16)
		var wrong: Dictionary = area.use_site(other,demo.feet.position)
		t.check(not wrong.ok and area.snapshot()==before,"同投影不串层 "+f.title)
	if not f.service.is_empty():
		services[f.service] = int(services.get(f.service,0))+1
		var early: Dictionary = area.use_site(f.id,demo.feet.position,{"workshop":true})
		t.check(not early.ok and area.snapshot()==before,"未借工具禁止跳过首次动手 "+f.title)
	var number: int = demo.store.generation
	_act()
	visits.append(shop)
	var now: Dictionary = area.snapshot()
	var changed := _model(after_tag)
	if not t.check(now.stories==visits and now.serial==before.serial+1 and demo.store.generation==number+1,"单次走访只写一次 "+f.title):
		return false
	t.check(not changed.is_empty() and changed!=from and _model("before_"+str(shop)).is_empty(),"前后实物切换 "+f.title)
	t.check(f.after in demo.hud.notice and f.body in demo.hud.notice,"近景反馈 "+f.title)
	counters[shop] = changed
	if shop==9:
		t.check("indigo" in area.active_tags() and "bleached" not in area.active_tags(),"挑绸后屋顶同批布匹显色")
	_act()
	if not t.check(demo.menu=="workshop" and demo.pending_site==f.id,"重访先看手艺，不自动付货 "+f.title):
		return false
	if f.service=="map" or f.service=="journal":
		_act()
		t.check(demo.menu==f.service,"本店展开 "+f.service)
		_act(KEY_ESCAPE)
	elif f.service=="night":
		_act()
		t.check(demo.night==1.0 and area._night==1.0,"灯屋可入夜市")
		_act()
		_act()
		t.check(demo.night==0.0 and area._night==0.0,"借灯可复明")
	else:
		_act(KEY_ESCAPE)
	t.check(area.snapshot()==now and demo.store.generation==number+1,"重看与取消不重复盖印 "+f.title)
	t.check(not area.use_site(f.id,demo.feet.position,{},int(now.serial)).ok and area.snapshot()==now,"旧票不结算 "+f.title)
	_act(KEY_L)
	t.check(demo.lite and _model(after_tag)==changed,"低配保留铺内手艺 "+f.title)
	_act(KEY_L)
	print("走访 · %02d %s / %s / %s，手艺 %s，案面 %s → %s" % [shop+1,f.level,f.title,f.action,f.use,from.left(10),changed.left(10)])
	return true

func _shops() -> bool:
	for shop in 24:
		if not _visit(shop):
			return false
		await t.process_frame
	t.check(counters.size()==24 and impressions.size()==24 and trades.size()==24 and services.size()>=6,"24 户手艺及叙事、六类可用服务")
	demo.nav.set_mode(1)
	demo.refresh()
	if not t._guide_walk("走访后归灯"):
		return false
	_act()
	_act()
	var snapshot: Dictionary = area.snapshot()
	if not t.check(demo.menu=="finished","走访后实际归灯存退") or not await _open():
		return false
	t.check(area.snapshot()==snapshot and demo.store.generation==25 and "indigo" in area.active_tags(),"重进读回走访账和染青屋顶")
	for shop in 24:
		t.check(_model("visit_"+str(shop))==counters[shop] and _model("before_"+str(shop)).is_empty(),"重进案面与材料一致 "+str(shop))
	var broken := snapshot.duplicate(true)
	broken.stories[12] = broken.stories[11]
	t.check(not area.restore(broken) and "stories" in area.error and area.snapshot()==snapshot,"走访重号拒收并保留全部实物")
	t.check(area.restore(snapshot),"恢复走访及陈设真档")
	print("铺内 · ",impressions.size()," 条来由，",counters.size()," 个可换中盘，工艺通道 ",materials.keys(),"。依行当借用 ",services,"，第 ",demo.store.generation," 版重建场景")
	return true

func _drying() -> bool:
	if not t._reach("harvest",[[0,0,-4.71]]):
		return false
	for j in 4:
		_act()
		t.check(area.ledger.data.fresh==j+1,"取蕊 "+str(j+1))
		if j<3:
			area._process(6.03)
	if not _travel("dry_0"):
		return false
	_act()
	var cue: int = area.sound.last_voice
	area._process(5.02)
	t.check(area.sound.last_voice==cue+1 and "ready_0" in area.active_tags(),"首筛收干只报一次铃并翻出筛签")
	area._process(1.05)
	t.check(area.sound.last_voice==cue+1 and "ready_0" in area.active_tags(),"花圃复花时不能重报已干筛")
	for j in [1,2]:
		if not _travel("dry_"+str(j)):
			return false
		_act()
		t.check(area.ledger.data.racks[j]>0 and demo.feet.position.y==-219,"屋顶晾香 "+str(j))
	var slope: Array = demo.nav.trails.leg("high_to_low")
	var start: float = demo.feet.travelled
	if not t._drive("屋顶接西坡",[demo.feet.position,area.island([15.42,9,-25.62]),area.island([-15.42,9,-25.62]),slope[0]]) or not t._drive("最高晾廊到最低染渠",slope) or not _travel("dry_3"):
		return false
	var wrong: Dictionary = area.use_site(P+"dry_0",demo.feet.position)
	t.check(not wrong.ok and area.ledger.data.racks[0]==0 and demo.feet.position.y==-238,"最低筛不串回楼上")
	_act()
	cue = area.sound.last_voice
	area._process(6.05)
	t.check(area.sound.last_voice==cue+1 and area.ledger.data.racks==[0.0,0.0,0.0,0.0],"后三筛同帧收干合报一次")
	var ready_grams := {}
	for j in 4:
		ready_grams[j] = _model("ready_"+str(j))
		t.check(not ready_grams[j].is_empty() and not _model("dry_"+str(j)).is_empty(),"筛签和真盘实物 "+str(j))
	var state: Dictionary = area.snapshot()
	print("风干 · 屋顶东筛至最低染渠 %.3f 米，实际落差 19 米，四筛同时待收，复花未重响" % (demo.feet.travelled-start))
	if not await _open():
		return false
	t.check(state==area.snapshot(),"重进四筛待收计时一致")
	for j in 4:
		if not _travel("dry_"+str(j)):
			return false
		t.check(ready_grams[j]==_model("ready_"+str(j)),"重进原筛签仍在 "+str(j))
		_act()
		t.check(area.ledger.data.dried==j+1 and _model("dry_"+str(j)).is_empty() and _model("ready_"+str(j)).is_empty(),"取回干蕊、收盘撤签 "+str(j))
		_act()
		t.check(area.ledger.data.dried==j+1 and area.ledger.data.racks[j]==-1,"空筛不得重复取货 "+str(j))
	return true

func _service(shop: int) -> bool:
	if not _choose(shop):
		return false
	_act()
	if not t.check(demo.menu=="workshop","店内服务预览 "+str(shop)):
		return false
	_act()
	return true

func _mix(shop: int,parts: Array) -> bool:
	if not _service(shop) or not t.check(demo.menu=="blend","借用铺内缝囊台"):
		return false
	for j in posmod(demo.recipes.find(parts)-demo.recipe_index,demo.recipes.size()):
		_act(KEY_RIGHT)
	var powder: int = area.ledger.data.powder
	_act()
	return t.check(area.ledger.data.last_mix==parts and area.ledger.data.powder==powder-1,"店内缝囊 "+str(parts))

func _dining() -> bool:
	if not _service(1) or not t.check(area.ledger.data.powder==3 and area.ledger.data.dried==3,"木杵坊可研三份粉"):
		return false
	for i in 3:
		var parts: Array = [[3,2,1],[1,3,2],[2,1,3]][i]
		if not _mix([3,21,3][i],parts) or not _service([6,12,23][i]):
			return false
		if not t.check(area.ledger.data.perfect==i+1 and area.ledger.data.tastes[i].guest==i and area.ledger.count()==0,"三个食肆与客人逐次试味 "+str(i)):
			return false
		print("同桌 · ",area.ledger.GUESTS[i],"  第 ",i+1," 批 ",parts,"，「",area.ledger.data.tastes[i].note,"」")
	if not _service(1):
		return false
	for i in 3:
		if not _mix(21,[[1,1,4],[4,1,1],[1,4,1]][i]):
			return false
	if not _service(22) or not t.check(demo.menu=="trade" and demo.offer.price==7,"烫金坊替行商开价"):
		return false
	var pending: Dictionary = area.snapshot()
	_act(KEY_ESCAPE)
	t.check(area.snapshot()==pending and area.ledger.count()==3,"铺内看价取消三包仍在")
	if not _service(22) or not await _open():
		return false
	t.check(area.snapshot()==pending and demo.menu.is_empty(),"铺内报价重进不吞货")
	var stock := {}
	for i in 3:
		if not _service(22) or not t.check(demo.menu=="trade" and demo.offer.price==[7,9,12][i],"轮换报价 "+str(i)):
			return false
		stock[i] = _model("sale_"+str(i))
		var old: Dictionary = demo.offer.duplicate(true)
		_act()
		t.check(not stock[i].is_empty() and _model("sale_"+str(i)).is_empty() and area.ledger.data.coins==[7,16,28][i],"轮换陈设和收款 "+str(i))
		var repeat: Dictionary = area.use_site(P+"story_22",demo.feet.position,{"workshop":true,"quote":old},int(old.serial))
		t.check(not repeat.ok and area.ledger.count()==2-i,"异铺重复票拒绝 "+str(i))
	t.check(stock[0]==_model("sale_0") and stock[0]!=stock[1] and stock[1]!=stock[2] and stock[0]!=stock[2],"三次换货实物各异，末次回到首摊")
	var done: Dictionary = area.snapshot()
	if not _travel("return"):
		return false
	_act()
	_act()
	if not t.check(demo.menu=="finished","从各店回到归灯结束页") or not await _open():
		return false
	t.check(done==area.snapshot() and done.perfect==3 and done.coins==28 and done.batches.size()==6 and done.trades.size()==3 and done.stories==visits,"存退重进总账、来客、三转交易和门店均一致")
	t.check("perfect" in area.active_tags() and "served" in area.active_tags() and "indigo" in area.active_tags() and stock[0]==_model("sale_0"),"同桌、亮灯、染绸和货台随读档恢复")
	print("存退 · 第 ",demo.store.generation," 版，24 户、4 筛收干、6 批、3 客合味、3 次换货计 28 茶钱，三次换铺已复原首摊。隔离新档原样读回")
	return true

func run(runner) -> bool:
	t = runner
	demo = t.demo
	area = t.area
	if not await _shops():
		return false
	if not await _drying():
		return false
	return await _dining()
