extends Control
## 在独立场景直接打开 GLB，不扫描或导入主游戏目录。
const FacialResponse = preload("res://expression.gd")
const Attention = preload("res://attention.gd")
const KEYS = ["youtiao","hongshu","guokui","zongzi","lvdou","taohua","ciba","guihua","tangyuan","hetao","xueli","tuanzi","tangou","tanghulu_winter","tanghulu_spring"]
const NAMES = ["油条","烤红薯","锅盔烧饼","粽叶粽","绿豆糕","桃花酥","红糖糍粑","桂花糕","芝麻汤圆","红枣核桃","冰糖雪梨","抹茶团子","桂花糖藕","糖葫芦 · 冬装","糖葫芦 · 双髻红裙"]
const GROUPS = "aaaabbbbcccccdd"
const MOODS = ["晴昼","逆光","夜灯","阴天"]
const VIEWS = ["正面","左前","右前","侧面","背面"]
const ANGLES = [0.,-36.,36.,90.,180.]
const MINT = Color("91e6ca")
const BLUE = Color("9ec6ee")
const INK = Color("eef7fa")
const MUTED = Color("a4bdc9")
const CORE = ["head","chest","neck","spine"]
const EYES = ["iris.L","iris.R","lipUp","lipDown"]
var root_dir: String
var group_root: String
var actor_index:=13
var lighting:=0
var compare_mode:=0
var active_mode:=0
const MODES=["模型","追视与口型","近景受光"]
var view:=0
var face_view:=true
var high:=false
var auto_aim:=true
var paused:=false
var audit:=false
var busy:=false
var t:=0.
var reply:=-1.
var status_label:Label
var title_label:Label
var note:Label
var stages:Array[Dictionary]=[]
var menu:OptionButton
var labels:Array[Label]=[]
var captions:Array[Label]=[]
var switches:Dictionary={}
var equal_files:=false
var font_face:SystemFont
var error_count:=0
var probes:Array[Dictionary]=[]

func _ready() -> void:
    root_dir=OS.get_environment("WANWEI_REVIEW_SOURCE").replace("\\","/")
    group_root=ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
    audit="--audit" in OS.get_cmdline_user_args()
    var key:=OS.get_environment("WANWEI_REVIEW_ACTOR")
    if key in KEYS: actor_index=KEYS.find(key)
    font_face=SystemFont.new()
    font_face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Segoe UI"])
    compare_mode=clampi(OS.get_environment("WANWEI_REVIEW_MODE").to_int(),0,MODES.size()-1)
    _ui()
    if not root_dir.is_absolute_path() or not FileAccess.file_exists(root_dir.path_join("jobs/01_assembly/project/voyage/neighbors.gd")):
        _fail("找不到项目角色目录，请从本机启动文件进入。")
        if audit: get_tree().quit(1)
        return
    _load_pair(actor_index)
    if audit: _exercise.call_deferred()

func _text(parent:Node,txt:String,at:Vector2,box:Vector2,fs:int,tint:Color=INK) -> Label:
    var l:=Label.new()
    l.position=at
    l.size=box
    l.text=txt
    l.clip_text=true
    l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_override("font",font_face)
    l.add_theme_font_size_override("font_size",fs)
    l.add_theme_color_override("font_color",tint)
    parent.add_child(l)
    return l

func _box(bg:Color,border:Color) -> StyleBoxFlat:
    var theme_box:=StyleBoxFlat.new()
    theme_box.bg_color=bg
    theme_box.border_color=border
    theme_box.set_border_width_all(1)
    theme_box.set_corner_radius_all(7)
    theme_box.content_margin_left=12
    theme_box.content_margin_right=12
    return theme_box

func _style(b:BaseButton) -> void:
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_override("font",font_face)
    b.add_theme_font_size_override("font_size",16)
    b.add_theme_color_override("font_color",INK)
    b.add_theme_color_override("font_hover_color",MINT)
    b.add_theme_stylebox_override("normal",_box(Color("192e3a"),Color("34505e")))
    b.add_theme_stylebox_override("hover",_box(Color("234353"),Color("629c9b")))
    b.add_theme_stylebox_override("pressed",_box(Color("19483f"),MINT))

