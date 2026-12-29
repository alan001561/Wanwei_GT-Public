extends "45_pilot.gd"
## 同一实例完成两口的逆行和所有回路。每一条实际通过的边只在首次收点。
## 两个入选落点在 XZ 平面的间距不小于 1.50 米，即使重叠在上下楼也不重复。
const SPACING:=1.50
const WEST := "A A.w B.e B B.w W.s W W.w E.e E E.w P.e P P.w D44_45_16 D44_45"
const NORTH := "A A.n rs D.s D D.n rn F.s F F.n N.s N N.n D40_45_16 D40_45"
const LOWER := "A A.e C.w C C.e T.s T T.w W.e W W.s B.w B B.e A.w A"
const UPPER := "A A.n rs re C.n C C.e T.s T T.n F.e F F.s rn rw B.n B B.e A.w A"
const RING := "A A.n rs re rn rw rs A.n A"
const RIDGE := "A A.w B.e B B.w W.s W W.w E.e E E.w P.e P P.n N.w N N.s F.n F F.s rn D.n D D.s rs A.n A"
var covered:={}
var spans:={}
var meter:={}
var entries:={}
var raw_length:=0.
var admitted:=0.
var count:=0
var visit_order:=0
var reverse_runs:=0
var addresses:={}
var output:FileAccess
var write_points:=false
var saved_clock:=[]
var go_upper:=false
var go_lower:=false

func _index_edges():
	for n in mod.routes.lines.size():
		var e: Array=mod.routes.lines[n]
		entries[e[1]+":"+e[2]]=[n,1]
		entries[e[2]+":"+e[1]]=[n,-1]

func _include(pos:Vector3) -> bool:
	var p:=Vector2(pos.x,pos.z).snapped(Vector2.ONE*.001)
	var cell:=Vector2i(floori(p.x/SPACING),floori(p.y/SPACING))
	for i in range(cell.x-1,cell.x+2):
		for j in range(cell.y-1,cell.y+2):
			for q in meter.get(Vector2i(i,j),[]):
				if p.distance_squared_to(q)<SPACING*SPACING+.0006:
					return false
	if not meter.has(cell):
		meter[cell]=[]
	meter[cell].append(p)
	return true

func _count_edge(n:int,direction:int):
	if covered.has(n) or track.size()<2:
		return
	var start:=admitted
	var last:Vector3=track[0]
	# 第一落脚点只作测距起点，无论其是否与旧脚印重合，均不凭空多计一段。
	for j in range(1,track.size()):
		var p:Vector3=track[j]
		if Vector2(p.x-last.x,p.z-last.z).length()<SPACING+.002:
			continue
		if not _include(p):
			continue
		count+=1
		admitted+=SPACING
		last=p
		if write_points:
			output.store_line("%d,%d,%d,%d,%.3f,%.3f,%.3f"%[visit_order,n,direction,j,p.x,p.y,p.z])
	spans[n]=admitted-start

func pass_gate(gid:String):
	var g: Dictionary=mod.yard.gates[mod.SEAMS.find(gid)]
	var end:Vector3=mod.art.vec(g.point)
	var inside:Vector3=mod.art.vec(g.inward)
	var stop:Vector3=mod.art.vec(g.terminal)
	await go_to(stop+inside*1.32)
	check(guest.current_point==gid and not mod.gate_open[gid] and mod.blocked(stop+HOME),gid+" 屏前未到")
	if failed:return
	# 闸前逆行几步再折返，确认从侧面回来仍可操作。
	await go_to(stop+inside*2.49)
	await go_to(stop+inside*1.22)
	tap(KEY_E)
	await wait(3)
	check(mod.gate_open[gid] and guest.local_gate==gid and guest.compass.goal()=="return",gid+" 输入解屏")
	check(not mod.gate_parts[gid][1].visible and mod.gate_parts[gid][0].disabled,gid+" 端屏实体未解除")
	await go_to(end+inside*.113,true,.04)
	var reached:=here()
	check(reached.distance_to(end)<.19,gid+" 未到本侧边线")
	var current_seq: int=guest.slots.revision
	tap(KEY_F5)
	check(guest.slots.revision==current_seq and "foot" in guest.save_error,"屏外误存档")
	print("45_GATE_IN | ",gid," | 到 ",guest.walker.position.snapped(Vector3.ONE*.001),
		" | 距端点 %.3f 米"%reached.distance_to(end)," | 回程指引 ",guest.compass.title," | 屏外存档拒绝")

