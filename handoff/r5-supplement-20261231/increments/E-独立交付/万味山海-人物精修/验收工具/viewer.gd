extends SceneTree
## Interactive local viewer. Uses the live harbor scene's imported rigs, lighting and faces.
const STUDIO=preload("res://voyage/studio.gd")
const LIST=[3,7,13,14,0,1,2,4,5,6,8,9,10,11,12]
const HEAD=[1.62,1.50,1.67,1.57,1.38,1.34,1.31,1.41,1.27,1.48,1.44,1.25,1.46,1.35]
const VIEWS=["晴昼", "薄暮", "夜航", "晨雾", "阵雨"]
var game
var guests
var camera:Camera3D
var space
var background_button:Button
var studio_names:=["青瓷","宣纸","月色"]
var panel:CanvasLayer
var title:Label
var place:Label
var weather_button:Button
var pose_button:Button
var caption:Label
var words_line:Label
var auto_reply:=-1.
var second_line:=false
var sky:=0
var idx:=0
var current:=3
var target:=3
var heading:=0.0
var angle:=.13
var distance:=3.12
var distance_target:=3.12
var tilt:=.015
var drag:=false
var ready_actor:=false
var loading_for:=0.
var qa:=false
var folder:=""
var errors:=0
var last_time:=0
var busy:=false

func _initialize() -> void:
    init_scene.call_deferred()

func put_label(parent:Node,text:String,size:int,col:String,brush:=false) -> Label:
    var l:=Label.new()
    l.text=text
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.add_theme_color_override("font_color",Color(col))
    l.add_theme_font_size_override("font_size",size)
    if brush: l.add_theme_font_override("font",load("res://voyage/art/MaShanZheng-Regular.ttf"))
    l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    parent.add_child(l)
    return l

func plate(col:String,edge:String,padding:int,roundness:=8) -> StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=Color(col)
    s.border_color=Color(edge)
    s.set_border_width_all(1)
    s.set_corner_radius_all(roundness)
    s.content_margin_left=padding
    s.content_margin_right=padding
    s.content_margin_top=8
    s.content_margin_bottom=8
    return s

func choice(parent:Control,text:String,action:Callable,accent:=false) -> Button:
    var b:=Button.new()
    b.text=text
    b.custom_minimum_size=Vector2(100,41)
    b.focus_mode=Control.FOCUS_NONE
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    b.add_theme_font_size_override("font_size",16)
    b.add_theme_color_override("font_color",Color("122e31" if accent else "f6ecd8"))
    b.add_theme_color_override("font_hover_color",Color("f9f6e8"))
    b.add_theme_color_override("font_pressed_color",Color("ffffff"))
    b.add_theme_stylebox_override("normal",plate("e9c98a" if accent else "193c40e9","d8bd82" if accent else "47706a",14))
    b.add_theme_stylebox_override("hover",plate("28615e","aed9c5",14))
    b.add_theme_stylebox_override("pressed",plate("0d3438","edcb88",14))
    b.pressed.connect(action)
    parent.add_child(b)
    return b

func layout() -> void:
    panel=CanvasLayer.new()
    panel.layer=99
    root.add_child(panel)
    var top:=PanelContainer.new()
    panel.add_child(top)
    top.position=Vector2(24,24)
    top.mouse_filter=Control.MOUSE_FILTER_IGNORE
    top.add_theme_stylebox_override("panel",plate("0d272be8","a29371b0",19,10))
    var words:=VBoxContainer.new()
    words.mouse_filter=Control.MOUSE_FILTER_IGNORE
    words.add_theme_constant_override("separation",1)
    top.add_child(words)
    place=put_label(words,"",14,"e5c482")
    title=put_label(words,"",34,"fdf2dd",true)
    var align:=CenterContainer.new()
    panel.add_child(align)
    align.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    align.offset_top=-112
    align.offset_bottom=-12
    align.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var bottom:=VBoxContainer.new()
    align.add_child(bottom)
    bottom.add_theme_constant_override("separation",6)
    var bar:=PanelContainer.new()
    bar.add_theme_stylebox_override("panel",plate("10292cee","bba36d70",9,13))
    bottom.add_child(bar)
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    bar.add_child(row)
    choice(row,"‹  上一位",switch_by.bind(-1))
    choice(row,"下一位  ›",switch_by.bind(1),true)
    pose_button=choice(row,"全身  F",toggle_zoom)
    background_button=choice(row,"素景  G",toggle_studio)
    weather_button=choice(row,"晴昼  N",change_weather)
    choice(row,"问候  Q",wave)
    choice(row,"跟随  T",switch_tracking)
    choice(row,"复位  R",reset_camera)
    words_line=put_label(panel,"",21,"fff5d6")
    words_line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    words_line.offset_top=22.
    words_line.offset_bottom=57.
    words_line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    words_line.add_theme_constant_override("outline_size",7)
    words_line.add_theme_color_override("font_outline_color",Color("0d2632ed"))
    caption=put_label(bottom,"拖动环视    ·    滚轮缩放    ·    ← → 换人    ·    H 隐藏界面    ·    Esc 退出",15,"fff9ed")
    caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    caption.add_theme_constant_override("outline_size",5)
    caption.add_theme_color_override("font_outline_color",Color("0c292dcf"))

