extends SceneTree
# Run the real material controllers and light rig, swapping only the edited surfaces for evaluation.
const STUDIO:=preload("res://voyage/studio.gd")
const WEAR:=preload("res://voyage/costume.gd")
var camera:Camera3D
var stage
var model:Node3D
var nick:String
var eye:float
var dest:String
var player:AnimationPlayer
var face
var shade:Shader

func _initialize() -> void:
    start.call_deferred()

func view(id:String,azimuth:float,offset:float,span:float,preset:int,clip:="idle",at:=.37) -> void:
    stage.preset(preset)
    model.rotation.y=azimuth
    player.play(clip if player.has_animation(clip) else clip+"-loop")
    player.seek(at,true)
    player.pause()
    camera.fov=rad_to_deg(2.*atan(span/(2.*4.25)))
    camera.position=Vector3(0.,eye+offset,4.25)
    camera.rotation=Vector3.ZERO
    for frame in 3: await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    assert(image.save_jpg(dest.path_join(nick+"-"+id+".jpg"),.98)==OK)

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
    var config:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dest.path_join('session.json')))
    var portrait:=GDScript.new()
    portrait.source_code=FileAccess.get_file_as_string(config.script)
    if portrait.reload()!=OK:
        quit(2)
        return
    shade=Shader.new()
    shade.code=FileAccess.get_file_as_string(config.shader)
    for item in config.cast:
        nick=item.id
        eye=item.eye
        var doc:=GLTFDocument.new()
        var state:=GLTFState.new()
        if doc.append_from_file(item.path,state)!=OK:
            quit(3)
            return
        model=doc.generate_scene(state) as Node3D
        root.add_child(model)
        player=model.get_node('AnimationPlayer')
        face=portrait.new(model,nick)
        var dress=WEAR.new(model,nick)
        face.sync_distance(1.)
        dress.sync_distance(1.)
        for mesh:MeshInstance3D in model.find_children('*','MeshInstance3D',true,false):
            for i in mesh.mesh.get_surface_count():
                var mat:=mesh.get_surface_override_material(i) as ShaderMaterial
                if mat and mat.resource_name.begins_with('Portrait_'):
                    mat.shader=shade
        stage.feature(model)
        for id in config.views:
            match id:
                'look':await view(id,-.39,-.094,.82,1)
                'night':await view(id,.33,-.09,.82,2)
                'face':await view(id,0.,.039,.45,0)
                'head':await view(id,-.36,.021,.48,1)
                'side':await view(id,-PI*.5,.016,.57,0)
                'rear':await view(id,2.84,-.09,.84,0)
                'front':await view(id,0.,(eye+.289)*.49-eye,(eye+.289)*1.1,0)
                'back':await view(id,PI,(eye+.289)*.49-eye,(eye+.289)*1.1,0)
                'smile':await view(id,.38,.008,.57,1,'greet',.86)
                'blink':await view(id,-.19,.02,.44,1,'greet',.311)
                'eyes':await view(id,.12,-.02,.246,0)
        stage.clear_actor()
        model.queue_free()
        await process_frame
        print('PREVIEW ',nick,' ',config.views)
    stage.hide_space()
    quit(0)

