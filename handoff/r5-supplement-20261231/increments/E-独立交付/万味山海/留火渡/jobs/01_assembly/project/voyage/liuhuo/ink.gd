extends Control
## 油墨、纸边和小图形。所有故事界面都在 1280×720 的安全框内编排。
const FONT=preload("res://voyage/art/MaShanZheng-Regular.ttf")
const INK:=Color("0b252e")
const GOLD:=Color("ffce82")
const TEA:=Color("93dac8")
const IVORY:=Color("fff1d5")
const FADE:=Color("b0cdca")
const VERMILION:=Color("b94f32")
const PINE:=Color("1a4a50")
const SHADOW:=Color("03181d99")
const HAIRLINE:=Color("83bcb071")
var body:Font=ThemeDB.fallback_font
var brushes:Dictionary={}
var hit_zones:Array[Dictionary]=[]
var offset:=Vector2.ZERO
var zoom:=1.
var mouse_pt:=Vector2(-100,-100)
var clock:=0.
var overflow:=0
var bounds_report:Dictionary={}

func frame() -> void:
	zoom=minf(size.x/1280.,size.y/720.)
	offset=(size-Vector2(1280,720)*zoom)*.5
	draw_set_transform(offset,0,Vector2.ONE*zoom)

func dim(a:=.55) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.013,.06,.087,a))

func box(rect:Rect2,fill:Color,line:=Color.TRANSPARENT,border:=0.,radius:=7) -> void:
	var key:=[fill,line,border,radius]
	if not brushes.has(key):
		var brush:=StyleBoxFlat.new()
		brush.bg_color=fill
		brush.set_corner_radius_all(radius)
		brush.set_border_width_all(roundi(border))
		brush.border_color=line
		brush.anti_aliasing=true
		brushes[key]=brush
	draw_style_box(brushes[key],rect)

func write_at(at:Vector2,words:String,px:=18,ink:=IVORY,brush:=false,shade:=false) -> void:
	var font:Font=FONT if brush else body
	if shade:draw_string_outline(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,SHADOW)
	draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func center(at:Vector2,words:String,px:=18,ink:=IVORY,brush:=false,shade:=false) -> void:
	var font:Font=FONT if brush else body
	write_at(at-Vector2(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0),words,px,ink,brush,shade)

func end_text(at:Vector2,words:String,px:=18,ink:=IVORY,brush:=false) -> void:
	var font:Font=FONT if brush else body
	write_at(at-Vector2(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x,0),words,px,ink,brush)

# 部分中文字体由系统补字，逐字 get_char_size 不能反映最终排版宽度。
# 使用与 draw_string 同一套 shaping 测整行，逐段缓存，避免逐帧重复测量。
var wrap_cache:Dictionary={}
func lines_for(value:String,w:float,px:int) -> Array[String]:
	var key:=[value,w,px]
	if wrap_cache.has(key):return wrap_cache[key]
	var result:Array[String]=[]
	var line:=""
	var end_stop:="。！？、，：；…）》”’」』】％,.!?"
	var opening:="“（《‘「『【"
	for j in value.length():
		var ch:=value[j]
		if ch=="\n":
			result.append(line)
			line=""
			continue
		var stop:=j+1
		if opening.contains(ch) and stop<value.length():stop+=1
		while stop<value.length() and end_stop.contains(value[stop]):stop+=1
		var probe:String=line+value.substr(j,stop-j)
		if not line.is_empty() and body.get_string_size(probe,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:
			result.append(line)
			line=""
		line+=ch
	if not line.is_empty():result.append(line)
	wrap_cache[key]=result
	return result

func prose(p:Vector2,value:String,w:float,px:=19,line_h:=30,ink:=IVORY,limit:=4) -> int:
	var rows:=lines_for(value,w,px)
	if rows.size()>limit and not bounds_report.has(value):
		overflow+=1
		bounds_report[value]=rows.size()
		push_warning("文字超过预留行数 %d/%d · %s"%[rows.size(),limit,value])
	for j in rows.size():
		if body.get_string_size(rows[j],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w+.5 and not bounds_report.has(value):
			overflow+=1
			bounds_report[value]=rows.size()
			push_warning("文字超过预留宽度 · "+value)
		write_at(p+Vector2(0,j*line_h),rows[j],px,ink)
	return rows.size()

func diamond(at:Vector2,r:float,ink:Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),ink)

func wire(at:Vector2,r:float,ink:Color,width:=1.) -> void:
	draw_polyline(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r,at+Vector2.UP*r]),ink,width,true)

