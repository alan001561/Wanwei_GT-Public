extends SceneTree
const Scene=preload("res://demo/28_walk.tscn")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
var demo
var zone
var supplied:Dictionary
var checks:=0
var errors:=[]
var valid_sites:=0
var rejected:=0
var free_angles:=0

func _initialize() -> void:
	_run.call_deferred()

func ck(ok:bool,label:String) -> bool:
	checks+=1
	if not ok:
		if errors.size()<16:printerr("28 临界检查 · ",label)
		errors.append(label)
	return ok

func _at(x:float,z:float) -> Vector3:
	var p:=Routes.local(x,z,-199.)
	p.y=zone.contact.pick_floor(p,true)
	return p

func _sites() -> void:
	for i in 3:
		zone.restore(supplied)
		var p:Vector3=[_at(-4.46,-14.31),_at(23.24,-14.),_at(-46.21,23.)][i]
		demo.feet=p
		demo.yaw=PI*.5 if i==0 or i==2 else -PI*.5
		demo._update_targets()
		if not ck(demo.target.get("id","")=="28_oldoven_site_"+str(i),"青牌选址 "+str(i)):return
		demo.command("interact")
		for kind in [0,2,14,18]:
			var plan:Dictionary=demo.builder.plan
			if not ck(plan.get("ok",false) and plan.record.kind==kind,"青牌工序 "+str(plan)):return
			demo.command("interact")
		var platform:Dictionary=zone.frame.records[0]
		var top:Vector3=platform.at
		var legs:=[]
		for leg in platform.legs:
			legs.append(top.y-leg.y)
			ck(absf(zone.contact.pick_floor(leg,true)-leg.y)<.0002,"脚柱接地")
		var outward:=Frame.turn(Vector3.BACK,zone.frame.ready_oven().yaw)
		var a:=top+outward*3.146
		a.y=zone.contact.pick_floor(a,true)
		var d:=top+outward*.711
		if i==1:
			var low:=_at(top.x,top.z-4096.+3.146)
			var wrong:Vector3=zone.walk(low,top-low,false)
			ck(outward==Vector3.FORWARD or outward.is_equal_approx(Vector3.FORWARD),"东坡入口必须向高侧")
			ck(wrong.distance_to(top)>2.3,"低坡不能越坎穿背墙")
		var inside:Vector3=zone.walk(a,d-a,false)
		ck(inside.distance_to(d)<.012 and not zone.blocked(inside),"从采光口进入 "+str(i)+" "+str(inside))
		var state:Dictionary=zone.snapshot()
		var food:Vector3i=zone.frame.inventory()
		for j in 4:
			zone.restore(JSON.parse_string(JSON.stringify(state,"",true,true)))
			ck(zone.last_restore_error=="" and zone.frame.inventory()==food and not zone.blocked(inside),"第 %d 次重进"%j)
		ck(zone.walk(inside,a-inside,false).distance_to(a)<.012,"从炉前退到坡地")
		ck(not zone.build_plan({},p).ok and not zone.build_plan({"ok":true,"request":null,"rev":zone.frame.revision},p).ok,"空图样")
		var rev:Array=zone.frame.records.duplicate()
		rev.reverse()
		for r in rev:
			ck(zone.salvage(r.uid,p).ok and not zone.salvage(r.uid,p).ok,"回收只结一次")
		ck(zone.frame.inventory()==Frame.INITIAL and zone.construct.parts.size()==0,"拆除后无残留")
		print("28 ",zone.sites["28_oldoven_site_"+str(i)].title,"　四脚至台面 ",legs,"　朝向 ",outward,"　炉前 ",inside,"　复原余料 ",zone.frame.inventory())
		valid_sites+=1

