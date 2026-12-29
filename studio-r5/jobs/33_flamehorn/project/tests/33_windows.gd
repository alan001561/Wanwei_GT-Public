extends RefCounted
## 受击验收基准写在测试侧，避免运行表和断言一起改错。所有区间都是整数战斗拍。
const Duel := preload("res://districts/glass_deep/33_flamehorn/33_duel.gd")
const RATES := [15,24,30,50,60,75,90,120,144,165,240,0]
const VARIATION := [1./240.,1./23.,1./59.,1./144.,1./30.,.083,1./90.,.011]
const WIND := [118,142,131,166,124,148]
const ACTIVE := [20,38,24,26,22,91]
const HURT := [16,21,19,21,22,24]
const STAGE := [1,1,2,2,3,3]
const SLOT := [0,1,0,1,0,1]
const PLACE := [3.5,3.5,4.,4.,4.,2.625]
const HAZARD_DELAY := [0,14,0,0,0,0]
var checks:=0
var errors:=PackedStringArray()
var rate:=0
var log_rows:=[]
var coast:=0

func _name() -> String:
	return "%d"%rate if rate>0 else "抖动"

func check(value: bool, what: String) -> void:
	checks+=1
	if not value:errors.append("帧间隔 %s ｜ %s"%[_name(),what])

func fixture(k: int):
	var d:=Duel.new()
	d.pos=Duel.HOME+Vector3.BACK*float(PLACE[k])
	d.ready_to_fight=true;d.active=true;d.stage=STAGE[k];d.sequence=SLOT[k]
	d._begin_move()
	return d

func _interval(frame: int) -> float:
	return 1./rate if rate>0 else VARIATION[frame%VARIATION.size()]

func until(d, ticks: int, input: Dictionary={}) -> void:
	var left:float=ticks/120.
	var frame:=0
	while left>1e-10:
		var interval:=minf(left,_interval(frame));left-=interval
		d.advance(interval,input)
		frame+=1

func keys(d,key: String) -> Array:
	var seq:=[]
	for e in d.events:
		if e.id==key:seq.append(e.tick)
	return seq

func _natural(k: int) -> void:
	var d=fixture(k)
	var prev:=0;var contact_frame:=-1;var contact_tick:=-1;var max_step:=0
	var timeline:=0.;var frame:=0
	while timeline<2.18:
		var dt:=_interval(frame);timeline+=dt;frame+=1
		d.advance(dt,{})
		max_step=maxi(max_step,d.clock-prev)
		if d.hp<100 and contact_frame<0:
			contact_frame=frame;contact_tick=d.clock
		prev=d.clock
	var expected:int=WIND[k]+HAZARD_DELAY[k]
	check(keys(d,"warn")==[0] and d.events[0].move==k,"招 %d 蓄力事件"%k)
	check(keys(d,"danger")==[WIND[k]],"招 %d 前摇应为 %d 拍，得到 %s"%[k,WIND[k],keys(d,"danger")])
	check(keys(d,"hurt")==[expected] and d.hp==100-HURT[k],"招 %d 应只在 %d 拍扣 %d，实际 %s / %d"%[k,expected,HURT[k],keys(d,"hurt"),d.hp])
	check(contact_tick>=expected and contact_tick<expected+max_step,"招 %d 外帧未及时交付受击"%k)
	check(d.clock==floori(timeline*120.+1e-7),"招 %d 分步时钟漂移"%k)
	log_rows.append([_name(),k,keys(d,"danger")[0] if keys(d,"danger") else -1,keys(d,"hurt")[0] if keys(d,"hurt") else -1,contact_frame,contact_tick,100-d.hp])

func _border(k: int, tick: int, expected: bool, distance:=0.) -> void:
	# 只在指定时刻进入判定区，前面全程站在攻击范围外。
	var d=fixture(k)
	var dest:Vector3=d.pos if distance==0. else Duel.HOME+Vector3.BACK*distance
	d.pos=Duel.HOME+Vector3.LEFT*16.
	until(d,WIND[k]+tick-1)
	check(d.hp==100,"招 %d 在范围外误伤"%k)
	d.pos=dest;until(d,1)
	check((d.hp<100)==expected,"招 %d 生效偏移 %d 拍，预期命中 %s，实际伤害 %d"%[k,tick,expected,100-d.hp])
	if tick==ACTIVE[k]:check(d.mode=="recover" and d.timer==0,"招 %d 收招边界"%k)

