shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform float age;
uniform float night_amount;
uniform bool economy;
varying vec2 island;

// 沿航程连续采样；纵向 256 米循环与脚本一致，跨界不跳相。
float rand_cell(vec2 p) {
    vec3 q = fract(vec3(p.x,mod(p.y,256.),p.x)*vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}

float eddy(vec2 p) {
    vec2 i = floor(p);
    vec2 s = fract(p);
    s = s*s*(3.-2.*s);
    return mix(mix(rand_cell(i),rand_cell(i+vec2(1.,0.)),s.x),
               mix(rand_cell(i+vec2(0.,1.)),rand_cell(i+vec2(1.)),s.x),s.y);
}

void vertex() {
    island = VERTEX.xz;
}
void fragment() {
    if (any(lessThan(island, vec2(-16384.))) || any(greaterThanEqual(island, vec2(16384.)))) {
        discard;
    }
    float outer = COLOR.r;
    float bank = 31.*COLOR.g + 15.*outer;
    float phase = age*.9817477;
    vec2 drift = vec2(cos(phase),sin(phase));
    vec2 q = vec2(UV.x*mix(5.,2.,outer)+bank, UV.y);
    float roll = eddy(q + .32*drift);
    float froth = eddy(q*vec2(3.35,2.) + vec2(roll*2.,-roll) + .56*drift.yx);
    float lace = froth;
    if (!economy) {
        vec2 bubbles = island*4.2 + vec2(froth,roll)*2.1 + drift;
        float resolved = 1.-smoothstep(.32,1.6,length(fwidth(bubbles)));
        lace = mix(froth,eddy(bubbles),resolved*.56);
    }
    float warp = UV.x + .28*(roll-.5) + .115*(froth-.5);
    float edge = smoothstep(0.,.20,UV.x)*(1.-smoothstep(.76,1.,UV.x));
    float crest = 1.-smoothstep(.035,.218,abs(warp-.62));
    float flecks = smoothstep(.42,.72,lace+.31*(roll-.45));
    float channel = smoothstep(.42,.78,froth*.52 + lace*.48 + .26*(roll-.5));
    float white = mix(channel, max(crest*(.34+froth),flecks),outer);
    vec3 ink = mix(vec3(.09,.63,.62),vec3(.92,1.,.975),clamp(white+.08,0.,1.));
    ALBEDO = ink * mix(vec3(1.),vec3(.22,.51,.63),night_amount);
    ALPHA = COLOR.a * edge * mix(.12+.48*channel,.2+.75*white,outer);
}