func _rotate() -> void:
	zone.restore(supplied)
	for item in [[-22.,-25.],[36.,-24.],[-62.,29.]]:
		var center:=_at(item[0],item[1])
		var guest:=_at(item[0]+4.971,item[1])
		for j in 12:
			var rot:=j*PI/12.+.017
			var plan:Dictionary=zone.frame.plan(1,center,rot,false,0,guest)
			var answer:Dictionary=zone.build_plan(plan,guest)
			if not ck(answer.ok,"石基旋转 "+answer.message):return
			var old:Dictionary=zone.snapshot()
			zone.restore(JSON.parse_string(JSON.stringify(old,"",false,true)))
			var restored:Dictionary=zone.frame.by_id(answer.record.uid)
			ck(absf(rot-restored.yaw)<.00001 and not restored.snap,"保留自由角")
			ck(not zone.build_plan(plan,guest).ok and zone.frame.records.size()==1,"读档前的图样作废")
			ck(not zone.salvage(restored.uid,restored.at).ok,"脚下作业保护")
			ck(zone.salvage(restored.uid,guest).ok,"坡地拆基")
			free_angles+=1
	print("28 三处自由旋转、重载、拆卸 ",free_angles," 轮")

func _door() -> void:
	zone.restore(supplied)
	var f=zone.frame
	var p:=_at(-18,-26)
	var base:Dictionary=f.commit(f.plan(0,p,0.,true)).record
	var door:Dictionary=f.commit(f.plan(4,p,PI,true,base.uid)).record
	var outside:Dictionary=f.commit(f.plan(0,p+Vector3.BACK*4.,0.,true)).record
	ck(not f.plan(18,outside.at+Vector3(0,0,-.69),0.,false,outside.uid).ok,"邻台器具占了门扇开区")
	ck(not f.plan(2,outside.at,0.,true,outside.uid).ok,"共用边不能叠墙")
	ck(not f.plan(18,base.at+Vector3(0,0,.758),0.,false,base.uid).ok,"器具堵门")
	ck(f.door(door.uid).ok and f.door(door.uid).ok,"门仍可开关")
	zone.restore(supplied)

func _replace_entry() -> void:
	zone.restore(supplied)
	var p:=_at(34,-22)
	var guest:=_at(39.5,-22)
	var a:=PI/4.
	# 两面高侧砌墙，先装东南的旧阶，再给西南开口装新阶。
	for item in [[0,0],[26,0],[2,0],[2,3],[26,3]]:
		var angle:float=a+item[1]*PI*.5
		var plan:Dictionary=zone.frame.plan(item[0],p,angle,false,0 if item[0]==0 else 1,guest)
		if not ck(zone.build_plan(plan,guest).ok,"换阶前落件 "+str(item)):return
	if not ck(zone.salvage(2,guest).ok,"新阶落地后回收旧阶"):return
	var ramp:Dictionary=zone.frame.by_id(5)
	var origin:Vector3=ramp.at
	var outside:=origin+Frame.turn(Vector3.BACK*3.862,ramp.yaw)
	outside.y=zone.contact.pick_floor(outside,true)
	var inside:Vector3=zone.walk(outside,origin-outside,false)
	if not ck(inside.distance_to(origin)<.013 and not zone.blocked(inside),"实走新阶入室 "+str(inside)):return
	demo.feet=inside
	var before:Dictionary=zone.snapshot()
	var wallet:Vector3i=zone.frame.inventory()
	if not ck(demo.write_game(),"斜地换阶后保存 "+demo.notice):return
	zone.restore(supplied)
	if not ck(demo.read_game() and demo.feet.distance_to(inside)<.001,"从新阶回到台面"):return
	ck(zone.frame.inventory()==wallet and zone.frame.records.size()==4,"换阶余料与记录")
	ck(not zone.salvage(5,guest).ok and not zone.salvage(2,guest).ok,"仅有的踏步和已拆踏步不可回收")
	var bad:=before.duplicate(true)
	bad.frame.items.pop_back()
	zone.restore(bad)
	if not ck(zone.last_restore_error.contains("frame.items") and zone.frame.inventory()==wallet and zone.frame.by_id(5).kind==26,"无退路档拒收并保留当前台面"):return
	var end:Vector3=zone.walk(demo.feet,outside-demo.feet,false)
	ck(end.distance_to(outside)<.013 and not zone.blocked(end),"重读后踏新阶出室 "+str(end))
	print("28 东坡换阶 · 45 度台，旧阶 2 → 新阶 5，保存重载，缺末阶拒收，走回 ",end,"，余料 ",wallet)
	zone.restore(supplied)

