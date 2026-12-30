extends "res://voyage/neighbor_test.gd"
## 独立模拟键鼠输入。运动、搭船、任务以及收好手印均走玩家主场景，不写进度或绕开碰撞。
var b
var f
var dish_order:=[0,1,2,3,4,5,6,7]

func speak_until(next_mode:int) -> bool:
	for i in 8:
		if b.mode!=b.SPEAK:break
		await tap(KEY_E,1)
	return expect(b.mode==next_mode,"交谈后状态 %d 应为 %d"%[b.mode,next_mode])

func ready_at(i:int) -> bool:
	var diff:Vector3=game.pos-f.actor_pos(i)
	await face(atan2(diff.x,diff.z))
	for frame in 480:
		if f.people.has(i) and f.who_near()==i:break
		await physics_frame
	return expect(f.people.has(i) and f.who_near()==i and f.people[i].node.visible,"在 %d 摊前站稳且人物可见"%i)

func go_to_stove(i:int) -> bool:
	var p:Vector3=f.service(i)
	if not await drive(Vector3(game.pos.x,f.CENTER.y,f.CENTER.z)):return false
	if not await drive(Vector3(p.x,f.CENTER.y,f.CENTER.z)):return false
	if not await drive(p):return false
	return await ready_at(i)

func move_cursor() -> bool:
	var chef=b.kit
	var initial:int=chef.step
	var started:bool=chef.manual
	if chef.kind in ["cut","pound"] and not started:await tap(KEY_RIGHT)
	for _t in 15:
		if chef.at_target():break
		if chef.kind=="fill":
			if chef.lump.x!=0:await tap(KEY_LEFT if chef.lump.x>0 else KEY_RIGHT)
			else:await tap(KEY_UP if chef.lump.y>0 else KEY_DOWN)
		elif chef.kind=="order":await tap(KEY_RIGHT)
		else:await tap(KEY_LEFT if chef.cursor>chef.rec.answer[initial] else KEY_RIGHT)
	if not expect(chef.at_target(),"可用方向键抵达目标 %s"%str(chef.rec.food)):return false
	await tap(KEY_E,3)
	return expect(chef.step==initial+1,"按住 E 一步一答")

func help_cook(i:int) -> bool:
	stage="厨事·"+str(b.cooks[i].food)
	if not await go_to_stove(i):return false
	await tap(KEY_X,2)
	if not expect(b.mode==b.SPEAK and b.talking==i and b.page==0 and not b.from_town,"初访掌灶人"):return false
	await tap(KEY_RIGHT)
	await tap(KEY_LEFT)
	expect(b.page==0,"交谈可回读")
	if not await speak_until(b.WORK):return false
	var start:Vector3=game.pos
	var state:int=game.firelights
	await tap(KEY_F9)
	await tap(KEY_F6)
	await tap(KEY_2)
	await tap(KEY_TAB)
	await tap(KEY_M)
	expect(b.mode==b.WORK and game.pos==start and not game.traveling and not game.chart.help,"厨事时不穿透正在使用的按键")
	if b.kit.kind=="cut":await tap(KEY_LEFT)
	if b.kit.at_target():await tap(KEY_RIGHT)
	await tap(KEY_SPACE)
	expect(b.kit.step==0 and b.kit.blink>0 and game.firelights==state,"错选重来，不扣也不送进度")
	if i in [0,4,5]:
		var remember=[b.kit.step,b.kit.cursor,b.kit.lump,b.kit.timer,b.kit.manual]
		await tap(KEY_H)
		await frames(39)
		expect(b.watching and b.hit_zones.is_empty() and f.stoves[i].on_stage,"H 观看手艺时隐藏面板")
		await tap(KEY_F9)
		await tap(KEY_LEFT)
		await tap(KEY_ESCAPE)
		expect(not b.watching and b.mode==b.WORK and game.firelights==state and game.pos==start,"退出近看，仍在原摊位")
		expect(remember==[b.kit.step,b.kit.cursor,b.kit.lump,b.kit.timer,b.kit.manual],"近看期间手艺进度暂停")
		await tap(KEY_H)
		await frames(246)
		expect(not b.watching and b.mode==b.WORK and game.firelights==state and game.pos==start,"看完四秒，自动回到做菜")
	if i==0:
		if not await move_cursor():return false
		await tap(KEY_ESCAPE)
		expect(not b.reading() and game.firelights==0 and not f.stoves[i].on_stage and not f.stoves[i].prop.visible,"半途退出")
		await frames(20)
		await tap(KEY_E)
		if not await speak_until(b.WORK):return false
		expect(b.kit.step==0,"停下后重开")
	var total:int=b.kit.rec.answer.size()
	for j in total:
		if not await move_cursor():return false
		expect(game.pos==start,"方向键只动厨事")
	expect(b.mode==b.SPEAK and b.next=="finish" and game.firelights==(state|(1<<i)),"完成并展示结果")
	expect(saved_fields().get("firelights")==game.firelights and f.dishes[i].visible,"端菜与航记一致")
	if not await speak_until(b.FREE):return false
	print("COOK ",i," ",b.cooks[i].who," ",b.cooks[i].food," steps=",total," lights=",game.firelights," pos=",game.pos)
	if i==2:
		await tap(KEY_F6)
		await home()
		await travel(KEY_F9)
		expect(f.in_market() and on_floor() and game.firelights==7 and game.host_met==1,"存读档记住灶火和甲板")
		if not await ready_at(i):return false
	if i in [0,2,7]:
		await tap(KEY_X)
		expect(b.next=="repeat" and b.lines[0]==b.cooks[i].again,"重访有独立对白")
		if i==2:
			if not await speak_until(b.WORK):return false
			for j in total:
				if not await move_cursor():return false
			if not await speak_until(b.FREE):return false
			expect(game.firelights==7,"重做不重复计数")
		else:await tap(KEY_ESCAPE)
	return true

