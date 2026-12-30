extends Node3D
## Viewer-only portrait space. The actor is the same live mesh. Restore every affected layer on exit.
const LAYER:=1<<18
var lens:Camera3D
var original_env:Environment
var original_layers:=0
var lights:Dictionary={}
var materials:Dictionary={}
var env:Environment
var bg:MeshInstance3D
var paper:ShaderMaterial
var key:DirectionalLight3D
var fill:DirectionalLight3D
var draft:DirectionalLight3D
var legs:Skeleton3D
var left_ankle:=-1
var right_ankle:=-1
var running:=false
var index:=0
var hero:Node3D

func lamp(ang:Vector3,tint:String,energy:float) -> DirectionalLight3D:
    var light:=DirectionalLight3D.new()
    light.layers=LAYER
    light.light_cull_mask=LAYER
    light.light_color=Color(tint)
    light.light_energy=energy
    light.rotation_degrees=ang
    light.shadow_enabled=false
    add_child(light)
    return light

func setup(camera:Camera3D) -> void:
    lens=camera
    env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("527582")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("dedeea")
    env.ambient_light_energy=.67
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    bg=MeshInstance3D.new()
    var back:=QuadMesh.new()
    back.size=Vector2(2.,2.)
    bg.mesh=back
    bg.layers=LAYER
    bg.extra_cull_margin=100.
    bg.ignore_occlusion_culling=true
    bg.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(bg)
    var shade:=Shader.new()
    shade.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
void vertex(){POSITION=vec4(VERTEX.xy,-.999999,1.);}
uniform vec3 top:source_color=vec3(.2,.3,.4);
uniform vec3 lower:source_color=vec3(.9,.86,.71);
uniform vec3 light:source_color=vec3(1.,.97,.86);
uniform vec3 center=vec3(.0);
uniform vec2 left_foot=vec2(.10,.03);
uniform vec2 right_foot=vec2(-.10,.03);
uniform vec2 front=vec2(.0,1.);
uniform float weight=.0;
float footprint(vec2 pt){
    vec2 d=vec2(dot(pt,vec2(front.y,-front.x))/.078,dot(pt,front)/.149);
    return exp(-dot(d,d));
}
void fragment(){
    vec2 uv=vec2(UV.x,1.-UV.y);
    vec2 p=uv-vec2(.50,.47);
    float radial=exp(-5.32*dot(p*vec2(1.57,1.),p*vec2(1.57,1.)));
    float floor_glow=smoothstep(.63,.95,uv.y);
    vec3 c=mix(top,lower,.78*smoothstep(-.1,1.,uv.y)+.19*floor_glow);
    c=mix(c,light,.38*radial);
    // Project the same ground plane into the backdrop. Mark the two ankles independently.
    vec4 eye=INV_PROJECTION_MATRIX*vec4(2.*uv.x-1.,2.*uv.y-1.,1.,1.);
    vec3 ray=mat3(INV_VIEW_MATRIX)*eye.xyz;
    vec3 src=INV_VIEW_MATRIX[3].xyz-center;
    if(ray.y<-.000002 && src.y>0. && weight>0.){
        vec2 h=src.xz-ray.xz*(src.y/ray.y);
        float soft=exp(-dot(h,h)*6.45);
        float feet=footprint(h-left_foot)+footprint(h-right_foot);
        c=mix(c,vec3(.036,.058,.092),weight*min(.64,.225*soft+.384*feet));
    }
    float d=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
    ALBEDO=c+(d-.5)*.004;
}"""
    paper=ShaderMaterial.new()
    paper.shader=shade
    bg.material_override=paper
    key=lamp(Vector3(-33,-35,0),"ffe7cf",1.00)
    fill=lamp(Vector3(-15,49,0),"c9dffe",.29)
    draft=lamp(Vector3(-26,146,0),"ffdbbd",.48)
    visible=false
    bg.visible=false
    preset(0)

func preset(sel:int) -> void:
    index=posmod(sel,3)
    var set_lights:=[
        ["414d62","aec3be","f9e8d2","ffe7d7","d3d8ee",.84,1.28,.38,.52],
        ["b2a69d","efe4d6","fff2df","ffe6c8","f7dee0",.79,1.21,.36,.44],
        ["101a31","414663","73aaa9","c3deff","b2b4e7",.68,.85,.31,.77]][index] as Array
    paper.set_shader_parameter("top",Color(set_lights[0]))
    paper.set_shader_parameter("lower",Color(set_lights[1]))
    paper.set_shader_parameter("light",Color(set_lights[2]))
    key.light_color=Color(set_lights[3])
    env.ambient_light_color=Color(set_lights[4])
    env.ambient_light_energy=set_lights[5]
    key.light_energy=set_lights[6]
    fill.light_energy=set_lights[7]
    draft.light_energy=set_lights[8]

func clear_actor() -> void:
    for mesh in materials:
        if is_instance_valid(mesh): mesh.layers=materials[mesh]
    materials.clear()
    hero=null
    legs=null
    paper.set_shader_parameter("weight",0.)

func feature(actor:Node3D) -> void:
    if not running or hero==actor: return
    clear_actor()
    hero=actor
    for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
        materials[mesh]=mesh.layers
        mesh.layers=LAYER
    global_position=actor.global_position
    legs=actor.find_child("*Skeleton3D*",true,false) as Skeleton3D
    if not legs:
        var rigs:=actor.find_children("*","Skeleton3D",true,false)
        if not rigs.is_empty(): legs=rigs[0]
    if legs:
        left_ankle=legs.find_bone("foot.L")
        right_ankle=legs.find_bone("foot.R")
        _process(0.)

func _process(_dt:float) -> void:
    if not running or not is_instance_valid(hero) or not is_instance_valid(legs) or left_ankle<0 or right_ankle<0: return
    var base:=hero.global_position
    var facing:=hero.global_basis.z.normalized()
    var one:Vector3=legs.global_transform*legs.get_bone_global_pose(left_ankle).origin-base+facing*.029
    var two:Vector3=legs.global_transform*legs.get_bone_global_pose(right_ankle).origin-base+facing*.029
    paper.set_shader_parameter("center",base)
    paper.set_shader_parameter("front",Vector2(facing.x,facing.z))
    paper.set_shader_parameter("left_foot",Vector2(one.x,one.z))
    paper.set_shader_parameter("right_foot",Vector2(two.x,two.z))
    paper.set_shader_parameter("weight",1.)

func open() -> void:
    if running: return
    running=true
    original_layers=lens.cull_mask
    original_env=lens.environment
    lens.cull_mask=LAYER
    lens.environment=env
    for light:Light3D in get_tree().root.find_children("*","Light3D",true,false):
        if not is_ancestor_of(light) and light.light_cull_mask&LAYER:
            lights[light]=light.light_cull_mask
            light.light_cull_mask=light.light_cull_mask & ~LAYER
    visible=true
    bg.visible=true

func hide_space() -> void:
    if not running: return
    running=false
    clear_actor()
    lens.cull_mask=original_layers
    lens.environment=original_env
    for light in lights:
        if is_instance_valid(light):light.light_cull_mask=lights[light]
    lights.clear()
    visible=false
    bg.visible=false