func _keep_footing() -> void:
	zone.restore(supplied)
	var guest:=_at(39.5,-22)
	var p:=_at(34,-22)
	var f=zone.frame
	if not ck(zone.build_plan(f.plan(0,p,0.,true,0,guest),guest).ok,"查踏步接地前安台"):return
	var deck:Vector3=f.by_id(1).at
	if not ck(zone.build_plan(f.plan(26,deck,0.,true,1,guest),guest).ok,"迎客踏步落到低侧"):return
	ck(not f.plan(0,deck+Vector3.BACK*4.,0.,true,0,guest).ok,"相邻木台不可覆盖已有迎客踏步")
	ck(not f.plan(1,deck+Vector3.BACK*4.44,0.,false,0,guest).ok,"错开半步的石基也须避开踏板")
	if not ck(zone.salvage(2,guest).ok,"高处还有入口可以撤阶"):return
	ck(f.plan(0,deck+Vector3.BACK*4.,0.,true,0,guest).ok,"移动踏板后原位置可接台")
	var foot:=deck+Vector3.FORWARD*1.12
	for i in 4:
		var response:Dictionary=zone.build_plan(f.plan(25,deck,0.,false,1,guest),guest)
		if not ck(response.ok,"安置谷灯 "+str(i)):return
		var key:String=zone.construct.tag(response.record.uid)
		ck(zone.use(key,foot).ok and zone.recipe.visited.has(key) and zone.construct.lamp_switches[response.record.uid],"点亮自己的谷灯")
		ck(zone.salvage(response.record.uid,guest).ok and not zone.recipe.visited.has(key),"撤灯后清掉该物件的开关状态")
	ck(f.inventory()==Frame.INITIAL-Frame.COST[0] and zone.validate_state(zone.snapshot()).ok,"拆装不积累旧灯状态或材料")
	print("28 踏步净空 · 拒绝压阶的吸附木台与自由石基，拆阶可接台，谷灯四次点亮回收")
	zone.restore(supplied)

func _loft() -> void:
	zone.restore(supplied)
	var a:=_at(-22,-30)
	var b:=a+Vector3.RIGHT*4.
	var c:=a+Vector3.BACK*4.
	var d:=b+Vector3.RIGHT*4.
	var guest:=_at(-16,-26)
	for req in [[0,a,0,0],[2,a,1,1],[2,a,3,1],[11,a,0,1],
			[0,b,0,0],[2,b,0,5],[6,b,2,5],[11,b,0,5],[0,c,0,0],[12,c,0,9],
			[0,d,0,0],[2,d,0,11],[6,d,2,11],[11,d,0,11]]:
		var plan:Dictionary=zone.frame.plan(req[0],req[1],req[2]*PI*.5,true,req[3],guest)
		if not ck(zone.build_plan(plan,guest).ok,"连间楼构件 "+str(req)+" "+plan.message):return
	var start:=_at(-22,-23.28)
	var top:Vector3=zone.frame.by_id(4).at
	var loft:Vector3=zone.frame.by_id(14).at
	var entry:Vector3=zone.walk(start,top-start,false)
	var feet:Vector3=zone.walk(entry,loft-entry,false)
	if not ck(entry.distance_to(top)<.014 and feet.distance_to(loft)<.014,"上楼横走两间 "+str(feet)):return
	var balance:Vector3i=zone.frame.inventory()
	var outside_plan:Dictionary=zone.frame.plan(5,loft,PI*.5,true,14,guest)
	ck(outside_plan.ok,"人在地面可以先隔二层，再续楼梯")
	ck(not zone.build_plan(outside_plan,feet).ok,"确认时人已在远间，不能用花窗截断回梯")
	ck(not zone.frame.plan(2,top,-PI*.5,true,4,feet).ok,"另一间不能封死回梯路线")
	ck(not zone.salvage(8,feet).ok and zone.frame.by_id(8).kind==11,"人在远间禁止抽走中间楼板")
	ck(zone.frame.inventory()==balance,"拒绝截路后材料不动")
	demo.feet=feet
	if not ck(demo.write_game() and demo.read_game() and demo.feet.distance_to(feet)<.01,"远间楼上写档重读"):return
	var back:Vector3=zone.walk(demo.feet,top-demo.feet,false)
	var exit_at:Vector3=zone.walk(back,start-back,false)
	if not ck(back.distance_to(top)<.015 and exit_at.distance_to(start)<.015,"走回并下楼 "+str(exit_at)):return
	var wall:Dictionary=zone.frame.plan(5,loft,PI*.5,true,14,guest)
	if not ck(zone.build_plan(wall,guest).ok,"回地面可继续隔间"):return
	ck(not zone.frame.loft_return(feet) and not demo.store.write(zone,feet,0.,0.).ok,"不写入悬隔楼间的落脚点")
	var stale:Dictionary=demo.store.append_generation({"slot":demo.store.FORMAT,"feet":[feet.x,feet.y,feet.z],"look":[0.,0.],"district":zone.snapshot()})
	ck(stale.ok and demo.read_game() and demo.feet==Routes.START and zone.frame.records.size()==15,"旧坐标孤立时带现有建筑回安全坪")
	print("28 三间连楼 · 直梯上楼至 ",feet,"，拒绝两侧隔断和抽板，重读后原路下楼至 ",exit_at,"，过期落脚点回坪")
	zone.restore(supplied)

