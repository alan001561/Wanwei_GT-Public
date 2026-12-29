extends Node3D

## 独立试玩层。宿主导入 module.tscn 时不创建这里的镜头、输入或存档。
const District := preload("res://districts/glass_deep/44_mirrorcourt/44_court.gd")
const Map44 := preload("res://demo/44_map.gd")
const Dish44 := preload("res://demo/44_dish.gd")
const START := District.START
const TITLE := "镜花食府"
const WALK := 4.55
const RUN := 7.3
const SAVE_NAME := "user://44_mirrorcourt_local"
const INK := Color("193634")
const IVORY := Color("ffefd1")
const GOLD := Color("f4c172")
const RED := Color("96392a")

@onready var court: District = $"44_mirrorcourt"
var walker: CharacterBody3D
var lens: Camera3D
var sun: DirectionalLight3D
var sky: WorldEnvironment
var ready_for_play := false
var _body_socket: Node3D
var _camera_query: PhysicsShapeQueryParameters3D
var _canopy: StaticBody3D
var _held_cake: MeshInstance3D
var _grip: Node3D
var _dish_view:Dish44
var _keys := {}
var _pad_move := Vector2.ZERO
var _pad_look := Vector2.ZERO
var _pad_run := false
var _pointer := false
var _map_hold:=false
var _map_press:=Vector2.ZERO
var _map_dragged:=false
var chart: Map44
var _fingers: Dictionary = {}
var _dragged := {}
var _left_finger := -1
var _touch_move := Vector2.ZERO
var _yaw := 0.0
var _pitch := -0.17
var _distance := 4.72
var _arm := 4.72
var _motion := Vector3.ZERO
var _mode := "walk"
var _plate_table := -1
var _plate_pos := Vector2.ZERO
var _plate_turn := 0
var _preview_error := ""
var _view_index := -1
var _ink: CanvasLayer
var _title: Label
var _prompt: Label
var _feedback: Label
var _tools: Label
var _panel: Label
var _touch_bar: Label
var _touch_head: Label
var _touch_page: Control
var _pulse: Tween
var _message_timer := 0.0
var _refresh_timer := 0.0
var _save_prefix := SAVE_NAME
var _last_input := "键鼠"
var _root_font: SystemFont
var _menu_choice := 0
var _help_choice := 0
var last_notice := ""
var last_action := ""

func _ready() -> void:
	if not is_instance_valid(court) or not court.ready_for_play:
		push_error("44_独立入口未能挂载镜花食府")
		return
	_build_rig()
	_build_light()
	_build_ink()
	ready_for_play = true
	_weather()
	_update_camera(0.0)
	_update_hud()
	_tip("石埠左前方有一蓬新莲。穿过九曲桥，便到藕香穿堂。",6.0)
	print("44_独立试玩已就绪  出生 ",island_position(),"  模型实例 ",court.display.assets.size(),"  地景块 ",court.display.chunks.size())

func _build_rig() -> void:
	var rig := Node3D.new()
	rig.name = "44_本地行走原点"
	rig.position = START
	add_child(rig)
	walker = CharacterBody3D.new()
	walker.name = "44_行走碰撞"
	walker.collision_layer = 2
	walker.collision_mask = 1
	walker.floor_snap_length = 0.18
	rig.add_child(walker)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.299
	capsule.height = 1.68
	shape.position.y = 0.872
	shape.shape = capsule
	walker.add_child(shape)
	_body_socket = Node3D.new()
	_body_socket.name = "44_外部角色挂接"
	walker.add_child(_body_socket)
	lens = Camera3D.new()
	lens.name = "44_肩后镜头"
	lens.near = 0.07
	lens.far = 845
	lens.fov = 57.0
	rig.add_child(lens)
	lens.current = true
	_camera_query=PhysicsShapeQueryParameters3D.new()
	var surround:=SphereShape3D.new()
	surround.radius=.162
	_camera_query.shape=surround
	_camera_query.collision_mask=5
	_camera_query.margin=.018
	_canopy=StaticBody3D.new()
	_canopy.name="44_仅镜头避檐"
	_canopy.collision_layer=4
	_canopy.collision_mask=0
	rig.add_child(_canopy)
	for row in court.library.terrain.props:
		match row.m:
			"44_hall":
				for side in [-4.0,4.0]:_cap(row,Vector3(0,3.22,side),Vector3(12.38,.956,.328))
			"44_roof":_cap(row,Vector3(0,.451,0),Vector3(13.94,1.236,10.574))
			"44_walk":_cap(row,Vector3(0,3.754,0),Vector3(5.724,.581,6.016))
			"44_pavilion":_cap(row,Vector3(0,4.412,0),Vector3(8.764,.778,7.526))
			"44_moon":_cap(row,Vector3(0,4.018,0),Vector3(9.4,.521,.514))
			"44_basket":_cap(row,Vector3(0,.158,0),Vector3(.444,.316,.444))

