extends "res://voyage/liuhuo/story_test.gd"
## 沿原街坊的通行路线逐人做菜。检验手印、桌上点心、身份、夜话与重访。
func street() -> bool:
	var group=game.neighbors
	var signed_bits:=0
	for row in WALKS:
		var waypoint:=Vector3(row[0],0,row[1])
		if not await drive(waypoint):return false
		if row.size()<3:continue
		var i:int=row[2]
		var data:Dictionary=b.locals[i]
		stage="街坊·"+str(data.who)
		var delta:Vector3=game.pos-group.feet[i]
		await face(atan2(delta.x,delta.z))
		for k in 340:
			if group.current==i and group.live.has(i) and game.running_time>group.lock_until:break
			await physics_frame
		if not expect(group.current==i and group.live.has(i),"实走到原来客跟前"):return false
		expect(group.NAMES[i]==data.food and group.IDS[i]==data.id,"食名身份一致")
		if i==0:
			await tap(KEY_Q)
			expect(game.met==1 and game.signatures==0,"只问候没有手印")
		await tap(KEY_X,2)
		if not expect(b.mode==b.SPEAK and b.from_town and b.talking==i and b.face==data.who,"听街坊的手艺"):return false
		if not await speak_until(b.WORK):return false
		expect(is_instance_valid(b.hand_model) and b.hand_model.joints.has("chest") and b.hand_model.enabled,"街坊手臂与身体动作")
		expect(is_instance_valid(b.tray) and b.tray.has_node("Taste%d"%i),"食盘出现")
		await frames(18)
		if i==3:
			await tap(KEY_ESCAPE)
			expect(game.signatures==signed_bits and not b.tray,"离开灶台无错误手印")
			await tap(KEY_X)
			if not await speak_until(b.WORK):return false
		var total:int=b.kit.rec.answer.size()
		for k in total:
			if not await move_cursor():return false
		signed_bits|=1<<i
		expect(game.signatures==signed_bits and b.mode==b.SPEAK and b.next=="sign","帮厨落印")
		expect(f.sweets[i].visible and f.nameplates[i].visible and f.stamps[i].visible,"灯、点心与姓名同时出现")
		var saved:=saved_fields()
		expect(saved.get("signatures")==signed_bits and saved.get("met")==signed_bits and saved.get("firelights")==0 and saved.get("logbook")==0,"手印独立，问候同一人")
		await tap(KEY_SPACE)
		expect(not b.reading() and not b.hand_model and not b.tray,"退回街道")
		if i==13:
			await tap(KEY_V)
			for k in 350:
				if not group.changing and not game.winter:break
				await physics_frame
			expect(not game.winter and group.live[i].file.ends_with("_spring.glb"),"小照换装")
		await tap(KEY_X)
		expect(b.next=="repeat" and str(b.lines[0]).contains(data.again),"旧身份新对白")
		if i==13:
			if not await speak_until(b.WORK):return false
			expect(is_instance_valid(b.hand_model) and b.hand_model.enabled,"春装也可帮厨")
			for k in total:
				if not await move_cursor():return false
			expect(game.signatures==signed_bits,"换装复做不多收手印")
		await tap(KEY_ESCAPE)
		print("STREET ",data.id," ",data.who," ",data.food," ",b.kit.kind," steps=",total," marks=",signed_bits)
	if not expect(game.signatures==16383 and game.met==16383 and not game.winter,"十四人全部帮厨"):return false
	await tap(KEY_F6)
	await travel(KEY_6)
	await travel(KEY_F9)
	expect(game.signatures==16383 and game.met==16383 and not game.winter and game.logbook==0,"远观不写航印，F9 复原")
	await tap(KEY_M)
	await tap(KEY_RIGHT)
	expect(b.mode==b.BOOK and b.tab==1 and b.marked(7),"笺中可见手艺")
	await tap(KEY_DOWN)
	var mark:int=b.selected
	await tap(KEY_E)
	expect(not b.reading() and game.chart.tracked==mark,"原港追踪指向街坊")
	return true

func exercise() -> void:
	b=game.nightbook
	f=game.market
	if not await street():return
	if not await open_ferry():return
	for i in [7,0,1,2,3,4,5,6]:
		stage="先味后灯·"+str(i)
		if not await go_to_stove(i):return
		await tap(KEY_X)
		if not await speak_until(b.WORK):return
		for k in b.kit.rec.answer.size():
			if not await move_cursor():return
		if not await speak_until(b.FREE):return
		expect(game.signatures==16383 and game.firelights&(1<<i),"任意顺序做菜")
	if not await ring_harbor_lamp():return
	if not await travel(KEY_X):return
	if not await conclude(1,false):return
	if not await conclude(0,true):return
	await tap(KEY_M)
	await tap(KEY_LEFT)
	await tap(KEY_UP)
	expect(b.tab==3 and b.selected==4 and b.marked(4),"十四手印和两席后的尾声")
	await tap(KEY_ESCAPE)
	var spot:Vector3=f.CENTER+Vector3(f.SIDEBOARD.x,0.,4.31)
	for point in [Vector3(game.pos.x,f.CENTER.y,f.CENTER.z),f.CENTER+Vector3(-18.81,0.,0.),f.CENTER+Vector3(-18.81,0.,4.31),spot]:
		if not await drive(point):return
	await face(PI)
	var taste:int=f.dessert_near()
	if not expect(taste>=7 and taste<14,"靠近南面食案"):return
	await tap(KEY_X)
	expect(b.mode==b.BOOK and b.tab==1 and b.selected==taste,"尝点心找到做它的人")
	await travel(KEY_E)
	expect(game.pos==game.DOCK and game.chart.tracked==taste,"可直接返港寻访")
	await travel(KEY_F9)
	expect(game.meals==1 and game.seatings==3 and game.firelights==255 and game.signatures==16383 and game.logbook==0 and not game.winter,"存读完整不串航印")
	if not failures:print("LIUHUO STREET PASS cooked=23 stamps=14 endings=2 extra=1 outfit=2")
