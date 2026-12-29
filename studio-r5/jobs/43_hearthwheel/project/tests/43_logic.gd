extends SceneTree

const Circuit := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Kitchen := preload("res://districts/glass_deep/43_hearthwheel/43_kitchen.gd")
var bad := 0
var checked := 0

func want(v: bool, name: String) -> void:
	checked += 1
	if not v:
		printerr("失败  ",name)
		bad += 1

func _initialize() -> void:
	var road := Circuit.new()
	var kitchen := Kitchen.new()
	var total := 0.0
	print("43 纯逻辑，地址和中心线抽样不作为实走里程")
	for key in road.trails:
		var route: PackedVector3Array = road.trails[key]
		var d := 0.0
		var gaps := 0
		for i in route.size()-1:
			var a := route[i]
			var b := route[i+1]
			d += a.distance_to(b)
			var n := maxi(1,ceili(a.distance_to(b)/.5))
			for j in n:
				var p := a.lerp(b,float(j)/n)
				if road.solid(p) or absf(road.floor_at(p)-p.y)>.15:
					if gaps<2:
						print("断面 ",key," ",p," y ",road.floor_at(p))
					gaps += 1
		total += d
		print(key," 中心线 ",snappedf(d,.001)," m 异常 ",gaps)
		want(gaps==0,key+" 连通")
	want(total-7.0>=6000,"路线长度预算")
	want(road.floor_at(Circuit.ORIGIN+Vector3(0,0,-86))==-228,"桥下")
	want(absf(road.floor_at(Circuit.ORIGIN+Vector3(0,5.76,-86))+222.24)<.002,"桥上")
	for key in road.stops:
		want(not road.solid(road.stops[key][0]),key+" 接触点")
	for i in 4:
		kitchen.reset()
		var manual := i==3
		if not manual:
			want(kitchen.act("sluice",1).ok,"抬闸")
			kitchen.tick(12.0)
		var stage := 1
		for op in (["foot","stone","fire"] if manual else ["catch","grind","steam"]):
			stage += 1
			want(kitchen.act(op,stage).ok, op+" 可开工")
			var pristine := kitchen.copy()
			want(not kitchen.act(op,stage).ok and kitchen.state==pristine,"去重 "+op)
			kitchen.tick(.66)
			var cut := kitchen.copy()
			var restore := Kitchen.new()
			want(restore.load_checked(JSON.parse_string(JSON.stringify(cut))),op+" 中断")
			restore.tick(6)
			kitchen.tick(6)
			want(restore.state.hand==kitchen.state.hand and kitchen.mass(kitchen.state)==16,"恢复 "+op)
		want(kitchen.act("send%d" % (i%3),5).ok,"出篮")
		kitchen.tick(5)
		var reload := Kitchen.new()
		want(reload.load_checked(kitchen.copy()),"出篮存读")
		reload.tick(25)
		want(reload.act("inn",6).ok and reload.state.hand=="home","分糕")
		want(reload.act("return",7).ok and reload.state.taken==1,"带回")
		want(reload.mass(reload.state)==16 and reload.validate(reload.state)=="","总账")
		if not manual:
			reload.act("sluice",8)
			reload.tick(1.95)
			want(reload.state.speed[0]==0.0 and reload.state.speed[3]>.15,"停水有迟滞")
			reload.tick(26)
			var stopped: Array = reload.state.phase.duplicate()
			reload.tick(5.0)
			want(stopped==reload.state.phase,"不能永动")
	var saved := kitchen.copy()
	for key in Kitchen.FIELDS:
		var damaged := kitchen.copy()
		damaged.erase(key)
		want(not kitchen.load_checked(damaged) and key in kitchen.last_error and saved==kitchen.state,"缺字段 "+key)
	var forged := saved.duplicate(true)
	forged.reserve = Kitchen.TOTAL
	want(not kitchen.load_checked(forged) and kitchen.state==saved,"守恒拒收")
	print("43 逻辑合计 ",checked," 失败 ",bad)
	quit(1 if bad else 0)