func _button(id:String,txt:String,x:int,y:int,w:int,callback:Callable) -> void:
    var b:=Button.new()
    b.text=txt
    b.position=Vector2(x,y)
    b.size=Vector2(w,42)
    _style(b)
    b.pressed.connect(callback)
    add_child(b)
    switches[id]=b

func _ui() -> void:
    _text(self,"万味山海     /     人物验收台",Vector2(32,13),Vector2(500,26),16,MINT)
    title_label=_text(self,"加载角色…",Vector2(30,39),Vector2(500,44),29)
    _button("mode","Tab  模型",335,27,219,_change_mode)
    _button("previous","‹  上一位",580,27,106,_cycle.bind(-1))
    menu=OptionButton.new()
    menu.position=Vector2(697,27)
    menu.size=Vector2(265,42)
    _style(menu)
    var pop:=menu.get_popup()
    pop.add_theme_font_override("font",font_face)
    pop.add_theme_font_size_override("font_size",17)
    for label in NAMES:menu.add_item(label)
    menu.item_selected.connect(_load_pair)
    add_child(menu)
    _button("next","下一位  ›",973,27,106,_cycle.bind(1))
    _button("outfit","V   糖葫芦换装",1090,27,160,_toggle_outfit)
    for side in 2:
        var x:=30+side*616
        var panel:=Panel.new()
        panel.position=Vector2(x,94)
        panel.size=Vector2(604,560)
        panel.add_theme_stylebox_override("panel",_box(Color("152936"),Color("34505b")))
        add_child(panel)
        labels.append(_text(panel,"",Vector2(16,4),Vector2(580,40),18,BLUE if side==0 else MINT))
        var holder:=SubViewportContainer.new()
        holder.position=Vector2(2,48)
        holder.size=Vector2(600,468)
        holder.stretch=true
        holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
        panel.add_child(holder)
        var vp:=SubViewport.new()
        vp.size=Vector2i(600,468)
        vp.own_world_3d=true
        vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
        holder.add_child(vp)
        captions.append(_text(panel,"",Vector2(16,518),Vector2(572,38),15,MUTED))
        stages.append(_stage(vp))
    _button("face","",30,673,139,_change_focus)
    _button("angle","",179,673,137,_change_view)
    _button("sky","",326,673,137,_change_lighting)
    _button("quality","",473,673,157,_change_detail)
    _button("talk","Q  问候",640,673,136,_greet)
    _button("look","",786,673,155,_change_aim)
    _button("pause","",951,673,137,_pause)
    _button("step","→  单帧",1098,673,152,_step)
    status_label=_text(self,"",Vector2(32,724),Vector2(1217,30),16,MINT)
    note=_text(self,"独立同机位对照    ·    只读角色源件    ·    灯光为验收台预设，实际游戏画面与性能另验。",Vector2(32,756),Vector2(1217,29),14,MUTED)

func _stage(vp:SubViewport) -> Dictionary:
    var root:=Node3D.new()
    vp.add_child(root)
    var backdrop:=WorldEnvironment.new()
    var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    backdrop.environment=env
    root.add_child(backdrop)
    var cam:=Camera3D.new()
    root.add_child(cam)
    cam.current=true
    cam.near=.025
    cam.far=25.
    var ground:=MeshInstance3D.new()
    var base:=CylinderMesh.new()
    base.top_radius=.96
    base.bottom_radius=.98
    base.height=.052
    base.radial_segments=72
    ground.mesh=base
    ground.position.y=-.026
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color("476274")
    mat.roughness=.76
    ground.material_override=mat
    root.add_child(ground)
    var key:=DirectionalLight3D.new()
    var rim:=DirectionalLight3D.new()
    root.add_child(key)
    root.add_child(rim)
    var soft:=OmniLight3D.new()
    soft.light_color=Color("ffddad")
    soft.omni_range=1.85
    soft.omni_attenuation=1.6
    soft.light_specular=.08
    soft.shadow_enabled=false
    soft.visible=false
    root.add_child(soft)
    var fill:=OmniLight3D.new()
    root.add_child(fill)
    fill.omni_range=3.7
    return {"root":root,"vp":vp,"camera":cam,"env":env,"key":key,"rim":rim,"fill":fill,"soft":soft,"candidate_light":not stages.is_empty(),"actor":null,"anim":null,"aim":null,"height":1.45}

