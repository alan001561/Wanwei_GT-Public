extends Node3D

## 北庭独立子区。仅收岛内米，不接管宿主的摄像机、输入、存储或环境。
const L=preload("42_layout.gd")
const Ground=preload("42_ground.gd")
const Palette=preload("42_palette.gd")
const Stream=preload("42_stream.gd")
const Pools=preload("42_pools.gd")
const Architecture=preload("42_architecture.gd")
const Motion=preload("42_motion.gd")
const VERSION:=1
const MAX_TIDE:=L.TIDE_SECONDS*100.0
const USE_KINDS:=["harvest","window","story","return","stove","bell","terminal","lookout","craft"]

signal changed
signal feedback(code:String,text:String)
var layout:L
var ground:Ground
var palette:Palette
var decor:Stream
var pools:Pools
var building:Architecture
var motion:Motion
var focus:=L.S
var dark:=.0
var rain:=.0
var lite:=false
var seconds:=0.0
var last_restore_error:=""
var active:=false
var taken_shell:=false
var taken_leaf:=false
var cooked:=false
var served:=false
var visits:Array=[]
var _open:Dictionary={}
var _warm_lights:Array[OmniLight3D]=[]
var _last_lit:=Vector3.INF

func _ready() -> void:
	layout=L.new()
	ground=Ground.new(layout)
	ground.mount(self)
	palette=Palette.new()
	palette.optics(to_global(L.S),lite,dark,rain)
	decor=Stream.new(self,palette)
	building=Architecture.new(self,ground,palette,decor)
	pools=Pools.new(self,ground,palette,decor)
	motion=Motion.new(self)
	for gate in _open: ground.set_gate(gate,_open[gate])
	for i in 4:
		var lamp:=OmniLight3D.new()
		lamp.name="42_随行灯池_%d"%i
		lamp.light_color=Color("ffba78")
		lamp.omni_range=5.3
		lamp.shadow_enabled=false
		lamp.visible=false
		add_child(lamp)
		_warm_lights.append(lamp)
	active=true
	set_notify_transform(true)
	_refresh()
	palette.tick(seconds)
	motion.advance(0.)

func _notification(what:int) -> void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and active and is_inside_tree():
		palette.optics(to_global(L.S),lite,dark,rain)

func _process(delta:float) -> void:
	if not active: return
	seconds=fposmod(seconds+delta,MAX_TIDE)
	palette.tick(seconds)
	motion.advance(delta)

func _flags() -> Dictionary:
	var out:={"shell":not taken_shell,"leaf":not taken_leaf,"cooked":cooked,"served":served,
		"shell_chip":taken_shell,"leaf_stub":taken_leaf}
	for id in ["inlay","hang","share","join","chime"]: out[id]=visits.has(id)
	return out

func _lamps(force:bool) -> void:
	if not force and focus.distance_squared_to(_last_lit)<4.: return
	_last_lit=focus
	var lights:=decor.lit_near(focus,2 if lite else 4)
	for i in _warm_lights.size():
		var lamp:=_warm_lights[i]
		lamp.visible=i<lights.size()
		if lamp.visible:
			lamp.position=lights[i][1]
			lamp.light_energy=(.87+dark*.86)*(1.-smoothstep(121.,707.,lights[i][0]))

func _refresh() -> void:
	if not active: return
	var flags:=_flags()
	decor.refresh(focus,lite,flags,true)
	building.state_changed(flags,lite)
	motion.apply()
	pools.upper.visible=not lite
	_lamps(true)
	changed.emit()

func set_focus(p:Vector3) -> void:
	if not p.is_finite(): return
	focus=p
	if active:
		decor.refresh(p,lite,_flags())
		_lamps(false)

func set_night(amount:float) -> void:
	if not is_finite(amount): return
	dark=clampf(amount,0.,1.)
	if active:
		palette.optics(to_global(L.S),lite,dark,rain)
		motion.apply()
		_lamps(true)

func set_rain(amount:float) -> void:
	if not is_finite(amount): return
	rain=clampf(amount,0.,1.)
	if active:
		palette.optics(to_global(L.S),lite,dark,rain)
		motion.apply()

func set_low_detail(enabled:bool) -> void:
	if enabled==lite: return
	lite=enabled
	if active:
		palette.optics(to_global(L.S),lite,dark,rain)
		_refresh()

func floor_height(p:Vector3) -> float:
	return ground.floor_at(p) if active else -INF

func blocked(p:Vector3) -> bool:
	return not active or ground.blocked(p)

func anchors() -> Array:
	return layout.anchors.duplicate(true) if active else []

