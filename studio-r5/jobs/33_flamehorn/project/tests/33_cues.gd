extends RefCounted
## 同一份独立场景中的实际材质、动作总线和音频流。这里只观测参数，不推断 GPU 像素和听感。
const Windows:=preload("33_windows.gd")
const Duel:=preload("res://districts/glass_deep/33_flamehorn/33_duel.gd")
var counts:=0
var routed:=0
var faults:=PackedStringArray()
var table:=[]

func require(value:bool,label:String,why:String) -> void:
	counts+=1
	if not value:faults.append(label+" "+why)

func play(bank,d,dt:float,label:String) -> void:
	if d.events.is_empty():return
	var first:int=bank.serial
	bank.update(dt,{"duel":d,"lit":false},d.events)
	for e in d.events:
		var key:String="warn%d"%e.move if e.id=="warn" else e.id
		var player:AudioStreamPlayer=bank.voices[first%bank.voices.size()]
		require(player.bus==&"33_动作" and player.stream==bank.clips.get(key) and player.playing,label,"事件 %s 第 %d 拍未送入动作总线"%[key,e.tick])
		first+=1;routed+=1
	require(bank.serial==first,label,"动作总线上有缺失或重复的声音")
	d.events.clear()

func marks(layer,d,k:int,label:String) -> void:
	var zones:Array=d.zones()
	for i in 3:
		var hint=layer.hints[i]
		require(hint.visible==(i<zones.size()),label,"第 %d 道预警显隐"%i)
		if i>=zones.size():continue
		var z:Array=zones[i];var mat:ShaderMaterial=hint.paint
		require(hint.mesh is ArrayMesh and hint.mesh.surface_get_array_index_len(0)>=6 and hint.material_override==mat and mat.render_priority==5,label,"预警网格或层级")
		require(hint.position.is_equal_approx(z[1]) and hint.basis.z.is_equal_approx(d.heading),label,"预警原点或朝向")
		require(mat.get_shader_parameter("design")==z[0] and mat.get_shader_parameter("radii").is_equal_approx(Vector2(z[2],z[3])) and is_equal_approx(mat.get_shader_parameter("angle"),z[4]) and is_equal_approx(mat.get_shader_parameter("span"),z[5]),label,"预警宽度、半径或角度与判定不符")
		require(mat.get_shader_parameter("active")==0. and mat.get_shader_parameter("fade")>0.,label,"起手已亮危险色或隐藏")
	require(zones.size()==(3 if k in [3,5] else 1),label,"预警区域数")

func run(app,suite) -> bool:
	var bank=app.mixer
	var layer=app.district.performance_layer
	for row in suite.log_rows:
		var k:int=row[1];var hz:=int(row[0]) if row[0]!="抖动" else 0
		var label:="帧间隔 %s ｜ %s"%[row[0],Duel.MOVES[k][0]]
		var d=suite.fixture(k)
		d.space=app.district
		var previous:=routed
		layer.warning(d)
		marks(layer,d,k,label)
		play(bank,d,0.,label)
		var frame:=0;var danger:=-1;var hurt:=-1;var received:=-1;var first_seen:=-1
		var mismatch:=-1;var bad_signal:=-1
		while frame<700 and d.mode!="recover":
			var dt:float=1./hz if hz else Windows.VARIATION[frame%Windows.VARIATION.size()]
			frame+=1;d.advance(dt,{})
			layer.warning(d)
			for e in d.events:
				if e.id=="danger":danger=e.tick
				if e.id=="hurt":hurt=e.tick;received=d.clock;first_seen=frame
			play(bank,d,dt,label)
			if d.mode!="hit":continue
			for i in 3:
				var hint=layer.hints[i]
				if not hint.visible:continue
				var mat:ShaderMaterial=hint.paint
				var bright:bool=mat.get_shader_parameter("active")>.5 and mat.get_shader_parameter("fade")>.01
				var active:bool=k!=5 or (d.timer>=i*30 and d.timer<i*30+14)
				if active!=bright and bad_signal<0:bad_signal=d.timer
				if k==1 and mismatch<0:
					# 推炭前方的区域仍应保留预警，危险色随判定前沿推进。
					var front:Variant=mat.get_shader_parameter("front")
					var span:float=mat.get_shader_parameter("span")
					var reached:float=span if front==null else float(front)
					var expected:=minf(span,span*(d.timer+4.)/38.+1.)
					if not is_equal_approx(reached,expected):mismatch=d.timer
		require(mismatch<0,label,"推炭危险色前沿与受击范围不符，危险偏移第 %d 拍"%mismatch)
		require(bad_signal<0,label,"预警强度与生效区间不符，危险偏移第 %d 拍"%bad_signal)
		require(d.mode=="recover" and not layer.hints[0].visible and not layer.hints[1].visible and not layer.hints[2].visible,label,"收招后仍有预警残留")
		require(danger==row[2] and hurt==row[3] and first_seen==row[4] and received==row[5] and 100-d.hp==row[6],label,"接入真实地形与音频后时序改变")
		require(routed-previous==3,label,"一次起手、危险和受击应恰好三声")
		table.append([row[0],Duel.MOVES[k][0],danger,hurt,first_seen,received,100-d.hp,routed-previous])
	require(table.size()==72 and routed==216,"六招","实测条件或声音事件数不全")
	for why in faults.slice(0,12):print("33_提示不符 ",why)
	print("33_声画联核 组合=",table.size()," 动作音事件=",routed," 检查=",counts," 失败=",faults.size())
	if "--33-trace" in OS.get_cmdline_user_args():
		for row in table:print("33_明细 ",JSON.stringify(row))
	return faults.is_empty()
