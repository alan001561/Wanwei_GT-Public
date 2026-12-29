extends CanvasLayer

## 演示层本地字幕与席笺。UI 不执行账务操作，只发出玩家选择。
signal selected(key: String,args: Dictionary)
const INK=Color("10242be9")
const SHADE=Color("0b1c22cf")
const GOLD=Color("f6c978")
const SILK=Color("f4edd9")
const JADE=Color("aed7c7")
const SOOT=Color("233337")
var root: Control
var title: Label
var step: Label
var guide: Label
var bag: Label
var roster: Label
var reminder: Label
var prompt: Button
var toast: Label
var toast_box: PanelContainer
var shade: ColorRect
var menu: PanelContainer
var heading: Label
var story: Label
var options: VBoxContainer
var menu_open:=false
var toast_seconds:=0.
var motion: Tween
var closing: Button
var action_ids: Array=[]
var last_message: String=""

func _style(fill: Color,border: Color,edge: int=1,rounding: int=10) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(edge)
	s.set_corner_radius_all(rounding)
	s.content_margin_left=19.
	s.content_margin_right=19.
	s.content_margin_top=12.
	s.content_margin_bottom=12.
	return s

func _box(host: Control,anchor: int,rect: Rect2,skin: StyleBox) -> PanelContainer:
	var p:=PanelContainer.new()
	host.add_child(p)
	p.set_anchors_and_offsets_preset(anchor)
	p.offset_left=rect.position.x
	p.offset_top=rect.position.y
	p.offset_right=rect.end.x
	p.offset_bottom=rect.end.y
	p.add_theme_stylebox_override("panel",skin)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return p

func _label(host: Control,size: int,c: Color,wrap:=false) -> Label:
	var l:=Label.new()
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",c)
	l.add_theme_constant_override("line_spacing",5)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	host.add_child(l)
	return l

func _press(k: String,parameters: Dictionary) -> void:
	selected.emit(k,parameters)

func _button(host: Control,text: String,key: String,args: Dictionary={},bright:=false) -> Button:
	var b:=Button.new()
	b.text=text
	b.custom_minimum_size.y=45.
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_color_override("font_color",SOOT if bright else SILK)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_color_override("font_pressed_color",SOOT)
	b.add_theme_color_override("font_focus_color",SOOT if bright else GOLD)
	b.add_theme_stylebox_override("normal",_style(GOLD if bright else Color("233d42"),Color("5e6a56"),1,7))
	b.add_theme_stylebox_override("hover",_style(Color("354c47"),GOLD,1,7))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,GOLD,2,7))
	b.add_theme_stylebox_override("pressed",_style(JADE,JADE,1,7))
	b.pressed.connect(_press.bind(key,args))
	host.add_child(b)
	return b

func _ready() -> void:
	root=Control.new()
	root.name="35_Silk"
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=Theme.new()
	var system:=SystemFont.new()
	system.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","WenQuanYi Zen Hei"])
	style.default_font=system
	root.theme=style
	var left:=_box(root,Control.PRESET_TOP_LEFT,Rect2(32,30,461,125),_style(SHADE,Color("95784489")))
	var col:=VBoxContainer.new()
	left.add_child(col)
	title=_label(col,24,GOLD)
	title.text="桂火长宴　·　千灶地海"
	step=_label(col,19,SILK)
	guide=_label(col,17,JADE)
	var right:=_box(root,Control.PRESET_TOP_RIGHT,Rect2(-468,30,436,123),_style(SHADE,Color("95784489")))
	var status:=VBoxContainer.new()
	right.add_child(status)
	bag=_label(status,18,SILK)
	roster=_label(status,17,JADE)
	reminder=_label(status,17,GOLD)
	var side:=_box(root,Control.PRESET_BOTTOM_RIGHT,Rect2(-235,-94,203,66),_style(Color.TRANSPARENT,Color.TRANSPARENT,0))
	var tab:=_button(side,"席笺　Tab","menu")
	tab.focus_mode=Control.FOCUS_NONE
	tab.tooltip_text="赠送、回席、存档与操作说明"
	var lower:=_box(root,Control.PRESET_CENTER_BOTTOM,Rect2(-318,-107,636,76),_style(Color.TRANSPARENT,Color.TRANSPARENT,0))
	prompt=_button(lower,"","interact",{},true)
	prompt.focus_mode=Control.FOCUS_NONE
	toast_box=_box(root,Control.PRESET_CENTER_BOTTOM,Rect2(-355,-239,710,99),_style(INK,Color("a7824f")))
	toast=_label(toast_box,20,SILK,true)
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast_box.visible=false
	shade=ColorRect.new()
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color("07161777")
	shade.gui_input.connect(_outside)
	menu=_box(root,Control.PRESET_CENTER_RIGHT,Rect2(-592,-355,552,710),_style(INK,Color("b7965c")))
	menu.mouse_filter=Control.MOUSE_FILTER_STOP
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	menu.add_child(scroll)
	var page:=VBoxContainer.new()
	page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",13)
	scroll.add_child(page)
	heading=_label(page,29,GOLD)
	story=_label(page,18,SILK,true)
	options=VBoxContainer.new()
	options.add_theme_constant_override("separation",8)
	page.add_child(options)
	closing=_button(page,"收起席笺　Esc","close")
	shade.visible=false
	menu.visible=false

func _outside(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		selected.emit("close",{})

func show_card(caption: String,paragraph: String,rows: Array) -> void:
	menu_open=true
	menu.visible=true
	shade.visible=true
	heading.text=caption
	story.text=paragraph
	story.visible=paragraph!=""
	action_ids.clear()
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	var first: Button
	for row in rows:
		var btn:=_button(options,row[0],row[1],row[2] if row.size()>2 else {},row.size()>3 and row[3])
		action_ids.append(row[1])
		if first==null:first=btn
	if first==null:first=closing
	first.grab_focus()
	menu.get_child(0).scroll_vertical=0

func close_card() -> void:
	menu_open=false
	menu.visible=false
	shade.visible=false
	action_ids.clear()
	root.get_viewport().gui_release_focus()

func notify(text: String,seconds:=3.55) -> void:
	last_message=text
	toast.text=text
	toast_box.visible=true
	toast_seconds=seconds
	if motion and motion.is_valid():motion.kill()
	toast_box.modulate.a=1.
	toast_box.pivot_offset=toast_box.size*.5
	toast_box.scale=Vector2(.974,.974)
	motion=create_tween()
	motion.tween_property(toast_box,"scale",Vector2.ONE,.215).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if toast_seconds<=0.:return
	toast_seconds=maxf(0.,toast_seconds-delta)
	toast_box.modulate.a=clampf(toast_seconds/.43,0.,1.)
	toast_box.visible=toast_seconds>0.
