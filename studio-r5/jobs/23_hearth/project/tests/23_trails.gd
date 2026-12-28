extends "res://tests/23_pilgrim.gd"

## 核对玩家看到的导行在长路、转角和换层时是否真的可用。
## 不喂路径顶点，不跳脚点，只按旅图选路、朝向、前进和交互键。去重另在 verify.gd 实测。
const PORTS := {"west":"D22_23","east":"D23_24","north":"D18_23","south":"D23_28"}
var code := ""
var outward := 0.0
var back := 0.0
var terminal := Vector3.ZERO

func _route() -> bool:
	if not v.test_mode or not g_ok() or not r.initialized or v.p != v.START or not v.slot.read(r).is_empty():
		return _fail("起点或隔离档不符")
	var port := -1
	for i in range(r.atlas.ports.size()):
		if r.atlas.ports[i].id == code:
			port = i
	if port < 0:
		return _fail("未登记边口")
	var origin: Dictionary = r.snapshot()
	_tap(KEY_TAB)
	_tap(KEY_Z)
	_tap(KEY_1+port)
	if v.route_to != "23_hearth_end_"+code or not v.overlay.is_empty():
		return _fail("旅图选路未命中")
	if not _follow("border",18500):
		return false
	var edge: Dictionary = r.atlas.ports[port]
	var center: Vector3 = v.Walk.vec(edge.position)
	var normal: Vector3 = v.Walk.vec(edge.normal)
	var target := center-normal*10.0
	terminal = v.p
	outward = meters
	if terminal.distance_to(target) > .86 or v.context.port != code or r.walker.opened[code] \
			or not r.gallery.latches[code].visible or not r.blocked(center-normal*8):
		return _fail("十米终点或边闩不符")
	_tap(KEY_E)
	if v.route_to != "23_hearth_return" or r.walker.opened[code] or r.snapshot() != origin:
		return _fail("交互后没有闭闩回城指引")
	print("23 旅图到达　",code,"　脚点 ",terminal,"　至边线 %.3f 米　已给出回城指引" % (center-terminal).dot(normal))
	if not _follow("return",18500):
		return false
	back = meters-outward
	if v.p.distance_to(v.RETURN) > .86 or r.snapshot() != origin or v.seat != -1 or minf(outward,back) < 1900.0:
		return _fail("回程中断或改变了共灶收据")
	_tap(KEY_E)
	if completed != 1 or v.overlay != "finished" or v.slot.active.is_empty() or not g_ok():
		return _fail("旅程结束未存档")
	print("23 旅图返回　",code,"　接引台 ",v.p,"　沿途未开闩、未采集、未开宴")
	return true

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--h23-walk="):
			code = PORTS.get(arg.trim_prefix("--h23-walk="),"")
	if code.is_empty():
		quit(2)
		return
	v = Visit.instantiate()
	v.get_node("H23_Wanzao").low = true
	root.add_child(v)
	v.set_physics_process(false)
	r = v.region
	camera = v.cam.get_instance_id()
	r.journey_end.connect(func(): completed += 1)
	await physics_frame
	await physics_frame
	var ok := _route()
	print("23 旅图实走　%s　去程 %.3f 米　回程 %.3f 米　物理步 %d　射线 %d　最大步 %.4f 米　最大相邻镜位 %.4f 米　异常 %d　%s" % [
		code,outward,back,frames,rays,max_step,max_camera,errors,"抵达并存退" if ok and errors == 0 else "未完成，后续未跑"])
	print("23 本次不累计去重里程。起点到各口再原路返回出生点的精确计量见 verify.gd。")
	v.queue_free()
	await process_frame
	quit(0 if ok and errors == 0 else 1)
