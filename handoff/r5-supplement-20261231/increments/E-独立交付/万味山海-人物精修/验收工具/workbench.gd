extends SceneTree
const CAST:=preload("res://voyage/neighbors.gd")
const STUDIO:=preload("res://voyage/studio.gd")
var stage
var camera:Camera3D
var actor:Node3D
var player:AnimationPlayer
var portrait
var costume
var motion
var mesh:MeshInstance3D
var rig:Skeleton3D
var dest:String
var focus:=1.5
var name_id:String
var failing:=[]
var goals:=[]
var capture_count:=0
var readings:Dictionary={}
var chosen:=""
var report:Dictionary={}
var running:=false
var n_mods:=0

func _initialize() -> void:
    start.call_deferred()

func expect(value:bool,msg:String) -> void:
    if not value:
        print("FAILED ",name_id," ",msg)
        failing.append([name_id,msg])

func sample_rig() -> void:
    if not running: return
    n_mods+=1
    var row:Dictionary={}
    for joint in ["foot.L","foot.R","hand.L","hand.R","staff","utensil","spear","head","chest"]:
        var b:=rig.find_bone(joint)
        if b>=0: row[joint]=rig.get_bone_global_pose(b)
    readings[chosen]=row

func measure_turn() -> void:
    running=true
    n_mods=0
    readings.clear()
    motion.modification_processed.connect(sample_rig)
    for j in [0,1,-1,2]:
        chosen=str(j)
        var angle:float=0. if j==2 else j*1.05
        for i in 95: motion.follow(1./60.,angle,0.,1.83,1.26,-1.,true)
        player.play("idle")
        player.seek(.37,true)
        player.pause()
        rig.set_bone_pose_rotation(0,rig.get_bone_pose_rotation(0))
        for r in 3: await process_frame
    running=false
    motion.modification_processed.disconnect(sample_rig)
    expect(readings.size()==4,"missing modifier callback "+str(readings.keys()))
    if readings.size()!=4: return
    var ref:Dictionary=readings["0"]
    var max_foot:=0.
    var max_grip:=0.
    var head_change:=0.
    var chest_change:=0.
    var reset:=0.
    for label in ["1","-1","2"]:
        var v:Dictionary=readings[label]
        for leg in ["foot.L","foot.R"]:
            for corner in [Vector3.ZERO,Vector3(.043,.105,.021),Vector3(-.041,.073,-.017)]:
                var first:Vector3=ref[leg]*corner
                max_foot=maxf(max_foot,first.distance_to(v[leg]*corner)*1000.)
        for bone in ["staff","utensil","spear"]:
            if not ref.has(bone): continue
            for hand in ["hand.L","hand.R"]:
                var bind:Vector3=ref[bone].affine_inverse()*ref[hand].origin
                var after:Vector3=v[bone].affine_inverse()*v[hand].origin
                max_grip=maxf(max_grip,bind.distance_to(after)*1000.)
        if label!="2":
            head_change=maxf(head_change,rad_to_deg(ref.head.basis.z.angle_to(v.head.basis.z)))
            chest_change=maxf(chest_change,rad_to_deg(ref.chest.basis.z.angle_to(v.chest.basis.z)))
        else: reset=rad_to_deg(ref.head.basis.z.angle_to(v.head.basis.z))
    expect(max_foot<.002,"shoe movement "+str(max_foot))
    expect(max_grip<.02,"weapon relation "+str(max_grip))
    expect(head_change>25. and head_change<58. and chest_change>7. and chest_change<22.,"check head or chest "+str([head_change,chest_change]))
    expect(reset<.12,"pose accumulated "+str(reset))
    goals.append({"id":name_id,"callbacks":n_mods,"foot_delta_mm":max_foot,"hand_prop_delta_mm":max_grip,"head_deg":head_change,"chest_deg":chest_change,"return_error_deg":reset})
    motion.active=false

