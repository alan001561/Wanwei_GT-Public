extends SceneTree

const DISTRICT="res://districts/glass_deep/28_oldoven/"
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Contact=preload("res://districts/glass_deep/28_oldoven/land/28_contact.gd")
const Strata=preload("res://districts/glass_deep/28_oldoven/land/28_strata.gd")
const Gallery=preload("res://districts/glass_deep/28_oldoven/forms/28_gallery.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
const Construct=preload("res://districts/glass_deep/28_oldoven/craft/28_construct.gd")
var contact:=Contact.new()
var frame:=Frame.new(contact)
var root_node:=Node3D.new()
var bank:=Gallery.new()
var bad:=[]
var seen:={}
var craft
var checks:=0

func _initialize() -> void:
	_run.call_deferred()

func check(value:bool,why:String) -> void:
	checks+=1
	if not value:
		bad.append(why)
		printerr("未过 ",why)

func put(k:int,p:Vector3,s:=0,parent:=0,snap:=true) -> Dictionary:
	var preview:=frame.plan(k,p,s*PI*.5,snap,parent)
	var r:=frame.commit(preview)
	check(r.ok,"放置 "+Frame.NAMES[k]+" "+r.message)
	if not r.ok:return {}
	seen[k]=true
	craft.place(r.record)
	check(not frame.commit(preview).ok,"防重复提交 "+str(k))
	return r.record

func recycled(serial:int) -> void:
	var response:=frame.remove(serial)
	check(response.ok,"回收 "+str(serial)+" "+response.message)
	if response.ok:
		craft.remove(serial)
		var wallet:=frame.inventory()
		check(not frame.remove(serial).ok and wallet==frame.inventory(),"重复回收")

func clear_all() -> void:
	var indices:=frame.records.duplicate()
	indices.reverse()
	for r in indices:recycled(r.uid)
	check(frame.inventory()==Frame.INITIAL,"全回收没有守恒")

func _travel(start:Vector3,end:Vector3,label:String) -> Vector3:
	var pos:=start
	var aim:=end-start
	aim.y=0.
	var steps:=maxi(1,ceili(aim.length()/.119))
	for i in steps:
		var after:=contact.step_to(pos,aim/steps,false)
		if after.distance_to(pos)<.001:
			check(false,label+" 受阻 "+str(pos)+" "+contact.obstacle(pos+aim/steps))
			return pos
		pos=after
	check(pos.distance_to(end)<.04,label+" 落点 "+str(pos)+" 应在 "+str(end))
	return pos

func _roundtrip(note:String) -> void:
	var saved=JSON.parse_string(JSON.stringify(frame.pack_state(),"",false,true))
	var copy:=Frame.new(contact)
	var why:=copy.decode(saved)
	check(why=="",note+" 读档 "+why)
	check(copy.inventory()==frame.inventory(),note+" 材料")
	check(copy.records.size()==frame.records.size(),note+" 构件数")
	if why=="":
		frame=copy
		craft.rebuild(frame)

func _run() -> void:
	root.add_child(root_node)
	var land:=Strata.new()
	land.build(root_node,Routes.new(),contact,bank)
	craft=Construct.new(root_node,contact,bank)
	var p:=Routes.local(-10,-14)
	check(not frame.plan(0,p,0.,true).ok,"没领料")
	frame.supplied=true
	check(not frame.plan(0,Routes.START,0.,false).ok,"出生地防封")
	for i in 4:
		var plan:=frame.guided(p)
		var work:=frame.commit(plan)
		check(work.ok,"推荐第%d步 "%(i+1)+work.message)
		if work.ok:
			seen[work.record.kind]=true
			craft.place(work.record)
	check(not frame.ready_oven().is_empty(),"可以开炉")
	check(not frame.remove(frame.records[0].uid).ok,"有荷载底座")
	check(not frame.remove(frame.records[-1].uid,Frame.NONE,frame.records[-1].uid).ok,"炉火未歇")
	_roundtrip("坡地窑")
	clear_all()
	var first:=put(0,p)
	var door:=put(4,first.at,2,first.uid)
	var window:=put(5,first.at,1,first.uid)
	put(3,first.at,0,first.uid)
	put(6,first.at,3,first.uid)
	put(15,first.at,0,first.uid)
	put(17,first.at,0,first.uid)
	var front:Vector3=first.at+Vector3.BACK*1.851
	check(contact.blocked(front),"关门仍能穿")
	check(contact.blocked(first.at+Vector3.LEFT*1.85),"窗碰撞")
	check(not frame.door(door.uid,front).ok,"扫门夹人")
	check(frame.door(door.uid).ok,"开门")
	craft.door_change(door)
	check(not contact.blocked(front),"开门仍受阻")
	var outside:Vector3=first.at+Vector3.BACK*3.33
	outside.y=contact.pick_floor(outside)
	_travel(outside,first.at,"穿门")
	_travel(first.at,outside,"离开")
	var boom:=contact.shorten_camera(first.at+Vector3.UP*1.49,Vector3(0,3.71,-2.19))
	check(boom>1. and boom<3.72,"屋顶转镜缩臂 "+str(boom))
	_roundtrip("门窗屋顶")
	check(not contact.blocked(front),"开门读档")
	check(frame.by_id(window.uid).kind==5,"窗件读档")
	clear_all()
	var base:=put(0,Routes.local(-14,-26))
	var posts:=[]
	for i in 4:posts.append(put(8 if i%2 else 9,base.at,i,base.uid))
	for k in [1,3]:put(10,base.at,k,base.uid)
	var upper:=put(11,base.at,0,base.uid)
	check(not frame.remove(posts[0].uid).ok,"承重柱不能拆")
	# 同一坡向接台，直跑从南向北穿入上层。
	var approach:=put(0,base.at+Vector3.BACK*4.)
	var stair:=put(12,approach.at,0,approach.uid)
	var entry:Vector3=approach.at+Vector3.BACK*2.72
	entry.y=contact.pick_floor(entry)
	if not stair.is_empty():
		_travel(entry,upper.at,"直梯上楼")
		_roundtrip("楼梯")
		_travel(upper.at,entry,"直梯下楼")
		check(not frame.remove(stair.uid,upper.at).ok,"身在楼上不得卸梯")
		recycled(stair.uid)
	var second:=put(13,approach.at,2,approach.uid)
	if not second.is_empty():
		var origin:Vector3=approach.at+Vector3(.88,0,-1.931)
		var a:Vector3=approach.at+Vector3(.88,1.6,1.514)
		var b:Vector3=approach.at+Vector3(-.88,1.6,1.514)
		var c:Vector3=upper.at+Vector3(-.88,0,1.317)
		_travel(origin,a,"折梯第一跑")
		_travel(a,b,"折梯中转")
		_travel(b,c,"折梯第二跑")
		_roundtrip("折梯楼上")
		_travel(c,b,"折梯下行第一跑")
		_travel(b,a,"折梯下行中转")
		_travel(a,origin,"折梯回底台")
		recycled(second.uid)
	clear_all()
	var free:=frame.plan(1,Routes.local(36,-24),.337,false)
	var flat:=frame.commit(free)
	check(flat.ok,"自由摆放石基")
	if flat.ok:
		craft.place(flat.record)
		seen[1]=true
		var levels:=[]
		for foot in flat.record.legs:
			levels.append(foot.y)
			check(absf(contact.pick_floor(foot,true)-foot.y)<.0002,"脚底贴坡")
		check(levels.max()-levels.min()>.075,"实测斜地落差")
		print("28 自由角石基实测四脚 ",levels,"，角度 ",flat.record.yaw)
		_roundtrip("自由角")
	clear_all()
	var hill:=put(0,Routes.local(34,-22))
	put(2,hill.at,0,hill.uid)
	put(2,hill.at,2,hill.uid)
	put(16,hill.at,0,hill.uid)
	put(7,hill.at,1,hill.uid)
	check(not frame.plan(27,hill.at,1.5*PI,true,hill.uid).ok,"最后一条出口不能封")
	clear_all()
	var craft_base:=put(0,Routes.local(34,-22))
	var steps:=put(26,craft_base.at,0,craft_base.uid)
	if not steps.is_empty():recycled(steps.uid)
	var rack:=put(27,craft_base.at,1,craft_base.uid)
	if not rack.is_empty():recycled(rack.uid)
	for k in range(18,26):
		var r:=put(k,craft_base.at+Vector3(.8,0,.66),0,craft_base.uid)
		if not r.is_empty():recycled(r.uid)
	clear_all()
	check(seen.size()==28,"实放种类 "+str(seen.keys()))
	print("28 实放使用网格 ",JSON.stringify(bank.active_keys.keys()))
	print("28 建筑实放 ",seen.size()," 种，断言 ",checks,"，失败 ",bad.size())
	root_node.free()
	quit(0 if bad.is_empty() else 1)