func _cap(row:Dictionary,mid:Vector3,span:Vector3) -> void:
	var n:=_canopy.create_shape_owner(_canopy)
	var shape:=BoxShape3D.new()
	shape.size=span*row.scale
	var frame:=court.display.transform_for(row)
	_canopy.shape_owner_add_shape(n,shape)
	_canopy.shape_owner_set_transform(n,Transform3D(frame.basis.orthonormalized(),frame*mid))

func attach_actor(actor: Node3D,grip:Node3D=null) -> bool:
	if not is_instance_valid(actor) or actor.get_parent()!=null or not is_instance_valid(_body_socket):return false
	if _body_socket.get_child_count()>0:return false
	if grip!=null and not actor.is_ancestor_of(grip):return false
	_body_socket.add_child(actor)
	actor.position = Vector3.ZERO
	_grip=grip
	_update_carry()
	return true

func _build_light() -> void:
	sky = WorldEnvironment.new()
	sky.name = "44_独立洞庭环境"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0037
	env.fog_sky_affect = 0.91
	sky.environment = env
	add_child(sky)
	sun = DirectionalLight3D.new()
	sun.name = "44_天井斜光"
	sun.directional_shadow_max_distance = 58.0
	sun.shadow_bias = 0.062
	sun.shadow_normal_bias = 0.72
	sun.light_angular_distance = 0.76
	add_child(sun)

func _weather() -> void:
	var n := court.display.night
	var w := court.display.wet
	var env := sky.environment
	sun.rotation_degrees = Vector3(-37.0-n*8.0,-38.0+n*116.0,0)
	sun.light_color = Color("ffdda9").lerp(Color("b4d7ff"),n)
	sun.light_energy = lerpf(1.37,0.51,n)*(1.0-w*0.32)
	sun.shadow_enabled = not court.display.low
	env.ambient_light_color = Color("b4d5d5").lerp(Color("7195b3"),n)
	env.ambient_light_energy = lerpf(0.69,0.39,n)
	env.background_color = Color("658f94").lerp(Color("173548"),n)
	env.fog_light_color = Color("7b9995").lerp(Color("213e51"),n)
	env.fog_density = 0.0037+0.0027*w

func _label(parent: Control, anchors: Vector4, edges: Vector4, size: int, ink: Color, fill: Color) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.anchor_left = anchors.x
	label.anchor_top = anchors.y
	label.anchor_right = anchors.z
	label.anchor_bottom = anchors.w
	label.offset_left = edges.x
	label.offset_top = edges.y
	label.offset_right = edges.z
	label.offset_bottom = edges.w
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",_root_font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",ink)
	if fill.a>0:
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(7)
		style.content_margin_left = 12.0
		style.content_margin_right = 12.0
		style.content_margin_top = 6.0
		style.content_margin_bottom = 6.0
		style.border_width_left = 3
		style.border_color = GOLD if ink==IVORY else RED
		label.add_theme_stylebox_override("normal",style)
	else:
		label.add_theme_color_override("font_outline_color",Color("102b30"))
		label.add_theme_constant_override("outline_size",5)
	return label

func _build_ink() -> void:
	_root_font = SystemFont.new()
	_root_font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","PingFang SC","SimHei","sans-serif"])
	_root_font.font_weight = 550
	_ink = CanvasLayer.new()
	_ink.name = "44_试玩题签"
	add_child(_ink)
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = _label(page,Vector4.ZERO,Vector4(24,24,354,76),22,INK,Color("fff3dbee"))
	_tools = _label(page,Vector4(1,0,1,0),Vector4(-872,22,-23,72),19,IVORY,Color.TRANSPARENT)
	_tools.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feedback = _label(page,Vector4(.5,1,.5,1),Vector4(-524,-149,524,-86),23,IVORY,Color.TRANSPARENT)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt = _label(page,Vector4(.5,1,.5,1),Vector4(-408,-79,408,-26),21,IVORY,Color("112f32ee"))
	_panel = _label(page,Vector4(.5,.5,.5,.5),Vector4(-386,-228,386,228),23,INK,Color("fff3dbfb"))
	_panel.add_theme_constant_override("line_spacing",10)
	_panel.hide()
	_touch_page = page
	_touch_bar = _label(page,Vector4(1,1,1,1),Vector4(-397,-88,-9,-13),22,INK,Color("fff3dbf5"))
	_touch_head = _label(page,Vector4(1,0,1,0),Vector4(-247,16,-9,82),22,INK,Color("fff3dbf5"))
	_touch_bar.hide()
	_touch_head.hide()
	chart=Map44.new()
	chart.name="44_循水园图"
	page.add_child(chart)
	chart.setup(court,_root_font)