func _light(s:Dictionary) -> void:
    var env:Environment=s.env
    env.background_color=Color(["536e80","6f5258","18263d","506372"][lighting])
    env.ambient_light_color=Color(["d6e7ff","edd9d7","96b7eb","dce8f1"][lighting])
    env.ambient_light_energy=[.62,.51,.41,.82][lighting]
    var key:DirectionalLight3D=s.key
    key.rotation_degrees=Vector3([-38.,-17.,-26.,-54.][lighting],[-29.,149.,-47.,-35.][lighting],0.)
    key.light_color=Color(["fff2de","ffcb89","b9d6ff","e5efff"][lighting])
    key.light_energy=[1.36,1.65,.53,.78][lighting]
    key.shadow_enabled=high
    key.directional_shadow_max_distance=7.
    var rim:DirectionalLight3D=s.rim
    rim.rotation_degrees=Vector3(-19,132,0)
    rim.light_energy=[.6,.19,.65,.32][lighting]
    rim.light_color=Color(["deeeff","fff4e2","9fbdff","ebefff"][lighting])
    var fill:OmniLight3D=s.fill
    fill.position=Vector3(.71,1.61,.96)
    fill.light_color=Color("ffd49d") if lighting==2 else Color("fff1e6")
    fill.light_energy=[.12,.47,1.18,.06][lighting]
    # 两个独立世界。柔光只在同一人物的受光对照页开启，保留主光和材料。
    var soft:OmniLight3D=s.soft
    soft.position=Vector3(-.57,s.height+.18,.81)
    soft.light_energy=[0.,.29,.21,.095][lighting]
    soft.visible=compare_mode==2 and s.candidate_light and lighting!=0
    var vp:SubViewport=s.vp
    vp.msaa_3d=Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED

func _focus() -> void:
    var height:float=stages[0].height
    var target:=Vector3(0,height if face_view else height*.57,0)
    var normal:=Vector3.BACK.rotated(Vector3.UP,deg_to_rad(ANGLES[view]))
    for s in stages:
        var cam:Camera3D=s.camera
        cam.fov=32. if face_view else 40.
        cam.position=target+normal*(1.03 if face_view else maxf(2.95,height*2.12))+Vector3.UP*(.035 if face_view else .13)
        cam.look_at(target,Vector3.UP)
        _light(s)
    switches.mode.text="Tab  对照 · "+MODES[compare_mode]
    switches.face.text="F  切到全身" if face_view else "F  切到近景"
    switches.angle.text="R  "+VIEWS[view]
    switches.sky.text="N  "+MOODS[lighting]
    switches.quality.text="L  高档 4×" if high else "L  轻量档"
    switches.look.text="E  追视开启" if auto_aim else "E  追视关闭"
    switches.pause.text="空格  继续" if paused else "空格  暂停"
    note.text="逐帧时关闭实时追视与口型，只对照模型自带动作。" if paused else "独立同机位对照    ·    只读角色源件    ·    灯光为验收台预设，实际游戏画面与性能另验。"
    switches.step.disabled=not paused
    switches.talk.disabled=paused

func _fail(text:String) -> void:
    error_count+=1
    status_label.text=text
    status_label.add_theme_color_override("font_color",Color("ffc18a"))
    print("REVIEW_ERROR ",text)

