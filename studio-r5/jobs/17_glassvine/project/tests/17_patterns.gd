extends SceneTree

const Brew = preload("res://districts/glass_deep/17_glassvine/17_cellar.gd")
const Storage = preload("res://demo/17_save.gd")
var failures:Array=[]
var passed:=0
var brew=Brew.new()

func expect(ok:bool,label:String) -> void:
	if not ok:
		failures.append(label)
		printerr("失败 ",label)
	else:passed+=1

func check_state(d:Dictionary) -> String:
	if not d.get("cellar") is Dictionary:return "cellar 缺字段"
	return brew.assess(d.cellar)

func _initialize() -> void:
	var storage=Storage.new(true)
	expect(storage.load_newest(check_state).is_empty(),"隔离缺档")
	for vat in 4:
		brew=Brew.new()
		expect(brew.command("pick",0,1),"剪转色果")
		expect(not brew.command("pick",0,1) and brew.s.batch==1,"去重剪果")
		expect(brew.command("press",0,2),"入榨")
		for t in 61:brew.advance(1./60.)
		var mid:=JSON.stringify(brew.s,"",true,true)
		expect(storage.save_state({"cellar":brew.s},check_state),"写入压榨中途 "+storage.info)
		var stored=storage.load_newest(check_state)
		expect(not stored.is_empty(),"读档压榨中途 "+storage.info)
		if not stored.is_empty():
			var resumed=Brew.new()
			expect(resumed.apply(stored.cellar) and resumed.s.grade==1 and resumed.s.stage=="pressing" and absf(resumed.s.elapsed-brew.s.elapsed)<.00001,"恢复半熟和进度")
		brew.advance(-560000.)
		expect(mid==JSON.stringify(brew.s,"",true,true),"负时间不推进")
		for t in 20:brew.advance(.1)
		expect(brew.command("vat",vat,3),"选窖")
		for t in 9:brew.advance(.1)
		var sealed=Brew.new()
		expect(sealed.apply(brew.s) and sealed.s.stage=="sealing","封坛中途离场")
		brew=sealed
		for t in 20:brew.advance(.1)
		var age:float=brew.s.age
		for k in 50:
			var next=Brew.new()
			expect(next.apply(JSON.parse_string(JSON.stringify(brew.s,"",true,true))) and next.s.stage=="rest" and is_equal_approx(next.s.age,age),"重载不熟")
			brew=next
		expect(not brew.command("vat",vat,4),"未熟不可取")
		for t in 1000:
			brew.advance(.1)
			if brew.s.stage=="ready":break
		print("窖 ",vat,"　达到开坛温积的游玩秒数 ",snappedf(brew.s.age,.01))
		expect(brew.command("vat",vat,5),"开坛")
		expect(brew.command("serve",0,6),"置杯")
		for t in 6:brew.advance(.1)
		var s2=Brew.new()
		expect(s2.apply(brew.s),"中途分杯")
		for t in 19:s2.advance(.1)
		expect(s2.s.served==1 and not s2.command("serve",0,6) and s2.s.stage=="empty","单杯单结算")
		expect(storage.save_state({"cellar":s2.s},check_state),"写入回桥 "+storage.info)
		expect(storage.corrupt_probe("age"),"注入缺失 age")
		var fallback=storage.load_newest(check_state)
		print("故障记录 ",storage.info)
		expect(not fallback.is_empty() and storage.recovered and storage.info.contains("cellar.age"),"定位及回退")
		expect(storage.save_state({"cellar":s2.s},check_state),"恢复完整副本")
	var fresh=Brew.new()
	fresh.command("pick",1,1)
	fresh.command("press",1,2)
	for i in 30:fresh.advance(.1)
	expect(fresh.command("press",1,3) and fresh.s.stage=="fresh","鲜饮装瓶")
	expect(fresh.command("season",0,4) and fresh.s.spice==1,"可改调味")
	print("制酿与双档核验 ",passed," 项通过，失败 ",failures.size())
	if failures.is_empty():print("17_PATTERNS_OK")
	quit(0 if failures.is_empty() else 1)