func _corruption() -> void:
	var p:=_at(-14,-18)
	var guest:=_at(-9,-18)
	var plan:Dictionary=zone.frame.plan(0,p,0.,true,0,guest)
	if not ck(zone.build_plan(plan,guest).ok,"注错前底台"):return
	var original:Dictionary=zone.snapshot()
	for change in [["owner",421],["night",INF],["low",1],["format",null],["contract","GT-D0"],["frame",[]],["bake",null],["frame.next",0],["frame.supplied",false],["frame.items",["a"]],["bake.seen",["28_oldoven_missing"]],["bake.phase",4],["bake.time_left",-1],["bake.oven",2],["bake.busy",1.]]:
		var fake:=original.duplicate(true)
		var keys:PackedStringArray=change[0].split(".")
		if keys.size()==1:fake[keys[0]]=change[1]
		else:fake[keys[0]][keys[1]]=change[1]
		zone.restore(fake)
		if ck(zone.last_restore_error!="" and zone.snapshot()==original,"隔离坏字段 "+change[0]):rejected+=1
	for col in [0,1,3,6,7,8]:
		var bad:=original.duplicate(true)
		bad.frame.items[0][col]={0:0,1:28,3:-220.,6:"错",7:6,8:true}[col]
		zone.restore(bad)
		if ck(zone.last_restore_error.contains("frame.items[0]") and zone.snapshot()==original,"坏构件列 "+str(col)):rejected+=1
	zone.set_gate_open("D28_29",true)
	zone.restore(original)
	ck(zone.gates["D28_29"] and not zone.gates["D27_28"],"档案不接管宿主关口")
	zone.set_gate_open("D28_29",false)
	demo.feet=guest
	ck(demo.write_game(),"坏摘要测试前写入")
	var name:String=demo.store.folder+"/28_oven_000000002.json"
	if not ck(name.begins_with("res://.28_tests/") and not FileAccess.file_exists(name),"坏档只写新测试代"):return
	var file:=FileAccess.open(name,FileAccess.WRITE)
	file.store_string(JSON.stringify({"text":"{}","sha256":"破损"}))
	file.close()
	ck(demo.read_game() and demo.store.diagnostics[0].contains("sha256") and zone.snapshot()==original,"坏摘要回退")
	var disk:Dictionary=demo.store.append_generation({"slot":demo.store.FORMAT,"feet":[0.,-589.,4096.],"look":[0.,0.],"district":original})
	ck(disk.ok and demo.read_game() and demo.feet==Routes.START and zone.frame.records.size()==1,"脚下无面时带材料回安全坪")
	print("28 坏字段与坏构件拒收 ",rejected," 例，另验摘要损坏与无面归坪")

func _run() -> void:
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	zone=demo.zone
	await physics_frame
	zone.use("28_oldoven_cart",Routes.local(1.618,-6.14))
	supplied=zone.snapshot()
	_sites()
	_rotate()
	_door()
	_corruption()
	_replace_entry()
	_keep_footing()
	_loft()
	ck(valid_sites==3 and rejected==21 and free_angles==36,"临界用例完整")
	print("28 坡地与坏档 · 断言 ",checks,"，失败 ",errors.size())
	demo.free()
	quit(0 if errors.is_empty() else 1)
