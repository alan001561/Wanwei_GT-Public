extends RefCounted

const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Feet = preload("res://19_demo/19_feet.gd")
const Routes = preload("res://19_demo/19_routes.gd")
var visitor: Feet
var zone: Node3D
var guide := Routes.new()
var errors: Array[String] = []
var summary: Array = []
var steps := 0
var sections: Dictionary = {}
var unique := 0.0
var addresses: Dictionary = {}
var meter := 0.0
var stride_max := 0.138
var activated_gates := 0
var segments: Array = []
var rejected := 0
var vertices: Dictionary = {}

func _init(root: Node3D, feet: CharacterBody3D) -> void:
	zone = root
	visitor = feet

# 只对实走完整的段计量。反走同一段、整段拆分、两端局部重合均按几何并集计。
# 在三维中比较直线，桥面和桥底投影相交不误扣。
func credit_length(a: Vector3, b: Vector3, measured: float) -> float:
	var width := a.distance_to(b)
	if width<0.0001 or measured<=0.0:
		return 0.0
	var tangent := (b-a)/width
	var remaining := [Vector2(0,width)]
	for line in segments:
		var p: Vector3 = line[0]-a
		var q: Vector3 = line[1]-a
		if tangent.cross(p).length()>0.008 or tangent.cross(q).length()>0.008:
			continue
		var low := minf(p.dot(tangent),q.dot(tangent))
		var high := maxf(p.dot(tangent),q.dot(tangent))
		var next := []
		for iv: Vector2 in remaining:
			if high<=iv.x or low>=iv.y:
				next.append(iv)
				continue
			if low>iv.x+0.001:
				next.append(Vector2(iv.x,low))
			if high<iv.y-0.001:
				next.append(Vector2(high,iv.y))
		remaining = next
		if remaining.is_empty():
			rejected += 1
			return 0.0
	var total := 0.0
	for interval: Vector2 in remaining:
		total += interval.y-interval.x
	segments.append([a,b])
	return measured*minf(1.0,total/width)

func path(nodes: PackedVector3Array, credit := false, label := "") -> bool:
	for target in nodes:
		var origin := visitor.position
		if origin.distance_to(target) < 0.0009:
			continue
		var n := ceili(origin.distance_to(target)/stride_max)
		var start := visitor.travelled
		for j in range(n):
			var dst := origin.lerp(target,float(j+1)/n)
			if not visitor.stride(dst):
				print("落脚诊断 · 射线命中 ",visitor.grounded,"，落空 ",visitor.ungrounded,"，最大误差 ",visitor.discrepancy)
				var msg := "%s 中止 %s → %s，目标 %s，查询 %.6f，禁入 %s，最近侧碰 %s" % [
					label,visitor.position,dst,target,zone.floor_height(dst),zone.blocked(dst),visitor.last_solid]
				errors.append(msg)
				printerr(msg)
				return false
			steps += 1
			addresses[P.cell(visitor.position)] = true
		if visitor.position.distance_to(target)>0.15:
			errors.append("目标层偏差 %s / %s" % [visitor.position,target])
			return false
		if credit:
			var accepted := credit_length(origin,visitor.position,visitor.travelled-start)
			if accepted>0.0:
				sections[sections.size()] = [origin,visitor.position,accepted]
				unique += accepted
	return true

func route(index: int, reverse := false, credit := false) -> bool:
	var row: Array = P.PATHS[index]
	var seq := PackedVector3Array()
	for pos in row[2]:
		seq.append(P.place(pos))
	if index in [1,2,3]:
		seq[seq.size()-1] = P.inward(P.SEAMS.keys()[index-1],11.4)
	if reverse:
		seq.reverse()
	var start := visitor.travelled
	var result := path(seq,credit,row[0])
	summary.append([row[0],"反" if reverse else "正",snappedf(visitor.travelled-start,0.001),result])
	return result

func _goto(id: int, label: String) -> bool:
	var sequence := guide.graph.get_point_path(guide.nearest(visitor.position),id)
	if sequence.is_empty():
		errors.append("指引图不连通 "+label)
		return false
	return path(sequence,false,label)

