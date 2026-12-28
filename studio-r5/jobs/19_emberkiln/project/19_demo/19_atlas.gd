extends RefCounted

# 地图从实走折线绘制，远图收起窑街密集点，局部图只展开近处四站。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Stories = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const BRASS := Color("efb76b")
const IVORY := Color("f4e7c6")
const WATER := Color("8bdbcd")
const ASH := Color("a59d92")
const NIGHT := Color("111e28fa")
const PATH := [Color("93e2c6"),Color("68b1bd"),Color("dc8262"),Color("d6b77a"),
	Color("e29755"),Color("96bcb3"),Color("96bcb3"),Color("dc8262"),Color("7cc5d1")]

static func project(at: Vector3, center: Vector2, local: bool) -> Vector2:
	var delta := at-P.O
	return center+(Vector2(delta.x,delta.z)+Vector2(0,29 if local else -910))*(2.75 if local else 0.148)

static func _roads(hud: Control, at: Vector2, local: bool, picked: int) -> void:
	for r in ([0,7,8] if local else [1,2,3,5,6,4]):
		var line := PackedVector2Array()
		for raw in P.PATHS[r][2]:
			line.append(project(P.place(raw),at,local))
		var selected: bool = picked!=11 and Stories.ROWS[picked][0]==r
		if r==4:
			hud.draw_polyline(line,NIGHT,8.5,true)
		hud.draw_polyline(line,PATH[r] if selected else Color(PATH[r],0.76),4.1 if selected else 2.15,true)
		if not local and r in [1,2,3]:
			var end := line[line.size()-1]
			hud.draw_circle(end,4.7,PATH[r])
			hud._text(P.PATHS[r][0],end.x-32,end.y+(-12 if r!=3 else 24),15,PATH[r],64,true)
	if local:
		for i in range(P.WORK.size()):
			var q := project(P.site(P.WORK[i]).origin,at,true)
			hud.draw_arc(q,4.4,0,TAU,16,BRASS,1.75,true)
		hud._text("七坊",at.x-24,at.y-44,13,IVORY,48,true)
		hud._text("窑背",at.x-25,at.y+115,14,IVORY,50,true)
	else:
		var kiln := project(P.O,at,false)
		hud.draw_circle(kiln,7.0,Color("ea713e"))
		hud._text("八阶窑",kiln.x-42,kiln.y-16,16,BRASS,84,true)
		hud._text("北",at.x-316,at.y+97,15,IVORY,40,true)
		hud.draw_line(at+Vector2(-296,108),at+Vector2(-296,140),IVORY,1.4)
		hud.draw_colored_polygon(PackedVector2Array([at+Vector2(-296,102),at+Vector2(-301,117),at+Vector2(-291,117)]),BRASS)
		hud.draw_line(at+Vector2(-233,132),at+Vector2(-159,132),ASH,2.0)
		hud._text("500 米",at.x-234,at.y+121,13,ASH,76,true)

static func paint(hud: Control, journey: Node3D, width: float, height: float) -> void:
	var x := (width-1072.0)*0.5
	var y := (height-610.0)*0.5
	var bits: int = journey.district.batch.seen
	var cursor: int = journey.map_cursor
	var far := Vector2(x+356,y+243)
	var local := Vector2(x+155,y+461)
	hud.draw_rect(Rect2(0,0,width,height),Color("091621a8"))
	hud._plaque(Rect2(x,y,1072,610),NIGHT,BRASS,15)
	hud._text("赤瓮火庭    ·    行路图",x+31,y+48,25,IVORY,414,false,true)
	hud._text("路上记忆   %02d / 12" % Stories.total(bits),x+744,y+47,19,WATER,192)
	hud._chip("map","收图",x+956,y+20,90,true)
	hud.draw_line(Vector2(x+716,y+24),Vector2(x+716,y+584),Color("825e40"),1.2)
	hud.draw_line(Vector2(x+28,y+68),Vector2(x+687,y+68),Color("825e40"),1.2)
	_roads(hud,far,false,cursor)
	# 左下是放大的工坊。全图上的相同点只画一次。
	hud._plaque(Rect2(x+23,y+374,260,211),Color("172c36ed"),Color("4a645e"))
	hud._text("坊内",x+29,y+402,13,ASH,56,true)
	_roads(hud,local,true,cursor)
	for i in range(12):
		var small := i in [0,1,2,11]
		var marker := project(Stories.stop(i),local if small else far,small)
		if i==6:
			var shift := Vector2(18,12)
			hud.draw_line(marker,marker+shift,BRASS,1.2)
			marker += shift
		var marked := bool(bits & (1<<i))
		var color := WATER if marked else IVORY
		hud.draw_circle(marker,11.4,NIGHT)
		hud.draw_arc(marker,11.5,0,TAU,28,BRASS if i==cursor else color,2.8 if i==cursor else 1.3,true)
		hud._text(str(i+1),marker.x-11,marker.y+5,13,color,22,true)
		hud.regions["story_pin_"+str(i)] = Rect2(marker-Vector2(14,14),Vector2(28,28))
		var ry := y+77+i*41.5
		var box := Rect2(x+737,ry,310,37)
		hud.regions["story_"+str(i)] = box
		if i==cursor:
			hud._plaque(box,Color("254848"),BRASS,6)
		hud._text("%02d" % (i+1),x+752,ry+25,15,BRASS,30)
		hud._text(Stories.route(i),x+789,ry+25,15,ASH,68)
		hud._text(Stories.title(i),x+861,ry+25,17,color,112)
		hud._text("看过" if marked else "引路",x+973,ry+25,14,WATER if marked else BRASS,65,true)
	var p: Vector3 = journey.feet.position
	var inside := absf(p.x-P.O.x)<49 and p.z-P.O.z<12 and p.z-P.O.z> -59
	var dot := project(p,local if inside else far,inside)
	hud.draw_arc(dot,6.4,0,TAU,32,Color("ffce70"),1.8,true)
	hud.draw_circle(dot,3.2,Color("ffce70"))
	hud._text("沿路探访",x+400,y+455,20,BRASS,260,false,true)
	hud._text("点选地点，或用上下键与回车标路。",x+400,y+489,15,IVORY,294)
	hud._text("按空格循路，随时可停。",x+400,y+516,15,IVORY,282)
	hud._text("空手近看，给路边人家搭把手。",x+400,y+543,15,IVORY,282)
	hud._text("回礼碗铃要等小满席开饭。",x+400,y+570,15,WATER,282)
