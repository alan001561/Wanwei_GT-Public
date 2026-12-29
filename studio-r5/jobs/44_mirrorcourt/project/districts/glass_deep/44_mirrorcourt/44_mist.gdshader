shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;

// 细雨采用绕轴收尖的水滴，蒸汽为连续卷起的立体薄壳。实例色携带每颗微粒的衰减。
varying vec4 droplet;
void vertex(){
    droplet = COLOR;
}
void fragment(){
    float rim = abs(dot(normalize(NORMAL),VIEW));
    float fringe = 0.19 + 0.81 * smoothstep(0.0,0.73,rim);
    vec3 srgb = droplet.rgb;
    ALBEDO = OUTPUT_IS_SRGB ? srgb : pow(srgb,vec3(2.2));
    ALPHA = min(0.84,droplet.a * fringe);
}
