extends "res://tests/40_input_suite.gd"
## 从入口出发沿三街步行。与送餐测试共享按键、焦点和胶囊，所有选取只走 Q 和 E。
const Life40=preload("res://districts/glass_deep/40_bluecloth/40_life.gd")
const Paths40=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
var records:=[]
var points:={}
var switches:=0
var pairs:=0
var rooms:=0
var lit:=0

func _at_stop(id:String,event:String,first:=true) -> bool:
	var n:int=demo.prompt_stack.size()
	var hit:=false
	for j in n:
		if demo.prompt_stack[demo.selected].key==id:
			hit=true
			break
		_tap(KEY_Q)
	_check(hit,"未抵达 "+id)
	if not hit:return false
	var label:String=demo.current_prompt()
	var p:Vector3=demo.walker.position
	var before:int=demo.district.life.revision
	_tap(KEY_E)
	_advance(21)
	var valid:bool=demo.last_signal.get("id","")==event and demo.last_signal.changed==first and demo.district.life.revision==before+int(first)
	_check(valid,"操作未生效或重复结算 "+id+" 期待 "+event)
	_check(not demo.district.blocked(demo.walker.global_position),"操作时落在障碍内 "+id)
	if valid:
		records.append([id,label,p.x,p.y,p.z,event,first,demo.walker.distance])
		points[id]=true
	return valid

func _lantern(i:int,x:float) -> bool:
	var row:Array=Life40.STOPS[i]
	var name:="lamp/%02d"%(i+1)
	var p:float=row[0]-row[2]*1.34
	if not _go(p,row[1]):return false
	var ward=demo.district
	var item:Dictionary=ward.town.hearts[i]
	var form:Dictionary=ward.works.library["lamp%02d"%(i+1)]
	var wick:ShaderMaterial=ward.works.lamplight[i][0]
	_check(item.light.light_color==Color(form.traits.colour),"光色规格 "+name)
	_check(ward.works.lamplight[i].size()==1 and wick.get_shader_parameter("lit_silk"),"灯火独立材质 "+name)
	if not ward.life.state.lamps[i] and not _at_stop(name,"light"):return false
	for target:bool in [false,true]:
		if not _at_stop(name,"light"):return false
		switches+=1
		_check(ward.life.state.lamps[i]==target and ward.fire[i]==float(target),"灯火过渡 "+name)
		_check(is_equal_approx(wick.get_shader_parameter("shine"),float(target)),"绢面光 "+name)
		_check(item.light.visible==target and (not target or item.light.light_energy>0.),"局部光 "+name)
		_check(ward.lit_count<=6,"光源预算")
	lit+=1
	print("40 逐灯熄启 ",name," ",form.title," ",form.traits.colour," ",int(form.traits.kelvin)," K 实走 ",demo.walker.position)
	return _along(0,x)

func _fabric(i:int,x:float) -> bool:
	var name:="silk/%02d"%(i+1)
	var stop:Dictionary=demo.district.life.by_id[name]
	var side:=signf(stop.pos.x-x)
	var approach:float=stop.pos.x-side*1.934
	var z:float=stop.pos.z
	# 两顶中央吐水棚从瓮旁够到拉索，避开接雨瓮的实体。
	if i in [2,5]:
		z+=1.299
		approach=stop.pos.x-side*1.451
	if not _go(approach,z):return false
	var opened:bool=demo.district.life.state.cloth[i]
	for target:bool in [not opened,opened]:
		if not _at_stop(name,"fold"):return false
		_advance(15)
		_check(demo.district.life.state.cloth[i]==target,"帘棚开关 "+name)
		_check(absf(demo.district.cloth[i]-float(target))<.001,"帘棚动画 "+name)
		for mat:ShaderMaterial in demo.district.works.silks[i]:
			_check(absf(mat.get_shader_parameter("reveal")-float(target))<.001,"帘棚绑材质 "+name)
	pairs+=1
	return _along(0,x)

func _repeat(key:String,kind:String) -> bool:
	if not _at_stop(key,kind):return false
	var after:Dictionary=demo.district.snapshot()
	if not _at_stop(key,kind,false):return false
	_check(after.notes==demo.district.life.state.notes and after.craft==demo.district.life.state.craft,"重复查看改写 "+key)
	return true

