extends RefCounted
## 只用已公开的蜂场操作制造空花期、补种、封顶与分巢。故意破坏的副本不会进入游戏册。
const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const P:=Map.NS
const BOX:=P+"arch"
const BED:=P+"first"
const CLOCK:=P+"seasons"
var tests:=0
var fails:=0
var sim=Eco.new()

func expect(ok: bool, name: String) -> bool:
	tests+=1
	if not ok:
		fails+=1
		printerr("库存失败 · ",name)
	return ok

func _switch(seed: int) -> void:
	for i in 6:
		if sim.s.variety==seed: return
		sim.act("choose")

func _winter() -> void:
	sim.reset()
	for i in 3: sim.act("use",CLOCK)
	sim.act("use",P+"marten")
	# 在冬天让所有可达花畦都只有休花的金盏葵。
	for id in sim.gardens: expect(sim.act("use",id).ok,"全区休花 · "+id)

func _roundtrip() -> void:
	var wire:String=JSON.stringify(sim.snapshot(),"",true,true)
	var next:=Eco.new()
	next.setup(Map.sites())
	expect(next.restore(JSON.parse_string(wire)),"重入 "+next.last_error)
	sim=next

func _inventory() -> void:
	_winter()
	var base:int=sim.total_honey()
	expect(base==12 and sim.s.colonies.size()==3,"初始三群十二份")
	sim.advance(180.)
	for id in sim.boxes:
		var g:Dictionary=sim.resident(id)
		if g.is_empty(): continue
		expect(g.stock==4 and g.pending==0 and g.trips==0 and g.stage==0,"休花不出勤 "+id)
		for k in 4: expect(not sim.act("use",id).ok,"休花拒收 "+id)
		expect(not sim.act("split",id).ok,"不足两家口粮拒分 "+id)
	_roundtrip()
	sim.advance(180.)
	expect(sim.s.made==0 and sim.s.gathered==0 and sim.s.honey==0 and sim.total_honey()==base,"休花六分钟净增零")
	print("全区休花  六畦  三群  360 模拟秒  留粮 ",sim.total_honey(),"  收得 ",sim.s.gathered,"  产量 ",sim.s.made)
	_switch(3)
	expect(sim.act("use",BED).ok,"冬补雪绒蔷")
	sim.advance(8.7)
	expect(sim.resident(BOX).stock==7,"冬蔷首趟三份")
	expect(not sim.act("split",BOX).ok and sim.resident(BOX).stock==7,"七份拒分")
	sim.advance(8.7*3.)
	var g:Dictionary=sim.resident(BOX)
	expect(g.stock==16 and g.trips==4,"第四趟 16")
	sim.advance(6.5)
	expect(g.stock==16 and g.pending==2,"第五趟只进两份")
	_roundtrip()
	sim.advance(2.2)
	g=sim.resident(BOX)
	expect(g.stock==18 and g.pending==0 and g.trips==5,"精确封顶 18")
	sim.advance(60.)
	expect(g.stock==18 and g.trips==5 and sim.s.bed[BED].left==1,"满箱不耗最后一趟")
	expect(sim.act("use",BOX).ok and not sim.act("use",BOX).ok,"满箱只收一次")
	expect(g.stock==4 and sim.s.honey==14,"保留满四份，取走十四份")
	sim.advance(8.7)
	expect(g.stock==7 and g.trips==6 and sim.s.bed[BED].left==0,"第六趟耗尽")
	var total:int=sim.total_honey()
	sim.advance(120.)
	expect(sim.total_honey()==total and g.stock==7 and g.stage==0,"谢花后待机")
	expect(sim.act("use",BOX).ok and sim.s.honey==17 and g.stock==4,"短花期尾蜜")
	expect(sim.act("use",BED).ok,"原畦补种同品种")
	sim.advance(17.4)
	total=sim.total_honey()
	expect(sim.act("split",BOX).ok and sim.s.colonies.size()==4,"补种两趟可分巢")
	expect(sim.total_honey()==total and g.stock==6,"划走四份守恒")
	_roundtrip()
	print("补种追踪  4 → 7 → 16 + 待封 2 → 18  连收 14  最后一趟 3  花谢静置 120 秒  补种分巢 ",sim.s.colonies.size()," 群  合计 ",sim.total_honey())

func _seasons() -> void:
	for season in 4:
		for seed in 6:
			sim.reset()
			for k in season: sim.act("use",CLOCK)
			_switch(seed)
			sim.act("use",BED)
			sim.advance(8.7)
			var yield_amount:int=Eco.YIELDS[season][seed]
			var g:Dictionary=sim.resident(BOX)
			expect(g.stock==4+yield_amount and g.pending==0,"季产 %s %s"%[Eco.SEASONS[season],Eco.FLOWERS[seed]])
			expect(sim.s.bed[BED].left==(6 if yield_amount==0 else 5),"有产量才扣访花")
	# 跨季的在途工蜂仍按出发季结算，后续休花。
	sim.reset()
	for i in 2: sim.act("use",CLOCK)
	sim.act("use",BED)
	sim.advance(.1)
	sim.act("use",CLOCK)
	_roundtrip()
	sim.advance(50.)
	expect(sim.resident(BOX).stock==5 and sim.resident(BOX).trips==1,"秋末出发冬季归来")
	# 出花中途换成无产花，不消耗新畦，不产生幽灵蜜。
	_winter()
	_switch(3)
	sim.act("use",BED)
	sim.advance(6.4)
	_switch(0)
	sim.act("use",BED)
	sim.advance(30.)
	expect(sim.s.bed[BED].left==6 and sim.resident(BOX).stock==4 and sim.resident(BOX).trips==0,"访花中途换种")
	print("花季矩阵  4 × 6  加跨季归来、临归换种")

