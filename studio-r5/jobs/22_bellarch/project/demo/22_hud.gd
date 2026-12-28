extends Control
## 黑漆细边、铜线、朱签。字体来自本机字体回退，不随件复制。
const FONT := Color("f5e7c7")
const GOLD := Color("f0bd6d")
const PALE := Color("a6cbc1")
const WALL := Color("0b2325e8")
const INK := Color("142427")
const RED := Color("bd5131")
const RULE := Color("c894527a")
var face := SystemFont.new()
var caption := SystemFont.new()
var toast := ""
var remaining := .0
var age := 0.0
var demo: Node
var menu := false
var touch := false
var controls := {}
var joystick := Vector2.ZERO
var origin := Vector2.ZERO
var hotkey := ""
var gamepad := false
var safe := 28.0
var status := "随行"
var show_ui := true
var toasts := []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Source Han Sans CN","SimHei"])
	caption.font_names = PackedStringArray(["STZhongsong","SimSun","Noto Serif CJK SC","Source Han Serif SC","Microsoft YaHei"])
	caption.font_weight = 660
	touch = DisplayServer.is_touchscreen_available()

func say(text: String, seconds := 3.4) -> void:
	toast = text
	remaining = seconds
	age = 0

func _process(delta: float) -> void:
	if remaining>0:
		remaining -= delta
	age += delta
	if DisplayServer.get_name()!="headless":
		queue_redraw()

func _line(a: Vector2, b: Vector2, color: Color, width := 1.0) -> void:
	draw_line(a,b,color,width,true)

func _text(at: Vector2, text: String, pixels: int, color := FONT, centered := false, wide := -1.0, title := false) -> void:
	var f: Font = caption if title else face
	var loc := at
	if centered:
		loc.x -= f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x*.5
	draw_string(f,loc+Vector2(0,1.4),text,HORIZONTAL_ALIGNMENT_LEFT,wide,pixels,Color(0,0,0,.33*color.a))
	draw_string(f,loc,text,HORIZONTAL_ALIGNMENT_LEFT,wide,pixels,color)

func _diamond(p: Vector2, r: float, color: Color, filled := true) -> void:
	var poly := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r])
	if filled:
		draw_colored_polygon(poly,color)
	else:
		poly.append(poly[0])
		draw_polyline(poly,color,1.5,true)

func _panel(corner: Vector2, w: float, h: float, accent := GOLD, alpha := 1.0) -> void:
	var xy := corner
	var color := WALL
	color.a *= alpha
	var line := accent
	line.a *= .48*alpha
	var poly := PackedVector2Array([xy+Vector2(9,0),xy+Vector2(w-9,0),xy+Vector2(w,9),xy+Vector2(w,h-9),
		xy+Vector2(w-9,h),xy+Vector2(9,h),xy+Vector2(0,h-9),xy+Vector2(0,9)])
	draw_colored_polygon(poly,color)
	poly.push_back(poly[0])
	draw_polyline(poly,line,1.0,true)
	_line(xy+Vector2(13,4),xy+Vector2(minf(w*.27,74.0),4),line,1.25)
	_line(xy+Vector2(w-13,h-4),xy+Vector2(w-minf(w*.27,74.0),h-4),line,1.25)

func _bell(at: Vector2, scale_factor: float, tint: Color) -> void:
	draw_arc(at+Vector2(0,-13)*scale_factor,3.7*scale_factor,0,TAU,20,tint,1.6,true)
	var curve := PackedVector2Array()
	for i in range(-9,10):
		var u := i/9.0
		curve.append(at+Vector2(u*(9.0+4*pow(absf(u),6)), -10+.6*u*u+17*pow(u,4))*scale_factor)
	draw_polyline(curve,tint,2,true)
	_line(at+Vector2(-13,8.4)*scale_factor,at+Vector2(13,8.4)*scale_factor,tint,2.0)
	_line(at+Vector2(-9,4)*scale_factor,at+Vector2(9,4)*scale_factor,tint,1.0)
	_diamond(at+Vector2(0,12.8)*scale_factor,2.94*scale_factor,tint)
	_diamond(at-Vector2(0,2)*scale_factor,3.43*scale_factor,tint,false)

