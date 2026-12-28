extends Control
## 游历层题签和路引。世界节点只传数据，不接管界面或按键。
const W = preload("res://districts/glass_deep/29_silkstream/29_weaver.gd")
const D = preload("res://districts/glass_deep/29_silkstream/29_finishes.gd")
const R = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
const H = preload("res://districts/glass_deep/29_silkstream/29_houses.gd")
const GOLD := Color("f3ca82")
const CREAM := Color("fff2cc")
const CYAN := Color("b5e6d9")
const WATER := Color("39858a")
const VERMILION := Color("b84b32")
const BLACK := Color("192a32")
const INK := Color(0.043,0.104,0.123,0.91)
const GHOST := Color(0.046,0.101,0.136,0.712)
const SOFT := Color("adc9c1")
const SHELL := Color("e9d098")
const MENU_LABELS := ["继续游历","保存此刻","读最近一册","基础操作","环境声","动作声","丝弦","明暗","细节","保存并离开"]
var guest: Node
var face: SystemFont
var presses := []
var styles := {}
var progress := 0.0
var notice := ""
var time_left := 0.0
var max_time := 0.0
var near_view := true
var focus_idx := 0
var pad_mode := false
var hide_record := false
var atlas_scale := 1.0
var thumb := false

func bind(node: Node) -> void:
	guest=node
	face=guest.district.street.font
	thumb=DisplayServer.is_touchscreen_available()
	queue_redraw()

func update_time(dt: float) -> void:
	var active:=time_left>0.0
	time_left=maxf(time_left-dt,0.0)
	progress+=dt
	if progress>=0.0416 or active or thumb:
		queue_redraw()
		progress=0.0

func toast(msg: String,duration: float=3.31) -> void:
	if msg.is_empty():
		return
	notice=msg
	time_left=duration
	max_time=duration
	queue_redraw()

func what(pos: Vector2) -> String:
	for j in range(presses.size()-1,-1,-1):
		if presses[j][0].has_point(pos):
			return presses[j][1]
	return ""

func _slab(r: Rect2,c: Color=INK,line: Color=Color.TRANSPARENT,rounding: int=12) -> void:
	var key:=c.to_html()+line.to_html()+str(rounding)
	if not styles.has(key):
		var fx:=StyleBoxFlat.new()
		fx.bg_color=c
		fx.set_corner_radius_all(rounding)
		if line.a>0:
			fx.border_color=line
			fx.set_border_width_all(1)
		styles[key]=fx
	draw_style_box(styles[key],r)

func _text(txt: String,pos: Vector2,pts: int=20,col: Color=CREAM,width: float=-1,center: bool=false) -> void:
	draw_string(face,pos,txt,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,width,pts,col)

func _button(key: String,r: Rect2,title: String,active: bool=false,pts: int=20) -> void:
	var on:=active or (not pad_mode and not thumb and r.has_point(get_local_mouse_position()))
	_slab(r,VERMILION if on else Color(0.076,0.181,0.199,0.923),GOLD if on else Color("47716e"),9)
	_text(title,r.position+Vector2(0,r.size.y*0.5+pts*0.364),pts,CREAM,r.size.x,true)
	presses.append([r,key])

func _shuttle(q: Vector2,s: float,col: Color=GOLD) -> void:
	var shape:=PackedVector2Array([q+Vector2(-s,0),q+Vector2(-s*0.412,-s*0.35),q+Vector2(0.39*s,-s*0.35),q+Vector2(s,0),q+Vector2(0.41*s,0.35*s),q+Vector2(-s*0.4,s*0.35)])
	draw_colored_polygon(shape,col)
	draw_line(q-Vector2(s*0.438,0),q+Vector2(s*0.438,0),INK,2.3,true)

func _flower(q: Vector2,r: float) -> void:
	draw_arc(q,r,0,TAU,36,GOLD,1.4,true)
	for i in 6:
		var v:=Vector2.RIGHT.rotated(i*TAU/6.0)*r
		var b:=v.orthogonal()*0.169
		draw_colored_polygon(PackedVector2Array([q+v*0.12,q+v*0.494+b,q+v*0.836,q+v*0.494-b]),GOLD)

func _draw() -> void:
	presses.clear()
	if guest==null or hide_record:
		return
	var mode: String=guest.mode
	if mode=="walk":
		_hud()
	elif mode=="map":
		_atlas()
	elif mode=="help":
		_instructions()
	else:
		_menu(mode)
	if time_left>0.0 and mode!="help":
		_message()

