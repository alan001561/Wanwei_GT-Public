extends RefCounted
# 从下往上找物件底面，从上往下找承托面。两条射线各查自己的可见三角网格。
const V=preload("41_views.gd")
const Q=preload("res://districts/glass_deep/41_cedarpiazza/41_quarters.gd")
var survey:=V.new()
var city
var results:=[]
var problems:=[]
var worst:=0.

func _contact(label:String,p:Vector3,item:String,base:String,tolerance:=.004) -> void:
	var world:Vector3=city.ORIGIN+p
	city.set_focus(world)
	var models:=survey.sight._visible_near(city,world,.42)
	var upper:Variant=null
	var lower:Variant=null
	var end:=world+Vector3.UP*.037
	var begin:=world-Vector3.UP*.033
	for hit in survey.hits_between(city,begin,end,models):
		if hit.mesh.trim_suffix("_lo")==item:
			upper=hit.local[1]
			break
	for hit in survey.hits_between(city,end,begin,models):
		if hit.mesh.trim_suffix("_lo")==base:
			lower=hit.local[1]
			break
	var record:={"point":label,"low":city.low_detail,"local":V.xyz(p),"object":item,"support":base,"bottom":upper,"surface":lower}
	if upper==null or lower==null:
		problems.append(label+" 没有找到实物或承托面 "+str([upper,lower]))
	else:
		var gap:=snappedf(float(upper)-float(lower),.0001)
		record.gap_m=gap
		worst=maxf(worst,absf(gap))
		if absf(gap)>tolerance:problems.append(label+" 承托高度差 "+str(gap))
	results.append(record)

func _item(label:String,obj:MeshInstance3D,base:String) -> void:
	_contact(label,obj.position,obj.mesh.resource_name,base)

func _state(room:String,offset:Vector3,support:String,before:bool) -> void:
	var node:MeshInstance3D=city.view.crafts.states[room][0 if before else 1]
	_contact(Q.VISITS[room][0]+("操作前" if before else "操作后"),node.transform*offset,node.mesh.resource_name,support)

func measure(module) -> void:
	city=module
	var original:Dictionary=city.snapshot()
	for low in [false,true]:
		city.restore(original)
		city.set_low_detail(low)
		_item("麦粉袋",city.view.bowl,"stall")
		for before in [true,false]:
			if not before:
				for id in Q.VISITS:
					var foot:Vector3=city.ORIGIN+Q.VISITS[id][4]
					city.use(foot,id)
			_state("trace_seed",Vector3(.093,0,.035),"base",before)
			_state("trace_rim",Vector3(.039,0,.055),"base",before)
			_state("trace_honey",Vector3(-.536,.899,.378),"court_07",before)
			_state("trace_clay",Vector3(.091,.899,.412),"court_05",before)
			_state("trace_cup",Vector3(.091,.899,.412),"court_09",before)
			_state("trace_script",Vector3(.405 if not before else -.062,.90,.328),"court_06",before)
			_state("trace_wheat",Vector3(.627,.899,.251),"court_08",before)
			_state("trace_seat",Vector3(.067,-.001,.206),"theater",before)
			_state("trace_guest",Vector3(.62,0,.055) if before else Vector3(.17,1.157,.025),"base" if before else "court_11",before)
		for id in ["buy","mill","oven","oven","side","table","return"]:
			var pos:Vector3=city.ORIGIN+city.Geo.vec(city.city.markers[id])
			city.use(pos)
			if city.journey.step==3:
				_item("炉台生坯",city.view.food,"oven")
				city._process(4.1)
		_item("长台主盘",city.view.food,"supper")
		for i in 4:_item("长台席布"+str(i+1),city.view.extra_food[i],"supper")
		_item("归客托盘",city.view.crafts.returning,"41_return_tray")
		_contact("南灯座",Vector3(2.998,0,7.29),"lantern","base")
		_contact("东桂柱脚",Vector3(2.38,0,-6.431),"portico","base")
		_contact("长台左前脚",Vector3(-104.201,0,-45.761),"table","base")
		survey.sight.tables.clear()
	city.restore(original)
	city.set_low_detail(false)
	city.set_focus(city.ORIGIN)
	problems.append_array(survey.sight.issues)
	print("器物承托  样本 ",results.size(),"  最大高度差米 ",worst,"  异常 ",problems.size())
