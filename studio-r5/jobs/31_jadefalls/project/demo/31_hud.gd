extends Control
## 控制提示锚在屏幕边缘，中央给水幕、平台和手部动作留出视野。

const INK:=Color("0b262bee")
const MUTED:=Color("acd2c9")
const MILK:=Color("fff4d6")
const JADE:=Color("93e7ce")
const AMBER:=Color("ffc26a")
var face:=SystemFont.new()
var title_face:=SystemFont.new()
var demo
var hint:=""
var invitation:=""
var words:=""
var clock_time:=0.
var age:=0.
var region:=""
var memory:=""
var direction:=Vector2.ZERO
var distance:=0.
var action_progress:=0.
var show_guide:=true
var help:=false
var stopped:=false
var first_visit:=true
var _callout:=StyleBoxFlat.new()

func setup(scene) -> void:
	demo=scene
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","SimHei"])
	title_face.font_names=PackedStringArray(["STZhongsong","SimSun","Noto Serif CJK SC","Microsoft YaHei"])
	title_face.font_weight=650
	_callout.bg_color=INK
	_callout.set_corner_radius_all(12)
	_callout.anti_aliasing=true

func speak(text: String) -> void:
	words=text
	clock_time=clampf(2.4+text.length()*.081,3.,7.3)
	age=0.
	queue_redraw()

