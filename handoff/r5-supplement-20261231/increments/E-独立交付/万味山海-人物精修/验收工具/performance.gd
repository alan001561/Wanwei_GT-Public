extends SceneTree
const CAST=preload("res://voyage/neighbors.gd")
const STUDIO=preload("res://voyage/studio.gd")
const RATE:=25
const FRAMES:=136
var dest:String
var results:=[]
var errors:=[]
var rig:Skeleton3D
var report:Dictionary
var motion
var call_count:=0
var lower:=-1
var upper:=-1
var signed_gap:=0.
var time_stamp:=0.
var series:=[]

func _initialize() -> void:
    start.call_deferred()
func test(valid:bool,tag:String) -> void:
    if not valid:
        errors.append(tag)
        print('FAILED ',tag)
func measured() -> void:
    call_count+=1
    signed_gap=(rig.get_bone_pose_position(upper).y-rig.get_bone_pose_position(lower).y)*530.
    report.peak_gap=maxf(report.peak_gap,signed_gap)
    report.min_gap=minf(report.min_gap,signed_gap)
    report.max_tip=maxf(report.max_tip,absf(motion.acting.tip))
    report.max_nod=maxf(report.max_nod,absf(motion.acting.nod))
    report.max_wave=maxf(report.max_wave,absf(motion.acting.wave))
    report.max_smile=maxf(report.max_smile,rig.get_bone_pose_position(motion.acting.smile_l).y)
    report.brow=maxf(report.brow,rig.get_bone_pose_position(motion.acting.brow).y)
    report.blink=maxf(report.blink,-rig.get_bone_pose_position(rig.find_bone('LidDown')).y/.070)
func start() -> void:
    var args:=OS.get_cmdline_user_args()
    dest=args[0]
    assert(OS.get_user_data_dir().replace('\\','/').contains('/万味山海-人物精修-试玩/qa/'))
    root.unfocusable=true
    root.position=Vector2i(-8100,-8100)
    root.msaa_3d=Viewport.MSAA_4X
    var lens:=Camera3D.new()
    root.add_child(lens)
    lens.current=true
    lens.near=.03
    var stage:=STUDIO.new()
    root.add_child(stage)
    stage.setup(lens)
    stage.open()
    var entries:Array=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
    for data in entries:
        var nick:String=data.id
        var who:String=nick.split('_')[0]
        var i:=CAST.IDS.find(who)
        var scene:=load('res://voyage/characters/'+nick+'.glb') as PackedScene
        var actor:=scene.instantiate() as Node3D
        root.add_child(actor)
        rig=actor.find_children('*','Skeleton3D',true,false)[0]
        var player:=actor.get_node('AnimationPlayer') as AnimationPlayer
        var portrait:=CAST.PORTRAIT.new(actor,who)
        var costume:=CAST.COSTUME.new(actor,nick)
        motion=CAST.POISE.new()
        rig.add_child(motion)
        motion.setup(rig,who)
        var line:String=CAST.SAY[i]
        var alt:String=CAST.AGAIN[i]
        lower=rig.find_bone('SpeakLower')
        upper=rig.find_bone('SpeakUpper')
        test(lower>=0 and upper>=0,nick+' missing lip joints')
        if not errors.is_empty(): quit(2);return
        stage.feature(actor)
        stage.preset(1 if i in [3,4,8,13,2,6,10] else 0)
        lens.fov=rad_to_deg(2.*atan(.919/5.50))
        lens.position=Vector3(.0,data.eye_height_m-.113,2.75)
        lens.rotation=Vector3.ZERO
        actor.rotation.y=-.147
        costume.sync_distance(2.1)
        player.play('idle')
        player.seek(0.,true)
        player.pause()
        for t in 3: await RenderingServer.frame_post_draw
        report={'id':nick,'text':line,'alt':alt,'peak_gap':0.,'min_gap':0.,'max_tip':0.,'max_nod':0.,'max_wave':0.,'max_smile':0.,'brow':0.,'blink':0.}
        series=[]
        call_count=0
        motion.modification_processed.connect(measured)
        var length:=player.get_animation('greet').length
        for frame in FRAMES:
            time_stamp=float(frame)/RATE
            var speaking:float=time_stamp-.8
            var elapsed:float=speaking if speaking>=0. and speaking<4.3 else -1.
            var face_angle:=lerpf(-.38,.147,smoothstep(.03,.59,time_stamp))
            var d:=lerpf(3.7,1.97,smoothstep(.0,.62,time_stamp))
            var anim:='greet' if speaking>=0. and speaking<length else 'idle'
            var when:=speaking if anim=='greet' else (time_stamp if speaking<0. else speaking-length)
            player.play(anim,0.)
            player.seek(when,true)
            player.pause()
            motion.follow(1./RATE,face_angle,.0,d,time_stamp,elapsed,true,line)
            portrait.tick(1./RATE,Vector3.BACK.rotated(Vector3.UP,face_angle-motion.facing())*d,d,time_stamp,motion.acting.glance)
            rig.set_bone_pose_rotation(0,rig.get_bone_pose_rotation(0))
            await RenderingServer.frame_post_draw
            var shot:=root.get_texture().get_image()
            var saved:=shot.save_webp(dest.path_join('%s-%03d.webp'%[nick,frame]),true,.924)
            test(saved==OK,nick+' capture failure')
            series.append([snappedf(time_stamp,.001),snappedf(signed_gap,.001),snappedf(portrait.eye_direction.x,.001),snappedf(motion.facing(),.001),snappedf(portrait.prev_blink,.001)])
        report.reset_mm=absf(signed_gap)
        report.samples=call_count
        report.timeline=series
        report.pauses=motion.acting.pauses
        report.beats=motion.acting.beats.size()
        test(call_count>=FRAMES-1,nick+' callbacks')
        test(report.peak_gap>1. and report.peak_gap<9.2 and report.reset_mm<.02,nick+' lip range/reset')
        test(report.max_nod>.03 and report.max_tip>.025 and report.max_smile>.009 and report.brow>.003 and report.blink>.97,nick+' character expression')
        test(report.beats>4,nick+' speech timing')
        motion.modification_processed.disconnect(measured)
        var alt_peak:=0.
        for step in 113:
            motion.follow(.04,.0,.0,2.,time_stamp+.04*step,step*.04 if step<108 else -1.,true,alt)
            alt_peak=maxf(alt_peak,motion.acting.word)
        test(alt_peak>.44 and motion.acting.word<.002 and motion.acting.last_line==alt,nick+' alternate timing')
        report.alt_peak=alt_peak
        results.append(report)
        print('ACT ',nick,' callbacks=',call_count,' jaw_mm=',report.peak_gap,' reset=',report.reset_mm,' nod=',report.max_nod,' wave=',report.max_wave,' blink=',report.blink,' errors=',errors.size())
        var file:=FileAccess.open(dest.path_join('acting.json'),FileAccess.WRITE)
        file.store_string(JSON.stringify({'errors':errors,'rate':RATE,'frames':FRAMES,'results':results},'  '))
        file.close()
        stage.clear_actor()
        actor.queue_free()
        await process_frame
        if not errors.is_empty(): quit(3); return
    stage.hide_space()
    print('PERFORMANCE PASS styles=',results.size(),' frames=',FRAMES*results.size())
    quit(0)