func _hud() -> void:
	var mid:=size.x*0.5
	var w=guest.district.work
	var s: Dictionary=w.s
	var aim: Dictionary=guest.bearing
	_slab(Rect2(29,27,322,82),GHOST,Color("8e855f"),16)
	_flower(Vector2(74,67),25)
	_text("绫泉织坊",Vector2(114,64),28,CREAM)
	_text("千灶地海    ·    "+("夜泉" if guest.district.night>0.5 else "泉昼"),Vector2(115,93),17,CYAN)
	if not aim.is_empty():
		var r:=Rect2(mid-151,31,302,54)
		_slab(r,GHOST,Color("76684c"),27)
		var next: Vector3=aim.next-guest.actor.position
		var v:=Vector2(next.x,next.z).normalized().rotated(guest.rig.yaw)
		var base:=Vector2(mid-116,57)
		if next.length()<1.6:
			_flower(base,13)
		else:
			var side:=v.orthogonal()
			draw_colored_polygon(PackedVector2Array([base+v*16,base-v*10+side*11,base-v*5,base-v*10-side*11]),GOLD)
		var dist: float=aim.remaining
		var length_txt: String=("%d 米"%roundi(dist)) if dist<1000.0 else "%.2f 公里"%(dist/1000)
		_text(aim.title,Vector2(mid-83,65),20,CREAM)
		_text(length_txt,Vector2(mid+36,65),18,CYAN,99,true)
	_button("map",Rect2(size.x-262,32,116,49),"M  路引",false,18)
	_button("pause",Rect2(size.x-134,32,103,49),"手札",false,19)
	if guest.district.low:
		_text("轻装",Vector2(size.x-103,109),17,GOLD)
	var session: Dictionary=guest.closest
	var current:=w.status() as String
	var bottom:=size.y-35.0
	var strip:=Rect2(mid-248,bottom-65,496,65)
	_slab(strip,INK,Color("7d775d"),13)
	_shuttle(strip.position+Vector2(42,31),21)
	_text(current,strip.position+Vector2(74,32),20,CREAM)
	_text("已织 %d   ·   挂出 %d   ·   手记 %d / 12"%[s.finished,s.hung.size(),s.read.size()],strip.position+Vector2(75,54),15,SOFT)
	if s.stage in ["weaving","bath"]:
		draw_line(strip.position+Vector2(14,61),strip.position+Vector2(482,61),BLACK,5)
		draw_line(strip.position+Vector2(14,61),strip.position+Vector2(14+468*s.progress,61),GOLD,4)
	if not session.is_empty():
		var key: String=session.key
		var action: String=w.verb(key)
		if session.kind=="terminus":
			action="沿来路返程"
		if session.kind=="story":
			action="翻看手记"
		var txt:=session.title as String
		var key_txt: String="A" if pad_mode else "E"
		var message:=txt+"    ·    "+action
		var width:=maxf(354.0,face.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+127)
		var r:=Rect2(mid-width*0.5,bottom-148,width,65)
		_slab(r,INK,GOLD,14)
		draw_circle(r.position+Vector2(40,32),20.2,VERMILION)
		_text(key_txt,r.position+Vector2(18,40),21,CREAM,44,true)
		_text(message,r.position+Vector2(78,41),22,CREAM)
		presses.append([r,"interact"])
		if key=="dye" and s.stage in ["empty","fiber","carrying"]:
			_selection(mid,bottom-213,"dye","Q  换色",W.DYES[s.dye],s.dye)
		if key=="loom" and s.stage in ["empty","fiber","dyed","spool"]:
			_selection(mid-151,bottom-213,"motif","R  纹样",W.PATTERNS[s.motif])
			_selection(mid+151,bottom-213,"form","F  用途",W.FORMS[s.form])
	if thumb:
		var origin: Vector2=guest.joy_center if guest.joy_id>=0 else Vector2(148,size.y-149)
		draw_circle(origin,74,Color(0.079,0.21,0.24,0.37))
		draw_arc(origin,73,0,TAU,42,Color(0.95,0.902,0.717,0.59),2,true)
		draw_circle(origin+guest.joy_axis*51,28,Color(0.98,0.876,0.672,0.82))
		_button("interact",Rect2(size.x-196,size.y-158,147,88),"动手",not session.is_empty(),24)
		_button("camera",Rect2(size.x-141,size.y-243,93,57),"近看")
		_button("run",Rect2(size.x-257,size.y-243,101,57),"疾行",guest.auto_run)
	else:
		_slab(Rect2(32,bottom-58,319,55),GHOST)
		_text("WASD  走    Shift  跑    拖动看四周",Vector2(47,bottom-35),16,CYAN)
		_text("E  动手    C  近看    H  操作",Vector2(48,bottom-13),16,CREAM)
		_button("camera",Rect2(size.x-170,bottom-54,138,51),"C  "+("退开" if guest.rig.close_up else "近看"),guest.rig.close_up,18)

