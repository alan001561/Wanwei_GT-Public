extends "res://voyage/liuhuo/story_test.gd"
## 分站测试鼠标，复用玩家主场景按键及渲染后的命中范围。各站直接就位，步行另测。
var taps:=0
var methods:={}
var total:=0

func press(p:Vector2,key:=MOUSE_BUTTON_LEFT) -> void:
	var xy:Vector2=root.get_screen_transform()*(p*b.zoom+b.offset)
	# Input.parse_input_event 接受窗口客户区坐标，去掉屏幕原点。
	xy-=root.get_screen_transform().origin
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.pressed=down
		ev.button_index=key
		ev.position=xy
		ev.global_position=xy
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await physics_frame
	taps+=1

func hit(cmd:String,n:=-1) -> bool:
	await RenderingServer.frame_post_draw
	for rect in b.hit_zones:
		if rect.cmd==cmd and rect.n==n:
			await press(rect.rect.get_center())
			return true
	return expect(false,"找不到按钮 %s %d 状态 %d"%[cmd,n,b.mode])

func next_until(want:int) -> bool:
	for attempt in 7:
		if b.mode not in [b.SPEAK,b.CINEMA]:break
		if not await hit("next"):return false
	return expect(b.mode==want,"点击翻页后为 %d，应为 %d"%[b.mode,want])

func plate() -> bool:
	var k=b.kit
	var c:Vector2=b.work_center
	if not await hit("watch"):return false
	await frames(12)
	if not expect(b.watching and b.hit_zones.is_empty(),"进入四秒近看"):return false
	await press(Vector2(352,231))
	if not expect(not b.watching and b.mode==b.WORK and k.step==0,"点击结束近看"):return false
	methods[k.kind]=1
	if k.kind=="order":
		await press(c+Vector2(((int(k.rec.answer[0])+1)%3-1)*129,0))
	else:
		await press(c+Vector2(26,26) if k.kind=="fill" else c+Vector2.UP*77 if k.kind in k.CIRCLE else c+Vector2(-155,0))
		if k.at_target():await hit("right")
		if not await hit("serve"):return false
	if not expect(b.mode==b.WORK and k.step==0 and k.blink>0,"错选有提示"):return false
	for z in k.rec.answer.size():
		var v=k.rec.answer[z]
		if k.kind=="order":
			await press(c+Vector2((int(v)-1)*129,0))
		else:
			if k.kind=="fill":await press(c)
			elif k.kind in k.LINEAR:await press(c+Vector2((int(v)-4)*38.75,0))
			else:await press(c+Vector2.UP.rotated(float(v)*TAU/8.)*77.)
			if not expect(k.at_target(),"鼠标可调节 "+str(k.rec.food)):return false
			if not await hit("serve"):return false
		if not expect(k.step==z+1,"每次按下只前进一步"):return false
	total+=1
	return expect(b.mode==b.SPEAK,"点击完成厨事")

func station(i:int) -> bool:
	var dir:Vector3=f.service(i)-f.actor_pos(i)
	game._place(f.service(i),game.WALK,atan2(dir.x,dir.z),-.14)
	game._update_camera(1.)
	for z in 200:
		if f.people.has(i) and f.who_near()==i:break
		await physics_frame
	await tap(KEY_X)
	return expect(b.mode==b.SPEAK and b.talking==i,"到达灶前")

func exercise() -> void:
	b=game.nightbook
	f=game.market
	if not expect(DisplayServer.get_name()!="headless","需有渲染窗口"):return
	stage="笺页与来历"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await tap(KEY_M)
	if not await hit("back"):return
	if not expect(not b.reading() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"点击关闭不意外锁住鼠标"):return
	await tap(KEY_M)
	await frames(10)
	print("POINTER screen=",root.size," viewport=",b.size," zoom=",b.zoom," offset=",b.offset," window=",root.get_screen_transform())
	var origins:={}
	for idx in [0,1]:
		if not await hit("tab",idx):return
		if not await hit("origin"):return
		if not expect(b.origins and b.tab==idx,"点击初来人间"):return
		for z in b.tab_len():
			var d:Dictionary=b.cooks[b.ORDER[b.selected]] if b.tab==0 else b.locals[b.selected]
			origins[d.origin]=d.who
			await press(Vector2(148,223),MOUSE_BUTTON_WHEEL_DOWN)
			if not expect(b.selected==(z+1)%b.tab_len(),"滚轮翻阅"):return
		await tap(KEY_C)
		if not expect(not b.origins,"按 C 返回"):return
	if not expect(origins.size()==23 and b.overflow==0,"二十三段来历独立排版"):return
	if not await hit("tab",2) or not await hit("select",5):return
	if not expect(b.tab==2 and b.selected==5,"选中星盐渊"):return
	await press(Vector2(7,7),MOUSE_BUTTON_RIGHT)
	if not expect(not b.reading(),"右键退出寻味笺"):return
	stage="街坊的手艺"
	for row in WALKS:
		if row.size()<3:continue
		var group=game.neighbors
		var i:int=row[2]
		var p:Vector3=Vector3(row[0],group.feet[i].y,row[1])
		p.y=game.island.floor_height(p)
		var dir:Vector3=p-group.feet[i]
		game._place(p,game.WALK,atan2(dir.x,dir.z),-.102)
		game._update_camera(1.)
		for tick in 200:
			if group.live.has(i) and group.current==i and game.running_time>group.lock_until:break
			await physics_frame
		await tap(KEY_X)
		if not await next_until(b.WORK) or not await plate() or not await next_until(b.FREE):return
		if not expect(game.signatures&(1<<i)!=0 and not b.tray,"街坊与食案"):return
	stage="船票与八灶"
	game.home()
	await tap(KEY_M)
	if not await hit("ferry") or not await next_until(b.FREE):return
	for i in 88:
		if not game.traveling:break
		await physics_frame
	if not expect(f.in_market(),"小渡落脚"):return
	if not await station(8) or not await next_until(b.FREE):return
	for i in 8:
		stage="帮厨·"+str(b.cooks[i].food)
		if not await station(i) or not await next_until(b.WORK):return
		if i in [0,4,5]:
			await frames(18)
			var v:int=game.firelights
			if i==4:await press(Vector2(60,33),MOUSE_BUTTON_RIGHT)
			else:await hit("back")
			if not expect(not b.reading() and game.firelights==v and not f.stoves[i].on_stage and not f.stoves[i].prop.visible and f.people[i].anim.current_animation=="idle","中断未加灶火"):return
			await frames(18)
			if not await station(i) or not await next_until(b.WORK):return
		if not await plate() or not await next_until(b.FREE):return
	stage="铲锅巴与两席"
	if not await ring_harbor_lamp():return
	for i in 2:
		if not await station(8):return
		if i==0 and (not await next_until(b.WORK) or not await plate()):return
		if not await next_until(b.CHOICE) or not await hit("choice",i):return
		if not expect(b.mode==b.CINEMA and b.choice==i and b.lines.size()==4,"两席有彩蛋"):return
		if not await next_until(b.FREE):return
	if not expect(total==23 and methods.size()==13 and game.firelights==255 and game.signatures==16383 and game.seatings==3 and b.overflow==0,"厨事完整"):return
	print("LIUHUO POINTER PASS clicks=",taps," recipes=",total," kinds=",methods.size()," origins=",origins.size()," overflow=",b.overflow)
