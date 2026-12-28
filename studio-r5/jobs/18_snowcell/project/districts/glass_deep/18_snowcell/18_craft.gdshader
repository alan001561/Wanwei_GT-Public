shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int kind = 5;
uniform float dusk : hint_range(0.,1.) = 0.;
uniform float beads : hint_range(0.,1.) = 0.;
uniform bool lean = false;
varying vec3 local_point;
varying float breath;
float dice(vec2 p) {
    vec3 r = fract(vec3(p.xyx)*.10313);
    r += dot(r,r.zyx+31.71);
    return fract((r.x+r.z)*r.y);
}
float wav(vec2 p) {
    vec2 n = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.-2.*f);
    return mix(mix(dice(n),dice(n+vec2(1,0)),f.x),mix(dice(n+vec2(0,1)),dice(n+vec2(1,1)),f.x),f.y);
}
void vertex() {
    local_point = VERTEX;
    breath = sin(TIME*4.3 + VERTEX.x*.61) * .46 + sin(TIME*7.62+VERTEX.z*2.48)*.22;
    if (kind == 12) {
        VERTEX.x += .041*breath;
        VERTEX.y += .061*sin(TIME*8.1+VERTEX.x*3.7+VERTEX.z*.62);
    }
}
void fragment() {
    vec3 al = COLOR.rgb;
    float rough = .65;
    float specular_level = .26;
    float metalness = 0.;
    float glow = 0.;
    vec2 t = UV;
    vec3 p = local_point;
    float cut = wav(p.xz*2.5+p.yy*.91);
    float grain = lean ? cut : wav(t*vec2(.83,14.7)+vec2(3.,2.)+cut*.31);
    float fres = pow(1.-abs(dot(VIEW,NORMAL)),3.);
    if (kind == 5) {
        float line = .5+.5*sin(t.y*156.2+t.x*.62+grain*6.1+cut*2.65);
        al *= .70+grain*.32+cut*.12+line*.13;
        rough = .58+grain*.21;
    } else if (kind == 6 || kind == 19) {
        metalness = .63;
        al *= .79+grain*.24+.12*cut;
        rough = .28+.16*grain;
        glow = .036+fres*.18;
    } else if (kind == 7 || kind == 14) {
        float salt = lean ? .5 : wav(p.xz*42.+p.y*9.);
        al *= .87+salt*.066+cut*.082;
        specular_level = .60;
        rough = kind == 14 ? .49 : .20;
        glow = .052+fres*.074;
        if (kind == 7 && beads > 0.01) {
            vec2 water = p.xz*33.+p.y*vec2(0.,26.);
            float d = length(fract(water)-.5);
            float bead = (1.-smoothstep(.12,.25,d))*step(.73,dice(floor(water)))*beads;
            rough -= bead*.15;
            glow += bead*.36;
        }
    } else if (kind == 8 || kind == 16) {
        float weave = sin(t.x*116.2)*sin(t.y*138.6);
        al *= .92+cut*.11+weave*.048;
        rough = .91;
    } else if (kind == 9 || kind == 12 || kind == 17 || kind == 18) {
        glow = kind == 17 ? .40 : (kind == 12 ? 1.82 : .98);
        glow *= 1.+.20*dusk+breath*.079;
        al *= .93+.07*grain;
        rough = .78;
    } else if (kind == 15) {
        al *= .77+.21*cut+.08*grain+.06*sin(t.x*33.);
        rough = .47;
    } else {
        al *= .86+.14*grain;
    }
    al = clamp(al,vec3(.01),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? al : pow(al,vec3(2.2));
    ROUGHNESS = rough;
    METALLIC = metalness;
    SPECULAR = specular_level;
    EMISSION = ALBEDO*(glow+.051*(1.-.42*dusk));
}
