extends Control

## 只写在演示画布上的引导。所有数值从真实的钓线、路网和旅程读取。
const F=preload("res://districts/glass_deep/25_moonpool/25_fishery.gd")
const PAPER:=Color("f5efd8")
const INK:=Color("081921ed")
const SHADOW:=Color("08141cee")
const WATER:=Color("81d5cb")
const ASH:=Color("b0c9c7")
const GOLD:=Color("ffd389")
const ALERT:=Color("ff9d64")
const NOTE:=["从高岸寻一尾银鳞","带成鱼回灶边","留一碗羹给食灵","回游的灯已亮起"]
var host
var font25: SystemFont
var boxes:={}
var phase_note:=""
var controls:=""

func bind(scene25) -> void:
	host=scene25
	font25=SystemFont.new()
	font25.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","Noto Sans CJK SC","Source Han Sans SC","PingFang SC","SimHei","sans-serif"])
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func hit(p: Vector2) -> String:
	for action in boxes:
		if boxes[action].has_point(p): return action
	return ""

func _text(s: String,x: float,y: float,pt: int,tint:=PAPER,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var p:=Vector2(x,y).round()
	draw_string_outline(font25,p,s,align,width,pt,3,SHADOW)
	draw_string(font25,p,s,align,width,pt,tint)

func _center(s: String,y: float,pt:=18,tint:=PAPER) -> void:
	_text(s,0,y,pt,tint,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _line(a: Vector2,b: Vector2,c: Color,w:=1.) -> void:
	draw_line(a,b,c,w,true)

func _pad(rect: Rect2,c: Color,roundness:=12.) -> void:
	var r:=minf(roundness,rect.size.y*.5)
	var q:=rect.position
	var end:=rect.end
	var path:=PackedVector2Array()
	for k in 4:
		var p: Vector2=[Vector2(end.x-r,q.y+r),end-Vector2.ONE*r,Vector2(q.x+r,end.y-r),q+Vector2.ONE*r][k]
		for j in 7:
			path.append(p+Vector2.from_angle(PI*.5*(k-1+j/6.))*r)
	draw_colored_polygon(path,c)

func _button(action: String,words: String,rect: Rect2,active:=false,pt:=17) -> void:
	boxes[action]=rect
	_pad(rect,GOLD if active else Color("3b615ff2"),12.)
	var tint:=PAPER if not active else Color("173338")
	draw_string(font25,(rect.position+Vector2(0,rect.size.y*.5+pt*.35)).round(),words,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pt,tint)

func _sigil(p: Vector2,r: float) -> void:
	draw_arc(p,r,.76,5.41,58,WATER,2.35,true)
	draw_arc(p+Vector2(4.,-4.),r*.89,1.15,4.87,46,PAPER,1.12,true)
	var ribbon:=PackedVector2Array()
	for j in 30:
		var f:=j/29.
		ribbon.append(p+Vector2(r*(2*f-1.),r*(.32+.094*cos(f*TAU*1.64))))
	draw_polyline(ribbon,WATER,1.44,true)
	draw_circle(p+Vector2(.36*r,-.26*r),.155*r,GOLD,true,-1.,true)
	var fin:=p+Vector2(.12,.11)*r
	draw_colored_polygon(PackedVector2Array([fin+Vector2(-9,-3),fin+Vector2(2,-2),fin+Vector2(8,-6),fin+Vector2(7,0),fin+Vector2(9,4),fin+Vector2(2,2),fin+Vector2(-7,1)]),PAPER)

func _compass() -> void:
	var g=host.guide
	var corner:=Vector2(size.x-63.,57.)
	var a: float=g.angle_from(host.walker.position,host.yaw)
	var toward:=Vector2(sin(a),-cos(a))
	var side:=toward.orthogonal()
	draw_circle(corner,32.,INK,true,-1.,true)
	draw_arc(corner,28.,.22,TAU-.22,62,Color("699d9c"),1.,true)
	for i in 8:
		var arm:=Vector2.from_angle(i*TAU/8)
		_line(corner+arm*22.,corner+arm*26.,ASH,.8)
	if g.length_left>1.7:
		draw_colored_polygon(PackedVector2Array([corner+toward*19.,corner-toward*10.+side*8.,corner-toward*4.,corner-toward*10.-side*8.]),GOLD)
	else:
		draw_arc(corner,11.,0,TAU,32,GOLD,2.,true)
		draw_circle(corner,4.,GOLD,true,-1.,true)
	var d: float=g.length_left
	var distance:="%.2f 公里"%(d/1000.) if d>=1000. else "%d 米"%roundi(d)
	_text(g.next_name()+"   "+distance,size.x-391,56,20,GOLD,282,HORIZONTAL_ALIGNMENT_RIGHT)
	_text("循路  ·  "+g.trail,size.x-391,81,15,ASH,282,HORIZONTAL_ALIGNMENT_RIGHT)
	boxes["guide"]=Rect2(size.x-282,20,259,79)

func _header(f) -> void:
	_pad(Rect2(24,22,310,84),Color("091e28bd"),20.)
	_sigil(Vector2(65,63),25.)
	_text("镜 鳞 幽 潭",107,59,24)
	_text("千灶地海    /    "+("暮潮" if host.basin.night>.5 else "流光"),108,84,15,ASH)
	_text("拾记  %02d / 12"%f.discoveries,224,58,14,GOLD)
	_line(Vector2(109,66),Vector2(309,66),Color("6b99897a"))
	_compass()
	if host.input_kind!="touch":
		boxes["help"]=Rect2(24,22,310,84)

func _prompt(f) -> String:
	var pad: bool=host.input_kind=="pad"
	var touch: bool=host.input_kind=="touch"
	var button:="轻触" if touch else ("A" if pad else "E")
	match f.phase:
		F.SIT:
			return button+"   抛竿" if f.level==0 else ("B" if pad else ("离开" if touch else "Q"))+"   起身"
		F.CAST: return "线出水面，稍等"
		F.WAIT: return "看浮标   ·   双涟再提竿"
		F.BITE: return button+"   提竿！"
		F.REEL: return "松开  ·  让鱼走一会儿" if f.pull>.70 else ("按住" if touch else ("按住 X" if pad else "按住空格"))+"   收线"
		F.NEAR: return button+"   抄鱼"
		F.LIFT: return "抄网过石沿"
		F.COOK: return "青葱入盏   ·   等羹收稠"
		F.FREE: return "松手   ·   回到潭里去"
	if not host.nearby.is_empty():
		var a: Dictionary=host.nearby
		return button+"    "+a.title+"   ·   "+a.verb
	return NOTE[f.level]

func _tension(f,y: float) -> void:
	var middle:=size.x*.5
	var left:=middle-151.
	_pad(Rect2(left-26,y-60,354,98),INK,23.)
	var band: int=f.tension_zone()
	var label: String="太松" if band<0 else ("太紧" if band>0 else "稳住")
	var color: Color=ALERT if band>0 else (ASH if band<0 else WATER)
	_text("线力  "+label,left,y-27,17,color)
	_text("余线  %.1f 米"%f.line_length,left,y-27,16,PAPER,302,HORIZONTAL_ALIGNMENT_RIGHT)
	for row in [[0.,.24,Color("596f77")],[.24,.77,Color("3e9d8b")],[.77,1.,Color("c47846")]]:
		_line(Vector2(left+row[0]*302.,y-5.),Vector2(left+row[1]*302.,y-5.),row[2],8.)
	var x: float=left+302.*f.pull
	draw_circle(Vector2(x,y-5.),7.,PAPER,true,-1.,true)
	_text("松",left,y+21,13,ASH)
	_text("收放交替",middle-60,y+21,14,WATER,120,HORIZONTAL_ALIGNMENT_CENTER)
	_text("断线",left+246,y+21,13,ALERT,56,HORIZONTAL_ALIGNMENT_RIGHT)

func _touch(f) -> void:
	var w:=size.x
	var h:=size.y
	var center: Vector2=host.touch_origin if "move" in host.touches.values() else Vector2(126.,h-123.)
	if f.phase==F.WALK:
		draw_circle(center,62.,Color("0818207c"),true,-1.,true)
		draw_arc(center,60.,0,TAU,60,Color("9adccaa9"),2.,true)
		draw_circle(center+host.touch_move*46.,22.,Color("e2eddbc4"),true,-1.,true)
		_button("run","快行",Rect2(w-235,h-107,81,59))
		_button("reset_view","转向",Rect2(w-137,h-204,99,54))
	else: _button("back","离开",Rect2(w-235,h-107,81,59))
	_button("reel" if f.phase==F.REEL else "act","收线" if f.phase==F.REEL else "交互",Rect2(w-137,h-135,99,87),true,21)
	_button("help","旅簿",Rect2(29,121,82,49))

func _sheet() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("00101687"))
	var m: Vector2=(size*.5).round()
	var help: bool=host.modal=="help"
	var box:=Vector2(608,397 if help else 256)
	var top:=m-box*.5
	_pad(Rect2(top,box),INK,26.)
	_sigil(top+Vector2(59,56),24.)
	var title: String={"return":"回灯石   ·   此程将歇","restore":"重读旅程","help":"镜鳞幽潭   ·   旅簿","ended":"归灯已点亮"}.get(host.modal,"旅簿")
	_text(title,top.x+102,top.y+65,25,GOLD)
	_line(top+Vector2(36,94),top+Vector2(box.x-36,94),Color("416468"))
	if help:
		var lines: Array=[
			["行走","W A S D 或方向键     Shift 快行     右键拖动转向"],
			["看路","G 换目的地     R 对准沿路方向     滚轮拉近"],
			["坐钓","E 交互与提竿     空格收放     Q 起身或收具"],
			["旅程","F5 记下进度     F9 重读     回灯石可存退"],
			["调节","N 昼夜     L 细节     M 声音     H 打开旅簿"]
		]
		if host.input_kind=="pad":
			lines=[["行走","左摇杆行走     右摇杆转向     右肩快行"],["看路","Y 切换目的地     左肩对准方向"],["坐钓","A 交互与提竿     按住 X 收线     B 起身"],["旅程","十字键上存档     下重读     回灯石可存退"],["旅簿","开始键打开或关闭"]]
		elif host.input_kind=="touch":
			lines=[["行走","左侧滑动行走，右侧滑动转向。"],["看路","轻触金针更改目的地，点转向对准沿路方向。"],["坐钓","双涟出现后交互提竿，收线时松紧交替。"],["归程","回灯石可存退，重进将恢复上次记录。"],["旅簿","轻触左侧旅簿暂停或保存。"]]
		for j in lines.size():
			var y:=top.y+131+j*40
			_text(lines[j][0],top.x+42,y,16,WATER)
			_text(lines[j][1],top.x+126,y,17)
		_button("save","保存进度",Rect2(top+Vector2(44,321),Vector2(220,50)))
		_button("act","继续走",Rect2(top+Vector2(290,321),Vector2(276,50)),true)
	elif host.modal=="ended":
		_center("已在本地记下进度。",top.y+140,19)
	else:
		var loading: bool=host.modal=="restore"
		var words:="将回到上次记录，当前尚未保存的变化会丢失。" if loading else "在此记下进度，结束这段本地旅程。"
		if host.hint.begins_with("存档未成功"): words=host.hint
		_center(words,top.y+137,18)
		var pad: bool=host.input_kind=="pad"
		var confirm:="A" if pad else "E"
		_button("back",("B" if pad else "Q")+"   继续走",Rect2(top+Vector2(43,175),Vector2(218,50)))
		_button("act",confirm+("   重读" if loading else "   保存并结束"),Rect2(top+Vector2(285,175),Vector2(280,50)),true)

func _draw() -> void:
	boxes.clear()
	if not is_instance_valid(host) or not host.booted or not font25: return
	if host.lost:
		draw_rect(Rect2(Vector2.ZERO,size),Color("06161fcc"))
		_center("已暂停   ·   回到窗口后继续",size.y*.5,22)
		return
	if not host.modal.is_empty():
		_sheet()
		return
	var f=host.basin.fish
	_header(f)
	phase_note=_prompt(f)
	var y:=size.y-84.
	var w:=clampf(font25.get_string_size(phase_note,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+60.,266.,620.)
	var rect:=Rect2((size.x-w)*.5,y-34,w,51)
	_pad(rect,INK,24.)
	var tint:=GOLD if f.phase in [F.BITE,F.NEAR] or (f.phase==F.WALK and not host.nearby.is_empty()) else PAPER
	_center(phase_note,y,20,tint)
	boxes["reel" if f.phase==F.REEL else "act"]=rect
	if f.phase==F.REEL: _tension(f,y-89.)
	if host.hint_time>0. and not host.hint.is_empty() and f.phase not in [F.BITE,F.NEAR]:
		var top:=y-184. if f.phase==F.REEL else y-64.
		_center(host.hint,top,17,Color("d9eee3"))
	if host.input_kind=="touch":
		_touch(f)
	else:
		controls="WASD  行走      右键  转向      E  交互      G  选路      R  对准      H  旅簿" if f.phase==F.WALK else "E  交互      空格  收线      Q  收具离开      H  旅簿"
		if host.input_kind=="pad": controls="左杆  行走      右杆  转向      A  交互      X  收线      B  返回      Y  选路"
		_center(controls,size.y-29.,15,ASH)