func snap(label:String,angle:float,height:float,scale:float,clip:="idle",at:=.37) -> void:
    actor.rotation.y=angle
    player.play(clip)
    player.seek(at,true)
    player.pause()
    camera.fov=rad_to_deg(2.*atan(scale/(2.*4.25)))
    camera.position=Vector3(0.,height,4.25)
    camera.rotation=Vector3.ZERO
    for k in 3: await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    expect(image.save_jpg(dest.path_join(name_id+"-"+label+".jpg"),.975)==OK,"save "+label)
    capture_count+=1

func distance_cases() -> void:
    var second:=load("res://voyage/characters/"+name_id+".glb").instantiate() as Node3D
    root.add_child(second)
    second.position=Vector3(.53,0.,10.)
    for other_mesh:MeshInstance3D in second.find_children("*","MeshInstance3D",true,false): other_mesh.layers=STUDIO.LAYER
    camera.fov=46.
    camera.position=Vector3(0.,focus,12.)
    camera.rotation=Vector3.ZERO
    var alt=CAST.PORTRAIT.new(second,name_id)
    var cloth=CAST.COSTUME.new(second,name_id)
    var count:=0
    var history:=[]
    for lane in [[12.,9.,8.5,8.49,8.50,9.,12.],[2.,12.,2.]]:
        var face=portrait if lane[0]==12. else alt
        var suit=costume if lane[0]==12. else cloth
        for d:float in lane:
            var expected:=1. if d<8.5 else 0.
            face.tick(1./60.,Vector3(0,0,d),d,0.)
            suit.sync_distance(d)
            expect(face.details.size()>0 and suit.detailed.size()>0,"materials not bound")
            for material in face.details:
                expect(material.get_shader_parameter("detail")==expected,"hair route "+str(d))
                count+=1
            for material in suit.detailed:
                expect(material.get_shader_parameter("fine")==bool(expected),"wardrobe route "+str(d))
            history.append([d,face.details[0].get_shader_parameter("detail")])
    expect(portrait.details[0]!=alt.details[0] and portrait.details[0].get_shader_parameter("detail")==0. and alt.details[0].get_shader_parameter("detail")==1.,"actor isolation")
    expect(not costume.close and cloth.close,"cloth parameters shared")
    await RenderingServer.frame_post_draw
    await RenderingServer.frame_post_draw
    expect(alt.details[0].get_shader_parameter("detail")==1. and portrait.details[0].get_shader_parameter("detail")==0.,"co-visible actor isolation")
    second.queue_free()
    report[name_id]={"calls":count,"path":history,"sections":costume.sections}

func far_frame(d:float,value:float) -> Image:
    actor.rotation.y=.32
    player.play("idle")
    player.seek(.37,true)
    player.pause()
    camera.fov=46.
    camera.position=Vector3(0.,focus,d)
    camera.rotation=Vector3.ZERO
    if value<0.:
        portrait.sync_distance(2.)
        portrait.sync_distance(d)
    elif value==1.:
        for material in portrait.details:material.set_shader_parameter("detail",1.)
    for k in 3: await RenderingServer.frame_post_draw
    var source:=root.get_texture().get_image()
    return source.get_region(Rect2(int(source.get_width()*.5)-90,int(source.get_height()*.5)-70,180,140))

func pixel_diff(a:Image,b:Image) -> Array:
    var worst:=0
    var total:=0
    for x in a.get_width():
        for y in a.get_height():
            var one:=a.get_pixel(x,y)
            var two:=b.get_pixel(x,y)
            var diff:=maxi(abs(one.r8-two.r8),maxi(abs(one.g8-two.g8),abs(one.b8-two.b8)))
            if diff>0: total+=1
            worst=maxi(worst,diff)
    return [total,worst]

func pixels() -> void:
    # Newly mounted controller for each cold start. Freeze everything except the hair uniform.
    var measures:=[]
    var kept:Array=[portrait]
    for d in [9.,12.]:
        var fresh=CAST.PORTRAIT.new(actor,name_id)
        portrait=fresh
        kept.append(fresh)
        portrait.sync_distance(d)
        costume.sync_distance(d)
        var cold:=await far_frame(d,0.)
        var old:=await far_frame(d,1.)
        var back:=await far_frame(d,-1.)
        var current:=pixel_diff(cold,back)
        expect(current==[0,0],"far route pixels "+str(current))
        var prior:=pixel_diff(old,back)
        for tag in ["cold","legacy","back"]:
            var image:Image={"cold":cold,"legacy":old,"back":back}[tag]
            image.save_png(dest.path_join(name_id+"-"+str(int(d))+"m-"+tag+".png"))
        measures.append({"distance_m":d,"different_pixels_and_max_channel":current,"forced_legacy_detail_1":prior})
    report[name_id].pixels=measures
    print("DISTANCE ",name_id," ",measures)

