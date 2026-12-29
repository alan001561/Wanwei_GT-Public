extends RefCounted

const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
var demo
var zone
var frame
var errors:=[]
var checks:=0
var built:=[]
var lower:Dictionary
var upper:Dictionary
var landing:Dictionary
var staircase:Dictionary
var entrance:Dictionary
var door:Dictionary
var first_post:Dictionary
var observer:Vector3
var approach:Vector3
var done:=false
var walked:=0.
var low_arm:=INF
var high_arm:=0.

func _init(app) -> void:
	demo=app
	zone=demo.zone
	frame=zone.frame
	observer=Routes.local(-17.,-26.)
	observer.y=zone.contact.pick_floor(observer+Vector3.UP*2.,true)

func check(value:bool,label:String) -> bool:
	checks+=1
	if not value:
		if errors.size()<20:printerr("28 屋检失败 · ",label)
		errors.append(label)
	return value

func _put(k:int,at:Vector3,s:=0,parent:=0) -> Dictionary:
	var plan:Dictionary=frame.plan(k,at,Frame.side_angle(s),true,parent,observer)
	var result:Dictionary=zone.build_plan(plan,observer)
	if not check(result.ok,Frame.NAMES[k]+" "+result.message):return {}
	built.append(result.record.uid)
	return result.record

func build() -> bool:
	if not frame.supplied:
		var answer:Dictionary=zone.use("28_oldoven_cart",Routes.local(1.618,-6.14))
		if not check(answer.ok,"借料"):return false
	lower=_put(0,Routes.local(-22.,-30.))
	if lower.is_empty():return false
	for i in 4:
		var column:=_put(9 if i%2==0 else 8,lower.at,i,lower.uid)
		if i==0:first_post=column
	for i in [1,3]:_put(10,lower.at,i,lower.uid)
	upper=_put(11,lower.at,0,lower.uid)
	if upper.is_empty():return false
	for i in [1,3]:_put(5 if i==1 else 2,upper.at,i,upper.uid)
	_put(3,upper.at,0,upper.uid)
	_put(16,upper.at,0,upper.uid)
	_put(17,upper.at,0,upper.uid)
	landing=_put(0,lower.at+Vector3.BACK*4.)
	if landing.is_empty():return false
	staircase=_put(12,landing.at,0,landing.uid)
	if staircase.is_empty():return false
	entrance=_put(0,landing.at+Vector3.BACK*4.)
	if entrance.is_empty():return false
	door=_put(4,entrance.at,2,entrance.uid)
	for i in [1,3]:_put(5 if i==1 else 3,entrance.at,i,entrance.uid)
	_put(15,entrance.at,0,entrance.uid)
	approach=entrance.at+Vector3.BACK*4.24
	approach.y=zone.contact.pick_floor(approach)
	return errors.is_empty()

func _go(target:Vector3,tag:String) -> bool:
	var length:float=demo.feet.distance_to(target)
	var n:=maxi(1,ceili(length/.115))
	var last:Vector3=demo.feet
	for i in n:
		var d:Vector3=(target-last)/(n-i)
		d.y=0.
		var q:Vector3=zone.walk(last,d,false)
		if not check(Vector2(q.x-last.x-d.x,q.z-last.z-d.z).length()<.003 and not zone.blocked(q),tag+" 卡于 "+str(last)+" → "+str(q)+" 障碍 "+zone.contact.obstacle(last+d)):return false
		walked+=last.distance_to(q)
		last=q
		demo.feet=q
		zone.set_focus(q)
		demo._camera(.016)
	demo._update_targets()
	demo.safe_point=last
	return check(last.distance_to(target)<.01,tag+" 落脚点 "+str(last)+" 目标 "+str(target))

func _cast(a:Vector3,b:Vector3) -> Dictionary:
	return zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b))

func _swing_camera(at:Vector3) -> void:
	demo.feet=at
	demo.zoom=8.9
	demo.inspect_until=0.
	for pitch in [-.98,-.716,-.19,.37]:
		demo.pitch=pitch
		for i in 48:
			demo.yaw=TAU*(i%2)*.5+TAU*float(i)/48.
			demo._camera(.016,i==0)
			var p:Vector3=demo.cam.position
			low_arm=minf(low_arm,demo.arm)
			high_arm=maxf(high_arm,demo.arm)
			check(p.is_finite() and demo.arm>=0. and demo.arm<=8.96,"缩臂数值")
			check(zone.contact.obstacle(p-Vector3.UP*.159,.159,.318)=="","镜头撞入墙顶 "+str(p))
			check(_cast(at+Vector3.UP*1.54,p).is_empty(),"胶囊视线到镜头有阻隔 "+str(p))

