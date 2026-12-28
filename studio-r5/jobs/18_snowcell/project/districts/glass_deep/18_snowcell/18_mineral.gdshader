shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 乳冰保留实心背面。以岩层方向和厚度决定吸光，避免透明物排序断层。
uniform int kind = 1;
uniform float ice_depth = 2.45;
uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform bool lean = false;
uniform float runoff : hint_range(0.0,1.0) = 0.0;
uniform vec3 focus = vec3(0.0, -228.0, -4096.0);
varying vec3 bed;
varying vec3 face;

float hash21(vec2 p) {
    vec3 a = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
    a += dot(a,a.yzx + 33.33);
    return fract((a.x+a.y)*a.z);
}
float stone(vec2 p) {
    vec2 i = floor(p);
    vec2 t = fract(p);
    t = t*t*(3.0-2.0*t);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),t.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),t.x),t.y);
}
float stripe(float d,float width) {
    float aa = min(0.45,0.7*fwidth(d)+0.003);
    return 1.0-smoothstep(width, width+aa, abs(fract(d)-0.5));
}
void vertex() {
    bed = VERTEX + vec3(0.0,228.0,4096.0);
    face = NORMAL;
}
void fragment() {
    vec3 p = bed;
    vec3 a = normalize(face);
    vec2 flat_p = p.xz + p.y*vec2(0.113,-0.075);
    vec2 rock_p = vec2(dot(p.xz,vec2(0.42,0.67)),p.y);
    float l = stone(flat_p*0.16);
    float q = stone(rock_p*vec2(0.17,0.27)+l*0.95);
    float joint = p.y*0.82+0.13*sin(p.x*0.28+p.z*0.19)+0.075*p.x+0.031*p.z+q*0.53;
    float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.5);
    vec3 base = COLOR.rgb;
    vec3 shine = vec3(0.);
    float rough = 0.71;
    float shade = mix(0.74,1.08,clamp(0.5+a.y*0.5,0.,1.));
    float water = 0.;
    if (kind <= 2) {
        float layers = stripe(joint,0.036) + stripe(joint*2.76+0.31,0.018)*0.28;
        float edge = stripe(dot(flat_p,vec2(0.27,-0.12))+1.43*l+q*0.27,0.005);
        float bubble = 0.;
        if (!lean) {
            vec2 cell = flat_p*13.4 + rock_p*4.2;
            float inclusion = hash21(floor(cell));
            float r = length(fract(cell)-vec2(0.5));
            bubble = smoothstep(0.916,1.,inclusion)*(1.-smoothstep(.045,.19,r))*0.6;
            edge += stripe(dot(flat_p,vec2(-.19,.31))+stone(flat_p*.32)*.97,0.004)*.43;
        }
        float skin = 1.0-exp(-ice_depth*0.24);
        float top = max(0.,a.y);
        float soft = smoothstep(.63,.91,l*.55+q*.45);
        float fleck = min(1.0,0.60*layers*(1.0-.69*top)+edge*.40+bubble+soft*.42);
        base *= 0.76+q*.26+l*.19;
        base = mix(base,vec3(0.82,0.99,1.0),fleck);
        float glint = smoothstep(.84,1.0,sin(.58*p.x+.31*p.z+.36*TIME+q*3.0))*top;
        shine = vec3(.16,.54,.66)*((.10+.14*skin)*rim+fleck*.091+.022+glint*.081);
        rough = clamp(.15+skin*.25+l*.18-fleck*.12,.12,.58);
        water = runoff;
    } else if (kind == 3 || kind == 4) {
        float flake = lean ? q : stone(flat_p*2.2+rock_p*3.24)*.5+q*.5;
        float layer = stripe(joint*1.4+l,0.017)*.34;
        float oc = smoothstep(.08,.89,q*.5+l*.28+flake*.22);
        base *= .69+oc*.44+layer*.25;
        if (kind == 3) {
            vec2 slate = flat_p*vec2(.56,.71)+vec2(.009*l,.012*q);
            slate.x += floor(slate.y)*.43;
            vec2 seams = abs(fract(slate)-.5);
            float grout = smoothstep(.476,.494,max(seams.x,seams.y))*(1.-smoothstep(.02,.18,fwidth(slate.y)));
            base *= 1.04-grout*.39*max(a.y,0.);
            water = smoothstep(.61,.84,l+.15*q)*.7;
        }
        rough = .84-.16*q;
    } else if (kind == 11) {
        float wave = sin(p.x*1.56+p.z*.31+TIME*1.02+l*5.6);
        float eddy = stone(flat_p*.67+vec2(.1*TIME,wave*.11));
        float current = stripe(eddy*2.4+wave*.13,.031);
        shine = vec3(.11,.44,.53)*(.22*rim+.14*current);
        base *= .63+.41*eddy+.21*current;
        rough = .19;
    } else {
        float flour = lean ? l : stone(flat_p*7.9+rock_p*5.7);
        base *= .81+q*.095+l*.07+flour*.071;
        shine = vec3(.15,.31,.39)*(.1+rim*.28);
        rough = .57+q*.16;
    }
    float vicinity = 1.-smoothstep(0.,8.,length((focus+vec3(0.,228.,4096.))-bed));
    water *= vicinity;
    base *= 1.-.16*water;
    rough = mix(rough,.09,water);
    base = clamp(base*shade,vec3(.012),vec3(.981));
    ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
    EMISSION = shine*(1.-.18*dusk) + ALBEDO*vec3(.035,.049,.071)*(1.-.47*dusk);
    ROUGHNESS = rough;
    SPECULAR = kind <= 2 || kind == 11 ? .58 : .24;
}