func _room(i:int,x:float) -> bool:
	var r:Array=Paths40.ROOMS[i]
	var inside:float=r[0]+r[2]*2.238
	if not _go(inside,r[1]):return false
	_check(demo.heading_text()==r[4] and demo.district.rainwork.sheltered(demo.walker.position),"入户判据 "+r[4])
	var note:Array=Life40.TALES[i]
	if not _along(2,note[1]):return false
	if absf(inside-note[0])>1.913:
		if not _along(0,note[0]-r[2]*1.71):return false
	if not _repeat("story/%02d"%(i+1),"story"):return false
	if not _along(0,inside):return false
	var station:Dictionary=demo.district.life.by_id["craft/%02d"%(i+1)]
	if not _go(station.pos.x-r[2]*1.38,station.pos.z):return false
	if not _repeat(station.key,"craft"):return false
	_check(demo.district.town.chores[i].visible,"铺务实物 "+r[4])
	if not _along(0,inside) or not _go(x,r[1]):return false
	_check(demo.heading_text()!=r[4],"离开 "+r[4])
	rooms+=1
	print("40 入户并原门返回 ",r[4]," · ",Life40.ROLES[i][0]," · ",note[2])
	return true

func _street() -> bool:
	if not _go(-4.05,-5.) or not _at_stop("silk/01","furl"):return false
	_advance(13)
	if not _at_stop("silk/01","fold"):return false
	_advance(13)
	_check(demo.district.cloth[0]==1.,"重新展帘")
	pairs+=1
	if not _go(3.26,-5.63,true) or not _at_stop("silk/02","borrow"):return false
	_advance(13)
	_tap(KEY_U)
	_advance(35)
	_check(not demo.district.life.state.cloth[1] and demo.district.cloth[1]==0.,"伞收合")
	pairs+=1
	if not _along(0,0.):return false
	# 先看纵街，再由北横街到西巷，最后从南横街绕回东街。
	for lane:int in [1,0,2]:
		var x:float=(lane-1)*27.5
		if lane==0 and not _go(x,-59.):return false
		if lane==2 and not _go(x,7.):return false
		var order:Array=[[4,6],[0,1,2,3],[7,5]][lane]
		for i in order:
			if not _room(i,x):return false
		var panels:Array=[[6,4],[3,2],[5,7]][lane]
		for i in panels:
			if not _fabric(i,x):return false
		var lights:Array=[range(13,7,-1),range(8),range(14,20)][lane]
		for i in lights:
			if not _lantern(i,x):return false
		await host.process_frame
	if not _go(0.,-48.):return false
	for r:Array in [[8,-59.,-57.819],[9,-48.,-46.769],[10,-15.,-15.846],[11,-15.,-15.206]]:
		var x:float=Life40.TALES[r[0]][0]
		if not _go(x,r[1]) or not _along(2,r[2]):return false
		if not _repeat("story/%02d"%(r[0]+1),"story"):return false
		if not _go(0.,r[1]):return false
	if not _along(2,0.):return false
	_check(demo.walker.position.length()<.19,"归至入口")
	_check(rooms==8 and lit==20 and switches==40 and pairs==8 and points.size()==48,"三街覆盖数量 "+str(points.size()))
	var ward=demo.district
	_check(ward.life.state.notes.count(true)==12 and ward.life.state.craft.count(true)==8 and ward.life.state.lamps.count(true)==20,"全街收藏与二十亮灯")
	_tap(KEY_F5)
	_tap(KEY_F9)
	_check(ward.life.state.notes.count(true)==12 and ward.life.state.craft.count(true)==8 and ward.life.state.lamps.count(true)==20,"逐项状态读回")
	return true

func run(tree:SceneTree) -> bool:
	host=tree
	host.root.size=Vector2i(1440,900)
	await _setup()
	_keyboard(KEY_SHIFT,true)
	var complete:=await _street()
	_keyboard(KEY_SHIFT,false)
	_check(complete,"三街步行中止")
	if OS.get_cmdline_user_args().has("--record40") and complete:
		var path:=ProjectSettings.globalize_path("res://").path_join("../proof/40_street.csv").simplify_path()
		var f:=FileAccess.open(path,FileAccess.WRITE)
		_check(f!=null,"街坊记录写入")
		if f!=null:
			f.store_csv_line(PackedStringArray(["交互","玩家提示","入口相对X","入口相对Y","入口相对Z","结果","现场变化","累计实际米"]))
			for row:Array in records:
				var fields:=PackedStringArray()
				for v in row:fields.append(str(v))
				f.store_csv_line(fields)
			f.close()
	print("40 街坊巡回 逐灯 ",lit," 熄启 ",switches," 伞帘 ",pairs," 进出 ",rooms," 旧事 ",demo.district.life.state.notes.count(true)," 手作 ",demo.district.life.state.craft.count(true)," 交互位 ",points.size()," 按键事件 ",events," 路程 %.3f 米（不计入长路）"%demo.walker.distance)
	print("40 街坊缺陷 ",errors)
	demo.queue_free()
	await host.process_frame
	await host.process_frame
	return errors.is_empty()