func _open_actor(path:String) -> Dictionary:
    if not FileAccess.file_exists(path):return {}
    var doc:=GLTFDocument.new()
    var state:=GLTFState.new()
    var rc:=doc.append_from_file(path,state)
    if rc!=OK:return {}
    var actor:=doc.generate_scene(state) as Node3D
    if actor==null:return {}
    var rigs:=actor.find_children("*","Skeleton3D",true,false)
    var players:=actor.find_children("*","AnimationPlayer",true,false)
    if rigs.size()!=1 or players.size()!=1:
        actor.free()
        return {}
    var rig:Skeleton3D=rigs[0]
    var anim:AnimationPlayer=players[0]
    var idle:="idle" if anim.has_animation("idle") else "idle-loop"
    if not anim.has_animation(idle) or not anim.has_animation("greet"):
        actor.free()
        return {}
    for bone in CORE:
        if rig.find_bone(bone)<0:
            actor.free()
            return {}
    var controls:=0
    for bone in EYES:
        if rig.find_bone(bone)>=0:controls+=1
    var blink:="四骨眼睑" if rig.find_bone("lidFall")>=0 else ("双侧眨眼" if rig.find_bone("blink.L")>=0 else "原始眼部")
    var meshes:=actor.find_children("*","MeshInstance3D",true,false)
    if meshes.is_empty():
        actor.free()
        return {}
    for mesh in meshes:
        if mesh.mesh==null:
            actor.free()
            return {}
    anim.get_animation(idle).loop_mode=Animation.LOOP_LINEAR
    anim.get_animation("greet").loop_mode=Animation.LOOP_NONE
    var label:="%d 根骨骼    ·    %s    ·    %s" % [rig.get_bone_count(),blink,"虹膜和唇部可控" if controls==4 else "无独立虹膜及唇控"]
    return {"node":actor,"rig":rig,"anim":anim,"idle":idle,"label":label,"controls":controls}

func _paths(i:int) -> Dictionary:
    var filename:String=KEYS[i]+".glb"
    var previous:=root_dir.path_join("play/voyage/characters").path_join(filename)
    var source:=root_dir.path_join("jobs/17_characters/"+GROUPS[i]+"/models").path_join(filename)
    var candidate:=group_root.path_join("C组表情候选/exports/models").path_join(filename)
    if i>=13:candidate=group_root.path_join("双装核验/hawthorn-1227/studio/cast").path_join(filename)
    var proof:=candidate.get_basename()+".verified"
    if i>=8 and FileAccess.file_exists(candidate) and FileAccess.file_exists(proof) and FileAccess.get_file_as_string(proof).strip_edges()==FileAccess.get_sha256(candidate):
        return {"left":source,"right":candidate,"a":"开发源件","b":"已核结构的候选"}
    return {"left":previous,"right":source,"a":"旧组装","b":"开发源件"}