func _cue(event: String) -> void:
	var at:=walker.position+Vector3.UP*1.06
	var target:=court.nearby(island_position())
	if event in ["window","cook","place","return","turn","arrange"] and not target.is_empty():
		at=target.p
		if event=="return":at=court.display.marks.gong.v+Vector3.UP*1.31
	court.sound.cue(event,at,maxi(court._held,0))

func island_position() -> Vector3:
	return START+walker.position

func _tip(s: String, seconds: float = 3.4) -> void:
	last_notice = s
	_message_timer = seconds
	_feedback.text = s
	_feedback.visible = not s.is_empty()
	if _pulse and _pulse.is_valid():_pulse.kill()
	_feedback.pivot_offset = _feedback.size*0.5
	_feedback.scale = Vector2.ONE*0.962
	_pulse = create_tween()
	_pulse.tween_property(_feedback,"scale",Vector2.ONE,0.215).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _update_hud() -> void:
	var q := walker.position
	var label := "石埠"
	var nearest := 19.5
	for c in court.library.terrain.courts:
		var d := q.distance_to(District.Ground.vec(c.p))
		if d<nearest:
			label = c.name
			nearest = d
	if nearest==19.5:
		if q.length()>112:label = "山水栈道"
		elif q.z< -7 and absf(q.x)<16:label = "桥下听水" if q.y< -0.2 else "九曲桥"
		elif q.length()>15:label = "连廊"
	_title.text = TITLE+"   ·   "+label
	var held := court._held
	var carry := str(court.library.terrain.courts[held].flavor)+"糕" if held>=0 else ("莲子 %d"% (8-court._plates.size()) if court._harvested else "空手")
	if not court._basket.is_empty():carry += "  ·  笼中 %d"%court._basket.size()
	var touch := _last_input=="触摸"
	var pad := _last_input=="手柄"
	var guide := "E 动手   Q 借景   Tab 园图   H 操作"
	if pad:guide = "A 动手   X 借景   视图 园图   菜单 操作"
	if touch:guide = "左侧走动    右侧看景"
	if held>=0 and not touch:guide+="    按右摇杆 看糕" if pad else "    V 看糕"
	_tools.text = carry+"   ·   已摆 %d    |    "%court._plates.size()+guide
	_touch_head.visible = touch
	_touch_head.text = "园图      操作" if _mode=="walk" else "返回      返回"
	_touch_bar.visible = touch and _mode in ["seat","walk","return","help"]
	_touch_bar.text = "细看    借景    换碟    动手"
	if _mode=="walk" and _can_inspect():_touch_bar.text="看糕    借景    换碟    动手"
	_tools.offset_right = -267.0 if touch else -23.0
	_prompt.offset_left = -573 if touch else -408
	_prompt.offset_right = 181 if touch else 408
	if _mode=="seat":
		_prompt.text = "方向键摆放   Q 转向   E 落碟   Esc 取消" if not pad else "左摇杆摆放   X 转向   A 落碟   B 取消"
		if _plate_table==District.HOME:_prompt.text += "   Y 排席" if pad else "   F 排席"
		if touch:
			_touch_bar.text = ("排席" if _plate_table==District.HOME else "原位")+"    转向    取消    落碟"
			_prompt.text = "拖动左侧挪碟   ·   落碟前可以取消"
		if not _preview_error.is_empty():_feedback.text = _preview_error
		_feedback.visible = not _preview_error.is_empty()
	elif _mode=="view":
		_prompt.text = str(court.vistas[_view_index].title)+("   ·   轻点结束" if touch else ("   ·   X 或 B 离开" if pad else "   ·   Q 或返回键离开"))
	elif _mode=="dish":
		var controls:="方向键或右键拖动   Q 远近   V 收好"
		if touch:controls="划动转看   轻点远近    右上角收好"
		if pad:controls="右摇杆转看   X 远近    B 收好"
		_prompt.text=str(court.library.terrain.courts[held].flavor)+"糕    ·    "+controls
	elif _mode=="walk":
		var t := court.nearby(island_position())
		if t.is_empty():
			if held>=0:
				_prompt.text = "可续访别园，或回水榭摆席   ·   距石埠 %d 米"%roundi(q.length())
			elif not court._plates.is_empty():
				_prompt.text = "糕点已入席   ·   到石埠归程钟旁存档"
			elif court._harvested:
				_prompt.text = "穿过九曲桥，入厅找右侧粉案"
			else:
				_prompt.text = "左前方荷缸可采莲   ·   也可随意游园"
			if q.length()>112 or chart.guide.goal!=0:
				_prompt.text = str(chart.guide.stations[chart.guide.goal].name)+"   ·   "+chart.guide.bearing(q)
				if q.length()>112 and chart.guide.goal==0:_prompt.text="沿石灯返园   ·   "+chart.guide.bearing(q)
		else:
			_prompt.text = ("A    " if pad else ("动手    " if touch else "E    "))+str(t.title)
			var story := court.nearby(island_position(),true)
			if not story.is_empty() and story.id!=t.id:
				_prompt.text += ("     Y 细看" if pad else ("     细看" if touch else "     F 细看"))+" · "+str(story.title)
			if t.id.begins_with("table_") and held>=0 and court._last_dish(t.i)>=0:
				_prompt.text += ("    左肩键收碟" if pad else ("    换碟收回" if touch else "    C 收碟"))
	_prompt.visible = _mode in ["walk","seat","view","dish"]
	_panel.visible = _mode in ["return","help"]
	if _mode=="return":
		_touch_bar.text = "向上    向下    取消    确认"
		var lines := ["保存并游园","保存并结束本地旅程","继续走走"]
		for j in lines.size():
			lines[j] = ("◆   " if j==_menu_choice else "      ")+lines[j]
		_panel.text = "归  程  钟\n\n"+"\n".join(lines)+"\n\n上下选择   E 或 A 确认   Esc 或 B 返回"
	elif _mode=="help":
		_touch_bar.text = "向上    向下    取消    确认"
		var choices := ["园图  Tab","续游  F9","保存  F5","时辰  T","雨水  R","细节  L","静音  M","换碟  C","环境 1","动作 2","音乐 3","单声 4"]
		for j in choices.size():
			if j==_help_choice:choices[j]="◆ "+choices[j]
		_panel.text = "镜花食府   ·   游园札记    %d / 13\n"%court._notes.count(true)
		_panel.text += "WASD 或左摇杆行走    Shift 或右肩键快走\n右键拖动或右摇杆看景    滚轮调远近\nE / A 动手    Q / X 借景    F / Y 细看或排席\nV 或按右摇杆看糕    C 或左肩键换碟    归程钟存退\n\n"
		for j in [0,4,8]:_panel.text += "      ".join(choices.slice(j,j+4))+"\n"
		_panel.text += "\n方向键选择   E 或 A 确认   Esc 或 B 返回"

