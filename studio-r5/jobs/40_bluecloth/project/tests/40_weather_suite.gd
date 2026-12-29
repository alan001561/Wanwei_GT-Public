extends RefCounted
const Ward=preload("res://districts/glass_deep/40_bluecloth/module.tscn")
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
var ward
var sky
var errors:=PackedStringArray()
var motions:=0
var checks:=0
var samples:=[]

func _check(condition:bool,label:String) -> void:
	checks+=1
	if condition:return
	if errors.size()<32:errors.append(label)

func _step(n:int,dt:=1./60.) -> void:
	for i in n:
		ward.advance(dt)
		motions+=1

func _take(tag:String) -> void:
	var s:Dictionary=ward.life.state
	var batch:=[tag,s.rain,s.damp,s.jar,s.pots[0],s.pots[1],s.pots[2],sky.sky_count,sky.hidden_canopy,str(sky.drops_on),ward.lit_count,ward.low_detail]
	samples.append(batch)
	print("40 雨样 ",tag," 雨强 %.3f，吸水 %.3f，四瓮 %.4f / %.4f / %.4f / %.4f"%[s.rain,s.damp,s.jar,s.pots[0],s.pots[1],s.pots[2]]," 檐滴 ",sky.drops_on," 近雨 ",sky.sky_count," 遮挡 ",sky.hidden_canopy," 近灯 ",ward.lit_count)

func _catchment() -> void:
	ward.set_focus(Paths.ORIGIN+Vector3(0,0,-14))
	_step(80)
	_take("四棚受雨")
	_check(sky.drops_on.size()==4 and sky.drops_on.count(9)==4,"各棚初次蓄水")
	_check(sky.sky_count>0 and sky.sky_count+sky.hidden_canopy==276 and sky.hidden_canopy>0,"雨层数量")
	_check(sky.sheltered(Vector3(0,-5.4,-25)) and not sky.sheltered(Vector3(13,-5.4,-25)),"桥下与桥间雨层")
	_check(sky._covered(Vector3(-2048.05,-82.,480.),false) and sky._covered(Vector3(-608.,-34.,2041.),false),"西南边界裁切")
	_check(ward.basin.rotation_angle>.01,"汲水轮转动")
	var full:Dictionary=ward.snapshot()
	for i in 4:
		var tip:Dictionary=ward.town.tips[i]
		var vector:Vector3=sky.slope_drops[i]
		var dest:Vector3=sky.outlet_end[i]-tip.jar
		_check(vector.y< -1.3 and Vector2(vector.x,vector.z).length()<.125,"第%d处檐滴方向"%i)
		_check(dest.y>.47 and dest.y<.87 and Vector2(dest.x,dest.z).length()<.01,"第%d处落入瓮心"%i)
		var cloth:int=tip.i
		var fixture:MeshInstance3D=ward.town.fabrics[cloth]
		var copper:=fixture.get_node("40_吐水") as Marker3D
		var offset:Vector3=copper.global_position-Paths.ORIGIN-sky.outlet_start[i]
		_check(offset.y>.043 and offset.y<.16 and absf(offset.x)<.001 and absf(offset.z)<.001,"湿沉与铜嘴一致 "+str(i))
		var at:=tip_foot(tip)
		_check(sky.sheltered(at),"棚下未遮雨 "+str(i))
		var s:Dictionary=ward.snapshot()
		s.cloth[cloth]=false
		ward.restore(s)
		_step(67)
		_take("单收第%d棚"%(i+1))
		_check(sky.drops_on[i]==0 and sky.drops_on.count(9)==3,"收单棚停流 "+str(i))
		_check(not sky.sheltered(at),"收棚仍遮雨 "+str(i))
		var reading:Dictionary=ward.snapshot()
		for k in 4:
			var old:float=s.jar if k==0 else s.pots[k-1]
			var actual:float=reading.jar if k==0 else reading.pots[k-1]
			_check((actual==old if i==k else actual>old),"分瓮水位 %d/%d"%[i,k])
		ward.restore(full)
	var old:Dictionary=full.duplicate(true)
	old.schema=3
	old.erase("pots")
	ward.restore(old)
	_check(ward.last_error=="" and ward.life.state.schema==4 and ward.life.state.pots.count(old.jar)==3,"单水位档迁移")
	var err:Dictionary=full.duplicate(true)
	err.erase("pots")
	ward.restore(err)
	_check(ward.last_error=="40_bluecloth/pots 缺字段","新版不可补缺字段")
	ward.restore(full)