func _faults() -> void:
	sim.reset()
	var clean:Dictionary=sim.snapshot()
	for v in [3,19]:
		var copy:=clean.duplicate(true)
		copy.colonies[0].stock=v
		expect(not sim.restore(copy) and sim.last_error.contains("stock") and sim.s==clean,"拒绝过量或侵占季粮 "+str(v))
	var false_maturity:=clean.duplicate(true)
	false_maturity.colonies[0].pending=3
	false_maturity.colonies[0].stage=2
	false_maturity.colonies[0].tick=21
	var accepted:bool=sim.restore(false_maturity)
	if accepted:
		sim.advance(.1)
		print("反例  从未访花却封出 ",sim.resident(BOX).stock-4," 份")
	expect(not accepted and sim.s==clean,"零趟不能有待封蜜")
	sim.reset()
	sim.act("use",BED)
	sim.advance(6.5)
	var copy:Dictionary=sim.snapshot()
	copy.colonies[0].pending=4
	expect(not sim.restore(copy) and sim.resident(BOX).pending==3,"循香群无接力加成，不能读出四份")
	sim.reset()
	var a:Dictionary=sim.act("use",P+"seeds",43)
	var b:Dictionary=sim.act("use",BED,44)
	expect(a.ok and b.ok and sim.s.last==44,"留种陶瓮只消耗一个操作序号")
	# 真实休花期中只开一畦低产花，封好唯一一趟，提箱。
	# 在副本中把这趟又填回待封栏。单看全场蜜量上限无法识别这次重算。
	_winter()
	_switch(2)
	sim.act("use",BED)
	sim.advance(8.7)
	expect(sim.act("move",BOX).ok and sim.in_hand().stock==5 and sim.s.made==1,"冬铃只封一份后可迁箱")
	var carried:Dictionary=sim.snapshot()
	var twice:=carried.duplicate(true)
	twice.colonies[0].stage=2
	twice.colonies[0].tick=21
	twice.colonies[0].pending=1
	var replayed:bool=sim.restore(twice)
	if replayed:
		sim.act("move",P+"lean")
		sim.advance(.1)
		print("反例  冬铃只访 ",sim.resident(P+"lean").trips," 趟却封了 ",sim.s.made," 次单份蜜")
	expect(not replayed and sim.s==carried,"同一趟不能在封蜜和待封栏各占一次")
	expect(sim.restore(carried),"原提箱存档仍可恢复")
	var fake_bed:=carried.duplicate(true)
	fake_bed.bed[BED].revision+=1
	expect(not sim.restore(fake_bed) and sim.last_error.contains("replants") and sim.s==carried,"无补种不能多出花期")
	sim.restore(carried)
	var false_style:=carried.duplicate(true)
	false_style.colonies[0].style=2
	expect(not sim.restore(false_style) and sim.last_error.contains("style") and sim.s==carried,"重进不应改变初始群型")
	sim.restore(carried)
	sim.act("move",BOX)
	sim.advance(.1)
	var flight:Dictionary=sim.snapshot()
	expect(flight.colonies[0].stage==1 and flight.colonies[0].yield==1,"冬铃已开始下一趟")
	# 暮秋、盛夏也有朱铃藤，但这一季才补种，不能据此否定跨季访花。
	expect(sim.restore(flight),"正常访花可读")

func _mixed() -> void:
	# 散布在封盖前后、换种和提放之间的读档，避免只覆盖手工挑出的整秒。
	sim.reset()
	var rng:=RandomNumberGenerator.new()
	rng.seed=301048
	var saves:=0
	var samples:=0
	for i in 1080:
		var target:String=sim.boxes[rng.randi_range(0,sim.boxes.size()-1)]
		match rng.randi_range(0,12):
			0: sim.act("use",CLOCK)
			1: sim.act("use",P+"marten")
			2: sim.act("use",P+"seeds")
			3,4,5:
				sim.act("use",sim.gardens[rng.randi_range(0,sim.gardens.size()-1)])
			6,7: sim.act("move",target)
			8: sim.act("split",target)
			9: sim.act("use",P+"fire")
			10: sim.act("use",P+"meal")
			_: sim.act("use",target)
		sim.advance(rng.randf_range(.001,5.12))
		samples+=1
		if i%9==0:
			var before:Dictionary=sim.snapshot()
			_roundtrip()
			saves+=1
			if before!=sim.s:
				for field in before:
					if before[field]!=sim.s[field]:
						print("不一致字段 ",field," ",JSON.stringify(before[field],"",true,true)," → ",JSON.stringify(sim.s[field],"",true,true))
			expect(before==sim.s,"连续混合操作 %d 次，重载无差异"%i)
			if fails>0: break
	var pending:=0
	for g in sim.s.colonies: pending+=g.pending
	expect(sim.total_honey()==12+sim.s.made+pending,"分巢与烹饪后全场库存守恒")
	print("混合操作  ",samples," 次  JSON 重载 ",saves," 次  群数 ",sim.s.colonies.size(),"  搬迁 ",sim.s.migrations,"  补种 ",sim.s.replants,"  蜜账 ",sim.total_honey())

func run() -> int:
	sim.setup(Map.sites())
	_inventory()
	_seasons()
	_mixed()
	_faults()
	print("花期库存  检查 ",tests,"  失败 ",fails)
	return fails