func _clear_controls() -> void:
	_keys.clear()
	_fingers.clear()
	_dragged.clear()
	_left_finger = -1
	_touch_move = Vector2.ZERO
	_pad_move = Vector2.ZERO
	_pad_look = Vector2.ZERO
	_pad_run = false
	_pointer = false
	_map_hold = false
	_map_dragged = false
	_motion = Vector3.ZERO

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_clear_controls()

func _switch(kind: String) -> void:
	var leave_table := _mode=="seat" and kind!="seat"
	if leave_table:court.hide_preview()
	if is_instance_valid(_dish_view) and kind!="dish":
		_dish_view.hide()
		_dish_view.queue_free()
		_dish_view=null
		_feedback.hide()
	_clear_controls()
	_mode = kind
	if leave_table:_update_carry()
	if kind=="dish":
		_dish_view=Dish44.new()
		_touch_page.add_child(_dish_view)
		_dish_view.serve(court)
		_tip(court.library.terrain.craft[court._held][1],5.8)
	_update_hud()
	if _mode=="map":
		chart.present(walker.position,_yaw,_last_input)
	else:chart.hide()

func _look(delta: Vector2) -> void:
	_yaw = wrapf(_yaw-delta.x,-PI,PI)
	_pitch = clampf(_pitch-delta.y,-1.03,0.47)