func _selection(center: float,y: float,key: String,caption: String,value: String,dye: int=-1) -> void:
	var r:=Rect2(center-146,y,292,48)
	_button(key,r,caption+"     "+value,false,18)
	if dye>=0:
		draw_circle(r.position+Vector2(24,24),10,D.PALETTE[dye])
		draw_arc(r.position+Vector2(24,24),10,0,TAU,24,SHELL,1.8,true)

func _message() -> void:
	var t:=minf(1.0,(max_time-time_left)*5.67)
	var h:=1.0+2.27*pow(t-1.0,3.0)+1.27*pow(t-1.0,2.0)
	var lines: Array[String]=[]
	var row:=""
	for chr in notice:
		if face.get_string_size(row+chr,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x>643:
			lines.append(row)
			row=""
		row+=chr
	lines.append(row)
	var width:=694.0 if lines.size()>1 else clampf(face.get_string_size(lines[0],HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+87,286.0,726.0)
	var box:=Rect2(size.x*0.5-width*0.5,89+24*h,width,32*lines.size()+24)
	_slab(box,INK,Color("b69c65"),13)
	for i in lines.size():
		_text(lines[i],box.position+Vector2(0,36+i*32),21,GOLD,box.size.x,true)

func _menu(mode: String) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.011,0.057,0.072,0.56))
	var total:=10 if mode=="pause" else (3 if mode=="return" else 2)
	var width:=542.0
	var height:=161+56.0*total
	var at:=Vector2(size.x-width,size.y-height)*0.5
	_slab(Rect2(at,Vector2(width,height)),INK,SHELL,22)
	_flower(at+Vector2(52,52),26)
	var title: String="旅人手札" if mode=="pause" else ("泉埠归灯" if mode=="return" else "灯已留，饭还热")
	_text(title,at+Vector2(102,64),32,GOLD)
	var sub: String="每次落笔另封一册，旧册仍在。" if mode=="pause" else "廊下的绫和手里的工序，都随这一册留下。"
	_text(sub,at+Vector2(46,103),18,CYAN)
	var actions:=["back","save","load","help","mix0","mix1","mix2","night","low","leave"]
	var words:=MENU_LABELS.duplicate()
	for k in 3:
		words[4+k]+="    "+("开" if guest.audio.part[k] else "关")
	words[7]+="    "+("入夜" if guest.night_target<0.5 else "天明")
	words[8]+="    "+("轻装" if guest.district.low else "完整")
	if mode=="return":
		actions=["save_return","back","leave"]
		words=["保存并结束本地旅程","继续走走","保存并离开"]
	if mode=="ended":
		actions=["back","exit"]
		words=["再沿泉渠走一程","离开"]
	for i in total:
		_button(actions[i],Rect2(at+Vector2(43,126+56*i),Vector2(width-86,47)),words[i],i==focus_idx,20)

func _instructions() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.011,0.051,0.054,0.632))
	var at:=(size-Vector2(809,637))*0.5
	_slab(Rect2(at,Vector2(809,637)),INK,GOLD,18)
	_text("织坊小札",at+Vector2(51,68),34,GOLD)
	_text("一桌相聚，先给食盒织块包巾吧。",at+Vector2(51,113),22,CREAM)
	var desc:=[
		"沿水声收泉麻，到染泉堂选草木。色定后去轮边收线，再入听梭坊。",
		"靠近工位按 E，离开会暂歇。回来再按一次，便能接着做。",
		"在四间廊院任选一处挂起，原处取回，再入染缸就能换色。",
		"WASD 行走   ·   Shift 疾行   ·   拖动转身   ·   滚轮调距   ·   C 近看",
		"Q 换草木   ·   R 选织纹   ·   F 选用途   ·   M 路引   ·   Tab 循路",
		"N 明暗   ·   L 轻装   ·   B 静音   ·   F5 存册   ·   F9 读册   ·   Esc 手札",
		"手柄左杆走，右杆看。A 动手，X 换色，Y 换纹，右肩键换用途。",
		"触屏左半移动，右半转身。点题签选择，双指操作各自独立。",
		"无论织到哪一步，泉埠南边的双灯下都能留册离开。"
	]
	for i in desc.size():
		_text(desc[i],at+Vector2(52,172+i*42),19,CYAN if i%3==0 else CREAM)
	_button("back",Rect2(at+Vector2(284,547),Vector2(249,55)),"去走走",true)

