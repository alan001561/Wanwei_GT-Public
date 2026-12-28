extends SceneTree
## 独立游戏逻辑回归。只在临时测试册架操作，不加载玩家存档。
const SCENE=preload("res://guest/29_guest.tscn")
const WAYS=preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
const O=WAYS.O
var g
var d
var checks:=0
var failures: Array[String]=[]
var tag:="verify-%d-%d"%[int(Time.get_unix_time_from_system()*1000000),Time.get_ticks_usec()]

class FullShelf:
	extends "res://guest/29_shelf.gd"
	func _seal(_record: Dictionary) -> bool:
		issue="测试：空间不足"
		return false

func _initialize() -> void:
	call_deferred("_run")

func expect(condition: bool,label: String) -> bool:
	checks+=1
	if not condition:
		failures.append(label)
		print("FAIL ",label)
	return condition

func open_scene() -> void:
	g=SCENE.instantiate()
	g.test_tag=tag
	root.add_child(g)
	g.set_physics_process(false)
	d=g.district

func walk_to(target: String) -> bool:
	var line: PackedVector3Array=g.nav.route(g.actor.position,target)
	if not expect(not line.is_empty(),"可寻路 "+target):
		return false
	for point in line:
		var delta: Vector3=point-g.actor.position
		var hops:=maxi(1,ceili(delta.length()/2.0))
		for remaining in range(hops,0,-1):
			g.actor.position=d.stride(g.actor.position,(point-g.actor.position)/float(remaining))
		if g.actor.position.distance_to(point)>0.065:
			return expect(false,"通行 "+target+" "+str(point-O)+" 实到 "+str(g.actor.position-O))
	g._refresh()
	return expect(g.closest.get("key")==target,"到达 "+target)

func travel() -> void:
	expect(d.initialized and g.actor.position==O,"起点")
	expect(d.anchors().size()>=29 and g.nav.pins.size()==25,"地标和手记")
	expect(d.get_node("Return").position.distance_to(O)==8.0,"返回灯距离")
	expect(d.roads.seam_report().is_empty(),"边口")
	var index: Dictionary=d.roads.seams["D28_29"].edge[2]
	var old: Vector3=index.position
	index.position.y+=0.001
	var issues: Array=d.roads.seam_report()
	index.position=old
	expect(issues.size()==1 and "D28_29" in issues[0] and "地坪" in issues[0],"1 毫米注错定位")
	expect(d.roads.seam_report().is_empty(),"复原缝")
	expect(is_equal_approx(d.floor_height(O+Vector3(-63,0,0)),O.y),"桥上层")
	expect(is_equal_approx(d.floor_height(O+Vector3(-63,-9,0)),O.y-9),"桥下层")
	for gate in WAYS.SIDES:
		var key: String="end_"+gate
		if not walk_to(key):
			return
		g.act("interact")
		expect(g.goal_key()=="return","终点返程 "+gate)
		d.set_gate_open(gate,true)
		expect(d.nearest(g.actor.position).is_empty(),"通行后撤提示 "+gate)
		d.set_gate_open(gate,false)
		expect(d.nearest(g.actor.position).get("key")==key,"封口恢复 "+gate)
		if not walk_to("return"):
			return
	g.goal=""

func _tick(count: int) -> void:
	for i in count:
		d.tick(0.1)