func _input(event: InputEvent) -> void:
	if not ready_for_play:return
	if _mode=="map" and (event is InputEventMouseButton or event is InputEventMouseMotion):
		if event is InputEventMouseButton:
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				chart.scale_around(1.32 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.32,event.position)
			if event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					_map_press=event.position
					_map_hold=true
					_map_dragged=false
				else:
					if _map_hold and not _map_dragged:_map_tap(event.position)
					_map_hold=false
		elif _map_hold:
			_map_dragged=_map_dragged or event.position.distance_to(_map_press)>6
			if _map_dragged:chart.pan(-event.relative)
		return
	if event is InputEventKey:
		if event.echo:return
		_last_input = "键鼠"
		var k := int(event.physical_keycode if event.physical_keycode!=0 else event.keycode)
		_button(k,event.pressed)
	elif event is InputEventMouseMotion and _pointer and _mode=="walk":
		_look(event.relative*0.0031)
	elif event is InputEventMouseMotion and _pointer and _mode=="dish":
		_dish_view.orbit(event.relative*Vector2(.011,-.007))
	elif event is InputEventMouseButton:
		_last_input = "键鼠"
		if event.button_index==MOUSE_BUTTON_RIGHT:_pointer = event.pressed
		if event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:_button(KEY_E,true)
			if _mode=="walk":
				if event.button_index==MOUSE_BUTTON_WHEEL_UP:_distance = maxf(1.75,_distance-0.38)
				if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:_distance = minf(6.06,_distance+0.38)
	elif event is InputEventJoypadMotion:
		var x: float = event.axis_value if absf(event.axis_value)>0.18 else 0.0
		if x!=0:_last_input = "手柄"
		match event.axis:
			JOY_AXIS_LEFT_X:_pad_move.x = x
			JOY_AXIS_LEFT_Y:_pad_move.y = x
			JOY_AXIS_RIGHT_X:_pad_look.x = x
			JOY_AXIS_RIGHT_Y:_pad_look.y = x
	elif event is InputEventJoypadButton:
		_last_input = "手柄"
		var binds := {JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_START:KEY_H,JOY_BUTTON_RIGHT_STICK:KEY_V,
			JOY_BUTTON_Y:KEY_F,JOY_BUTTON_BACK:KEY_TAB,JOY_BUTTON_LEFT_SHOULDER:KEY_C,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER:_pad_run = event.pressed
		if binds.has(event.button_index):_button(binds[event.button_index],event.pressed)
	elif event is InputEventScreenTouch:
		_last_input = "触摸"
		_update_hud()
		if event.pressed:
			_fingers[event.index] = event.position
			if _left_finger<0 and event.position.x<_touch_page.size.x*0.5:_left_finger = event.index
		elif _fingers.has(event.index):
			var start: Vector2 = _fingers[event.index]
			_fingers.erase(event.index)
			if event.index==_left_finger:
				_touch_move = Vector2.ZERO
				_left_finger = -1
			if not event.canceled and not _dragged.has(event.index) and start.distance_to(event.position)<14.0:_touch_tap(event.position)
			_dragged.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var start: Vector2 = _fingers[event.index]
		if (start-event.position).length()>=14:_dragged[event.index] = true
		if _mode=="map":
			chart.pan(-event.relative)
		elif _mode=="dish":
			_dish_view.orbit(event.relative*Vector2(.011,-.007))
		elif event.index==_left_finger:
			_touch_move = ((event.position-start)/75.0).limit_length()
		elif _mode=="walk" and start.x>=_touch_page.size.x*0.5:
			_look(event.relative*0.004)

func _touch_tap(pos: Vector2) -> void:
	if _mode=="map":
		_map_tap(pos)
		return
	var key := KEY_Q if _mode=="dish" else KEY_E
	if _touch_head.visible and _touch_head.get_rect().has_point(pos):
		key = (KEY_TAB if pos.x<_touch_head.position.x+_touch_head.size.x*.5 else KEY_H) if _mode=="walk" else KEY_ESCAPE
	elif _touch_bar.visible and _touch_bar.get_rect().has_point(pos):
		var index := clampi(int((pos.x-_touch_bar.position.x)*4/_touch_bar.size.x),0,3)
		var items := [KEY_F,KEY_Q,KEY_C,KEY_E]
		if _mode=="walk" and _can_inspect():items[0]=KEY_V
		if _mode=="seat":items[2]=KEY_ESCAPE
		if _mode in ["return","help"]:items=[KEY_UP,KEY_DOWN,KEY_ESCAPE,KEY_E]
		key = items[index]
	elif _mode in ["return","help","seat"]:
		return
	_button(key,true)
	_button(key,false)

func _map_tap(p:Vector2) -> void:
	var k:=chart.click_at(p)
	if k!=0:
		_button(k,true)
		_button(k,false)

func _button(k: int, pressed: bool) -> void:
	if k in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SHIFT]:
		_keys[k] = pressed
	if not pressed:return
	if k==KEY_ESCAPE or k==KEY_H:
		_switch("help" if _mode=="walk" else "walk")
		return
	if k==KEY_TAB and _mode in ["map","walk"]:
		_switch("map" if _mode=="walk" else "walk")
		return
	if _mode=="map":
		chart.key(k)
		return
	if _mode=="help":
		var stride:=1 if _last_input=="触摸" else 4
		if k in [KEY_DOWN,KEY_S]:_help_choice=posmod(_help_choice+stride,12)
		if k in [KEY_UP,KEY_W]:_help_choice=posmod(_help_choice-stride,12)
		if k in [KEY_RIGHT,KEY_D]:_help_choice = posmod(_help_choice+1,12)
		if k in [KEY_LEFT,KEY_A]:_help_choice = posmod(_help_choice-1,12)
		if k in [KEY_E,KEY_ENTER]:
			var selected:int = [KEY_TAB,KEY_F9,KEY_F5,KEY_T,KEY_R,KEY_L,KEY_M,KEY_C,KEY_1,KEY_2,KEY_3,KEY_4][_help_choice]
			_switch("walk")
			_button(selected,true)
		_update_hud()
		return
	if _mode=="return":
		if k in [KEY_DOWN,KEY_S]:_menu_choice = posmod(_menu_choice+1,3)
		if k in [KEY_UP,KEY_W]:_menu_choice = posmod(_menu_choice-1,3)
		if k in [KEY_E,KEY_ENTER]:
			if _menu_choice==2:_switch("walk")
			elif save_trip():
				if _menu_choice==1:get_tree().quit()
				else:_switch("walk")
		_update_hud()
		return
	if _mode=="seat":
		if k==KEY_F:
			_plate_pos = court.line_up() if _plate_table==District.HOME else court.propose(_plate_table)
			_preview()
		if k==KEY_Q:
			_plate_turn = posmod(_plate_turn+1,8)
			_preview()
		if k in [KEY_E,KEY_ENTER]:
			var error := court.place_plate(island_position(),_plate_table,_plate_pos,_plate_turn)
			if error.is_empty():
				last_action = "place"
				_switch("walk")
				var home := 0
				for dish in court._plates:
					if int(dish.table)==District.HOME:home+=1
				_tip("八味围成一朵花。莲子说「这下，一个也没少。」" if home==8 else "席灯亮了。莲子说「给下一位留个位置。」")
				_cue("complete" if home==8 else "place")
			else:_tip(error)
		return
	if _mode=="view":
		if k in [KEY_E,KEY_Q,KEY_ENTER]:_switch("walk")
		return
	if _mode=="dish":
		if k==KEY_Q:_dish_view.magnify()
		elif k in [KEY_E,KEY_V,KEY_ENTER]:_switch("walk")
		return
	match k:
		KEY_E,KEY_ENTER:_act()
		KEY_Q:_borrow()
		KEY_V:
			if court._held>=0:_switch("dish")
			else:_tip("做好一碟糕，再从笼中捧出来看")
		KEY_F:
			var result := court.read_story(island_position())
			last_action = result.kind
			_tip(result.text,5.1)
			_cue(last_action)
		KEY_C:
			if court.collect_from_table(island_position()) or court.cycle_carry():
				_update_carry()
				_tip("捧出"+str(court.library.terrain.courts[court._held].flavor)+"糕")
				_cue("take")
			else:_tip("笼中暂无别的糕点")
		KEY_T:
			var n := court.display.night
			court.set_night(0.54 if n<0.2 else (1.0 if n<0.95 else 0.0))
			_weather()
			_tip("日影移墙" if court.display.night<0.2 else ("暮色入园" if court.display.night<0.95 else "月照花窗"))
		KEY_R:
			court.set_rain(1.0-court.display.wet)
			_weather()
			_tip("荷池落雨" if court.display.wet>0.5 else "雨歇")
		KEY_L:
			court.set_low_detail(not court.display.low)
			_weather()
			_update_carry()
			_tip("轻量细节" if court.display.low else "完整细节")
		KEY_F5:save_trip()
		KEY_F9:load_trip()
		KEY_M:
			court.sound.set_muted(not court.sound.muted)
			_tip("本区静音" if court.sound.muted else "恢复本区声音")
		KEY_1,KEY_2,KEY_3:_tip(court.sound.adjust(k-KEY_1))
		KEY_4:
			court.sound.toggle_mono()
			_tip("单声道试听" if court.sound.mono else "恢复空间定位")
	_update_hud()

