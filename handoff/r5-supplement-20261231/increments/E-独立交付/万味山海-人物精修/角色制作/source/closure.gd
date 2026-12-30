extends SceneTree
## Close-range GPU visibility probe. One actor resident at a time. White = visible cornea.
const FACE = preload('res://voyage/portrait.gd')
var world:Node3D
var cam:Camera3D
var actor:Node3D
var rig:Skeleton3D
var mesh:MeshInstance3D
var anim:AnimationPlayer
var controller
var black:=ShaderMaterial.new()
var white:=ShaderMaterial.new()
var entries:Array=[]
var results:Array=[]
var errors:Array[String]=[]
var report_dir:String
var eyes:int

func _initialize() -> void:
    run.call_deferred()

func check(condition:bool,note:String) -> void:
    if not condition:
        errors.append(note)
        print('FAILED ',note)

func run() -> void:
    var args=OS.get_cmdline_user_args()
    report_dir=ProjectSettings.globalize_path('res://../shots/'+str(args[0])+'/').simplify_path()
    DirAccess.make_dir_recursive_absolute(report_dir)
    entries=JSON.parse_string(FileAccess.get_file_as_string('res://models.json'))
    world=Node3D.new()
    root.add_child(world)
    root.msaa_3d=Viewport.MSAA_4X
    cam=Camera3D.new()
    world.add_child(cam)
    cam.current=true
    cam.fov=23.
    cam.near=.02
    cam.environment=Environment.new()
    cam.environment.background_mode=Environment.BG_COLOR
    cam.environment.background_color=Color.BLACK
    cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
    for item in [white,black]:
        var code:=Shader.new()
        code.code="shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){ALBEDO=vec3(%s);}"%('1.0' if item==white else '0.0')
        item.shader=code
    # Use the exact production coverage function on a black diagnostic plate.
    # Save raw geometry results separately, including fractional edge samples.
    var code_text:String=FACE.SHADE.code
    var begin:=code_text.find('float visible_iris(')
    var stop:=code_text.find('float spot(',begin)
    assert(begin>=0 and stop>begin)
    var coverage:=code_text.substr(begin,stop-begin)
    var mat_shader:=Shader.new()
    mat_shader.code="shader_type spatial; render_mode unshaded, cull_disabled; uniform float shut; "+coverage+"void fragment(){ ALBEDO=vec3(visible_iris(shut));}"
    white.shader=mat_shader
    for entry:Dictionary in entries:
        var nick:String=entry.id
        if args[1]!='all' and not nick in args[1].split(','):continue
        var pack:=load('res://voyage/characters/'+nick+'.glb') as PackedScene
        if not pack:
            check(false,nick+' failed to load')
            continue
        actor=pack.instantiate() as Node3D
        world.add_child(actor)
        anim=actor.get_node('AnimationPlayer') as AnimationPlayer
        mesh=actor.find_children('*','MeshInstance3D',true,false)[0]
        rig=actor.find_children('*','Skeleton3D',true,false)[0]
        cam.position=Vector3(.0,entry.eye_height_m,.69)
        controller=FACE.new(actor,nick)
        check(controller.eye!=null,nick+' missing eye')
        if controller.eye==null:
            actor.free()
            continue
        var track_left:Vector2
        var track_right:Vector2
        for j in 32: controller.tick(1./60.,Vector3(-1.4,0.,1.6),2.13,.56)
        track_left=controller.eye_direction
        for j in 32: controller.tick(1./60.,Vector3(1.4,0.,1.6),2.13,.56)
        track_right=controller.eye_direction
        for j in 32: controller.tick(1./60.,Vector3(0.,0.,1.),1.,.56)
        check(track_left.x<-.32 and track_right.x>.32 and controller.eye_direction.length()<.003,nick+' gaze')
        var idle_peak:=0.
        anim.play('idle')
        for i in 121:
            anim.seek(i/30.,true)
            controller.sync_lids()
            idle_peak=maxf(idle_peak,controller.prev_blink)
        check(idle_peak>.995,nick+' idle blink')
        var steps=[]
        for sample in [.0,.225,.30,.32,.34,.43,.54,.87,anim.get_animation('greet').length]:
            anim.play('greet')
            anim.seek(sample,true)
            controller.sync_lids()
            steps.append(controller.prev_blink)
        check(steps[2]>.999 and steps[3]>.999 and steps[4]>.94 and steps[8]<.001,nick+' greet blink')
        var n_uv:=0
        eyes=0
        for s in mesh.mesh.get_surface_count():
            var mat=mesh.get_surface_override_material(s)
            var original=mesh.mesh.surface_get_material(s)
            if s in [0,2] or original.resource_name.ends_with('Bamboo_Leaf'):
                var data=mesh.mesh.surface_get_arrays(s)
                var ix=Mesh.ARRAY_TEX_UV2 if original.albedo_texture!=null and s!=2 else Mesh.ARRAY_TEX_UV
                var uv:PackedVector2Array=data[ix]
                check(uv.size()==data[Mesh.ARRAY_VERTEX].size(),nick+' UV cardinality')
                n_uv+=uv.size()
            if mat==controller.eye:
                eyes+=1
                mesh.set_surface_override_material(s,white)
            else: mesh.set_surface_override_material(s,black)
        check(eyes==1,nick+' eye surfaces')
        var opened=await capture(.0,.0)
        var partial=await capture(.225,.0)
        var closed=await capture(.30,.0)
        var held=await capture(.32,.0)
        var reopening=await capture(.34,.0)
        var angle=await capture(.30,.785398)
        var raw=await capture(.30,.785398,true)
        var side=await capture(.30,1.4835)
        var end=await capture(anim.get_animation('greet').length,.0)
        check(opened>500 and end>500 and opened>partial and partial>closed,nick+' tracking aperture')
        check(maxi(reopening,maxi(held,maxi(closed,maxi(angle,side))))==0,nick+' corneal pixels')
        print('CHECK ',nick,' open=',opened,' partial=',partial,' closed=',closed,' 45=',angle,' side=',side,' end=',end,' idle=',idle_peak,' UV=',n_uv)
        results.append({'id':nick,'open_px':opened,'partial_px':partial,'closed_front_px':closed,'closed_front_320ms_px':held,'reopening_340ms_px':reopening,'closed_45_px':angle,'raw_geometry_45_edge_samples':raw,'closed_side_px':side,'end_px':end,'gaze_left':track_left.x,'gaze_right':track_right.x,'gaze_reset':controller.eye_direction.x,'idle_peak':idle_peak,'greet_steps':steps,'uv_vertices':n_uv})
        controller=null
        actor.free()
    var file:=FileAccess.open(report_dir.path_join('closure.json'),FileAccess.WRITE)
    file.store_string(JSON.stringify({'capture':'768 x 640, MSAA 4x, 23 degree FOV, d=.69 m, unshaded visibility mask, white=cornea, production visible_iris, threshold >0/255; raw_geometry_45_edge_samples bypasses shader coverage','results':results,'errors':errors},'  '))
    file.close()
    print('DONE ',results.size(),' errors ',errors.size())
    quit(0 if errors.is_empty() else 1)

func capture(t:float,theta:float,raw:=false) -> int:
    actor.rotation.y=theta
    anim.play('greet')
    anim.seek(t,true)
    anim.pause()
    await process_frame
    await RenderingServer.frame_post_draw
    var phase:float=controller.prev_blink
    check(absf(phase-clampf(-rig.get_bone_pose_position(controller.blink_index).y/.070,0.,1.))<.0011,'stale eyelid uniform')
    white.set_shader_parameter('shut',0. if raw else phase)
    await process_frame
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    image.convert(Image.FORMAT_R8)
    var values:=image.get_data()
    var pixels:=values.size()-values.count(0)
    if t==.30 and pixels>0: image.save_png(report_dir.path_join(actor.name+'_'+str(theta)+'.png'))
    return pixels
