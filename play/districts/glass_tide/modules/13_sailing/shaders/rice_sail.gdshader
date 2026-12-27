shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform float night_amount;
uniform bool economy;
const vec3 INDIGO = vec3(.045,.28,.32);
const vec3 JADE = vec3(.09,.50,.49);
const vec3 VERMILION = vec3(.79,.20,.12);
const vec3 HONEY = vec3(.98,.68,.22);

float inside(float d, float aa) {
    return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
    vec2 uv = UV;
    float aa = max(.0004, .55*length(fwidth(uv)));
    float side = min(uv.x, 1.-uv.x);
    vec3 ink = mix(vec3(.90,.73,.47),vec3(1.,.96,.79), smoothstep(.0,.49,side));
    float pleat = fract(uv.y*7.0);
    float grain = sin(uv.x*158.+.65*sin(28.*uv.y));
    ink *= .955 + .052*sin(3.14159*pleat) + .022*grain*(1.-smoothstep(.004,.018,aa));
    // 朱红顶幅，缥青帆脚，描金浪牙与滚边。
    float tooth = abs(fract(uv.x*8.)-.5);
    float foot = .135 + .036*tooth;
    ink = mix(ink,HONEY,inside(uv.y-foot-.017,aa));
    ink = mix(ink,mix(JADE,INDIGO,uv.y*6.),inside(uv.y-foot,aa));
    ink = mix(ink,HONEY,inside(.865-.066*uv.x-uv.y,aa));
    ink = mix(ink,VERMILION,inside(.879-.066*uv.x-uv.y,aa));
    ink = mix(ink,HONEY,inside(side-.071,aa));
    ink = mix(ink,INDIGO,inside(side-.057,aa));
    ink = mix(ink,JADE,inside(side-.027,aa));
    if (!economy) {
        float wave = length(vec2(tooth*.133,uv.y-.035));
        ink = mix(ink,HONEY,inside(abs(wave-.065)-.004,aa)*.90);
        ink = mix(ink,HONEY,inside(abs(wave-.043)-.003,aa)*.65);
        float bead = abs(fract(uv.y*21.)-.5);
        ink = mix(ink,HONEY,inside(abs(side-.032)+.035*bead-.012,aa));
    }
    // 纹样沿同一片帆的 UV 着染，两面共享，桅柱从图案左缘经过。
    vec2 p = (uv-vec2(.609,.487))*vec2(.835,1.);
    float sun = length(p - vec2(0.,.066));
    ink = mix(ink,HONEY,inside(abs(sun-.206)-.006,aa));
    ink = mix(ink,mix(HONEY,vec3(1.,.82,.44),smoothstep(.04,.28,p.y)),inside(sun-.18,aa));
    float t = (p.y-.045)/.168;
    float wisp = (p.x+.010*sin(7.2*t)+.012*t)/.061;
    float steam = abs(wisp-clamp(round(wisp),-1.,1.))*.061;
    ink = mix(ink,VERMILION,inside(max(steam-.014+.006*t, max(-t,t-1.)*.13),aa));
    float bowl = max(p.y, length(p*vec2(.95,1.23)-vec2(0.,.048))-.211);
    ink = mix(ink,VERMILION,inside(min(bowl,max(abs(p.x)-.089,abs(p.y+.135)-.016)),aa));
    ink = mix(ink,INDIGO,inside(max(abs(p.y)-.015,abs(p.x)-.23),aa));
    ink = mix(ink,HONEY,inside(max(abs(p.y+.038)-.008,abs(p.x)-.19),aa));
    ink = mix(ink,HONEY,inside(abs(p.x)+abs(p.y+.082)-.034,aa));
    if (!OUTPUT_IS_SRGB) {
        ink = pow(ink, vec3(2.2));
    }
    ROUGHNESS = .92;
    ALBEDO = ink*.91;
    EMISSION = ink*(.22-.08*night_amount);
}