func _preview() -> void:
	_preview_error = court.preview(_plate_table,_plate_pos,_plate_turn)
	_update_hud()

func _act() -> void:
	var result := court.interact(island_position())
	last_action = result.kind
	_tip(result.text)
	_cue(last_action)
	match last_action:
		"return":
			_menu_choice = 0
			_switch("return")
		"arrange":
			_plate_table = result.table
			_plate_turn = 0
			_plate_pos = court.propose(_plate_table)
			_switch("seat")
			_preview()
		"turn":
			var dir: Vector3 = result.dir
			_yaw = atan2(-dir.x,-dir.z)
			chart.guide.select(0)
			_clear_controls()
	_update_carry()

func _can_inspect() -> bool:
	return court._held>=0 and court.nearby(island_position(),true).is_empty()

func _update_carry() -> void:
	if is_instance_valid(_held_cake):
		_held_cake.hide()
		_held_cake.queue_free()
		_held_cake = null
	if court._held<0 or _mode=="seat":return
	_held_cake = MeshInstance3D.new()
	_held_cake.name = "44_随行糕碟"
	_held_cake.mesh = court.library.form("44_cake",1 if court.display.low else 0)
	_held_cake.material_override = court.library.colors[court._held]
	court.trim_cake(_held_cake,court._held)
	# 未接外部手骨时收进食笼。独立演示仍可用 V 端详同一档糕碟和配料。
	if is_instance_valid(_grip) and _body_socket.is_ancestor_of(_grip):
		_grip.add_child(_held_cake)
		_held_cake.position=-District.Ground.vec(court.library.catalog["44_cake"].sockets["捧碟"][0])
	else:
		walker.add_child(_held_cake)
		_held_cake.hide()