func _load_pair(i:int) -> void:
    if busy or i<0 or i>=KEYS.size():return
    busy=true
    var files:=_paths(i)
    if compare_mode>0:
        files.left=files.right
        if compare_mode==1:
            files.a="原追视与问候"
            files.b="限制叠加后的表情"
        else:
            files.a="验收台预设"
            files.b="局部柔光候选"
    var pair:Array[Dictionary]=[]
    for path in [files.left,files.right]:
        var model:=_open_actor(path)
        if model.is_empty():
            for old in pair:old.node.free()
            compare_mode=active_mode
            menu.select(actor_index)
            _fail("载入失败，保留原人物。请核对 "+path.get_file()+" 的模型、骨架和动作。")
            busy=false
            return
        pair.append(model)
    equal_files=FileAccess.get_sha256(files.left)==FileAccess.get_sha256(files.right)
    actor_index=i
    active_mode=compare_mode
    menu.select(i)
    t=0.
    reply=-1.
    paused=false
    for k in 2:
        var s:=stages[k]
        var g:=pair[k]
        if is_instance_valid(s.actor):s.actor.free()
        s.root.add_child(g.node)
        s.actor=g.node
        s.anim=g.anim
        s.rig=g.rig
        s.idle=g.idle
        s.controls=g.controls
        s.height=g.rig.get_bone_global_rest(g.rig.find_bone("head")).origin.y+.073
        var aim=FacialResponse.new() if compare_mode==1 and k==1 else Attention.new()
        g.rig.add_child(aim)
        aim.setup(mini(i,13))
        aim.active=auto_aim
        s.aim=aim
        g.anim.play(g.idle)
        g.anim.seek(0.,true)
        captions[k].text=g.label
        labels[k].text=("A     "+files.a if k==0 else "B     "+files.b)
    title_label.text=NAMES[i]
    status_label.add_theme_color_override("font_color",MINT if not equal_files else Color("ffce93"))
    status_label.text="两侧模型相同，尚无差异可验。" if equal_files else "相同镜头与光照    ·    用 A / D 切换角色    ·    空格暂停后，按右方向键逐帧查看。"
    if compare_mode==1:
        status_label.text="同一模型，分别使用原表情与防止叠加的候选。按 Q 查看口型，待机时观察视线。" if stages[1].controls==4 else "这套模型没有独立虹膜与唇部控制，暂无表情差异可验。"
    elif compare_mode==2:
        status_label.text="同一模型与动作，右侧只改变近景柔光。按 N 切换晴昼、逆光、夜灯和阴天。"
    _focus()
    busy=false
    print("REVIEW_PAIR ",KEYS[i]," same=",equal_files," source=",files.b," controls=",stages[0].controls,"/",stages[1].controls)

func _change_mode() -> void:
    if busy:return
    compare_mode=(compare_mode+1)%MODES.size()
    _load_pair(actor_index)
func _cycle(d:int) -> void:_load_pair(posmod(actor_index+d,KEYS.size()))
func _toggle_outfit() -> void:_load_pair(14 if actor_index==13 else 13)
func _change_focus() -> void:
    face_view=not face_view
    _focus()
func _change_view() -> void:
    view=(view+1)%ANGLES.size()
    _focus()
func _change_lighting() -> void:
    lighting=(lighting+1)%MOODS.size()
    _focus()
func _change_detail() -> void:
    high=not high
    _focus()
func _change_aim() -> void:
    auto_aim=not auto_aim
    for s in stages:
        if is_instance_valid(s.aim):s.aim.active=auto_aim and not paused
    _focus()
func _pause() -> void:
    paused=not paused
    for s in stages:
        if is_instance_valid(s.anim):
            s.anim.speed_scale=0. if paused else 1.
            s.aim.active=auto_aim and not paused
    _focus()
func _step() -> void:
    if not paused:return
    for s in stages:
        if is_instance_valid(s.anim):
            var a:AnimationPlayer=s.anim
            var frame:=minf(a.current_animation_position+1./24.,a.current_animation_length-.00001)
            a.seek(frame,true)
func _greet() -> void:
    if paused:return
    reply=0.
    for s in stages:
        if not is_instance_valid(s.anim):continue
        var a:AnimationPlayer=s.anim
        a.clear_queue()
        a.play("greet",.12)
        a.seek(0.,true)
        a.queue(s.idle)
func _process(delta:float) -> void:
    if paused:return
    t+=delta
    if reply>=0.:
        reply+=delta
        if reply>4.3:reply=-1.
    var angle:=sin(t*1.27)*.68
    for s in stages:
        if is_instance_valid(s.aim) and auto_aim:s.aim.attend(angle,Vector3.BACK.rotated(Vector3.UP,angle)*1.65,0.,t,reply)

func _unhandled_key_input(e:InputEvent) -> void:
    if not e is InputEventKey or not e.pressed or e.echo:return
    match e.keycode:
        KEY_TAB:_change_mode()
        KEY_A,KEY_LEFT:_cycle(-1)
        KEY_D:_cycle(1)
        KEY_RIGHT:
            if paused:_step()
            else:_cycle(1)
        KEY_F:_change_focus()
        KEY_V:_toggle_outfit()
        KEY_Q:_greet()
        KEY_N:_change_lighting()
        KEY_L:_change_detail()
        KEY_R:_change_view()
        KEY_E:_change_aim()
        KEY_SPACE:_pause()
        KEY_ESCAPE:get_tree().quit()

