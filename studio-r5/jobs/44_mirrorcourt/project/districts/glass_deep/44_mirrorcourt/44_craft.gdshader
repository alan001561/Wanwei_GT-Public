shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 16 组周期材质。UV 以单元计，顶点色为材料色，透明通道仅存材质编号。
uniform sampler2D pattern : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D micro : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float wet : hint_range(0.0,1.0) = 0.0;
uniform float night : hint_range(0.0,1.0) = 0.0;
uniform float clock44 = 0.0;
uniform bool economy = false;
uniform vec3 stain = vec3(1.0);
varying vec3 world;
varying vec3 piece;
varying vec3 wood_tint;
varying flat float field;

void vertex() {
    piece = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    field = floor(COLOR.a * 15.0 + 0.5);
    wood_tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
}

void fragment() {
    vec2 cell = vec2(mod(field,4.0),floor(field/4.0));
    vec2 uv = (cell * 272.0 + vec2(8.0) + fract(UV)*256.0) / 1088.0;
    vec2 du = dFdx(UV) * (256.0 / 1088.0);
    vec2 dv = dFdy(UV) * (256.0 / 1088.0);
    float extent = max(length(du),length(dv)) * 1088.0;
    float detail = 1.0 - smoothstep(3.8,16.0,extent);
    float limit = max(1.0,extent/8.0);
    vec3 neutral = vec3(OUTPUT_IS_SRGB ? 0.79 : 0.587);
    vec3 grain = textureGrad(pattern,uv,du/limit,dv/limit).rgb;
    vec4 data = textureGrad(micro,uv,du/limit,dv/limit);
    vec3 tint = wood_tint * mix(vec3(1.0),grain/neutral,detail);
    if (field==1.0 || field==5.0 || field==3.0 || field==8.0) {
        tint *= stain;
    }
    float damp = wet * (0.67 + 0.23*sin(world.x*1.34+sin(world.z*1.51))+0.1*cos(world.z*2.73));
    float polish = 0.0;
    if (field == 10.0) {
        // 以通道自身的错缝为依据累积细粉。行人走亮的内沿遇湿才呈现水痕。
        vec2 lane = UV*vec2(3.0,4.0);
        lane.x += floor(lane.y)*0.5;
        vec2 inset = abs(fract(lane+0.5)-0.5)*vec2(0.96,0.43);
        float edge = min(inset.x,inset.y);
        vec2 q = world.xz-vec2(4096.0,-8192.0);
        float buff = sin(dot(q,vec2(0.52,1.1))+0.62*sin(q.x*2.64)) * 0.5 + 0.5;
        float silt = (1.0-smoothstep(0.004,0.05,edge))*buff*detail;
        float walk = smoothstep(0.033,0.17,edge) * (0.33+0.67*buff);
        tint *= vec3(1.0)-vec3(0.23,0.116,0.14)*silt;
        tint *= 0.963 + 0.065*walk + 0.019*sin(q.y*0.61+q.x*0.26);
        damp *= 0.63+0.36*buff;
        polish = 0.127*walk*detail;
    }
    if (field==0.0 || field==2.0 || field==9.0 || field==10.0 || field==12.0) {
        tint *= 1.0 - damp*0.21;
        if (field==2.0) {
            // 墙脚风化与沿墙移动的月光。只在粉墙上起作用。
            float h = piece.y;
            float foot = 1.0 - smoothstep(0.39,1.15+0.15*sin(world.z*6.0+world.x*3.0),h);
            tint *= vec3(1.0)-foot*vec3(0.23,0.18,0.14);
            float track = world.x*0.79+world.z*0.57+world.y*0.94-clock44*0.18;
            float pool = pow(max(0.0,cos(track)),6.0)*smoothstep(0.7,2.8,h);
            tint *= 0.94;
            EMISSION = tint * vec3(0.15,0.23,0.27)*pool*night;
        }
    } else {
        damp *= 0.22;
    }
    if (field==14.0) {
        float pulse = 0.986 + 0.014*sin(clock44*2.6+world.y);
        EMISSION = tint * vec3(1.0,0.84,0.65) * (0.24+0.73*night) * pulse;
    }
    if (field==4.0) {
        EMISSION = tint * vec3(0.074,0.051,0.033)*night;
    }
    if (!FRONT_FACING) { NORMAL = -NORMAL; }
    // 任意方向上的石板、柱身和帘布从连续 UV 求切线，省去额外顶点通道。
    if (!economy && detail>0.02) {
        vec3 dx = dFdx(VERTEX);
        vec3 dy = dFdy(VERTEX);
        vec3 px = cross(dy,NORMAL);
        vec3 py = cross(NORMAL,dx);
        vec3 tangent = px*du.x+py*dv.x;
        vec3 bitangent = px*du.y+py*dv.y;
        float gain = inversesqrt(max(0.00000000001,max(dot(tangent,tangent),dot(bitangent,bitangent))));
        vec2 bump = data.rg*2.0-1.0;
        NORMAL = normalize(NORMAL+(tangent*bump.x+bitangent*bump.y)*gain*0.64*detail);
    }
    ALBEDO = clamp(tint,vec3(0.0),vec3(0.97));
    ROUGHNESS = clamp(data.b-damp*0.28-polish,0.17,0.99);
    METALLIC = data.a;
    SPECULAR = 0.34;
}