func _borrow() -> void:
	var dist := 3.14
	var index := -1
	for i in court.vistas.size():
		var point := District.Ground.vec(court.vistas[i].pos)
		var d := point.distance_to(walker.position+Vector3.UP*1.52)
		if d<dist:
			index = i
			dist = d
	if index<0:
		_tip("到花窗内侧或外侧，沿窗棂借景")
		return
	_view_index = index
	_switch("view")

func _axis(plus: int,minus: int) -> float:
	return float(_keys.get(plus,false))-float(_keys.get(minus,false))

func _physics_process(delta: float) -> void:
	if not ready_for_play:return
	var control := Vector2(_axis(KEY_D,KEY_A),_axis(KEY_S,KEY_W))+_pad_move+_touch_move
	var arrows := Vector2(_axis(KEY_RIGHT,KEY_LEFT),_axis(KEY_DOWN,KEY_UP))
	if _mode=="walk":
		_look((arrows+_pad_look)*delta*1.94)
		var dir := Vector3(control.x,0,control.y).limit_length().rotated(Vector3.UP,_yaw)
		var sprint: bool = _keys.get(KEY_SHIFT,false) or _pad_run
		_motion = _motion.move_toward(dir*(RUN if sprint else WALK),delta*(25.6 if dir.length_squared()>0.0 else 35.0))
		if _motion.length_squared()>0.00001:
			var moved:=advance(_motion*minf(delta,0.08))
			court.sound.move(walker.position,moved,court.under_roof(walker.position))
			_body_socket.rotation.y = lerp_angle(_body_socket.rotation.y,atan2(-_motion.x,-_motion.z),minf(1,delta*15))
	elif _mode=="dish":
		var spin:Vector2=(arrows+_pad_look+control).limit_length()
		if spin.length_squared()>.01:_dish_view.orbit(spin*Vector2(2.6,1.1)*delta)
	elif _mode=="seat" and (control+arrows).length_squared()>0.01:
		_plate_pos = (_plate_pos+(control+arrows).limit_length()*delta*0.61).clamp(Vector2(-0.78,-0.35),Vector2(0.81,0.35))
		_preview()
	elif _mode=="map" and (control+arrows).length_squared()>.01:
		chart.pan((control+arrows).limit_length()*delta*453.0)
	_update_camera(delta)
	_message_timer -= delta
	if _message_timer<=0 and _mode!="seat":_feedback.hide()
	_refresh_timer -= delta
	if _refresh_timer<=0.0:
		_refresh_timer = 0.12
		_update_hud()

## 输入与无窗口回归共用这一步。小步检查脚下支承，再让物理胶囊扫过相同位移。
func advance(offset: Vector3) -> float:
	offset.y = 0.0
	if not offset.is_finite() or offset.is_zero_approx():return 0.0
	var start := walker.position
	var slices := maxi(1,ceili(offset.length()/0.205))
	var step := offset/float(slices)
	for i in slices:
		if _try_step(step):continue
		if not (_try_step(Vector3(step.x,0,0)) or _try_step(Vector3(0,0,step.z))):break
	court.set_focus(island_position())
	return start.distance_to(walker.position)

func _try_step(step: Vector3) -> bool:
	if step.length_squared()<0.0000001:return false
	var desired := walker.position+step
	if court.in_swing(desired):return false
	var y := court.surface.walkable(desired)
	if not is_finite(y):return false
	desired.y = y
	var delta := desired-walker.position
	if walker.move_and_collide(delta,true,0.0015)!=null:return false
	walker.move_and_collide(delta,false,0.0015)
	return true

func _update_camera(dt: float) -> void:
	if _mode=="dish":
		_body_socket.visible=false
		return
	if _mode=="view":
		_body_socket.visible=false
		var view: Dictionary = court.vistas[_view_index]
		lens.position = District.Ground.vec(view.pos)
		lens.look_at(START+District.Ground.vec(view.target))
		return
	if _mode=="seat":
		_body_socket.visible=false
		var table: Dictionary = court.display.marks[District._table(_plate_table)]
		var pose := court.display.transform_for(table)
		lens.position = pose*Vector3(0,2.539,1.091)
		lens.look_at(START+pose*Vector3(0,0.795,0))
		return
	var subject := walker.position+Vector3.UP*1.52
	var b := Basis(Vector3.UP,_yaw)*Basis(Vector3.RIGHT,_pitch)
	var wanted := b.z*_distance
	var reach := _distance
	if dt>0.0:
		var space := get_world_3d().direct_space_state
		_camera_query.transform=Transform3D(Basis.IDENTITY,START+subject)
		_camera_query.motion=wanted
		var fractions:=space.cast_motion(_camera_query)
		if fractions.size()==2 and fractions[0]<1.0:
			reach=minf(reach,maxf(.126,_distance*fractions[0]-.046))
		for side in [Vector3.ZERO,b.x*0.128,-b.x*0.128]:
			var a: Vector3 = START+subject+side
			var ray := PhysicsRayQueryParameters3D.create(a,a+wanted,5)
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():reach = minf(reach,maxf(0.126,a.distance_to(hit.position)-0.184))
	_arm = reach if reach<_arm or dt<=0 else lerpf(_arm,reach,1-exp(-8.5*dt))
	_body_socket.visible=_arm>.725
	lens.transform = Transform3D(b,subject+b.z*_arm)

