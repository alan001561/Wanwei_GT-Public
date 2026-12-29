extends Control

## 只绘制演示层可读的当前地点、操作和拾取反馈。文字边缘用实色描边。
var guest
var font42:=SystemFont.new()
var help:=false
var large:=false
var notice:=""
var duration:=0.
var born:=0.
var ink:=Color("09222d")
var rice:=Color("fff6da")
var teal:=Color("a0f5eb")
var honey:=Color("ffd080")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font42.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","sans-serif"])

func note(text:String,life:=2.68) -> void:
	notice=text
	duration=life
	born=0.
	queue_redraw()

func _process(delta:float) -> void:
	born+=delta
	if duration>0.:
		duration=maxf(0.,duration-delta)
		queue_redraw()

func _label(x:float,y:float,text:String,pt:int,color:Color,center:=false) -> void:
	if large: pt=roundi(pt*1.17)
	var a:=Vector2(x,y)
	if center: a.x-=font42.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5
	draw_string_outline(font42,a,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,6,ink)
	draw_string(font42,a,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func _route(w:float,p:Vector3) -> void:
	if guest.chart.plan.is_empty(): return
	var plan:Dictionary=guest.chart.plan
	var delta:Vector3=plan.at-p
	var direction:=Vector2(delta.x,delta.z).rotated(guest.yaw).normalized()
	var center:=Vector2(w*.5-112.,61.)
	var arc:=PackedVector2Array()
	for v:Vector2 in [Vector2(-10,8),Vector2(0,-11),Vector2(10,8)]:
		arc.append(center+v.rotated(direction.angle()+PI*.5))
	draw_arc(center,19.,0.,TAU,32,ink,6.,true)
	draw_arc(center,19.,0.,TAU,32,honey,2.,true)
	draw_polyline(arc,ink,8.,true)
	draw_polyline(arc,honey,4.,true)
	_label(center.x+34.,center.y+8.,plan.name+"　%.0f 米"%plan.left,20,rice)

func _bowl(at:Vector2) -> void:
	# 端粥状态用手绘青釉碗印。已接入外部角色时实体粥碗另挂拿取点。
	for pair in [[ink,8.],[teal,3.]]:
		draw_arc(at,17.,.14,PI-.14,21,pair[0],pair[1],true)
		draw_line(at-Vector2(18,0),at+Vector2(18,0),pair[0],pair[1],true)
		draw_line(at+Vector2(-8,18),at+Vector2(8,18),pair[0],pair[1],true)
	for j in 3:
		var steam:=PackedVector2Array()
		for i in 9: steam.append(at+Vector2(8.*(j-1)+sin(i*.59+born*2.+j)*2.2,-5.-i*1.89))
		draw_polyline(steam,ink,5.,true)
		draw_polyline(steam,rice,2.1,true)

func _draw() -> void:
	if guest==null or guest.chart==null or guest.chart.visible: return
	var d=guest.district
	var p:Vector3=guest.body.position
	var here:Dictionary=d.nearest(p)
	var w:=size.x
	var h:=size.y
	var region:="南券口"
	var dist:=INF
	for item in d.layout.anchors:
		if item.kind not in ["room","pool","gate","window","lookout","spawn"]: continue
		var e:=p.distance_to(item.position)
		if e<dist:
			region=item.name
			dist=e
	if dist>56.: region="退潮古栈" if guest.chart.road_title.is_empty() else guest.chart.road_title
	var height:float=d.palette.current
	var sign:="涨" if cos(height*TAU/d.L.TIDE_SECONDS)>0. else "退"
	_label(40,58,"墨潮珊庭",30,rice)
	_label(41,96,region+"　·　"+sign+"潮"+("　细雨" if d.rain>.5 else ""),21,teal)
	_route(w,p)
	var dish:="共食留香" if d.served else ("潮池鲜粥  × 1" if d.cooked else "栉扇  %d　鲜藻  %d"%[int(d.taken_shell),int(d.taken_leaf)])
	var edge:=w-(299. if large else 255.)
	if d.cooked and not d.served: _bowl(Vector2(edge-39.,48.))
	_label(edge,58,dish,22,honey)
	var guide:="左岸拾贝"
	if d.served: guide="沿灯再访北庭"
	elif d.cooked: guide="南券口共食案"
	elif not d.taken_leaf and d.taken_shell: guide="右岸采藻"
	elif d.taken_leaf and d.taken_shell: guide="粥铺熬粥"
	_label(edge,94,guide,20,teal)
	if not here.is_empty():
		var prompt:String=here.name
		if here.kind=="harvest": prompt="采集　"+prompt
		if here.kind=="stove": prompt="熬粥　"+prompt
		if here.kind=="craft" and d.visits.has(here.key): prompt="回看手艺"
		if here.kind=="terminal": prompt=here.name+"　标出归庭路"
		if here.kind=="story": prompt="细看　"+prompt
		if here.kind=="return":
			prompt="上桌共食" if d.cooked and not d.served else "回潮共食案　　回车存退"
		_label(w*.5,h-147.,("轻触右侧　" if guest.touch_ui else "E / A　")+prompt,25,honey,true)
	if duration>0.:
		var t:=clampf(born/.26,0.,1.)
		var lift:=9.*(1.-t)*cos(t*4.15)
		var limit:=maxi(12,floori((w-260.)/(27. if large else 23.)))
		if notice.length()>limit:
			_label(w*.5,h-104.+lift,notice.left(limit),22,rice,true)
			_label(w*.5,h-70.+lift,notice.substr(limit),22,rice,true)
		else: _label(w*.5,h-85.+lift,notice,22,rice,true)
	if guest.touch_ui:
		_label(39,h-30.,"行旅操作" if not help else "收起",22,rice)
		_label(w-199.,h-30.,"读档",22,rice)
		_label(w-92.,h-30.,"保存",22,rice)
		if p.distance_to(d.L.R)<2.85: _label(w-319.,h-30.,"存退",22,honey)
	else:
		_label(39,h-30.,"H　行旅操作　　Tab　潮图" if not help else "H　收起",18,rice)
	if help:
		var lines:=["WASD / 左摇杆　行走","Shift / 左肩　疾行","右键拖动 / 右摇杆　看向","E / 手柄 A　取用与交谈","F5 / X　保存　 F9 / Y　读档","共食案旁回车 / 开始键　存退","L / 十字左　精简　N / 下　明暗","R / 十字上　降雨　M / 右　静音","F / 按右摇杆　字号","Tab / 右肩　潮图　B 返回","图内十字上下缩放　左右换点","图内 A 标记　X 归位　Y 全庭","触屏左移右看　点地名开图"]
		for i in lines.size(): _label(40.,160.+i*(39. if large else 35.),lines[i],21,rice)