func tip_foot(tip:Dictionary) -> Vector3:
	var p:Vector3=tip.base+Vector3(.0,.0,2.04).rotated(Vector3.UP,tip.yaw)
	return Vector3(p.x,0.,p.z)

func _cycle() -> void:
	var wheel_start:float=ward.basin.rotation_angle
	ward.set_raining(false)
	_step(129)
	_take("雨歇途中")
	_check(ward.life.state.rain>0. and ward.life.state.rain<.6 and ward.life.state.damp>ward.life.state.rain,"石面滞后")
	_step(300,.1)
	_take("晴透")
	_check(ward.life.state.rain==0. and ward.life.state.damp==0. and not sky.rain.visible and not sky.drops.visible and not sky.rings.visible,"雨停与擦干")
	_check(ward.basin.rotation_angle>wheel_start and sky.sky_count==0,"晴天仍有水轮余流")
	for m:ShaderMaterial in ward.works.allocated:
		_check(absf(m.get_shader_parameter("damp"))<.009 and absf(m.get_shader_parameter("rain"))<.009,"晴材质 "+m.resource_name)
	var dry:Dictionary=ward.snapshot()
	_step(3)
	_check(dry.pots==ward.life.state.pots and dry.jar==ward.life.state.jar,"无雨不蓄水")
	sky.step(Vector3.ZERO,.0,1.,true)
	for i in 12:sky.step(Vector3(.0,0.,-i*.78),.0,0.,true)
	_check(sky.step_kinds.dry>0 and sky.step_kinds.wet>0 and sky.feet_wet<.01,"干路退湿")
	_check(sky.step(Vector3(0.,0.,-25.),.0,0.,true)=="board","桥上木板音色")
	var slope:=Vector3(48.,ward.floor_data.channel_height(48.),-25.)
	sky.step(slope,.0,.9,true)
	var footprint:Dictionary=sky.marks[sky.foot_index-1]
	_check(footprint.wet and footprint.pose.basis.y.x< -.16 and footprint.pose.basis.y.y>.95,"上坡鞋底贴合")
	_step(85,.1)
	for shoe:Dictionary in sky.marks:_check(shoe.is_empty(),"脚印按时消退")
	ward.set_raining(true)
	_step(25,.1)
	_take("再起细雨")
	_check(ward.life.state.damp<ward.life.state.rain,"蓄湿滞后")
	_step(121,.1)
	_take("重回满雨")
	_check(ward.life.state.rain==1. and ward.life.state.damp==1. and sky.drops_on.count(9)==4,"晴雨回环")
	for m:ShaderMaterial in ward.works.allocated:
		_check(m.get_shader_parameter("damp")>.991 and m.get_shader_parameter("rain")>.991,"雨材质 "+m.resource_name)
	print("40 退湿与足印 ",sky.step_kinds," 坡地印法线 ",footprint.pose.basis.y)