func _record_path(bank: int) -> String:
	return _save_prefix+"_"+str(bank)+".json"

func _read_bank(bank: int) -> Dictionary:
	var path := _record_path(bank)
	if not FileAccess.file_exists(path):return {"error":"缺档"}
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>49152:return {"error":"隔离档不可读"}
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK:return {"error":"外层 JSON 破损"}
	var envelope: Variant = parser.data
	if typeof(envelope)!=TYPE_DICTIONARY or typeof(envelope.get("data"))!=TYPE_STRING or typeof(envelope.get("sha256"))!=TYPE_STRING:return {"error":"缺校验字段"}
	var text: String = envelope.data
	if text.sha256_text()!=envelope.sha256:return {"error":"摘要不符"}
	if parser.parse(text)!=OK:return {"error":"内容破损"}
	var row: Variant = parser.data
	if typeof(row)!=TYPE_DICTIONARY or typeof(row.get("state"))!=TYPE_DICTIONARY:return {"error":"缺 state"}
	var error := District.validate_state(row.state)
	if not error.is_empty():return {"error":error}
	if not District._whole(row.get("serial"),1,2000000000):return {"error":"serial 无效"}
	if not District._number(row.get("yaw")) or absf(row.yaw)>TAU or typeof(row.get("p"))!=TYPE_ARRAY or row.p.size()!=3:return {"error":"视角或坐标无效"}
	for a in row.p:
		if not District._number(a) or absf(float(a))>2048.0:return {"error":"坐标越界"}
	var p := District.Ground.vec(row.p)
	error=court.saved_stance(p,row.state)
	if not error.is_empty():return {"error":error}
	return row

func _newer(a: Dictionary,b: Dictionary) -> int:
	return 1 if int(b.get("serial",0))>int(a.get("serial",0)) else 0

func save_trip() -> bool:
	var concern:=court.saved_stance(walker.position,court.snapshot())
	if not concern.is_empty():
		_tip("请在稳妥处再存   ·   "+concern)
		return false
	var banks := [_read_bank(0),_read_bank(1)]
	var latest := _newer(banks[0],banks[1])
	var index := 1-latest if not banks[latest].has("error") else 0
	var p := walker.position
	var serial := int(banks[latest].get("serial",0))+1
	var text := JSON.stringify({"serial":serial,"p":[p.x,p.y,p.z],"yaw":_yaw,"state":court.snapshot()},"",true,true)
	var file := FileAccess.open(_record_path(index),FileAccess.WRITE)
	if file==null:
		_tip("隔离档写入失败，仍可继续游园")
		return false
	file.store_string(JSON.stringify({"data":text,"sha256":text.sha256_text()}))
	file.close()
	var verified := _read_bank(index)
	if verified.get("serial",0)!=serial:
		_tip("写入复核失败，上一份记录保留")
		return false
	_tip("已保存本地旅程   ·   F9 续游")
	return true

func load_trip() -> bool:
	var banks := [_read_bank(0),_read_bank(1)]
	var latest := _newer(banks[0],banks[1])
	var record: Dictionary = banks[latest]
	if record.has("error"):
		_tip("本地没有记录，继续新旅程" if banks[0].error=="缺档" and banks[1].error=="缺档" else "未改动当前旅程   ·   "+str(banks[0].error)+" / "+str(banks[1].error))
		return false
	court.restore(record.state)
	if not court.last_error.is_empty():
		_tip("读档失败   ·   "+court.last_error)
		return false
	var q := District.Ground.vec(record.p)
	walker.position = q
	walker.reset_physics_interpolation()
	_yaw = record.yaw
	court.set_focus(island_position())
	_switch("walk")
	_weather()
	_update_carry()
	_update_camera(0.0)
	var other: Dictionary = banks[1-latest]
	_tip("已恢复上一份可用记录   ·   "+str(other.error) if other.has("error") and other.error!="缺档" else "莲香还在，继续游园")
	return true