func start() -> void:
    var args:=OS.get_cmdline_user_args()
    dest=args[0]
    assert(OS.get_user_data_dir().replace("\\","/").contains("/万味山海-人物精修-试玩/qa/"))
    root.unfocusable=true
    root.position=Vector2i(-8000,-8000)
    root.msaa_3d=Viewport.MSAA_4X
    camera=Camera3D.new()
    root.add_child(camera)
    camera.current=true
    camera.near=.04
    stage=STUDIO.new()
    root.add_child(stage)
    stage.setup(camera)
    stage.open()
    var entries:Array=JSON.parse_string(FileAccess.get_file_as_string(dest.path_join("models.json")))
    for item in entries:
        name_id=item.id
        focus=item.eye_height_m
        var res:PackedScene=load("res://voyage/characters/"+name_id+".glb")
        actor=res.instantiate()
        root.add_child(actor)
        mesh=actor.find_children("*","MeshInstance3D",true,false)[0]
        rig=actor.find_children("*","Skeleton3D",true,false)[0]
        player=actor.get_node("AnimationPlayer")
        portrait=CAST.PORTRAIT.new(actor,name_id)
        costume=CAST.COSTUME.new(actor,name_id)
        motion=CAST.POISE.new()
        rig.add_child(motion)
        motion.setup(rig,name_id)
        stage.feature(actor)
        await distance_cases()
        await RenderingServer.frame_post_draw
        if name_id in ["guihua","zongzi","tanghulu_winter","tanghulu_spring"]:await pixels()
        portrait.sync_distance(1.)
        costume.sync_distance(1.)
        await measure_turn()
        if args[1]=="proof":
            var h:float=focus+.289
            if name_id=="tanghulu_winter":h=2.08
            var mid:=h*.49
            stage.preset(0)
            await snap("front",0.,mid,h*1.10)
            await snap("side",-PI*.5,mid,h*1.10)
            await snap("back",PI,mid,h*1.10)
            stage.preset(1)
            await snap("look",-.39,focus-.094,.82)
            await snap("greet",.35,mid,h*1.14,"greet",.85)
            stage.preset(2)
            await snap("night",.33,focus-.09,.82)
            stage.preset(0)
            for k in ["clay","checker","wire"]:
                setup_diagnostic(k)
                await snap(k,-.28,mid,h*1.10)
        stage.clear_actor()
        actor.queue_free()
        await process_frame
        print("READY ",name_id," ",failing.size())
    var file:=FileAccess.open(dest.path_join("measures-"+args[1]+".json"),FileAccess.WRITE)
    file.store_string(JSON.stringify({"routes":report,"turns":goals,"errors":failing,"captures":capture_count},"  "))
    file.close()
    stage.hide_space()
    print("WORKBENCH ","PASS" if failing.is_empty() else "FAIL"," shapes=",entries.size()," captures=",capture_count," turns=",goals.size()," errors=",failing.size())
    quit(int(not failing.is_empty()))