func _protection() -> void:
	for lead in [5,6,30,31]:
		var d=fixture(0)
		until(d,117-lead)
		var start:int=d.clock
		# 让输入真的经过 advance 的缓存，包括一帧不足一拍的情况。
		var step:=_interval(0)
		d.advance(step,{"dodge":true,"walk":Vector3.FORWARD,"aim":Vector3.BACK})
		var left:float=60./120.-step
		d.advance(minf(left,.001),{"walk":Vector3.FORWARD,"aim":Vector3.BACK});left-=minf(left,.001)
		var frame:=1
		while left>1e-9:
			var dt:=minf(left,_interval(frame));frame+=1;left-=dt
			d.advance(dt,{"walk":Vector3.FORWARD,"aim":Vector3.BACK})
		var safe:bool=lead==6 or lead==30
		check(keys(d,"dash")==[start+1],"闪步输入相对首拍丢失或重复")
		check((keys(d,"evade")==[118])==safe and d.hp==(100 if safe else 84),"闪步第 %d 拍保护，体力 %d"%[lead,d.hp])
		check(d.dodges==(1 if safe else 0),"闪步计数 %d"%lead)
	for age in [1,26,27,45]:
		var d=fixture(0)
		until(d,118-age);until(d,age,{"guard":true})
		check(d.hp==(100 if age<=26 else 97) and d.guards==1 and d.opening==276,"格挡第 %d 拍的扣血和反击"%age)
		check(keys(d,"parry" if age<=26 else "guard")==[118],"格挡第 %d 拍事件"%age)
	for late in [85,86,87]:
		var d=fixture(0)
		until(d,118)
		check(d.blink==86 and d.hp==84,"首击后保护时长")
		# 保留第一击真实写入的受击保护，用受控的后一击隔离边缘。
		d.sequence=0;d._begin_move();d.timer=118-late
		until(d,late)
		check(d.hp==(84 if late<86 else 68),"相邻两击间隔 %d 拍的保护"%late)
	var dead=fixture(0);dead.hp=16
	until(dead,118)
	check(dead.failed and dead.hp==0 and not dead.active and keys(dead,"failed")==[118],"失败当拍退出")
	until(dead,1,{"retry":true})
	check(not dead.failed and dead.pos==Duel.RETRY and dead.hp==100 and dead.shells==300 and keys(dead,"retry")==[119],"下一拍立即重试")

func _weapons() -> void:
	for arm in 2:
		for boundary in ([[30,31,63,64],[42,43,80,81]][arm]):
			var d:=Duel.new();d.arm=arm
			d.advance(1./120.,{"attack":true});until(d,boundary-1)
			until(d,1,{"dodge":true})
			var free:bool=boundary in [[31,63],[43,80]][arm]
			check((d.dodge_tick>=0)==free,"武器 %d 取消第 %d 拍"%[arm,boundary])
		var live=fixture(0);live.arm=arm;live.opening=120
		until(live,1,{"attack":true,"aim":Vector3.FORWARD});until(live,90)
		check(live.hits==1 and live.shells==[236,248][arm],"武器 %d 反击只结算一次"%arm)
		check(keys(live,"cut" if arm==0 else "loose")==[[19,38][arm]],"武器 %d 释放时刻"%arm)
		var miss=fixture(0);miss.arm=arm
		until(miss,1,{"attack":true,"aim":Vector3.BACK});until(miss,90)
		check(miss.shells==300 and miss.hits==0,"武器 %d 背身误中"%arm)

func run() -> bool:
	for hz in RATES:
		rate=hz;var before:=checks;var failures:=errors.size()
		for k in 6:
			_natural(k)
			_border(k,-1,false)
			if k!=5:_border(k,ACTIVE[k]-1,true)
			_border(k,ACTIVE[k],false,8. if k==5 else 0.)
		for i in 3:
			var distance:float=[2.625,5.25,8.][i]
			for edge in [-1,0,13,14]:_border(5,30*i+edge,edge in [0,13],distance)
		_border(5,90,false,8.)
		_protection();_weapons()
		var at_frames:=PackedStringArray();var at_ticks:=PackedStringArray()
		for row in log_rows.slice(-6):
			at_frames.append(str(row[4]));at_ticks.append(str(row[3]))
		print("33_战斗 帧率=",_name()," 受击拍=",",".join(at_ticks)," 首见帧=",",".join(at_frames)," 检查=",checks-before," 失败=",errors.size()-failures)
	for why in errors.slice(0,12):print("33_不符 ",why)
	print("33_时序合计 检查=",checks," 失败=",errors.size())
	return errors.is_empty()