func _text(pos: Vector2,text: String,pt: int,color: Color,center:=false,display:=false) -> void:
	var f:=title_face if display else face
	if center:
		pos.x-=f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5
	draw_string(f,pos+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(0.,.058,.075,.74*color.a))
	draw_string(f,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func _panel(x: float,y: float,w: float,h: float) -> void:
	draw_style_box(_callout,Rect2(x,y,w,h))

func _emblem(p: Vector2) -> void:
	draw_arc(p,23.,-PI*.85,PI*.82,37,JADE,1.4,true)
	for i in 3:
		var line:=PackedVector2Array()
		for k in 19:
			var u:=k/18.
			line.append(p+Vector2((u-.5)*(29.-i*4.),-6.+i*6.1+sin(u*TAU+i*.48)*2.1))
		draw_polyline(line,AMBER if i==0 else JADE,1.86,true)
	draw_circle(p+Vector2(18,-15),3.45,AMBER)

func update_view(dt: float, row: Dictionary, target: Dictionary) -> void:
	var travel=demo.walker.travel
	var zone=demo.district
	var p: Vector3=demo.walker.position
	stopped=travel.frozen or demo.suspended
	if not demo.suspended:
		clock_time=maxf(0.,clock_time-dt)
		age+=dt
	region=target.get("near","桥头")
	invitation=target.get("title","")
	memory="歇脚 %d / 8     旧物 %d / 12    "%[zone.book.count("rests"),zone.book.count("stories")]
	if zone.book.values.served:
		memory+="已留一碗"
	elif zone.book.values.curd:
		memory+="豆花两碗"
	elif zone.book.values.water:
		memory+="已送清泉"
	else:
		memory+="初到桥头"
	var pad: bool=demo.controls.device=="pad"
	var touch: bool=demo.controls.device=="touch"
	var use: String="A" if pad else ("握" if touch else "E")
	var cancel_key: String="B" if pad else ("退" if touch else "X")
	hint=""
	if travel.busy():
		hint=travel.hint().replace("E ",use+"  ").replace("X ",cancel_key+"  ")
		action_progress=travel.ratio
	elif not row.is_empty():
		hint=use+"   "+zone.description(row)
	if not target.is_empty():
		var delta: Vector3=target.p-p
		distance=delta.length()
		var local:=Basis(Vector3.UP,-demo.camera.yaw)*delta
		direction=Vector2(local.x,local.z).normalized()
	queue_redraw()

func _touch_buttons(at_end: bool) -> void:
	var buttons: Dictionary=demo.controls.touch_buttons(size)
	var keys: Dictionary={"cancel":"退","interact":"握","jump":"跃","back":"停"}
	if at_end:
		keys={"interact":"再走","back":"离开"}
	elif help:
		keys={"back":"收起"}
	for key in keys:
		var p: Vector2=buttons[key]
		draw_circle(p,51.,INK)
		draw_arc(p,50,0,TAU,44,AMBER if key=="cancel" else JADE,1.6,true)
		_text(p+Vector2(0,9),keys[key],23 if keys[key].length()>1 else 27,MILK,true)

func _draw() -> void:
	if demo==null or not is_instance_valid(demo.walker):
		return
	var c:=size.x*.5
	var h:=size.y
	var touch: bool=demo.controls.device=="touch"
	var pad: bool=demo.controls.device=="pad"
	var busy: bool=demo.walker.travel.busy()
	if demo.ended:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.019,.094,.107,.58))
		_panel(c-330,h*.5-139,660,278)
		_emblem(Vector2(c,h*.5-87))
		_text(Vector2(c,h*.5-21),"泉声留在桥头",34,MILK,true,true)
		_text(Vector2(c,h*.5+27),memory,19,JADE,true)
		var end_line:="已保存    E  再走一程       Esc  离开"
		if pad:
			end_line="已保存    A  再走一程       Start  离开"
		if touch:
			end_line="已保存    轻触右下角再走一程"
			_touch_buttons(true)
		_text(Vector2(c,h*.5+86),end_line,19,AMBER,true)
		return
	_panel(34,32,279,80)
	_emblem(Vector2(74,72))
	_text(Vector2(115,67),"玉乳飞瀑",27,MILK,false,true)
	_text(Vector2(116,95),"千灶地海   ·   "+region,16,MUTED)
	if not touch:
		var x:=size.x-396.
		_panel(x,37,360,45)
		_text(Vector2(x+180,67),memory,16,MILK,true)
	if show_guide and not invitation.is_empty() and not busy and not help:
		_panel(35,125,332,61)
		var p:=Vector2(71,156)
		if direction.length_squared()>.5:
			var normal:=direction.orthogonal()
			draw_colored_polygon(PackedVector2Array([p+direction*14,p-direction*11+normal*8.5,p-direction*5.,p-direction*11-normal*8.5]),AMBER)
		else:
			draw_circle(p,6.,JADE)
		_text(Vector2(100,162),invitation+"   %.0f 米"%distance,18,MILK)
	if clock_time>0. and not help and not demo.suspended:
		var pt:=20
		var width:=minf(size.x-240.,maxf(341.,face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x+60.))
		while pt>14 and face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x+40.>width:
			pt-=1
		var y:=h-212.+13.*exp(-age*16.)*cos(age*15.)
		_panel(c-width*.5,y,width,56)
		draw_line(Vector2(c-width*.5+3,y+15),Vector2(c-width*.5+3,y+41),AMBER,3.)
		_text(Vector2(c,y+35),words,pt,MILK,true)
	if not hint.is_empty() and not help:
		var width:=maxf(246.,face.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+63.)
		var y:=h-134.
		_panel(c-width*.5,y,width,62)
		_text(Vector2(c,y+37),hint,22,AMBER if stopped else MILK,true)
		if busy:
			var base:=Vector2(c-width/2.+22,y+53)
			draw_line(base,base+Vector2(width-44,0),Color("38615e"),2.4)
			draw_line(base,base+Vector2((width-44)*action_progress,0),AMBER if stopped else JADE,2.4)
	if touch:
		_touch_buttons(false)
		if not help:
			var base: Vector2=demo.controls.touch_base if demo.controls.move_touch>=0 else Vector2(161,h-149)
			draw_circle(base,87.,Color(.08,.187,.218,.38))
			draw_circle(base+demo.controls.touch_axis*66.,25.,Color(.84,.949,.86,.67))
	else:
		var guide:="WASD  行走     Shift  快步     右键拖动  看向四周     E  动手     X  急停或退回     Tab  操作"
		if pad:
			guide="左摇杆  行走     右摇杆  环视     A  动手     B  急停或退回     ↑  操作"
		_text(Vector2(c,h-28),guide,17,MILK,true)
	if demo.suspended:
		_panel(c-227,h*.5-48,454,96)
		_text(Vector2(c,h*.5+8),"已停稳，回到窗口后继续",22,MILK,true)
	elif help:
		_panel(c-352,h*.5-213,704,426)
		_text(Vector2(c,h*.5-147),"行旅手记",31,MILK,true,true)
		var lines:=["WASD / 左摇杆    走动      空格 / 手柄 X    跳跃",
			"右键拖动 / 右摇杆    环视      R    看向引导点",
			"E / A    动手、继续      X / B    急停、再次按下退回",
			"H    隐藏路引      N    昼夜      L    低配      M    静音",
			"F5    保存已做完的事      F9    从桥头读回",
			"靠近归碗处，保存后可结束旅程。也可沿缓坡自由走动。"]
		if touch:
			lines=["左侧拖动走路，推远一些快步走。右侧拖动环视。",
				"轻触「握」动手或松闸，轻触「跃」跳起。",
				"滑索上按「退」急停，松手再按一次沿索退回。",
				"吊篮和攀索途中按「退」返回出发处。",
				"歇脚台会记住归处，落水后可以从那里重新出发。",
				"到桥头的归碗处轻触「握」保存旅程。"]
		for i in lines.size():
			_text(Vector2(c,h*.5-91+i*39.),lines[i],18,JADE if i==2 else MILK,true)
		var close_line:="轻触右上角收起手记" if touch else ("方向键 ↑ 或 Start   收起手记" if pad else "Tab 或 Esc   收起手记")
		_text(Vector2(c,h*.5+165),close_line,17,AMBER,true)
