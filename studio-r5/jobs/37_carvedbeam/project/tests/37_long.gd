extends RefCounted
## 自动持键沿中心线连续行进。每个控制点都必须实到，只统计正向首次覆盖。

const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
var bot
var guest
var land
var rider
var runs: Array=[]
var trace: Array[String]=["线路,方向,序号,物理步,岛内X,岛内Y,岛内Z,目标米差,累计实走米,出生点东向刻度,出生点南向刻度,本程计入"]
var fail:=""
var unique:=0.0
var covered:=0.0
var worst:=0.0
var coverage:={}
var max_mem:=0
var start_mem:=0
var last_focused:=Vector3.INF
var trail:=0.0
var seen_return:=false
var log_count:=0
var eligible:=false

func setup(replay) -> void:
	bot=replay
	guest=bot.guest
	rider=guest.rider
	land=guest.land
	start_mem=OS.get_static_memory_usage()
	max_mem=start_mem

func bad(msg:String) -> bool:
	fail=msg+"，坐标 "+str(bot.where())
	print("✘ ",fail)
	return false

func _open() -> bool:
	var aim: Dictionary=land.target_at(rider.position)
	if aim.get("kind")!="door":return bad("街上没有找到应经过的门扇")
	if not land.doors[aim.id].want:
		return bot.do_at("door")
	return true

func boulevard(side: int,back:bool) -> bool:
	if side==0:
		return bot.go(Vector3.ZERO if back else Vector3(0,0,20),back)
	if back:
		return bot.chain([[0,0,-68],[0,0,0]],true)
	for z in [-17.4,-29.4,-41.4,-59.4]:
		if not bot.go(Vector3(0,0,z)) or not _open():return false
	return bot.chain([[0,0,-68],[40*side,0,-68]])

func _reach(p: Vector3, key: String, direction: String, j: int) -> void:
	var measured: Vector3=bot.where()
	var error:=measured.distance_to(p)
	worst=maxf(error,worst)
	var v:Vector3=rider.position
	trace.append("%s,%s,%d,%d,%.7f,%.7f,%.7f,%.5f,%.5f,%d,%d,%d"%[key,direction,j,bot.ticks,v.x,v.y,v.z,error,
		rider.travel,roundi(measured.x*4096),roundi(measured.z*4096),int(eligible)])
	if last_focused.distance_squared_to(measured)>45.0*45.0:
		last_focused=measured
		land.fabric.flush()
		max_mem=maxi(OS.get_static_memory_usage(),max_mem)

func _unique(a:Vector3,b:Vector3) -> void:
	# 逐段取两次真实落脚，用实到弦长做保守估算。刻度与 CSV 一致，1 米 = 4096 刻度。
	var x:=roundi(a.x*4096)
	var z:=roundi(a.z*4096)
	var dx:=roundi(b.x*4096)-x
	var dz:=roundi(b.z*4096)-z
	var length_m:=sqrt(float(dx*dx+dz*dz))/4096.0
	var n:=maxi(0,floori((length_m-.5)*2))
	for j in n:
		var t:float=(.5+j*.5)/length_m
		var bin:=Vector2i(floori((x+dx*t)/2048.0),floori((z+dz*t)/2048.0))
		if not coverage.has(bin):
			coverage[bin]=true
			unique+=.5

func follow(path: Array,id:String,back:bool,measure:=true) -> bool:
	var button:=KEY_S if back else KEY_W
	var direction:="倒退" if back else "正向"
	var entry:=float(rider.travel)
	var initial:=bot.ticks as int
	var unique_start:=unique
	var prev: Vector3=path[0]
	var first: Vector3=bot.where()
	eligible=not back and measure
	var previous_stance:=first
	if first.distance_to(prev)>.315:return bad(id+" 起点不连续")
	_reach(prev,id,direction,0)
	bot.key(KEY_SHIFT,true)
	bot.key(button,true)
	for index in range(1,path.size()-1):
		var dest:Vector3=path[index]
		var stalled:=0
		var max_steps:=ceili(prev.distance_to(dest)*12)+55
		var head:=0.0
		for j in max_steps:
			var delta:Vector3=dest-bot.where()
			delta.y=0.0
			if delta.length()<.174:break
			var target:=atan2(-delta.x,-delta.z)+(PI if back else 0.0)
			if j==0 or absf(angle_difference(target,head))>.022:
				head=target
				bot.aim(target,-.151)
			var moved:float=bot.step(j%14==0)
			if moved<.0001:stalled+=1
			else:stalled=0
			if stalled>=9:break
		if dest.distance_to(bot.where())>.212:
			bot.key(button,false)
			bot.key(KEY_SHIFT,false)
			return bad("%s %s 路点 %d 目标 %s 受阻"%[id,direction,index,dest])
		_reach(dest,id,direction,index)
		if eligible:_unique(previous_stance,bot.where())
		previous_stance=bot.where()
		prev=dest
	bot.key(button,false)
	bot.key(KEY_SHIFT,false)
	var end:Vector3=path.back()
	if not bot.go(end,back,false,true):return bad(id+" 末端减速未到位")
	_reach(end,id,direction,path.size()-1)
	if eligible:_unique(previous_stance,bot.where())
	var actual:=float(rider.travel)-entry
	trail+=actual
	var detail:={"id":id,"direction":direction,"steps":bot.ticks-initial,"samples":path.size(),
		"actual":snappedf(actual,.001),"unique":unique-unique_start,"scene_memory_bytes":OS.get_static_memory_usage()}
	runs.append(detail)
	print("  长路 ",id," ",direction," %.2f 米，去重计入 %.1f 米，%d 路点"%[actual,unique-unique_start,path.size()])
	return true

