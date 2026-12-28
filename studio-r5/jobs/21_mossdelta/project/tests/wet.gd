extends "res://tests/game.gd"
## 从渡口步行入测水庐拨水尺，换季后原路回渡口，再在夜里走精简档的短线。
## 仅发键盘和右键拖动。每 0.3 秒一次朝向校正，检验临界水深下的拐角余量。
const OUT:=[Vector2.ZERO,Vector2(24,2),Vector2(32,51),Vector2(32,69),Vector2(42,69),Vector2(42,64)]
var drag_count:=0
var peak_depth:=0.
var on_water:=0.
var on_bridge:=0.

func frame() -> void:
	var before:Vector3=scene.feet.position
	super.frame()
	var p:Vector3=scene.feet.position
	var info:Dictionary=scene.zone.foot_info(p)
	peak_depth=maxf(peak_depth,info.depth)
	if info.bridge:on_bridge+=p.distance_to(before)
	if info.wet:on_water+=p.distance_to(before)

func turn_to(d:Vector2) -> void:
	var drag:=InputEventMouseMotion.new()
	var angle:=atan2(-d.x,-d.y)
	drag.relative=Vector2(wrapf(scene.yaw-angle,-PI,PI)/.0041,0.)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	scene._input(click)
	scene._input(drag)
	click.pressed=false
	scene._input(click)
	drag_count+=1

func visit(track:Array) -> bool:
	for goal in track:
		var budget:=1450
		stopped=0
		while budget>0:
			var p:Vector3=scene.feet.position-Land.O
			var d:Vector2=goal-Vector2(p.x,p.z)
			if d.length()<.4:break
			if budget==1450:
				key(KEY_W,true)
				key(KEY_SHIFT,d.length()>8.)
			if d.length()<3.:key(KEY_SHIFT,false)
			if budget==1450 or budget%12==0:turn_to(d)
			frame()
			budget-=1
			if stopped>36:break
		key(KEY_W,false)
		key(KEY_SHIFT,false)
		for j in range(18):frame()
		var end:Vector3=scene.feet.position-Land.O
		if budget==0 or Vector2(end.x,end.z).distance_to(goal)>.55:
			print("测水往返受阻 | ",end," → ",goal)
			fails+=1
			return false
	return true

func journey() -> void:
	align_every=18
	tap(KEY_L)
	tap(KEY_N)
	if not visit(OUT):return
	var here:Dictionary=scene.zone.context(scene.feet.position)
	if here.get("key")!="tide":
		print("未进入测水庐，附近 ",here)
		fails+=1
		return
	tap(KEY_E)
	if not scene.zone.catch.wet or not scene.zone.land.wet or scene.zone.catch.stage!=0:
		fails+=1
		return
	var back:=OUT.duplicate()
	back.reverse()
	if not visit(back):return
	print("换季 | 右键拖动 ",drag_count," 次，实走测水庐往返 %.3f m，入口偏差 %.3f m"%[walked,scene.feet.position.distance_to(Land.O)])
	tap(KEY_F5)
	tap(KEY_F9)
	if not scene.zone.low or not scene.zone.catch.wet or scene.day_amt!=1. or scene.save.generation!=1:
		fails+=1
		return
	var start:=walked
	on_water=0.
	on_bridge=0.
	peak_depth=0.
	super.journey()
	if peak_depth>scene.zone.LIMIT+.0001 or on_water<35. or on_bridge<38. or scene.save.generation!=2 or not scene.zone.court.table_lamp.visible:
		fails+=1
	print("灯夜丰水 | 精简档短线 %.3f m，涉水 %.3f m，最深 %.3f m，栈桥 %.3f m，终档第 %d 代"%[walked-start,on_water,peak_depth,on_bridge,scene.save.generation])