func _spine(i: int) -> bool:
	var head := P.place(P.PATHS[i][2][0])
	if not _goto(guide.points[head],"入口至主路 "+str(i)):
		return false
	if not route(i,false,true):
		return false
	var id: String = P.SEAMS.keys()[i-1]
	if zone.gate_near(visitor.position)!=id or not zone.blocked(P.inward(id,9.9)):
		errors.append(id+" 闭门未拦截")
		return false
	activated_gates += 1
	var before := unique
	if not route(i,true,true) or absf(before-unique)>0.001:
		errors.append("主路反走重复记长 "+id)
		return false
	return _goto(guide.points[P.O],id+" 返程")

func _minor(i: int) -> bool:
	var head := P.place(P.PATHS[i][2][0])
	var tail := P.place(P.PATHS[i][2][-1])
	if not _goto(guide.points[head],"支路起点 "+str(i)):
		return false
	if not route(i,false,true):
		return false
	if visitor.position.distance_to(tail)>0.13:
		return false
	var outward := visitor.travelled
	if not _goto(guide.points[P.O],"支路经另一主路接回 "+str(i)):
		return false
	var loop := visitor.travelled-outward
	if not _goto(guide.points[tail],"支路尾端回走 "+str(i)):
		return false
	var before := unique
	if not route(i,true,true) or absf(before-unique)>0.001 or visitor.position.distance_to(head)>0.13:
		errors.append("支路回走误差 "+str(i))
		return false
	print("回路 ",P.PATHS[i][0]," · 尾端接回入口 %.3f m，反向重计 %.6f m" % [loop,unique-before])
	return _goto(guide.points[P.O],"支路反向接回 "+str(i))

func workshop() -> bool:
	var start := visitor.travelled
	for i in range(7):
		if not _goto(guide.workshop[i],P.WORK[i][1]):
			return false
		if not zone.act(P.PREFIX+P.WORK[i][0],zone.batch.revision):
			errors.append("工位触发失败 "+str(P.WORK[i][1]))
			return false
		zone.advance_local(16.0 if i==3 else 3.0)
	if not _goto(guide.home,"回席后返程"):
		return false
	if visitor.position.distance_to(P.HOME)>0.11 or zone.batch.served<1:
		errors.append("回程或共席失败")
		return false
	print("入口→七处实物→返回点 连走 %.3f m，落席 %d" % [visitor.travelled-start,zone.batch.served])
	return _goto(guide.points[P.O],"返回入口")

func walk_all() -> bool:
	var start := Time.get_ticks_usec()
	var fixture := [credit_length(Vector3.ZERO,Vector3.RIGHT*20,20),
		credit_length(Vector3.RIGHT*18,Vector3.RIGHT*4,14),
		credit_length(Vector3.RIGHT*10,Vector3.RIGHT*30,20),
		credit_length(Vector3(0,11,0),Vector3(20,11,0),20)]
	if fixture!=[20.0,0.0,10.0,20.0]:
		errors.append("部分重合、反向和跨层去重失败")
		return false
	segments.clear()
	rejected = 0
	print("去重独立样本 · 正、反向子段、局部重合、异层平行 ",fixture,"，样本不计入行程")
	if not workshop():
		return false
	for i in range(1,4):
		if not _spine(i):
			return false
	print("三口首遍 %.3f m，接入与往返段不计" % unique)
	meter = unique
	for i in [4,5,6,7,8]:
		if not _minor(i):
			return false
	if not _goto(guide.home,"最后返程"):
		return false
	print("正反明细 ",summary)
	print("命中地址 ",addresses.size(),"，去重段 ",sections.size(),"，剔除反走段 ",rejected,"，去重 %.3f m，总行进 %.3f m" % [unique,visitor.travelled])
	print("动作步数 ",steps,"，足底命中 ",visitor.grounded,"，无地面 ",visitor.ungrounded,"，最大高度差 %.6f m" % visitor.discrepancy)
	print("无窗口逐步模拟耗时 %.3f s，实际时间未作游戏帧率解释" % ((Time.get_ticks_usec()-start)*0.000001))
	return errors.is_empty() and activated_gates==3 and meter>=6000 and visitor.ungrounded==0 and rejected==sections.size() and visitor.grounded==steps
