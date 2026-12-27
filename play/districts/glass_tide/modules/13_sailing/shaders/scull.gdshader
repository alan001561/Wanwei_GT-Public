shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night_amount;
uniform bool economy;
uniform vec2 wet_ends = vec2(2.);
varying vec3 wood;
varying float waterline;
varying float tide_mark;

void vertex() {
    wood = VERTEX;
    waterline = dot(INSTANCE_CUSTOM,vec4(VERTEX,1.));
    tide_mark = INSTANCE_ID == 0 ? wet_ends.x : wet_ends.y;
}

void fragment() {
    // 海面是透明材质。仅保留近水薄层，让叶尖在浪下消失，不穿到水面上方。
    if (waterline < -.052) { discard; }
    vec3 ink = COLOR.rgb;
    float aa = max(.001, fwidth(wood.x));
    float brass = float(UV.x > 1.5);
    if (UV.y > .001) {
        float edge = abs(wood.x)/UV.y;
        float border = smoothstep(.70,.81,edge);
        float ridge = 1.-smoothstep(.003,.011+aa,abs(wood.x));
        float band = abs(wood.z-.972-.58*abs(wood.x));
        float line = 1.-smoothstep(.008,.014+aa,band);
        ink = mix(ink,vec3(.08,.39,.36),border);
        brass = max(line, ridge*.59);
        ink = mix(ink,vec3(.94,.71,.34),brass);
    }
    if (!economy) {
        float rings = wood.x*187.+wood.y*92.+1.8*sin(wood.z*9.);
        ink *= 1.+.077*sin(rings)*(1.-brass)*(1.-smoothstep(.3,2.,fwidth(rings)));
    }
    if (!OUTPUT_IS_SRGB) { ink = pow(ink,vec3(2.2)); }
    float wet = smoothstep(tide_mark-.06,tide_mark+.02,wood.z);
    float dip = 1.-smoothstep(-.042,.014,waterline);
    float rim = 1.-smoothstep(.002,.019+aa,abs(waterline));
    ink = mix(ink*(1.-.26*wet),vec3(.055,.34,.34),dip);
    ALBEDO = ink;
    METALLIC = .25*brass;
    ROUGHNESS = mix(.68-.3*brass,.22,max(wet,dip));
    EMISSION = ink*(.12+.05*night_amount)+vec3(.25,.52,.51)*rim*(1.-.65*night_amount);
}