func _marker() -> void:
	var guide = demo.guide
	if not guide.visible or guide.distance<1.25 or demo.held or demo.watching:
		return
	var point: Vector3 = guide.target+Vector3.UP*1.1
	var cam: Camera3D = demo.cam
	var dir := point-cam.global_position
	var local_right := cam.global_basis.x.dot(dir)
	var forward := -cam.global_basis.z.dot(dir)
	var at := size*.5
	var arrow := 0
	if forward<.12:
		arrow = 1 if local_right>=0 else -1
		at = Vector2(size.x-48 if arrow>0 else 48.0,size.y*.54)
	else:
		at = cam.unproject_position(point)
		if at.x<42 or at.x>size.x-42:
			arrow = 1 if at.x>size.x*.5 else -1
		at = at.clamp(Vector2(54,176),Vector2(size.x-54,size.y-187))
	at.y += 3.5*sin(demo.world.now*2.15)
	if at.x<420 and at.y<186: at.y=188
	draw_circle(at,16,Color("0d2324b0"))
	if arrow:
		_line(at+Vector2(-4*arrow,-8),at+Vector2(6*arrow,0),GOLD,2)
		_line(at+Vector2(-4*arrow,8),at+Vector2(6*arrow,0),GOLD,2)
	else:
		_diamond(at,11,GOLD,false)
		_diamond(at,4,FONT)
	_line(at+Vector2(0,16),at+Vector2(0,24),GOLD)
	var delta: float = point.y-demo.world.focus.y-1.1
	var sign_mark := "↑ " if delta>2.0 else ("↓ " if delta< -2.0 else "")
	_text(at+Vector2(0,44),sign_mark+str(ceili(guide.distance))+" 米",16,FONT,true)

func _left() -> void:
	var guide = demo.guide
	var panel_w := 370.0
	if not guide.visible:
		_panel(Vector2(safe,safe),266,56,PALE)
		_bell(Vector2(safe+32,safe+28),.83,PALE)
		_text(Vector2(safe+56,safe+35),"铜铃栈城  ·  "+guide.place,18,FONT)
		return
	_panel(Vector2(safe,safe),panel_w,131)
	draw_circle(Vector2(safe+41,safe+44),24,Color("4f3927"))
	draw_arc(Vector2(safe+41,safe+44),24,0,TAU,40,GOLD,1.0,true)
	_bell(Vector2(safe+41,safe+44),1.12,GOLD)
	_text(Vector2(safe+82,safe+28),"千灶地海  /  铜铃栈城",15,PALE)
	_text(Vector2(safe+82,safe+61),guide.title,24,FONT,false,274,true)
	_line(Vector2(safe+20,safe+79),Vector2(safe+panel_w-20,safe+79),RULE)
	for j in 5:
		_diamond(Vector2(safe+26+j*17,safe+79),4.0,GOLD if j<=guide.stage else Color("507675"),j<=guide.stage)
	_text(Vector2(safe+20,safe+110),guide.hint,17,FONT,false,333)

func _right() -> void:
	var guide = demo.guide
	var world = demo.world
	var bar := 262.0
	var x := size.x-bar-safe
	var panel := Vector2(x,safe)
	_panel(panel,bar,69,PALE)
	var rose := panel+Vector2(36,34)
	draw_arc(rose,21,0,TAU,40,RULE,1.3,true)
	var north := Vector2(-cos(demo.yaw),sin(demo.yaw))
	var tangent := Vector2(-north.y,north.x)
	draw_colored_polygon(PackedVector2Array([rose+north*17,rose+tangent*4,rose-tangent*4]),GOLD)
	draw_colored_polygon(PackedVector2Array([rose-north*13,rose+tangent*4,rose-tangent*4]),PALE)
	_text(panel+Vector2(74,27),guide.place+"  ·  "+guide.heading(demo.yaw),17,FONT)
	var extras := "暮潮" if world.night>.55 else "晨潮"
	if world.low: extras += "  ·  轻装"
	if world.audio.muted: extras += "  ·  静音"
	_text(panel+Vector2(74,51),extras+"    "+str(world.marks.size())+"/12",15,PALE)
	if guide.readout!="":
		var p := panel+Vector2(0,79)
		_panel(p,bar,192)
		_text(p+Vector2(17,29),guide.readout,16,GOLD,false,232)
		for j in 4:
			var k := 3-j
			var y: float = p.y+59+j*29
			var col := GOLD if world.lift.target==k*2 else PALE
			var here: bool = world.lift.station()==k
			if here:
				_diamond(Vector2(x+20,y-5),5.8,FONT)
			_text(Vector2(x+35,y),str(1+k)+"    "+world.R.TITLES[k],17,col)
		var measure := clampf((world.lift.center_y+12)/36.0,0,1)
		_line(p+Vector2(233,53),p+Vector2(233,140),RULE,2)
		_diamond(p+Vector2(233,140-87*measure),5.3,FONT)
		_text(p+Vector2(19,176),"挂载  ·  "+world.holder+("   热饭" if world.hot else ""),15,PALE)