func set_gate_open(id:String,enabled:bool) -> void:
	if not L.GATES.has(id): return
	_open[id]=enabled
	if active: ground.set_gate(id,enabled)

func snapshot() -> Dictionary:
	# 通口由宿主显式掌控，持久化数据不授予开口权限。
	return {"owner":L.ID,"version":VERSION,"seconds":seconds,
		"shell":taken_shell,"leaf":taken_leaf,"cooked":cooked,"served":served,
		"visits":visits.duplicate()}

func _validate(s:Dictionary) -> String:
	for key in ["owner","version","seconds","shell","leaf","cooked","served","visits"]:
		if not s.has(key): return "缺少字段 "+key
	if typeof(s.owner)!=TYPE_STRING or s.owner!=L.ID: return "区域字段 owner 不符"
	if typeof(s.version) not in [TYPE_INT,TYPE_FLOAT] or s.version!=VERSION: return "版本字段 version 不符"
	if typeof(s.seconds) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(s.seconds) or s.seconds<0. or s.seconds>=MAX_TIDE: return "潮时字段 seconds 越界"
	for key in ["shell","leaf","cooked","served"]:
		if typeof(s[key])!=TYPE_BOOL: return "字段 "+key+" 需要布尔值"
	if s.cooked and not (s.shell and s.leaf): return "cooked 与采集记录不一致"
	if s.served and not s.cooked: return "served 缺少烹煮记录"
	if typeof(s.visits)!=TYPE_ARRAY or s.visits.size()>32: return "visits 格式错误"
	var seen:={}
	for item in s.visits:
		if typeof(item)!=TYPE_STRING or not layout.places.has(item) or seen.has(item): return "visits 条目无效"
		if layout.places[item].kind not in ["story","window","lookout","bell","terminal","craft"]: return "visits 种类无效"
		seen[item]=true
	return ""

func restore(state:Dictionary) -> void:
	if not active:
		last_restore_error="请在模块就绪后恢复"
		return
	last_restore_error=_validate(state)
	if not last_restore_error.is_empty(): return
	seconds=float(state.seconds)
	taken_shell=state.shell
	taken_leaf=state.leaf
	cooked=state.cooked
	served=state.served
	visits=state.visits.duplicate()
	palette.tick(seconds)
	_refresh()
	motion.clear()
	motion.advance(0.)

func nearest(p:Vector3) -> Dictionary:
	if not active or not p.is_finite(): return {}
	var best:=INF
	var result:={}
	for item:Dictionary in layout.places.values():
		if item.kind not in USE_KINDS: continue
		if item.kind=="terminal" and _open.get(item.key.trim_prefix("end_"),false): continue
		if (item.key=="shell" and taken_shell) or (item.key=="leaf" and taken_leaf): continue
		var d:=p.distance_to(item.position)
		if d>item.radius: continue
		# 完成的手艺适当让出同一张案面，退半步仍可再次查看成品。
		if item.kind=="craft" and visits.has(item.key): d+=.42
		if d<best:
			result=item
			best=d
	return result.duplicate()

func interact(p:Vector3) -> String:
	var item:=nearest(p)
	if item.is_empty(): return ""
	var code:String=item.key
	var text:String=item.text
	var previous:=visits.has(code)
	match code:
		"shell": taken_shell=true
		"leaf": taken_leaf=true
		"cook":
			if cooked:
				code="already"
				text="这一锅已经盛好。"
			elif not (taken_shell and taken_leaf):
				code="need"
				text="锅里温着白米。还缺"+("裙叶海莴苣。" if taken_shell else ("绯纹栉扇。" if taken_leaf else "一枚栉扇和一把鲜藻。"))
			else:
				cooked=true
				text="潮池鲜粥出锅了。『慢些端，别洒了这一汪月亮。』"
		"return":
			if cooked and not served:
				served=true
				code="served"
				text="鲜粥分作两碗。『来，一起趁热吧。』"
			else: text="可在这里存下潮时，结束本地旅程。"
		_:
			if item.kind=="bell":
				text="低处回了三声。卧月窗上方，潮水正%s。" % ("漫过贝脊" if cos(seconds*TAU/L.TIDE_SECONDS)>0. else "退向海眼")
			if not visits.has(code):
				visits.append(code)
			elif item.kind=="craft":
				text={"inlay":"灯笠上的八枚贝钿仍然在发光。","hang":"那束藻还在慢慢沥水。","share":"篓里已经有两人份的米了。","join":"鱼尾相接，铜扣还很牢靠。"}[code]
	_refresh()
	if not previous or code=="chime": motion.cue(code,item.position)
	feedback.emit(code,text)
	return code