func open_ferry() -> bool:
	stage="查看船票"
	await tap(KEY_M,3)
	expect(b.mode==b.BOOK and b.tab==0 and b.selected==0,"寻味笺首页")
	var start:Vector3=game.pos
	for k in 4:
		for row in b.tab_len():
			await tap(KEY_S)
			expect(game.pos==start and b.mark_text(b.selected).length()>0,"名册有内容且暂停行走")
		await tap(KEY_RIGHT)
	await tap(KEY_F)
	if not expect(b.mode==b.SPEAK and b.next=="ferry" and b.page==0,"从寻味笺登船仍会读船票"):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_X,2)
	if not expect(b.mode==b.SPEAK and b.next=="ferry" and b.page==0,"开场 X 收到红票"):return false
	await tap(KEY_ENTER,2)
	expect(b.page==1,"按键重复事件不翻过整页")
	await tap(KEY_SPACE)
	if not await travel(KEY_E,true):return false
	if not expect(f.in_market() and on_floor() and game.phase==0 and not game.host_met,"首次抵达留火渡"):return false
	await tap(KEY_TAB)
	expect(game.chart.help and game.chart.atlas.level==4,"渡内自动显示近岸图")
	await tap(KEY_MINUS)
	expect(game.chart.atlas.level==3,"缩小海图")
	await tap(KEY_TAB)
	await tap(KEY_L)
	expect(f.low and game.low,"轻量画质同步")
	if not await ready_at(8):return false
	await tap(KEY_X)
	if not expect(b.talking==8 and b.next=="hello" and b.page==0,"找到余晚"):return false
	if not await speak_until(b.FREE):return false
	expect(game.host_met==1 and b.target==0 and not b.lost_save and saved_fields().get("host_met")==1,"铜勺、灯和寻人指引")
	print("TICKET PASS arrival=",game.pos," host_met=",game.host_met," low=",game.low)
	return true

func ring_harbor_lamp() -> bool:
	stage="归灯宴·等港灯亮"
	if not await go_to_stove(8):return false
	await tap(KEY_X)
	expect(b.next=="home" and not game.seatings,"未开原宴先去点灯")
	if not await travel(KEY_E):return false
	expect(game.pos==game.DOCK and game.phase==0,"回栈桥接鱼")
	await tap(KEY_E,2)
	check_task(1,0)
	for waypoint in [game.SPAWN,PORCH,DOOR]:
		if not await drive(waypoint):return false
	await tap(KEY_E,2)
	check_task(2,0)
	for waypoint in [PORCH,game.SPAWN,game.DOCK]:
		if not await drive(waypoint):return false
	await tap(KEY_E,2)
	check_task(3,1)
	await frames(60)
	expect(game.weather==2 and game.firelights==255 and game.seatings==0,"完成原版三步")
	print("HOME PASS fish / inn / lamp meals=",game.meals," phase=",game.phase," weather=",game.weather)
	return true