func init_scene() -> void:
    var args:=OS.get_cmdline_user_args()
    qa=not args.is_empty() and args[0]=="review"
    if qa:
        folder=args[1]
        root.unfocusable=true
        root.position=Vector2i(-8000,-8000)
    if not OS.get_user_data_dir().replace("\\","/").contains("/万味山海-人物精修-试玩/"):
        push_error("人物预览须由独立入口打开")
        quit(2)
        return
    root.title="万味山海   ·   灯穗港来客"
    set_meta("voyage_test_save","user://journey_test_portrait_viewer.cfg")
    game=load("res://voyage/harbor.tscn").instantiate()
    root.add_child(game)
    game.chart.hidden_hud=true
    game.chart.help=false
    game.set_process(false)
    game.set_physics_process(false)
    game.set_process_unhandled_input(false)
    game.set_process_input(false)
    guests=game.neighbors
    camera=game.eye
    root.msaa_3d=Viewport.MSAA_4X
    space=STUDIO.new()
    root.add_child(space)
    space.setup(camera)
    layout()
    root.window_input.connect(on_event)
    last_time=Time.get_ticks_usec()
    process_frame.connect(frame)
    change_character(0)
    toggle_studio()
    if qa: validate.call_deferred()

func locate() -> void:
    var origin:Vector3=guests.feet[current]
    var h:float=[1.640,1.572,1.755,1.680,1.536,1.500,1.475,1.585,1.458,1.665,1.625,1.396,1.564,1.530][current]
    var full:=smoothstep(1.07,2.70,distance)
    var target_position:=origin+Vector3.UP*(lerpf(h-.067,h*.556-.099,full)+tilt)
    var radius:float=distance*(1.35 if space.running else 1.)
    var sideways:=wrapf(angle,-PI,PI)
    if not space.running and current in [2,3] and absf(sideways)>1.75:
        radius=minf(distance,lerpf(2.67,1.36,smoothstep(1.75,2.6,absf(sideways))))
    camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(23.7))*distance/radius))
    camera.position=target_position+Vector3.BACK.rotated(Vector3.UP,heading+angle)*radius+Vector3.UP*.044
    camera.look_at(target_position)
    if space.running: space.global_rotation.y=heading+angle
    guests.preview_guest=current
    guests.preview_yaw=wrapf(angle,-PI,PI)
    pose_button.text="近景  F" if distance_target>=1.96 else "全身  F"

func change_character(value:int) -> void:
    idx=posmod(value,LIST.size())
    target=LIST[idx]
    guests.talking=-1
    auto_reply=-1.
    second_line=false
    current=mini(target,13)
    ready_actor=false
    loading_for=0.
    game.winter=target!=14
    var name_text:String=guests.NAMES[current]
    if current==13: name_text+=" · "+("冬装" if game.winter else "双髻红裙")
    title.text=name_text
    place.text="%02d / 15    ·    %s"%[idx+1,guests.PLACES[current]]
    var origin:Vector3=guests.feet[current]
    heading=guests.FACING[current]
    var mark:=origin+Vector3.BACK.rotated(Vector3.UP,heading)*2.04
    mark.y=game.island.floor_height(mark)
    game._place(mark,game.WALK,heading,-.13)
    game._update_camera(1.)
    game._apply_sky(sky)
    angle=.13
    tilt=.015
    locate()

func switch_by(step:int) -> void:
    change_character(idx+step)

func toggle_zoom() -> void:
    distance_target=1.06 if distance_target>=1.96 else 3.12
    tilt=.015

func change_weather() -> void:
    if space.running:
        space.preset(space.index+1)
        weather_button.text=studio_names[space.index]+"  N"
        return
    sky=(sky+1)%VIEWS.size()
    weather_button.text=VIEWS[sky]+"  N"
    game._apply_sky(sky)

func toggle_studio() -> void:
    if space.running:
        space.hide_space()
        background_button.text="素景  G"
        weather_button.text=VIEWS[sky]+"  N"
        game._apply_sky(sky)
    else:
        space.open()
        if ready_actor and guests.live.has(current): space.feature(guests.live[current].node)
        background_button.text="港口  G"
        weather_button.text=studio_names[space.index]+"  N"
    locate()

func reset_camera() -> void:
    angle=.13
    tilt=.015
    distance_target=3.12

func switch_tracking() -> void:
    guests.preview_track=not guests.preview_track
    var button_node:=panel.find_children("*","Button",true,false)
    for item:Button in button_node:
        if item.text.ends_with("  T"): item.text=("跟随" if guests.preview_track else "定向")+"  T"

