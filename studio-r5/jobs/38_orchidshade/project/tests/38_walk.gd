extends RefCounted

## 验收驾驶器。只发送窗口输入，推进和演示层相同的控制器，位置不由路线写入。
var g
var window:Window
var dt:=1./30.
var frames:=0
var distance:=0.
var trace:=PackedVector3Array()
var fail:=""
var warm:=Vector3.INF
var move_events:=0
var _old_axes:={}
var timed:=PackedInt64Array()
var last_keys:=[]
var waypoints:=[]
var active_way:=""

func _init(guest,viewport):
	g=guest
	window=viewport

func key(code:int,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	window.push_input(e,true)
	if down:
		last_keys.append(OS.get_keycode_string(code))

func tap(code:int):
	key(code,true)
	key(code,false)

func button(which:int):
	var e:=InputEventJoypadButton.new()
	e.button_index=which
	e.pressed=true
	e.device=0
	window.push_input(e,true)
	e.pressed=false
	window.push_input(e,true)

func axis(id:int,value:float):
	if absf(float(_old_axes.get(id,-4.))-value)<.000007:
		return
	_old_axes[id]=value
	var evt:=InputEventJoypadMotion.new()
	evt.axis=id
	evt.axis_value=value
	evt.device=0
	window.push_input(evt,true)
	move_events+=1

func joy(v:Vector2):
	var desired:=v.rotated(-g.yaw)
	var d:=desired.normalized()*(.16+.84*minf(1.,desired.length())) if desired.length()>.00001 else Vector2.ZERO
	axis(JOY_AXIS_LEFT_X,d.x)
	axis(JOY_AXIS_LEFT_Y,d.y)

func advance(visual:bool=false):
	var a:Vector3=g.foot
	var start:=Time.get_ticks_usec()
	g.tick_controls(dt,visual)
	if g.foot.distance_squared_to(warm)>42.25:
		g.refresh(false)
		warm=g.foot
	g.zone._process(dt)
	frames+=1
	if frames%7==0:
		timed.append(Time.get_ticks_usec()-start)
	var step_m:=a.distance_to(g.foot)
	if step_m>.0:
		distance+=step_m
		trace.append(g.foot-g.zone.O)
	if step_m>dt*7.4+.201 and fail.is_empty():
		fail="位移越限 "+str(a)+" → "+str(g.foot)

func wait(seconds:float):
	joy(Vector2.ZERO)
	for i in ceili(seconds/dt):
		advance()
	g.refresh(false)

func aim(p:Vector3,finish:bool=true) -> bool:
	var target:Vector3=p+g.zone.O
	var duration:float=g.foot.distance_to(target)/7.4
	var limit:=ceili((duration+2.4)/dt)
	var stalled:=0
	if not g.held.has(KEY_SHIFT):
		key(KEY_SHIFT,true)
	var ok:=false
	for j in limit:
		var d3:Vector3=target-g.foot
		var d:=Vector2(d3.x,d3.z)
		var remain:=d.length()
		if remain<(.064 if finish else .183):
			ok=true
			break
		var v:=1.
		if finish:
			v=minf(1.,sqrt(2.*22.*remain)/7.4)
		joy(d.normalized()*v)
		var before:Vector3=g.foot
		advance()
		stalled=stalled+1 if before.distance_squared_to(g.foot)<.000001 else 0
		if stalled>5:
			break
	if finish or not ok:
		key(KEY_SHIFT,false)
		wait(.27)
	if not ok or (finish and g.foot.distance_to(target)>.284):
		var here:Vector3=g.foot-g.zone.O
		fail="未抵达 %s，停在 %s　脚下 %.4f　前方 %s"%[p,here,g.zone.floor_height(g.foot)-g.zone.O.y,_diagnose(here,p)]
		return false
	return true

func _diagnose(now:Vector3,goal:Vector3) -> String:
	var p:=now.move_toward(goal,.14)
	var s:="取高 "+str(g.zone.land.at(p))+" / "
	for b in g.zone.land.barriers:
		if (p-b[0]).length()<maxf(2.,b[1].length()+.5):
			s+=str(b[3])+str(b[0])+" "
	return s

func leg(title:String,chain:Array) -> bool:
	if not fail.is_empty():
		return false
	for p in chain:
		if not aim(p):
			print("【行走中断】",title,"　",fail)
			return false
	waypoints.append({"name":title,"at":str(g.foot-g.zone.O),"frames":frames,"distance":snappedf(distance,.001)})
	return true

func route(path:PackedVector3Array,reverse:bool,start:int=0,stop:int=-1) -> bool:
	if not fail.is_empty():
		return false
	var end:=path.size()-1 if stop<0 else stop
	var order:=range(end,start-1,-1) if reverse else range(start,end+1)
	for i in order:
		if not aim(path[i],i==order[-1]):
			print("【行走中断】中心线点 ",i,"　",fail)
			return false
	return true

func timing() -> Dictionary:
	var dt_list:=timed.duplicate()
	dt_list.sort()
	return {"抽样数":dt_list.size(),"中位微秒":dt_list[dt_list.size()/2],"95分位微秒":dt_list[int(dt_list.size()*.95)],"最慢微秒":dt_list[-1]}