func _measure(low:bool,lights:bool) -> void:
	var s:Dictionary=ward.snapshot()
	s.lamps.fill(lights)
	ward.restore(s)
	ward.set_focus(Paths.ORIGIN+Vector3(0,0,-24))
	ward.set_low_detail(low)
	_step(18)
	var times:=PackedInt64Array()
	var count_visible:=0
	var peak:=0
	var all:=Time.get_ticks_usec()
	for frame in 180:
		var start:=Time.get_ticks_usec()
		ward.advance(1./60.)
		times.append(Time.get_ticks_usec()-start)
		peak=maxi(peak,ward.lit_count)
	var wall:=Time.get_ticks_usec()-all
	var run:=0
	for t in times:run+=t
	times.sort()
	for e:Dictionary in ward.town.hearts:
		if e.light.visible:count_visible+=1
	var budget:=3 if low else 6
	_check(peak<=(budget if lights else 0) and count_visible==(budget if lights else 0),"灯额 "+str([low,lights,count_visible]))
	_check(sky.rain.multimesh.visible_instance_count==(74 if low else 276),"降雨实例数")
	_check(ward.town.trim.visible!=low and ward.basin.carving.visible!=low,"装饰卸载")
	_check(ward.works.ensure_assigned().is_empty(),"换档后材质")
	var near_count:=0
	for e:Dictionary in ward.works.mounted:
		if not e.low:near_count+=1
		if low:_check(e.low,"轻量档误用高模 "+e.key)
	_check((near_count==0 if low else near_count>0),"近处档位回切")
	var tag:="轻量" if low else "完整"
	tag+="全亮" if lights else "全灭"
	_take(tag)
	print("40 无窗口 ",tag," advance 180 次，区间 ",wall," μs，采样和 ",run," μs，P50 ",times[89]," μs，P95 ",times[170]," μs，最大 ",times[179]," μs，活跃灯峰 ",peak,"，近模 ",near_count,"。仅脚本和场景更新。")

func _visibility() -> void:
	var hit:Dictionary
	for e:Dictionary in ward.works.mounted:
		if e.key=="lamp01":hit=e
	ward.set_low_detail(false)
	var ref:Vector3=hit.node.global_position
	ward.set_focus(ref)
	_check(not hit.low,"近距")
	ward.set_focus(ref+Vector3.RIGHT*30.)
	_check(not hit.low,"滞回保留近模")
	ward.set_focus(ref+Vector3.RIGHT*33.)
	_check(hit.low,"远档切入")
	ward.set_focus(ref+Vector3.RIGHT*30.)
	_check(hit.low,"滞回保留远模")
	ward.set_focus(ref+Vector3.RIGHT*26.)
	_check(not hit.low,"近档切回")
	for amount:float in [-1.,.16,.49,.86,2.]:
		ward.set_night(amount)
		_check(ward.life.state.night==clampf(amount,0.,1.),"昼夜归一")
		for m:ShaderMaterial in ward.works.allocated:
			_check(is_equal_approx(m.get_shader_parameter("evening"),clampf(amount,0.,1.)),"昼夜材质 "+m.resource_name)
	var original:Vector3=ward.focus
	ward.set_focus(Vector3(NAN,0,0))
	ward.set_night(NAN)
	_check(ward.focus==original and ward.life.state.night==1.,"无效输入保留")
	ward.set_night(.86)
	for low:bool in [false,true]:
		ward.set_low_detail(low)
		for route:String in ["D39_40","D40_45","gallery","aqueduct","canal"]:
			for p:Vector3 in ward.floor_data.walks[route]:
				ward.set_focus(p+Paths.ORIGIN)
				_check(ward.basin.at_page==Paths.address(Paths.ORIGIN+p) and ward.basin.visible_pages>0,"跨页 "+route+" "+str(p))
		_check(not ward.blocked(Paths.ORIGIN),"档位切换改变地面")
	ward.set_low_detail(false)
	ward.set_focus(Paths.ORIGIN)

func run(tree:SceneTree) -> bool:
	ward=Ward.instantiate()
	tree.root.add_child(ward)
	ward.set_process(false)
	sky=ward.rainwork
	await tree.physics_frame
	_catchment()
	_cycle()
	_visibility()
	for low:bool in [true,false]:
		for on:bool in [true,false]:_measure(low,on)
	if OS.get_cmdline_user_args().has("--record40"):
		var file:=FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../proof/40_weather.csv").simplify_path(),FileAccess.WRITE)
		_check(file!=null,"晴雨记录落盘")
		if file!=null:
			file.store_csv_line(PackedStringArray(["情景","雨量","吸水","双槽","花瓣","舟弦","拱棚","近雨","裁隐","四处檐滴","局部光","轻量"]))
			for row in samples:
				var list:=PackedStringArray()
				for v in row:list.append(str(v))
				file.store_csv_line(list)
			file.close()
	print("40 晴雨与切档检查 ",checks," 项，常规模拟步 ",motions," 缺陷 ",errors)
	ward.queue_free()
	await tree.process_frame
	return errors.is_empty()