func seat_question() -> bool:
	if not game.last_table:
		if not await speak_until(b.WORK):return false
		expect(b.kit.kind=="scoop" and b.talking==8,"跟潮汤姑娘铲锅巴")
		for j in 3:
			if not await move_cursor():return false
		expect(game.firelights==255 and game.seatings==0 and b.next=="decide","第九口不改变八灯")
	return await speak_until(b.CHOICE)

func conclude(ending:int,skip:bool) -> bool:
	stage="开席·"+str(ending)
	if not await ready_at(8):return false
	var had:int=game.seatings
	var orig:=snapshot()
	var stamps:int=game.logbook
	await tap(KEY_X)
	if not await seat_question():return false
	await tap(KEY_LEFT)
	await tap(KEY_RIGHT)
	if b.choice!=ending:await tap(KEY_RIGHT)
	if ending==0 and game.seatings==0:
		await tap(KEY_ESCAPE)
		expect(game.seatings==0 and not b.reading(),"选择前反悔")
		await tap(KEY_X)
		if not await seat_question():return false
	await tap(KEY_E,1)
	if not expect(b.mode==b.CINEMA and b.cutscene and b.page==0,"进入实时结局"):return false
	expect(game.last_table==ending+1 and game.seatings==(had|(1<<ending)),"分支独立收录")
	expect(f.dishes[8].visible and saved_fields().get("seatings")==game.seatings and saved_fields().get("weather")==orig.weather,"席面与原天气已存档")
	var length:int=b.lines.size()
	expect(length==(4 if game.signatures==16383 else 3),"换班手印彩蛋")
	for k in length:
		await frames(50)
		if not expect(b.mode==b.CINEMA and b.page==k,"夜话页序"):return false
		expect(game.pos==orig.pos and game.eye.global_position.is_finite() and game.eye.position.distance_to(game.pos)>.95,"镜头移动保留玩家位置")
		if k==2 and ending==0:expect(game.weather==3 and b.cutscene.boat.visible,"雾晨靠窗")
		if k<3 and ending==1:expect(b.cutscene.boat.visible and b.cutscene.boat.has_node("Banquet"),"船载长桌")
		if skip and k==2:
			await tap(KEY_ESCAPE)
			break
		await tap(KEY_E,1)
	await frames(18)
	expect(not b.reading() and not b.cutscene and game.get_node_or_null("SupperFilm")==null,"临时镜头与道具已回收")
	expect(game.pos==orig.pos and game.weather==orig.weather and is_equal_approx(game.eye.fov,69.) and f.shuttle.visible and game.logbook==stamps,"原位置、天气、视角与航印不变")
	if not await ready_at(8):return false
	print("ENDING ",ending+1," pages=",length," skip=",skip," mask=",game.seatings," signatures=",game.signatures," returned=",game.pos)
	return true

func exercise() -> void:
	b=game.nightbook
	f=game.market
	if not await open_ferry():return
	for i in dish_order:
		if i==3:await tap(KEY_L)
		if not await help_cook(i):return
		if i==3:
			if not await drive(Vector3(game.pos.x,f.CENTER.y,f.CENTER.z)):return
			if not await drive(f.CENTER+f.TABLE+Vector3(2.24,0,0)):return
			await tap(KEY_X)
			expect(b.mode==b.SPEAK and b.title=="席边的旧木凳","沿过道走到席边")
			await tap(KEY_E)
	expect(game.firelights==255 and b.target==8,"八口灶全部点亮")
	if not await ring_harbor_lamp():return
	if not await travel(KEY_X):return
	if not await conclude(0,false):return
	await tap(KEY_N)
	await frames(55)
	if not await conclude(1,true):return
	await home()
	await travel(KEY_F9)
	expect(game.seatings==3 and game.last_table==2 and game.meals==1 and game.logbook==0 and f.in_market(),"F9 两个分支，不伪造航印")
	await tap(KEY_M)
	await tap(KEY_LEFT)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	expect(b.tab==3 and b.marked(2) and b.marked(3) and not b.marked(4),"复读夜话保留两席")
	await tap(KEY_E)
	expect(b.mode==b.CINEMA and b.choice==0 and game.seatings==3,"笺页复听第一夜")
	await tap(KEY_ESCAPE)
	await travel(KEY_F)
	expect(game.pos==game.DOCK and saved_fields().get("seatings")==3,"回港存档")
	if not failures:print("LIUHUO STORY PASS cooks=9 fire=8 choices=2 phase=",game.phase," stamps=",game.logbook)
