extends "res://voyage/journey.gd"
## 五景不依赖直接改坐标、注入收集或调用 interact。只从主场景接收状态。

func exercise() -> void:
	stage="五景巡游"
	for i in 5:
		if not await travel(KEY_J,i==0):
			return
		var route: PackedVector3Array = game.island.trails[i]
		if not expect(game.mode==game.VIEW and game.festival==i+1 and game.site==game.FAIR_PORT[i],
				"巡游顺序 "+str(i)):
			return
		if not await travel(KEY_E):
			return
		if not expect(on_floor() and game.pos.distance_to(route[0])<.4 and not game.shore_party,"落地在本景起点"):
			return
		await tap(KEY_F)
		expect(not game.traveling and game.mode==game.WALK and game.logbook==0,"观景不能认领实航船只")
		for j in range(1,route.size()):
			if not await drive(route[j]):
				return
		await tap(KEY_E,3)
		await tap(KEY_E)
		var marks: int=(1<<(i+1))-1
		expect(game.imprints==marks and saved_fields().get("imprints")==marks and game.phase==0,"只留一个印，不能误触宴席")
		await home()
		if not await travel(KEY_F9):
			return
		if not expect(on_floor() and game.festival==i+1 and game.imprints==marks and game.nearby_imprint()==i,"保存后原地归来"):
			return
		await capture("fair-%d"%(i+1))
		await home()
		print("IMPRINT ",i+1," ",game.island.FETE_NAMES[i]," mask=",game.imprints)
	var event:=InputEventKey.new()
	event.keycode=KEY_J
	event.shift_pressed=true
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(45)
	expect(game.mode==game.VIEW and game.festival==4,"Shift+J 逆向巡游")
	await home()
	expect(game.imprints==31 and game.logbook==0 and game.gate_marks==0,"五景成卷，不送航印或通口")
	if failures==0:
		print("FIVE FAIRS PASS imprints=31")