func edge(a:String,b:String):
	if failed:return
	var key:=a+":"+b
	mark=key
	check(entries.has(key),"路网缺边")
	if failed:return
	var n: int=entries[key][0]
	var sense: int=entries[key][1]
	var line: Array=mod.routes.lines[n]
	var points: PackedVector3Array=line[3].duplicate()
	if sense<0:
		points.reverse()
	visit_order+=1
	track.clear()
	track_on=true
	track.append(here())
	var previous:float=guest.travel
	check(here().distance_to(points[0])<.275,key+" 起点错位 "+str(here()))
	if line[4]=="gate" and sense>0:
		await pass_gate(b)
	else:
		for j in range(1,points.size()):
			await go_to(points[j],j==points.size()-1)
			if failed:break
			var address:Vector2i=mod.routes.address(guest.walker.position)
			addresses[address]=true
			if absf(here().x)<3. and absf(here().z+211)<3.:
				if absf(here().y+8.)<.1:go_lower=true
				if absf(here().y-22.)<.1:go_upper=true
	track_on=false
	if failed:return
	if b=="D44_45_16" or b=="D40_45_16":
		if line[4]=="gate":
			print("45_GATE_OUT | ",a," | 原路穿屏退出至 ",guest.walker.position.snapped(Vector3.ONE*.001))
	if line[4]!="gate" and a.ends_with("_16"):
		check(guest.local_gate.is_empty() and not mod.gate_open[a.left(-3)],"回程后屏障没有复原")
	var unique_before:=admitted
	_count_edge(n,sense)
	if write_points:
		var a0:Vector3=track[0]
		var b0:=here()
		print("45_VISIT | %d,%d,%d,%d,%.5f,%.2f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f"%[
			visit_order,n,sense,track.size(),guest.travel-previous,admitted-unique_before,
			a0.x,a0.y,a0.z,b0.x,b0.y,b0.z])
	var value:=1 if sense>0 else 2
	covered[n]=int(covered.get(n,0))|value
	raw_length+=guest.travel-previous
	if line[4]!="court" and (covered[n]!=3 or value==2):
		print("45_EDGE | %02d %s %s | 首次去重 %.1f 米 | 本次移动 %.2f 米 | %d 落脚样本"%[
			n,line[0],"正" if sense>0 else "逆",spans.get(n,0.),guest.travel-previous,track.size()])

func loop(title:String,path:String):
	var tags:=path.split(" ",false)
	var start_len:=raw_length
	var start_count:=admitted
	for turn in [false,true]:
		if turn:
			tags.reverse()
			reverse_runs+=1
		for n in range(1,tags.size()):
			if failed:return
			await edge(tags[n-1],tags[n])
		if failed:return
		if not turn and not tags[-1] in mod.SEAMS:
			tap(KEY_L)
			drag(Vector2(699.,-71.))
			await wait(3)
		if turn and not tags[0] in mod.SEAMS:
			tap(KEY_L)
		if turn:
			await go_to(Vector3.ZERO)
			check(here().length()<.164,title+" 未回到出生点")
		elif tags[-1]=="A":
			check(here().distance_to(Vector3(0,0,2))<.16,title+" 回路没有合拢")
	print("45_LOOP | ",title," | 完成正逆，回到出生点 | 累计 %.2f 米 | 本回新增去重 %.1f 米"%[
		raw_length-start_len,admitted-start_count])

func cycle(title:String,path:String):
	if failed:return
	mark="启程 "+title
	await go_to(Vector3(0,0,2))
	await loop(title,path)

func prove(emit_points:=false,only_ports:=false):
	write_points=emit_points
	await start()
	if write_points:
		DirAccess.make_dir_recursive_absolute(guest.slots.folder)
		output=FileAccess.open(guest.slots.folder+"45_steps.csv",FileAccess.WRITE)
		check(output!=null,"轨迹文件")
		if not failed:output.store_line("visit,edge,sign,tick,x,y,z")
	_index_edges()
	saved_clock=[Engine.physics_ticks_per_second,Engine.time_scale,Engine.max_physics_steps_per_frame,Engine.max_fps]
	# 与实操共用物理体和速度上限。提高隔离时钟，每物理步 1/15 秒，步距小于 0.42 米。
	Engine.physics_ticks_per_second=600
	Engine.max_physics_steps_per_frame=14
	Engine.time_scale=40.
	Engine.max_fps=0
	await wait(4)
	print("45_TRAVERSE | ",Engine.get_version_info().string," | 摇杆输入 / CharacterBody3D / 加速时钟，最大速度 5.23 米每秒")
	await cycle("西口盐道",WEST)
	await cycle("北口泉径",NORTH)
	check(guest.gate_visits==3 and guest.local_gate=="" and guest.rescues==0,"两口往返不完整")
	if not only_ports and not failed:
		await cycle("楼下回水",LOWER)
		await cycle("高廊绕梨泉",UPPER)
		await cycle("环楼四檐",RING)
		await cycle("驮道连两埠",RIDGE)
		if not failed:
			for n in mod.routes.lines.size():
				check(covered.get(n,0)==3,"未双向通过 "+str(n)+" "+mod.routes.lines[n][0])
			check(admitted>=6000.,"实际落脚全局去重不足 6000 米")
			check(go_lower and go_upper,"上、下层没有从两路实际经过")
			check(reverse_runs==6 and guest.rescues==0,"逆行、掉落退回")
			check(mod.art.failures.is_empty(),"沿途模型资源缺失")
	Engine.physics_ticks_per_second=saved_clock[0]
	Engine.time_scale=saved_clock[1]
	Engine.max_physics_steps_per_frame=saved_clock[2]
	Engine.max_fps=saved_clock[3]
	if output!=null:
		output.flush()
		check(output.get_error()==OK,"轨迹落盘")
		output.close()
		print("45_TRACK_FILE | ",guest.slots.folder.get_base_dir().get_file(),"/45_steps.csv")
	print("45_MILEAGE | 全程 %.2f 米，纳入图边 %.2f 米，%d 个全局互距至少 %.2f 米的实际落脚，保守去重 %.2f 米"%[
		guest.travel,raw_length,count,SPACING,admitted])
	print("45_COVER | ",covered.size()," / ",mod.routes.lines.size()," 边，",visit_order,
		" 次穿行，",reverse_runs," 趟逆行，",addresses.size()," 个行经地址 | 两层 ",go_upper," / ",go_lower)
	stats()
	await release()
	return not failed