func wave() -> void:
    if not ready_actor or not guests.live.has(current): return
    var anim:AnimationPlayer=guests.live[current].anim
    auto_reply=-1.
    guests.talking=current
    guests.until=game.running_time+4.3
    guests.spoken=guests.AGAIN[current] if second_line else guests.SAY[current]
    second_line=not second_line
    anim.clear_queue()
    anim.play("greet",.18)
    anim.seek(0.,true)
    anim.set_blend_time("greet","idle",.28)
    anim.queue("idle")

func frame() -> void:
    if busy or not is_instance_valid(game): return
    var now:=Time.get_ticks_usec()
    var dt:=clampf(float(now-last_time)/1000000.,.0001,.1)
    last_time=now
    game.running_time+=dt
    if not ready_actor:
        loading_for+=dt
        if guests.live.has(current) and guests.live[current].file==guests.asset(current):
            ready_actor=true
            if not qa: auto_reply=game.running_time+.84
            if space.running: space.feature(guests.live[current].node)
            print("VIEW ",guests.asset(current).get_file()," loaded")
        elif loading_for>8.:
            place.text="暂未载入，请切换人物重试"
    if auto_reply>0. and game.running_time>=auto_reply: wave()
    words_line.text=guests.spoken if guests.talking==current and guests.until>game.running_time else ""
    distance=lerpf(distance,distance_target,1.-exp(-dt*11.))
    locate()

func on_event(e:InputEvent) -> void:
    if busy: return
    if e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_LEFT,KEY_A: switch_by(-1)
            KEY_RIGHT,KEY_D: switch_by(1)
            KEY_G: toggle_studio()
            KEY_N: change_weather()
            KEY_F: toggle_zoom()
            KEY_R: reset_camera()
            KEY_T: switch_tracking()
            KEY_Q,KEY_SPACE: wave()
            KEY_H: panel.visible=not panel.visible
            KEY_ESCAPE: quit()
    if e is InputEventMouseButton:
        if e.button_index==MOUSE_BUTTON_LEFT:
            drag=e.pressed and (not panel.visible or e.position.y<root.get_visible_rect().size.y-112.)
        if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            distance_target=clampf(distance_target+(-.12 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .12),.68,3.3)
    if e is InputEventMouseMotion and drag and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
        angle=wrapf(angle-e.relative.x*.009,-PI,PI)
        tilt=clampf(tilt+e.relative.y*.0012,-.48,.28)

func wait_actor() -> bool:
    for f in 380:
        if ready_actor: return true
        await process_frame
    return false

func button(code:Key) -> void:
    var e:=InputEventKey.new()
    e.keycode=code
    e.pressed=true
    on_event(e)

func visible_pixels() -> int:
    var img:=root.get_texture().get_image()
    var w:=img.get_width()
    var h:=img.get_height()
    var found:=0
    for x in range(int(w*.39),int(w*.61),4):
        for y in range(int(h*.24),int(h*.75),4):
            var a:=img.get_pixel(x,y)
            var b:=img.get_pixel(x+4,y)
            if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.095:found+=1
    return found

func validate() -> void:
    for k in LIST.size():
        if k>0: button(KEY_RIGHT)
        if not await wait_actor():
            errors+=1
            push_error("未装载 "+str(k))
            continue
        if not guests.live[current].node.visible or guests.live[current].file!=guests.asset(current): errors+=1
        for i in 4: await RenderingServer.frame_post_draw
        var hits:=visible_pixels()
        print("VISIBILITY ",k," ",hits)
        if hits<112:
            print("MISSING ACTOR ",k)
            errors+=1
        if k==0 or k==3:
            if not space.running or space.hero!=guests.live[current].node: errors+=1
            root.get_texture().get_image().save_jpg(folder.path_join("viewer-full-"+str(k)+".jpg"),.96)
            button(KEY_T)
            if guests.preview_track: errors+=1
            button(KEY_T)
            if not guests.preview_track: errors+=1
            button(KEY_Q)
            await process_frame
            if guests.live[current].anim.current_animation!="greet": errors+=1
            button(KEY_N)
            button(KEY_F)
            if distance_target>1.3: errors+=1
            for f in 14: await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_jpg(folder.path_join("viewer-"+str(k)+".jpg"),.96)
            button(KEY_G)
            if space.running or camera.cull_mask==space.LAYER: errors+=1
            button(KEY_N)
            for f in 5: await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_jpg(folder.path_join("viewer-pier-"+str(k)+".jpg"),.96)
            button(KEY_G)
            button(KEY_H)
            if panel.visible: errors+=1
            button(KEY_H)
            button(KEY_R)
            for f in 11: await RenderingServer.frame_post_draw
        if k==3 and not guests.live[current].file.ends_with("_spring.glb"): errors+=1
    button(KEY_RIGHT)
    if idx!=0 or not await wait_actor(): errors+=1
    button(KEY_LEFT)
    if idx!=14 or not await wait_actor(): errors+=1
    if FileAccess.file_exists(game.save_path): errors+=1
    busy=true
    space.hide_space()
    space.queue_free()
    game.queue_free()
    await create_timer(.34).timeout
    print("VIEWER ","PASS" if not errors else "FAIL"," styles=15 errors=",errors)
    quit(int(errors!=0))