func bloom(at:Vector2,r:float,c:Color,angle:=0.) -> void:
	for j in range(5):
		var v:=Vector2.UP.rotated(j*TAU/5.+angle)
		draw_circle(at+v*r*.6,r*.36,c,true,-1,true)
	draw_circle(at,r*.31,INK,true,-1,true)
	draw_circle(at,r*.135,GOLD,true,-1,true)

func lamp(at:Vector2,r:float,on:bool) -> void:
	var c:=GOLD if on else Color("5b898d")
	draw_line(at+Vector2(0,-r*1.75),at+Vector2(0,-r),c,1.3,true)
	var p:=PackedVector2Array()
	for j in 30:p.append(at+Vector2(cos(j*TAU/30.)*r,sin(j*TAU/30.)*r*1.21))
	draw_colored_polygon(p,c if on else Color("204850"))
	p.append(p[0]);draw_polyline(p,c,1.35,true)
	for k in [-1.,1.]:
		draw_line(at+Vector2(-r*.57,r*1.12*k),at+Vector2(r*.57,r*1.12*k),c,2.,true)
		draw_line(at+Vector2(r*.23*k,r*1.03),at+Vector2(r*.23*k,-r*1.03),Color("bf6433") if on else c,1.1,true)
	draw_line(at+Vector2(0,r*1.11),at+Vector2(0,r*1.96),c,1.8,true)

func rolling_wave(x:float,y:float,length:float,tint:Color) -> void:
	for j in range(3):
		var pts:=PackedVector2Array()
		for t in 85:pts.append(Vector2(x+length*t/84.,y+j*4.4+2.4*sin(t*.346+j*.62)))
		draw_polyline(pts,tint,1.,true)

func bowl(at:Vector2,r:float,tint:Color) -> void:
	draw_arc(at,r,-.01,PI+.01,36,tint,2.1,true)
	draw_line(at+Vector2(-r,0),at+Vector2(r,0),tint,2.2,true)
	draw_line(at+Vector2(-r*.49,r),at+Vector2(r*.49,r),tint,2.1,true)
	for k in [-1,0,1]:
		var pts:=PackedVector2Array()
		for j in 15:pts.append(at+Vector2((k*.53+.093*sin(j*.469))*r,-r*(.19+j*.052)))
		draw_polyline(pts,tint,1.54,true)

func food_icon(at:Vector2,words:String,tint:Color) -> void:
	if words=="米线":
		for i in range(2):draw_line(at+Vector2(17,-16+i*6),at+Vector2(-16,-7+i*6),tint,1.8,true)
		for i in 5:
			var pts:=PackedVector2Array()
			for j in 16:pts.append(at+Vector2(-12+i*4+1.3*sin(j*.592),-4+j*1.46))
			draw_polyline(pts,tint,1.4,true)
	elif words=="撒花椒面":
		for j in 12:draw_circle(at+Vector2(sin(j*2.38),cos(j*2.38))*sqrt(33.*j),3.,tint,false,1.5,true)
	elif words=="轻推豆腐" or words=="熟配菜":
		for i in range(2):
			for j in range(2):
				var q:=at+Vector2((i-.5)*18.,(j-.5)*17.)
				if words=="熟配菜":bloom(q,8.,tint)
				else:box(Rect2(q-Vector2(7,6.5),Vector2(14,13)),INK,tint,2.,2)
	else:bowl(at,17,tint)

func hot(rect:Rect2,command:String,n:=-1) -> bool:
	hit_zones.append({"rect":rect,"cmd":command,"n":n})
	return rect.has_point(mouse_pt)

func pill(rect:Rect2,label:String,cmd:String,n:=-1,strong:=false) -> void:
	var over:=hot(rect,cmd,n)
	var fill:= (Color("ffe1a3") if over else GOLD) if strong else (Color("296765") if over else PINE)
	box(rect,fill,GOLD if strong else HAIRLINE,1.,5)
	center(rect.get_center()+Vector2(0,6),label,17,INK if strong else IVORY)

func folio(rect:Rect2,with_corner:=true) -> void:
	box(Rect2(rect.position+Vector2(0,9),rect.size),Color("06121768"),Color.TRANSPARENT,0.,14)
	box(rect,Color("0c282ff7"),Color("cdaf7282"),1.,11)
	if with_corner:
		for s in [-1,1]:
			var pos:=Vector2(rect.get_center().x+s*(rect.size.x*.5-19),rect.position.y+19)
			diamond(pos,4,GOLD)
			draw_line(pos-Vector2(8*s,0),pos-Vector2(98*s,0),HAIRLINE,1.,true)
			draw_line(pos+Vector2(0,8),pos+Vector2(0,49),HAIRLINE,1.,true)
