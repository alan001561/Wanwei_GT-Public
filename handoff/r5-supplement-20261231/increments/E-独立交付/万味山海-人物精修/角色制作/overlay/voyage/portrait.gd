extends RefCounted
## Per-instance face control. The GLB still plays idle and greet without this controller.
const SHADE := preload('res://voyage/portrait.gdshader')
var rig:Skeleton3D
var eye:ShaderMaterial
var blink_index := -1
var eye_direction := Vector2.ZERO
var idle_phase := 0.0
var prev_blink := -1.0
var was_close := false
var details:Array[ShaderMaterial]=[]

func _init(actor:Node3D,nick:String) -> void:
    var rigs:=actor.find_children('*','Skeleton3D',true,false)
    if rigs.is_empty(): return
    rig=rigs[0]
    blink_index=rig.find_bone('LidDown')
    if blink_index<0: return
    idle_phase=float(posmod(nick.hash(),73))*.073
    for mesh:MeshInstance3D in actor.find_children('*','MeshInstance3D',true,false):
        for i in mesh.mesh.get_surface_count():
            var orig:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
            if not orig: continue
            var id:=orig.resource_name
            var zone:=-1
            if id.ends_with('Peach') or id.ends_with('Warm_Porcelain'): zone=0
            elif id.ends_with('Combed_Hair') or id.ends_with('InkSilk') or id.ends_with('CombedSilk'): zone=1
            elif id.ends_with('Brocade') or id.ends_with('Silk_Damask'): zone=2
            elif id.ends_with('Gilt') or id.ends_with('Hammered_Gold'): zone=3
            elif id.ends_with('Glaze') or id.ends_with('HardCandy') or id.ends_with('Moon_Jade') or id.ends_with('Glazed_Jewel'): zone=4
            elif id.ends_with('PorcelainInk') or id.ends_with('Eye_Paint'): zone=5
            elif id.begins_with('Iris_'): zone=6
            elif id.ends_with('Bamboo_Leaf'): zone=7
            if zone<0: continue
            var mat:=ShaderMaterial.new()
            mat.shader=SHADE
            mat.resource_name='Portrait_'+id
            mat.set_shader_parameter('region',zone)
            if zone==6:
                var parts:=id.split('_')
                mat.set_shader_parameter('hue_low',Color(parts[1]))
                mat.set_shader_parameter('hue_high',Color(parts[2]))
                eye=mat
            if zone==1:
                var tone:='9ec7dc' if nick=='zongzi' else ('ffedb6' if nick=='guihua' else 'f2d8c7')
                mat.set_shader_parameter('strand_light',Color(tone))
            if zone==2 or zone==7:
                mat.set_shader_parameter('chart2',orig.albedo_texture!=null)
                if orig.albedo_texture:
                    mat.set_shader_parameter('cloth',orig.albedo_texture)
                    mat.set_shader_parameter('woven',true)
            if zone in [1,2,7]: details.append(mat)
            mesh.set_surface_override_material(i,mat)

    # Read the animated pose after the Skeleton3D update even when interaction processing is paused.
    # A distant actor cannot keep the shader value of the last nearby blink.
    if eye:
        rig.skeleton_updated.connect(sync_lids)
        sync_lids()

func tick(dt:float,local:Vector3,dist:float,clock:float) -> void:
    if not eye: return
    var close:=dist<8.5
    if close!=was_close:
        for mat in details: mat.set_shader_parameter('detail',1.0 if close else .0)
        was_close=close
    if not close: return
    var yaw:=atan2(local.x,local.z)
    var weight:=(1.0-smoothstep(2.4,4.9,dist))*(1.0-smoothstep(1.16,1.74,absf(yaw)))
    var ambient:=Vector2(.097*sin(clock*1.4+idle_phase),.038*sin(clock*1.86+idle_phase))
    var settle:=Vector2(clampf(.56*yaw,-.36,.36),clampf(local.y*.33,-.135,.135))
    var desired:=ambient.lerp(settle,weight)
    var moved:=eye_direction.lerp(desired,1.-exp(-dt*14.2))
    if moved.distance_squared_to(eye_direction)>.00000008:
        eye_direction=moved
        eye.set_shader_parameter('gaze',moved)

func sync_lids() -> void:
    if not eye: return
    var blend:=clampf(-rig.get_bone_pose_position(blink_index).y/.070,0.,1.)
    if absf(blend-prev_blink)>.001:
        eye.set_shader_parameter('shut',blend)
        prev_blink=blend