func run(tree:SceneTree) -> void:
	if not build():return
	await tree.physics_frame
	await tree.physics_frame
	var wallet:Vector3i=frame.inventory()
	var count:int=frame.records.size()
	check(not zone.salvage(first_post.uid,observer).ok and frame.inventory()==wallet and frame.records.size()==count,"承重柱拒拆与余料")
	check(not zone.salvage(lower.uid,observer).ok,"底台拒拆")
	check(not frame.plan(2,upper.at,PI,true,upper.uid,observer).ok,"梯口未封")
	check(not frame.plan(18,upper.at+Vector3.BACK*.74,0.,false,upper.uid,observer).ok,"炉体不能挡梯口")
	check(not frame.plan(0,Routes.local(-7.16,-14.31),0.,false).ok,"立牌保护")
	var at:Vector3=entrance.at
	var closed:=_cast(at+Vector3(0,1.,3.),at+Vector3(0,1.,.92))
	check(not closed.is_empty() and zone.blocked(at+Vector3.BACK*1.85),"门扇物理和逻辑闭合")
	var win:=_cast(at+Vector3(0,1.331,0),at+Vector3(-3.,1.331,0))
	check(not win.is_empty() and zone.blocked(at+Vector3.LEFT*1.85),"窗格阻挡")
	check(not frame.door(door.uid,at+Vector3.BACK*2.781).ok,"开门扫人")
	demo.feet=approach
	demo.yaw=0.
	demo._camera(.016,true)
	demo._update_targets()
	if not check(demo.target.get("serial",0)==door.uid,"门环候选"):return
	demo.command("interact")
	if not check(frame.by_id(door.uid).open,"门环开门"):return
	await tree.physics_frame
	await tree.physics_frame
	check(_cast(at+Vector3(0,1.,3.),at+Vector3(0,1.,.92)).is_empty(),"门扇移出通道")
	for i in 16:
		var step:Vector3=landing.at+Vector3(0,.2*(i+1),2.-.25*(i+.5))
		var hit:=_cast(step+Vector3.UP*.148,step-Vector3.UP*.108)
		check(not hit.is_empty() and absf(hit.position.y-step.y)<.001 and absf(zone.floor_height(step)-step.y)<.001,"梯级 "+str(i))
	if not _go(at,"穿前门") or not _go(upper.at,"直梯上楼"):return
	check(not zone.salvage(staircase.uid,demo.feet).ok,"上层保护楼梯")
	check(not zone.salvage(upper.uid,demo.feet).ok,"人在楼面不能拆脚下")
	_swing_camera(demo.feet)
	check(low_arm<2.5 and high_arm>low_arm+.75,"屋顶与窗口视角变化")
	check(demo.write_game(),"楼上写档")
	var copy:Dictionary=zone.snapshot().duplicate(true)
	copy.frame.items[1][7]=90044
	zone.restore(copy)
	check(zone.last_restore_error.contains("frame.items[1]") and zone.frame.records.size()==count,"破坏承重引用后原位恢复")
	if not check(demo.read_game(),"楼上重载 "+demo.notice):return
	frame=zone.frame
	check(demo.feet.distance_to(upper.at)<.001 and frame.inventory()==wallet and frame.by_id(door.uid).open,"楼板与门态、材料重载")
	await tree.physics_frame
	await tree.physics_frame
	_swing_camera(demo.feet)
	demo.yaw=PI
	demo.pitch=-.278
	demo.zoom=4.73
	if not _go(at,"直梯下楼") or not _go(approach,"由开门退出"):return
	for i in range(built.size()-1,-1,-1):
		var r:Dictionary=zone.salvage(built[i],observer)
		if not check(r.ok,"回收 "+str(built[i])+" "+r.message):return
		var left:Vector3i=frame.inventory()
		check(not zone.salvage(built[i],observer).ok and frame.inventory()==left,"重复返料 "+str(built[i]))
	check(frame.inventory()==Frame.INITIAL and frame.records.is_empty() and zone.construct.parts.is_empty(),"全回收守恒")
	check(not zone.contact.overlays.has("28_oldoven_frame_"+str(upper.uid)),"卸载碰撞")
	print("28 穿门上楼并原路退出 %.3f 米，实放 %d 件，16 级物理与步行面，楼上存取，转镜 384 次，臂长 %.3f 至 %.3f 米，回收后 %s"%[walked,count,low_arm,high_arm,frame.inventory()])
	done=true
