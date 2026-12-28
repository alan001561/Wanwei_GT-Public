extends "res://tests/16_route_test.gd"

# 让同一套手记在不同逻辑尺寸排版。路线上取样标记和朝向箭头的完整占位。
func test() -> void:
	before_visitor=fingerprint()
	await spawn()
	var hud: Control=g.hud
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tap(KEY_TAB)
	check(g.mode=="map","路图已开")
	for dims in [Vector2(1366,768),Vector2(1820,768),Vector2(1366,1025),Vector2(1366,1366)]:
		hud.size=dims
		hud.queue_redraw()
		await process_frame
		await process_frame
		var bounds:=Rect2(20,70,dims.x-40,dims.y-136)
		var total:=0
		var out:=0
		var first:=""
		for id in Plan.ROADS:
			var points: Array=Plan.ROADS[id]
			for remote in [false,true]:
				var line:=PackedVector2Array()
				for point in points:
					if not hud.add_map_point(line,point,remote):
						break
				check(line.size()>=2 or (not remote and id=="cut"),"路线存在 "+id)
				for mark in line:
					check(bounds.has_point(mark),"线段越过标题 "+id)
			for i in range(1,points.size()):
				for j in 9:
					var q: Vector3=points[i-1].lerp(points[i],j/8.0)
					var far_view: bool=hud.needs_far_map(q)
					var marker: Vector2=hud.map_point(q,far_view)
					var inside:=bounds.encloses(Rect2(marker-Vector2(20,20),Vector2(40,40)))
					if not inside:
						out+=1
						if not first:
							first="%s @ %s → %s"%[id,str(q),str(marker)]
					check(inside,"路标出界 "+str(dims)+" "+first)
					total+=1
		check(not hud.needs_far_map(Vector3.ZERO) and not hud.needs_far_map(Plan.BACK),"井台留在近图")
		check(not hud.needs_far_map(Plan.PLACES[4]),"灶边留在近图")
		tap(KEY_ESCAPE)
		tap(KEY_ESCAPE)
		check(g.mode=="pause","手记已开")
		for i in hud.menu_entries().size():
			var button: Rect2=hud.menu_rect(i)
			check(bounds.encloses(button) and hud.menu_at(button.get_center())==hud.menu_entries()[i][0],"手记按钮在界内")
		tap(KEY_TAB)
		print("手记 ",dims," · 道路线性采样 ",total,"，标记溢出 ",out,"，首例 ",first if first else "无")
	check(before_visitor==fingerprint(),"访客卷未改")
	print("路图逻辑布局 · 检查 ",checks,"，失败 ",errors,"。未做设备实绘。")
	await release_scene()
	quit(1 if errors else 0)