func weaving() -> void:
	expect(not g.resume_latest() and g.shelf.issue=="缺档","空册架")
	if not walk_to("spring"):
		return
	expect(d.interact("spring","first").ok,"采麻")
	expect(not d.interact("spring","first").ok,"重复采麻票")
	if not walk_to("dye"):
		return
	g.act("dye")
	g.act("interact")
	_tick(12)
	var progress: float=d.work.s.progress
	expect(progress>0 and progress<1 and not d.work.s.paused,"染制开始")
	if not walk_to("reel"):
		return
	_tick(4)
	expect(d.work.s.paused and d.work.s.progress==progress,"离位停染")
	expect(g.put_away(),"封存半成品")
	var data: Dictionary=g.shelf.latest(d)
	var missing: Dictionary=data.duplicate(true)
	missing.state.loom.erase("motif")
	expect(g.shelf.validate(missing,d)=="weaver.motif","缺字段定位")
	expect(not g.shelf.save(missing,d),"拒绝保存坏档")
	expect(g.shelf._seal(missing),"写入隔离坏档夹具")
	g.free()
	open_scene()
	expect(g.resume_latest() and g.shelf.recovered,"重建场景后回退前册")
	expect(d.work.s.paused and is_equal_approx(d.work.s.progress,progress),"进度无跳变")
	if not walk_to("dye"):
		return
	g.act("interact")
	_tick(61)
	expect(d.work.s.stage=="dyed","续染完成")
	if not walk_to("reel"):
		return
	g.act("interact")
	expect(d.work.s.stage=="spool","收线")
	if not walk_to("loom"):
		return
	g.act("motif")
	g.act("form")
	g.act("interact")
	_tick(52)
	if not expect(d.work.s.stage=="carrying" and d.work.s.finished==1,"下机一件"):
		return
	var original: Dictionary=d.work.s.hand.duplicate(true)
	expect(original.dye==1 and original.motif==1 and original.form==1,"选色纹样用途")
	if not walk_to("hall"):
		return
	var before: int=d.finishes.textiles.size()
	expect(d.interact("hall","post").ok and d.work.s.hung.size()==1,"廊下挂起")
	expect(d.finishes.textiles.size()==before+1,"布料注册一次")
	expect(g.put_away() and g.resume_latest(),"挂起后读回")
	expect(not d.interact("hall","post").ok and d.work.s.hung.size()==1,"同票重放不取回")
	g.act("interact")
	expect(d.finishes.textiles.size()==before,"取下同帧解除布料注册")
	_tick(1)
	if not walk_to("dye"):
		return
	g.act("dye")
	g.act("interact")
	_tick(63)
	var changed: Dictionary=d.work.s.hand
	expect(changed.get("id")==original.id and changed.get("motif")==original.motif and
			changed.get("dye")==2 and d.work.s.finished==1,"同件改色保留纹样")
	if not walk_to("return"):
		return
	g.act("interact")
	expect(g.mode=="return" and not d.work.s.brought_back,"返程只打开确认")
	var shelf=g.shelf
	g.shelf=FullShelf.new(tag)
	var snapshot: Dictionary=d.snapshot()
	var old_revision: int=d.work.revision
	var old_books: int=shelf._books().size()
	var returned_states: Array=[]
	var cues: Array=[]
	var stages: Array=[]
	var duplicate: Array=[]
	var on_return:=func():
		var disk: Dictionary=g.shelf.latest(d)
		# JSON 的数值统一读成浮点数；按册页格式往返后逐字段比较。
		var expected: Dictionary=JSON.parse_string(JSON.stringify(d.snapshot(),"",true,true))
		returned_states.append(not disk.is_empty() and disk.state==expected and
			disk.state.loom.brought_back and disk.state.loom.receipts.back()==d.work.s.receipts.back())
		if duplicate.is_empty():
			duplicate.append(false)
			duplicate[0]=g.put_away(true)
	d.returned.connect(on_return)
	d.feedback.connect(func(_note: String,cue: String): cues.append(cue))
	d.ordered.connect(func(stage: String): stages.append(stage))
	g.act("save_return")
	expect(g.mode=="return" and d.snapshot()==snapshot,"写档失败撤回返程结算")
	expect(returned_states.is_empty() and cues.is_empty(),"失败不通知返程或发出成功音效")
	expect(stages.is_empty() and d.work.revision==old_revision,"失败不刷新工序或消耗版本号")
	expect(shelf._books().size()==old_books,"失败保留原册架")
	returned_states.clear()
	cues.clear()
	stages.clear()
	duplicate.clear()
	g.shelf=shelf
	g.act("save_return")
	expect(g.mode=="ended" and d.work.s.brought_back,"成功封册才结束")
	expect(returned_states==[true] and cues==["hang"],"先可读回新册再通知返程一次")
	expect(duplicate==[false],"通知期间禁止重入写档")
	expect(stages.size()==1 and d.work.revision==old_revision+1,"重试只更新一次工序")
	g.act("save_return")
	expect(g.mode=="ended" and returned_states.size()==1 and shelf._books().size()==old_books+1,
		"结束页重复提交不叠加册页或结算")
	g.act("confirm")
	expect(g.mode=="walk","可继续游历")
	expect(g.resume_latest() and d.work.s.brought_back and d.work.s.hand.id==original.id,"返程读回")

func controls() -> void:
	g.act("low")
	expect(d.low and not g.sun.shadow_enabled,"低配切换")
	g.act("low")
	expect(not d.low and g.sun.shadow_enabled,"高配恢复")
	g.act("night")
	for i in 51:
		g._physics_process(1.0/30)
	expect(d.night>0.99,"明暗过渡")
	g.act("mix1")
	g.act("mute")
	expect(g.audio.part==[false,false,false],"静音")
	g.act("mute")
	expect(g.audio.part==[true,false,true],"恢复原分轨而非全开")
	var key:=InputEventKey.new()
	key.keycode=KEY_W
	key.pressed=true
	g._input(key)
	expect(g.held.has(KEY_W),"行走输入")
	g.act("map")
	expect(g.held.is_empty() and g.mode=="map","翻图清键")
	g.act("pin/hall")
	expect(g.goal_key()=="hall" and g.mode=="walk","路引选点")
	var touch:=InputEventScreenTouch.new()
	touch.index=2
	touch.pressed=true
	touch.position=Vector2(10,10)
	g._input(touch)
	touch.index=3
	touch.position=Vector2(g.hud.size.x*0.8,180)
	g._input(touch)
	expect(g.joy_id==2 and g.look_id==3,"双指分离")
	touch.pressed=false
	g._input(touch)
	expect(g.joy_id==2 and g.look_id<0,"松右指保留左指")
	g.turn=Vector2(0.85,0.02)
	g._input(key)
	g.stick=Vector2(0.5,0.5)
	g.auto_run=true
	g.dragging=true
	g._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	expect(g.joy_id<0 and g.turn==Vector2.ZERO and g.mode=="pause","失焦释放摇杆和视角")
	g._input(key)
	g.act("confirm")
	expect(g.mode=="pause" and g.held.is_empty() and g.stick.is_zero_approx() and
		not g.auto_run and not g.dragging,"失焦丢弃混合输入和误确认")
	g._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	g.act("confirm")
	expect(g.mode=="walk" and g.speed==Vector3.ZERO,"菜单确认恢复无残留")
	var resting: Vector3=g.actor.position
	g._physics_process(1.0/30)
	expect(g.actor.position==resting,"恢复焦点第一帧无漂移")

func _run() -> void:
	open_scene()
	await physics_frame
	travel()
	weaving()
	controls()
	g.free()
	await process_frame
	print("实际断言 ",checks," 失败 ",failures.size())
	if failures.is_empty():
		print("SILK_CHECK_OK")
	quit(0 if failures.is_empty() else 1)
