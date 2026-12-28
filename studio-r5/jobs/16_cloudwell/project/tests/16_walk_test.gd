extends "res://tests/16_route_test.gd"

func walk_chain(name: String, points: Array) -> bool:
	var length_before: float=g.travel
	for p in points:
		if not go(p,name):
			return false
	check(not w.joined and w.grain==0,"未修水也能通过 "+name)
	print(name," · 经过 ",points.size()," 处，步行 %.2f 米，落点 "%(g.travel-length_before),where())
	return true

func back_at_bridge(high: bool) -> void:
	var q:=Vector3(-25,0 if high else -9,-47)
	check(g.pivot.position.distance_to(Plan.SPAWN+q)<.23,"井桥分层脚下")
	tap(KEY_R)
	var path: PackedVector3Array=g.guide.route
	check(g.guide.id=="16_cloudwell/return" and path.size()>5,"分层回程引导")
	if path.size()>5:
		check(absf(path[0].y-q.y)<.12 and absf(path[1].y-q.y)<.5,"路标没有穿层")
		print("桥上返程" if high else "桥下返程"," · 第一段 ",path[0]," → ",path[1],"，建议 %.2f 米"%g.guide.distance)
	tap(KEY_R)

func test() -> void:
	before_visitor=fingerprint()
	await spawn()
	var bridge: Array=Plan.ROADS.west.duplicate()
	var ford: Array=Plan.ROADS.ford.duplicate()
	var dry: Array=Plan.ROADS.dry.duplicate()
	var main: Array=Plan.ROADS.main.duplicate()
	var top: Array=Plan.ROADS.top.duplicate()
	var ok:=walk_chain("井台到桥面",[top[2],top[1],top[0],bridge[1],bridge[2]])
	if ok:
		back_at_bridge(true)
		ok=walk_chain("西脊绕行到旱埂",bridge.slice(3))
	if ok:
		dry.reverse()
		ok=walk_chain("旱埂回高处",dry.slice(1)+[top[4],top[3],top[2]])
	if ok:
		ok=walk_chain("由主埂抵浅滩",main.slice(1)+ford.slice(1,4))
	if ok:
		back_at_bridge(false)
		ok=walk_chain("涉滩回桥头",ford.slice(4)+[top[1],top[2]])
	if ok:
		ok=walk_chain("井台折返",[Vector3.ZERO,Plan.BACK])
	if ok:
		check(g.nearest.get("kind")=="return" and not w.joined,"无需前置即可回程")
		# 只核验到达，不写测试旅程卷。
	for id in Plan.GATES:
		var gate: Array=Plan.GATES[id]
		var away: Vector3=gate[0]-gate[1]*11.0
		var hint: Dictionary=g.directions.next(away+Plan.SPAWN,w,true)
		check(hint.route.size()>180 and hint.distance>2000 and hint.route[-1]==Plan.BACK,"边口回程 "+id)
		check((hint.p-(away+Plan.SPAWN)).dot(gate[1])<0,"边口指向区内 "+id)
		print(id," · 返程提示 %.2f 米，首段朝内 "%hint.distance,(hint.p-(away+Plan.SPAWN)).dot(gate[1])<0)
	check(before_visitor==fingerprint(),"无访客卷访问写入")
	print("不修水的回环 · %.2f 米，单步最大 %.4f 米，%d 次模拟输入，%d 项检查，失败 %d"%[g.travel,largest,injections,checks,errors])
	await release_scene()
	quit(0 if errors==0 else 1)
