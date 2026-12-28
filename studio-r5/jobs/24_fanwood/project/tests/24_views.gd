extends RefCounted
## 验收专用固定机位。离屏比对与总控真绘共用相同的试玩镜头，不另造相机。
const Walk=preload("res://demo/24_walk.gd")
const A=Walk.A
const P=Walk.P
const NAMES:=["入口引穗","远望九骨","中景风磨","近看白穗","桥上逆光","桥下回望","树冠贴镜","磨坊转角","石磨接粉","竹灶开笼","归席一双筷","萤盆篷下"]
const MODES:=[["day",false,0.],["night",false,1.],["low_day",true,0.],["low_night",true,1.]]

static func sites() -> Array:
	# 足点和构图目标均使用岛内米制。下层与上层在同一 XZ 取高。
	var crown:=A.START+Vector3(-3.03,0,-33.)
	var canopy_ray:=Basis(Vector3.UP,-PI*.5+.19)*Basis(Vector3.RIGHT,-.86)*Vector3.FORWARD
	return [
		[A.START,P.point("grain")+Vector3.UP*.96,5.38],
		[A.START+Vector3(0,0,-13),A.START+Vector3(-18,51,-213),5.38],
		[A.at("lee"),A.at("mill")+P.WHEEL,6.1],
		[A.START+Vector3(0,0,-9.8),P.point("grain")+Vector3.UP*1.04,2.45],
		[Vector3(4076,-218.61,-126),Vector3(4065.4,-212.4,-109.04),6.32],
		[Vector3(4076,-233.127,-126),A.at("under")+Vector3.UP*2.2,6.32],
		[crown,crown+Vector3.UP*1.42+canopy_ray*1.26,7.4],
		[A.at("mill")+P.room_basis("mill")*Vector3(3.32,0,2.80),P.point("mill")+Vector3.UP*.99,5.8],
		[P.point("mill")+P.room_basis("mill")*Vector3(1.54,0,2.14),P.point("mill")+P.room_basis("mill")*Vector3(0,.317,1.127),2.45],
		[P.point("steam")+P.room_basis("steam")*Vector3(1.4,0,2.1),P.point("steam")+P.room_basis("steam")*Vector3(.164,1.548,.118),2.5],
		[P.point("bench")+Vector3(1.1,0,2.47),P.point("bench")+Vector3(-.19,1.01,.13),2.45],
		[A.at("se"),P.point("glow")+Vector3.UP*1.45,3.12]
	]

static func set_view(g:Walk,index:int,mode:int) -> Vector3:
	var row:Array=sites()[index]
	g.zone.set_low_detail(MODES[mode][1])
	g.get_node("24_入隙光").shadow_enabled=not MODES[mode][1]
	g.lighting(MODES[mode][2])
	g.motor.reseat(row[0])
	var target:Vector3=row[1]
	var d:Vector3=(g.motor.feet+Vector3.UP*1.42).direction_to(target)
	g.yaw=atan2(-d.x,-d.z)
	g.pitch=clampf(asin(d.y),-.91,.30)
	g.distance=row[2]
	if index==0:
		g.yaw=0.
		g.pitch=-.197
	if index==6:
		g.yaw=-PI*.5+.19
		g.pitch=-.86
	g._aim(0.,true)
	g._refresh()
	return target

static func stage(g:Walk,index:int,base:Dictionary) -> void:
	# 为机位布置可重做的真实物件状态，不承担任务完成或实走判定。
	g.zone.restore(base)
	if index in [8,9,10]:
		for id:String in ["grain","mill","steam","bench"]:
			var p:=P.point(id)
			var reach:=2.6 if id=="bench" else 2.1
			g.zone.interact(p+p.direction_to(A.at(P.STOPS[id][0]))*reach)
			if id=="mill":
				for i in (14 if index==8 else 48): g.zone.advance_mill(.2)
				if index==8: break
			if id=="steam":
				for i in 21: g.zone.advance_mill(.2)
				if index==9: break
	if index==11: g.zone.interact(A.at("se")+(P.point("glow")-A.at("se"))*.5)
	g.zone.craft.sync(g.zone.bag,1.)
