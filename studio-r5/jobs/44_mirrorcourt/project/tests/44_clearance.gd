extends SceneTree

## 从站位净空到实走回路。物理形体只用于空间查询，不加入场景。
const GUEST := preload("res://demo/44_guest.tscn")
const START := Vector3(4096,-228,-8192)
var guest
var count := 0
var errors := 0
var meters := 0.0

func _initialize() -> void:
	call_deferred("_start")

func _check(ok:bool,why:String) -> bool:
	count+=1
	if ok:return true
	if errors<8:printerr("44 净空失败 ",why)
	errors+=1
	return false

func _overlap(shape:Shape3D,center:Vector3) -> bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,START+center)
	q.collision_mask=1
	var state:PhysicsDirectSpaceState3D=guest.get_world_3d().direct_space_state
	return not state.intersect_shape(q,1).is_empty()

func _go(p:Vector3) -> bool:
	for k in 130:
		var at:Vector3=guest.walker.position
		var delta:=p-at
		if delta.length()<.004:return true
		var step:float=guest.advance(delta.limit_length(.127))
		if not _check(step>.0001 and step<.13,"返程受阻 "+str(at)):return false
		meters+=step
	return _check(false,"返程未到指定点 "+str(p))

func _start() -> void:
	guest=GUEST.instantiate()
	root.add_child(guest)
	await physics_frame
	await physics_frame
	if not _check(guest.ready_for_play,"独立试玩未启动"):
		quit(1)
		return
	var area=guest.court
	_check(area.get_node("Spawn").global_position==START,"出生坐标")
	_check(area.get_node("Return").global_position==START+Vector3(0,0,8),"返回坐标")
	var disk:=CylinderShape3D.new()
	disk.height=1.68
	disk.radius=4.0
	var strip:=BoxShape3D.new()
	strip.size=Vector3(3,1.68,8)
	# 高度与实际胶囊相同，离地留相同的 32 毫米足部间隙。
	_check(not _overlap(disk,Vector3(0,.872,0)),"出生圆柱内有阻挡")
	_check(not _overlap(strip,Vector3(0,.872,4)),"三米通道有阻挡")
	_check(_overlap(strip,Vector3(-2.528,.872,7.6)),"侧移查询未碰到归程钟")
	var grid:=0
	for j in range(-40,81):
		for i in range(-40,41):
			if i*i+j*j>1600 and (j<0 or absi(i)>15):continue
			var p:=Vector3(i*.1,0,j*.1)
			var y:float=area.floor_height(START+p)
			_check(is_finite(y) and absf(y-START.y)<.001,"地坪缺口 "+str(p))
			grid+=1
	# 除去 0.31 米安全边距，沿两侧分别前行、逆行，再走中线。
	for offset in [-1.19,1.19,0.0]:
		var near_end:=Vector3(offset,0,0)
		var far_end:=Vector3(offset,0,8)
		if not _go(near_end) or not _go(far_end):break
		_check(area.nearby(guest.island_position()).get("id","")=="return","到钟未出现归程交互")
		if not _go(near_end) or not _go(Vector3.ZERO):break
	_check(meters>=52.7 and guest.walker.position.length()<.004,"三次往返不完整")
	print("出生圆半径 4 米，归程长 8 米、宽 3 米，实测净高 1.68 米，侧移至钟体检出占用")
	print("地坪采样 ",grid," 间距 0.1 米  两侧及中线正逆实走米 ",snappedf(meters,.01)," 不计主路")
	print("净空  检查 ",count,"  失败 ",errors)
	guest.queue_free()
	await process_frame
	await process_frame
	if errors==0:print("44_CLEARANCE_PASS")
	quit(1 if errors else 0)