func _measure_face(k:int) -> void:
    var rig:Skeleton3D=stages[k].rig
    var data:Dictionary=probes[k]
    data.samples+=1
    for key in ["iris.L","iris.R","lipUp","lipDown","lidFall"]:
        var ix:=rig.find_bone(key)
        if ix<0:continue
        var shift:=rig.get_bone_pose_position(ix).distance_to(rig.get_bone_rest(ix).origin)
        data[key]=maxf(data.get(key,0.),shift)
        var p:=rig.get_bone_parent(ix)
        if p>=0:
            var local:=rig.get_bone_global_rest(p).basis.orthonormalized()*(rig.get_bone_pose_position(ix)-rig.get_bone_rest(ix).origin)
            data[key+"_X"]=maxf(data.get(key+"_X",0.),absf(local.x))
            data[key+"_Y"]=maxf(data.get(key+"_Y",0.),absf(local.y))

func _exercise() -> void:
    for tick in 4:await get_tree().process_frame
    if error_count!=0 or stages[0].actor==null:
        get_tree().quit(1)
        return
    var result:=true
    for k in 2:
        probes.append({"samples":0})
        stages[k].rig.skeleton_updated.connect(_measure_face.bind(k))
    for s in stages:
        result=result and s.anim.current_animation==s.idle and s.camera.is_current() and s.height>1. and s.height<2.
    _greet()
    for frame in 6:await get_tree().process_frame
    for s in stages:result=result and s.anim.current_animation=="greet" and s.aim.active
    _pause()
    var prev:float=stages[0].anim.current_animation_position
    _step()
    result=result and absf(stages[0].anim.current_animation_position-prev-1./24.)<.0001
    _pause()
    _change_aim()
    result=result and not stages[0].aim.active
    _change_aim()
    for i in 4:
        _change_lighting()
        result=result and not stages[0].soft.visible and stages[1].soft.visible==(compare_mode==2 and lighting!=0)
        result=result and stages[0].camera.transform==stages[1].camera.transform
        result=result and stages[0].env.ambient_light_energy==stages[1].env.ambient_light_energy
        result=result and stages[0].key.light_energy==stages[1].key.light_energy
        if compare_mode==2:result=result and equal_files and not stages[1].soft.shadow_enabled
    for i in 5:_change_view()
    _change_focus()
    _change_focus()
    _change_detail()
    _change_detail()
    for f in 152:await get_tree().process_frame
    for s in stages:result=result and s.anim.current_animation==s.idle
    for k in 2:
        var data:=probes[k]
        stages[k].rig.skeleton_updated.disconnect(_measure_face.bind(k))
        print("REVIEW_MOTION ",k," ",JSON.stringify(data))
        result=result and data.samples>30
        if stages[k].controls==4:
            for bone in EYES:
                result=result and data.get(bone,0.)>.00012
            result=result and data.get("lidFall",0.)>.03
    if compare_mode==1 and stages[1].controls==4:
        var q:=probes[1]
        var measured:bool=q.get("iris.L_X",0.)>0.0005 and q.get("iris.R_X",0.)>0.0005
        result=result and measured and equal_files
        for bone in ["iris.L","iris.R"]:
            result=result and q[bone+"_X"]<=.001902 and q[bone+"_Y"]<=.001202
        result=result and q["lipUp_Y"]<=.000902 and q["lipDown_Y"]<=.003902
        print("REVIEW_BOUND ",compare_mode," ",result)
    if actor_index>=13:
        var was:=actor_index
        _toggle_outfit()
        result=result and actor_index!=was
        _toggle_outfit()
        result=result and actor_index==was
    result=result and error_count==0 and view==0 and lighting==0 and face_view and not high
    print("REVIEW_", "PASS" if result else "FAIL", " actor=",KEYS[actor_index]," headless=",DisplayServer.get_name()=="headless")
    get_tree().quit(0 if result else 1)
