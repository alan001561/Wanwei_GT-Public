extends "res://voyage/journey.gd"
## 从出生点沿主街、下港横街和海仓外圈实走，用 Q 逐人登记。
const WALKS:=[
	[-71,64.35,0],[-66,64],[-62.6,62.84,13],[-57.3,60.68,1],[-47.7,57.13,2],
	[-34.3,51.84,4],[-16,45],[-7.5,43.04,5],[16.54,37.46,6],[36.52,32.78,7],
	[-16,45],[-16,53,8],[-16,78,10],[-16,95],[-37,95,9],[-55,95],[-55,99,3],
	[-55,121],[-41,121,12],[-55,121],[-55,95],[-58,84.6,11],[-58,83],[-66,64]]

func face(direction:float) -> void:
	for k in 115:
		var gap:float=angle_difference(game.target_yaw,direction)
		if absf(gap)<.028:
			break
		motion([KEY_LEFT if gap>0 else KEY_RIGHT])
		await physics_frame
	motion([])
	await frames(22)
	expect(absf(angle_difference(game.yaw,direction))<.06,"转向来客")

func exercise() -> void:
	stage="归灯宴来客"
	var group=game.neighbors
	var book:=0
	for i in group.feet.size():
		var p:Vector3=group.feet[i]
		print("GUEST ",group.IDS[i]," ",p," blocked=",game.island.blocked(p)," floor=",game.island.floor_height(p))
		expect(p.is_finite() and p.y>.1 and not game.island.blocked(p),"来客脚底 "+group.NAMES[i])
		expect(group.blocked(p) and not game.safe_walk(p).is_finite(),"来客占用位置需避让")
	await tap(KEY_Q)
	expect(game.met==0,"远处不能相识")
	var book_ui=game.chart
	await tap(KEY_B,2)
	expect(book_ui.roster and book_ui.selected==0 and book_ui.atlas.level==4,"名册首位未访")
	var baseline:Vector3=game.pos
	await tap(KEY_UP)
	await tap(KEY_LEFT)
	expect(book_ui.selected==13 and game.pos==baseline,"名册换行翻页且锁步")
	await tap(KEY_TAB)
	expect(book_ui.help and not book_ui.roster and book_ui.atlas.level==0,"收回名册恢复原图")
	await tap(KEY_B)
	await tap(KEY_E,2)
	expect(not book_ui.help and book_ui.tracked==0 and game.phase==0,"访客指引与主线分离")
	for row in WALKS:
		var waypoint:=Vector3(row[0],0,row[1])
		if not await drive(waypoint):
			return
		if row.size()<3:
			continue
		var i:int=row[2]
		stage=group.NAMES[i]
		var diff:Vector3=game.pos-group.feet[i]
		var direction:=atan2(diff.x,diff.z)
		if i==0:
			await face(direction+PI)
			await tap(KEY_Q)
			expect(group.current<0 and game.met==0,"背对来客不能隔空问候")
			await frames(65)
		await face(direction)
		for frame in 360:
			if group.current==i and game.running_time>group.lock_until:
				break
			await physics_frame
		if not expect(group.current==i and group.live.has(i),"问候范围 "+str(group.current)):
			return
		var player:AnimationPlayer=group.live[i].anim
		expect(player.current_animation=="idle" and player.get_animation("idle").loop_mode==Animation.LOOP_LINEAR,"待机")
		await tap(KEY_Q,3)
		book|=1<<i
		expect(player.current_animation=="greet" and group.talking==i,"近身问候")
		expect(game.met==book and saved_fields().get("met")==book,"来客入册")
		expect(group.spoken==group.SAY[i] and book_ui.tracked==-1,"初识对白与指引收束")
		if i==0:
			await frames(65)
			await tap(KEY_Q)
			expect(game.met==1 and group.spoken==group.AGAIN[i],"第二次问候不重复计数")
		if i==13:
			var gaps:=0
			send(KEY_V,true)
			expect(group.live.has(i) and group.live[i].node.visible,"换装首帧不可闪空")
			await physics_frame
			send(KEY_V,false)
			for tick in 360:
				if not group.live.has(i) or not group.live[i].node.visible:
					gaps+=1
				elif group.live[i].file.ends_with("_spring.glb"):
					break
				await physics_frame
			expect(gaps==0,"换装中断帧数 %d"%gaps)
			await tap(KEY_V)
			await frames(34)
			expect(not game.winter and group.current==13 and group.live.has(i) and group.live[i].file.ends_with("_spring.glb"),"换装去重")
			expect(saved_fields().get("winter")==false and game.met==book,"同身份")
		await capture("neighbor-"+group.IDS[i])
		print("MET ",group.IDS[i]," ",book)
	await home()
	if not await travel(KEY_F9):
		return
	expect(game.met==16383 and not game.winter and game.phase==0 and game.logbook==0,"读档完整，与主线分离")
	await tap(KEY_B)
	for k in 14:
		var p:Vector3=group.feet[book_ui.selected]
		expect(book_ui.atlas.center.distance_to(Vector2(p.x,p.z))<.01,"来客簿地图定位")
		await tap(KEY_RIGHT)
		if k%2==1:
			await tap(KEY_DOWN)
	await tap(KEY_ESCAPE)
	expect(not book_ui.help and not book_ui.roster and game.met==16383,"退出完整名册")
	if not failures:
		print("GUESTS PASS met=14 styles=15")