func journey(id:String,side:int) -> bool:
	if bot.where().length()>.217:return bad("离开入口前站位错误")
	var old_pages: int=land.fabric.freed
	if not boulevard(side,false):return bad(id+" 未走出主街")
	var points:Array=[]
	var joint:Dictionary=land.district.joints[id]
	var center:=Walk.vec(joint.center)
	var normal:=Walk.vec(joint.out)
	for p in land.district.paths[id]:
		var q:=Walk.vec(p)
		if q.distance_to(center)>12.01:points.append(q)
	points.append(center-11.47*normal)
	if not follow(points,id,false):return false
	land.fabric.flush()
	if land.fabric.freed<=old_pages:return bad(id+" 换页未卸载")
	if not bot.do_at("terminus"):return bad(id+" 终点提示失败")
	if land.terminals[id].open:return bad(id+" 外口默认开启")
	bot.aim(atan2(-normal.x,-normal.z))
	bot.key(KEY_W,true)
	bot.idle(52)
	bot.key(KEY_W,false)
	bot.idle(12)
	var stop_gap:=center.distance_to(bot.where())
	if stop_gap<10.31 or stop_gap>10.79:return bad("关闭时越过本侧限位或提前遇阻 "+str(stop_gap))
	land.set_gate_open(id,true)
	land.set_gate_open(id,true)
	if not bot.go(center-normal*.591):return bad(id+" 开口后未到界内")
	if land.blocked(rider.position):return bad(id+" 开口后残留阻挡")
	if not bot.go(points.back(),true):return bad(id+" 沿接应段倒退失败")
	land.set_gate_open(id,false)
	land.set_gate_open(id,false)
	points.reverse()
	if not follow(points,id,true):return false
	if not boulevard(side,true):return bad(id+" 返坊失败")
	land.fabric.flush()
	if bot.where().length()>.24:return bad(id+" 未实际回到出生点")
	if not land.fabric.last_error.is_empty():return bad(land.fabric.last_error)
	seen_return=true
	return true

func circuit() -> bool:
	# 从出生点全程连续走西线、两段联络路和东线，不把去岔口及返回街口的重复段计入。
	if not boulevard(-1,false):return false
	var left:Array=land.district.paths["37_carvedbeam_westloop"]
	var right:Array=land.district.paths["37_carvedbeam_eastloop"]
	var a:=[]
	var b:=[]
	for p in land.district.paths.D36_37:
		a.append(Walk.vec(p))
		if Walk.vec(p).distance_to(Walk.vec(left[0]))<.001:break
	for p in land.district.paths.D37_38:
		b.append(Walk.vec(p))
		if Walk.vec(p).distance_to(Walk.vec(right[0]))<.001:break
	if not follow(a,"西街至迎杉岔",false,false):return false
	var lo:=[]
	for p in left:lo.append(Walk.vec(p))
	if not follow(lo,"37_carvedbeam_westloop",false):return false
	var hi:=[]
	for p in right:hi.append(Walk.vec(p))
	hi.reverse()
	if not follow(hi,"37_carvedbeam_eastloop",false):return false
	b.reverse()
	if not follow(b,"绕梁岔至东街",false,false):return false
	if not boulevard(1,true):return false
	return bot.where().length()<.24

func run() -> bool:
	bot.count_frames=true
	if not journey("D36_37",-1):return false
	if not journey("D37_38",1):return false
	if not journey("D37_42",0):return false
	if not circuit():return false
	bot.count_frames=false
	return unique>=6000

func result() -> Dictionary:
	var stats:=PackedInt64Array(bot.times)
	stats.sort()
	var cost:={}
	if not stats.is_empty():
		cost={"fixed_steps":stats.size(),"p50_us":stats[stats.size()/2],
			"p95_us":stats[floori(stats.size()*.95)],"p99_us":stats[floori(stats.size()*.99)],"max_us":stats[-1]}
	return {"runs":runs,"distinct_m":unique,"outside_m":snappedf(trail,.001),"worst_sample_error_m":worst,
		"load_pages":land.fabric.made,"unload_pages":land.fabric.freed,"memory_before_bytes":start_mem,
		"sampled_memory_peak_bytes":max_mem,"logic_only":cost,"error":fail,"returned":seen_return}
