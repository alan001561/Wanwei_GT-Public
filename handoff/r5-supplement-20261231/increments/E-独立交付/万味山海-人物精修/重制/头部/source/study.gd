extends SceneTree

var world:Node3D
var cam:Camera3D
var sun:DirectionalLight3D
var env:Environment
var key:OmniLight3D
var actor:Node3D
var iris
var mesh:MeshInstance3D
var anim:AnimationPlayer
var face_y:float
var name_id:String
var dest:String
var cast := {"youtiao":1.588,"hongshu":1.522,"guokui":1.701,"zongzi":1.627,"lvdou":1.465,"taohua":1.427,"ciba":1.405,"guihua":1.512,"tangyuan":1.391,"hetao":1.589,"xueli":1.551,"tuanzi":1.334,"tangou":1.491,"tanghulu_spring":1.46,"tanghulu_winter":1.46}

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var args:=OS.get_cmdline_user_args()
    dest=ProjectSettings.globalize_path('res://../shots/'+args[0]+'/').simplify_path()
    DirAccess.make_dir_recursive_absolute(dest)
    world=Node3D.new()
    root.add_child(world)
    root.msaa_3d=Viewport.MSAA_4X
    cam=Camera3D.new()
    world.add_child(cam)
    cam.current=true
    cam.fov=28
    cam.near=.02
    env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    cam.environment=env
    sun=DirectionalLight3D.new()
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=8
    sun.shadow_bias=.04
    world.add_child(sun)
    key=OmniLight3D.new()
    world.add_child(key)
    key.position=Vector3(.67,1.58,.72)
    key.light_color=Color('ffc17a')
    key.omni_range=2.4
    var roster:Array=cast.keys() if args[1]=='all' else Array(args[1].split(','))
    for nick:String in roster:
        name_id=nick
        face_y=cast[nick]
        var pack:=load('res://original/'+nick+'.scn' if args[2]=='original' else ('res://voyage/characters/'+nick+'.glb')) as PackedScene
        assert(pack!=null)
        actor=pack.instantiate() as Node3D
        world.add_child(actor)
        anim=actor.get_node('AnimationPlayer') as AnimationPlayer
        mesh=actor.find_children('*','MeshInstance3D',true,false)[0]
        print('CAST ',nick,' ',anim.get_animation_list(),' ',anim.get_animation('idle').length,' ',anim.get_animation('greet').length,' ',mesh.mesh.get_surface_count())
        if FileAccess.file_exists('res://voyage/portrait.gd'):
            iris=load('res://voyage/portrait.gd').new(actor,nick)
        if args[2] in ['small','angles','inspect','light','check']:
            await snap('front')
            await snap('bust',-.32,1.62,-.095)
        if args[2] in ['light','angles']:
            await snap('three_quarter',-.785398)
            await snap('side',-1.571)
            await snap('back',PI,1.55,-.075)
            await snap('night',-.32,1.62,-.095,'idle',.55,1)
            await snap('rim',-.32,1.62,-.095,'idle',.55,2)
            await snap('full',-.18,4.37,-face_y*.42)
            await snap('wave',-.18,3.93,-face_y*.39,'greet',.83)
        if args[2] in ['check','angles','motion']:
            await snap('blink',0.,.89,0.,'greet',.30)
            await snap('smile',0.,.89,0.,'greet',.89)
            await snap('reset',0.,.89,0.,'greet',anim.get_animation('greet').length)
        if args[2]=='lod':
            for bias in [1.,.85,.65,.45,.30,.20]:
                mesh.lod_bias=bias
                var key_name='bias%03d'%roundi(bias*100.)
                await snap(key_name,-.24,1.73,-.12)
                print('LOD ',name_id,' ',key_name,' primitives ',RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
        if args[2]=='lines':
            setup_diagnostic('wire')
            await snap('wire',-.257,.76,.009)
        if args[2] in ['inspect','proof','original']:
            await snap('front')
            await snap('side',-1.571)
            await snap('three',-.7854)
            await snap('back',3.14159,1.92,-.094)
            await snap('full',-.18,4.37,-face_y*.42)
            await snap('braid',-1.05,2.48,-.063)
            await snap('day',-.32,1.65,-.095)
            await snap('night',-.32,1.65,-.095,'idle',.55,1)
            await snap('backlight',-.32,1.65,-.095,'idle',.55,2)
            await snap('half',-.22,.89,0.,'greet',.225)
            await snap('blink',-.22,.89,0.,'greet',.30)
            await snap('greet',-.22,3.85,-face_y*.39,'greet',.85)
            await snap('smile',-.22,.89,0.,'greet',.87)
            await snap('reset',-.22,.89,0.,'greet',anim.get_animation('greet').length)
            if iris and iris.eye:
                var pos1:=Vector3(-1.65,.18,1.66)
                var pos2:=Vector3(1.65,-.18,1.66)
                for j in 32: iris.tick(1./60.,pos1,pos1.length(),.5)
                await snap('left')
                var l:Vector2=iris.eye_direction
                for j in 32: iris.tick(1./60.,pos2,pos2.length(),.5)
                await snap('right')
                var r:Vector2=iris.eye_direction
                for j in 32: iris.tick(1./60.,Vector3(0.,0.,1.),1.,.5)
                print('GAZE ',name_id,' ',l,' ',r,' neutral ',iris.eye_direction)
            if args[2]=='proof':
                for mode:String in ['lod_high','lod_low']:
                    mesh.lod_bias=32. if mode=='lod_high' else .018
                    await snap(mode,-.24,1.73,-.12)
                    print('DETAIL ',name_id,' ',mode,' triangles ',RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
                mesh.lod_bias=1.0
                for flag in ['clay','albedo','checker','alternate','wire']:
                    setup_diagnostic(flag)
                    await snap(flag,-.257,.76 if flag=='wire' else 1.42,.009 if flag=='wire' else -.068)
        actor.free()
        iris=null
    quit(0)

func snap(label:String,theta:=0.,dist:=.89,dy:=.0,clip:='idle',stamp:=.55,light:=0) -> void:
    var night:bool=light==1
    env.background_color=Color('203143') if night else Color('618d94')
    env.ambient_light_color=Color('94aecf') if night else Color('adcdda')
    env.ambient_light_energy=.68 if night else .77
    key.light_energy=.31 if night else .0
    sun.light_energy=.40 if night else 1.16
    sun.light_color=Color('a3cded') if night else Color('ffe7be')
    sun.rotation_degrees=Vector3(-13.,-22.5,0.) if night else Vector3(-47.,-146. if light==2 else 58.,0.)
    actor.rotation.y=theta
    cam.position=Vector3(.0,face_y+dy,dist)
    anim.play(clip)
    anim.seek(stamp,true)
    anim.pause()
    if iris:
        iris.sync_lids()
        print('POSE ',label,' ',iris.prev_blink,' materials ',iris.details.size())
    await process_frame
    await RenderingServer.frame_post_draw
    var photo:=root.get_texture().get_image()
    assert(photo.save_png(dest.path_join(name_id+'_'+label+'.png'))==OK)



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
            if not (i in [1,2] or original.resource_name.begins_with('Iris_') or original.resource_name.ends_with('Eye_Paint') or original.resource_name.ends_with('PorcelainInk')):continue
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