func setup_diagnostic(flag:String) -> void:
    var shade:=Shader.new()
    var white:="shader_type spatial; render_mode cull_disabled; void fragment(){if(!FRONT_FACING){NORMAL=-NORMAL;} ALBEDO=vec3(.56); ROUGHNESS=.9;}"
    var paper:="shader_type spatial; render_mode unshaded,cull_disabled; void fragment(){ALBEDO=max(1.055*pow(max(COLOR.rgb,vec3(.0)),vec3(.41667))-.055,vec3(0.0));}"
    var wire:="shader_type spatial; render_mode unshaded,cull_disabled; void fragment(){ALBEDO=vec3(.08,.135,.192);}"
    if flag=='wire':
        var strokes:=MeshInstance3D.new()
        var line_mesh:=ArrayMesh.new()
        var line_shader:=Shader.new()
        line_shader.code="shader_type spatial; render_mode unshaded,cull_disabled; void vertex(){POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0);POSITION.z+=.000018;} void fragment(){ALBEDO=vec3(.36,.79,.8);}"
        var lib:=ShaderMaterial.new()
        lib.shader=line_shader
        for i in mesh.mesh.get_surface_count():
            var original=mesh.mesh.surface_get_material(i)
            if not (i==0 or original.resource_name.ends_with('Bamboo_Leaf') or original.resource_name.ends_with('Pastry')):continue
            var a:=mesh.mesh.surface_get_arrays(i)
            var tris:PackedInt32Array=a[Mesh.ARRAY_INDEX]
            var lines:=PackedInt32Array()
            lines.resize(tris.size()*2)
            for j in range(0,tris.size(),3):
                var k:=2*j
                lines[k]=tris[j]
                lines[k+1]=tris[j+1]
                lines[k+2]=tris[j+1]
                lines[k+3]=tris[j+2]
                lines[k+4]=tris[j+2]
                lines[k+5]=tris[j]
            a[Mesh.ARRAY_INDEX]=lines
            line_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,a)
        strokes.mesh=line_mesh
        strokes.material_override=lib
        strokes.transform=mesh.transform
        strokes.layers=mesh.layers
        strokes.skin=mesh.skin
        strokes.skeleton=mesh.skeleton
        mesh.get_parent().add_child(strokes)
    var check:="""shader_type spatial;
render_mode unshaded,cull_disabled;
uniform int test_type=1;
uniform bool second=false;
uniform bool inspect=false;
uniform bool strands=false;
float glyph(vec2 p, int digit) {
    int bitmask[10]=int[10](31599,11415,29671,29647,23497,31183,31215,29257,31727,31695);
    vec2 h=floor(p*vec2(3.,5.));
    if(h.x<0. || h.x>=3. || h.y<0. || h.y>=5.) {return 0.;}
    int bit=14-int(h.x)-3*int(h.y);
    return float((bitmask[digit] >> bit) & 1);
}
void fragment() {
    vec2 uv=second ? UV2 : UV;
    vec2 st=uv*(strands?vec2(4.,6.):vec2(2.5));
    vec2 cell=floor(st); vec2 p=fract(st);
    float parity=mod(cell.x+cell.y,2.);
    vec3 ink=mix(vec3(.117,.26,.39),vec3(.12,.55,.59),parity);
    vec2 m=(p-vec2(.285,.20))/vec2(.42,.60);
    float digit=glyph(m,int(mod(cell.x+3.*cell.y,10.)));
    if (min(p.x,p.y)<.029) {ink=vec3(.93,.66,.38);}
    if (test_type==1) {ink=mix(ink,vec3(.995,.99,.92),digit);}
    else {
        vec2 delta=p-.5;
        float a=atan(delta.y,delta.x+.00001);
        float radius=.231+.102*cos(5.*a);
        float rose=1.-smoothstep(.016,.04,abs(length(delta)-radius));
        ink=mix(vec3(.11,.26,.37),vec3(.98,.81,.41),rose);
        if(length(delta)<.065){ink=vec3(.95,.55,.31);}
    }
    ALBEDO=inspect?ink:vec3(.23,.31,.37)+COLOR.rgb*.15;
}"""
    shade.code=white if flag=='clay' else (paper if flag=='albedo' else (wire if flag=='wire' else check))
    for i in mesh.mesh.get_surface_count():
        var mat:=ShaderMaterial.new()
        mat.shader=shade
        var orig:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
        if flag in ['checker','alternate']:
            mat.set_shader_parameter('strands',i==2)
            mat.set_shader_parameter('inspect',i==0 or i==2 or orig.resource_name.ends_with('Bamboo_Leaf'))
            mat.set_shader_parameter('second',orig.albedo_texture!=null and i!=2)
            mat.set_shader_parameter('test_type',1 if flag=='checker' else 2)
        mesh.set_surface_override_material(i,mat)