func _prompt() -> void:
	var label: String = "回望桥街" if demo.watching else demo.guide.cue
	var at := Vector2(size.x*.5,size.y-117)
	var key := "A" if gamepad else "E"
	if label in ["选层","临停下台"]:
		key = "1–4" if not gamepad else "十字"
		label = "选站   ·   东侧可下台" if label=="临停下台" else "选站   ·   Q 半层接人"
	if label!="":
		var w := maxf(190.0,face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+102)
		_panel(at-Vector2(w*.5,28),w,57)
		var center := at-Vector2(w*.5-35,0)
		draw_circle(center,19,GOLD)
		_text(center+Vector2(0,6.5),key,17,INK,true)
		_text(center+Vector2(37,7.5),label,20,FONT)
	if remaining>0 and toast!="":
		var a := clampf(minf(remaining*3.1,age*9.1),0,1)
		var y := at.y-82+11*pow(1.0-a,2)
		var w := minf(size.x-90,face.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+68)
		_panel(Vector2(at.x-w*.5,y-25),w,53,PALE,a)
		_text(Vector2(at.x,y+7),toast,19,Color(FONT,a),true)
	if touch:
		_touch_draw()
	else:
		var footer := "WASD 走    Shift 跑    鼠标转镜    Home 对准引路    E 互动    R 细看    G 引路    F1 随行簿"
		if gamepad: footer = "左杆走    右杆转镜    A 互动    X 临停    Y 引路    十字键选层    菜单键 行囊"
		if demo.guide.readout!="":
			footer = "1–4 选站    E 互动    Q 临停或唤台    X 解钩    R 细看    F5 记档    F1 行囊" if not gamepad else "十字键选层    A 互动    X 临停    B 解钩    菜单键 行囊"
		var w := face.get_string_size(footer,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+51
		_panel(Vector2(at.x-w*.5,size.y-56),w,39,PALE,.92)
		_text(Vector2(at.x,size.y-30),footer,16,FONT,true)

func _touch_draw() -> void:
	controls.clear()
	var p := origin if origin!=Vector2.ZERO else Vector2(139,size.y-153)
	draw_circle(p,81,Color("1837369e"))
	draw_arc(p,80,0,TAU,52,PALE,1.25,true)
	draw_circle(p+joystick*55,29,Color("e7c889d9"))
	var at := size-Vector2(101,121)
	_button(at,53,"互动","act")
	_button(at-Vector2(128,-24),36,"引路","guide")
	_button(at-Vector2(95,100),37,"临停","mid")
	_button(at+Vector2(20,-135),35,"细看","read")
	_button(Vector2(65,size.y*.48),34,"行囊","menu")
	if demo.guide.readout!="":
		for i in 4:
			_button(Vector2(size.x-264+i*61,336),27,str(i+1),"floor"+str(i))
		if demo.world.holder=="挂钩":
			_button(at-Vector2(203,92),34,"解钩","unhook")

func _button(p: Vector2, r: float, label: String, command: String) -> void:
	draw_circle(p,r,WALL)
	draw_arc(p,r-3,0,TAU,36,GOLD,1.6,true)
	_text(p+Vector2(0,7),label,18,FONT,true)
	controls[command] = [p,r]

func touched(at: Vector2) -> String:
	for key in controls:
		if at.distance_to(controls[key][0])<=controls[key][1]:
			return key
	return ""

func _menu_draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061c21a0"))
	var p := size*.5-Vector2(343,238)
	_panel(p,686,476)
	_text(p+Vector2(343,61),"铜铃栈城  ·  随行簿",29,GOLD,true,-1,true)
	_text(p+Vector2(343,101),"桥下挂箱，随台上楼。热饭依旧可以手提走外梯。",18,FONT,true)
	_line(p+Vector2(46,127),p+Vector2(640,127),RULE)
	var rows := [
		["E   捧箱、挂箱、接饭、入席","R   看近景旧事"],
		["1 至 4   依次点选四座货站","Q   临停或唤台    X   解开"],
		["G   展开引路    Home   对准","N   晨暮    L   轻装    M   静音"],
		["F5   留下隔离档","F9   读回最近的完整档"],
		["Tab   释放鼠标    滚轮   拉近","Esc   收起随行簿"]]
	for j in rows.size():
		for k in 2:
			_text(p+Vector2(48+302*k,166+j*40),rows[j][k],17,FONT)
	_line(p+Vector2(46,351),p+Vector2(640,351),RULE)
	_text(p+Vector2(343,393),"桥头归铃可存退。此地不设关卡，任意时候都能转身离开。",18,PALE,true)
	_text(p+Vector2(343,439),"F1  /  Esc  /  轻触空白处  ·  返回",17,GOLD,true)

func _draw() -> void:
	if not is_instance_valid(demo) or not show_ui or not demo.is_node_ready():
		return
	if demo.held:
		_menu_draw()
		return
	_marker()
	_left()
	_right()
	_prompt()