func _atlas() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.014,0.038,0.045,0.68))
	var span:=minf(size.y-138,size.x-536)
	var corner:=(size-Vector2(span+388,span+63))*0.5
	_slab(Rect2(corner-Vector2(17,11),Vector2(span+423,span+93)),INK,SHELL,18)
	_text("绫泉路引",corner+Vector2(21,43),32,GOLD)
	_text("北  ↑",corner+Vector2(span-72,42),20,CYAN)
	_button("map_size",Rect2(corner+Vector2(207,5),Vector2(191,49)),"换看"+("四方" if near_view else "泉埠"))
	var base:=corner+Vector2(0,62)
	var bg:=Rect2(base,Vector2(span,span))
	_slab(bg,Color("243e44"),Color("6c9178"),10)
	var center:=bg.get_center()
	var scale_factor:=span/(101.0 if near_view else 4488.0)
	var origin:=Vector2(-5,-14) if near_view else Vector2.ZERO
	if near_view:
		var canal:=center+Vector2((-13-origin.x)*scale_factor,-span*0.499)
		draw_rect(Rect2(canal,Vector2(8*scale_factor,span*0.998)),WATER)
		for key in H.HOME:
			var item: Array=H.HOME[key]
			var x: float=item[1].x+(0.0 if item[1].x>0 else -item[4])
			var v:=Vector2(x,item[1].z-item[3]*0.5)
			var r:=Rect2(center+(v-origin)*scale_factor,Vector2(item[4],item[3])*scale_factor)
			_slab(r,Color("684c3e"),Color("a99268"),3)
	for path in guest.nav.traces:
		_poly(path,center,origin,scale_factor,bg,Color("9eb5a6"),2.35 if near_view else 3.23)
	var pos: Vector3=guest.actor.position
	var path: PackedVector3Array=guest.nav.route(pos,guest.goal_key())
	_poly(path,center,origin,scale_factor,bg,GOLD,4.0)
	for key in guest.nav.menu_targets:
		var cue: Dictionary=guest.district.cues[key]
		var q: Vector3=cue.position-R.O
		var point:=center+(Vector2(q.x,q.z)-origin)*scale_factor
		if not bg.has_point(point):
			continue
		if not near_view and not key.begins_with("end_"):
			continue
		draw_circle(point,8.2,GOLD if key==guest.goal_key() else CYAN)
		var title: String=cue.title
		var offset:=Vector2(11,5)
		if not near_view:
			offset=Vector2(-111 if q.x>0 else 13, 26 if q.z<0 else -13)
		elif key in ["reel","spring","return"]:
			offset=Vector2(-91,6)
		_text(title,point+offset,16,CREAM)
		presses.append([Rect2(point-Vector2(18,16),Vector2(36,32)),"pin/"+key])
	if near_view:
		for note in guest.district.street.letters:
			var v: Vector3=note.at
			var dot:=center+(Vector2(v.x,v.z)-origin)*scale_factor
			draw_circle(dot,4.1,SOFT if note.key in guest.district.work.s.read else VERMILION)
			presses.append([Rect2(dot-Vector2(9,9),Vector2(18,18)),"pin/"+note.key])
	var here:=center+(Vector2(pos.x-R.O.x,pos.z-R.O.z)-origin)*scale_factor
	if bg.has_point(here):
		draw_circle(here,10.6,VERMILION)
		draw_arc(here,11.0,0,TAU,24,CREAM,2.1,true)
		draw_line(here,here+Vector2.UP.rotated(-guest.rig.yaw)*19.3,CREAM,3.2,true)
	var keys: Array=guest.nav.menu_targets
	var row: float=(span-68)/keys.size()
	for i in keys.size():
		var key: String=keys[i]
		var cue: Dictionary=guest.district.cues[key]
		var title: String=cue.title
		if guest.district.work.s.hung.has(key):
			title+="    ·    已挂"
		_button("pin/"+key,Rect2(base+Vector2(span+22,row*i),Vector2(349,row-4)),title,i==focus_idx if pad_mode else key==guest.goal_key(),19)
	_button("trail",Rect2(base+Vector2(span+22,span-59),Vector2(169,56)),"跟随织单")
	_button("back",Rect2(base+Vector2(span+202,span-59),Vector2(169,56)),"收起")

func _poly(path: PackedVector3Array,center: Vector2,origin: Vector2,s: float,bg: Rect2,col: Color,weight: float) -> void:
	var pts:=PackedVector2Array()
	for q in path:
		var point:=center+(Vector2(q.x-R.O.x,q.z-R.O.z)-origin)*s
		if bg.has_point(point):
			pts.append(point)
		elif not pts.is_empty():
			if pts.size()>1:
				draw_polyline(pts,col,weight,true)
			pts.clear()
	if pts.size()>1:
		draw_polyline(pts,col,weight,true)
