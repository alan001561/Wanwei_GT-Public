shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 木、竹、篷布与釉陶各按线性顶点色着色。灯笼漫反射补足檐下的间接光。
uniform sampler2D weathered : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wood = 0.0;
uniform float metal = 0.0;
uniform float rough = 0.67;
uniform float night = 0.0;
uniform float rain = 0.0;
varying vec3 local_p;
varying vec3 t;
varying vec3 wharf;
varying float upper;
void vertex() {
    local_p = VERTEX;
    t = pow(max(COLOR.rgb,vec3(0.0005)),vec3(OUTPUT_IS_SRGB ? 0.47 : 0.92));
    wharf = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz - vec3(-256.,1.42,100.);
    upper = max(0.0,(MODEL_NORMAL_MATRIX * NORMAL).y);
}
void fragment() {
    vec3 ink = t;
    if (wood > 0.5) {
        vec2 uv = vec2(local_p.x*.26 + local_p.y*.62,local_p.z*.41 + local_p.y*.18);
        vec3 map = texture(weathered,uv).rgb;
        float fiber = dot(map,vec3(.32,.54,.14));
        float grain = 0.67 + min(.54, fiber * (OUTPUT_IS_SRGB ? 1.15 : 3.1));
        ink *= grain * vec3(1.,1.025,1.055);
    }
    // 桌面的暖反弹逐渐过渡到海面反射的蓝绿色。
    float k = abs(wharf.z);
    float u = abs(mod(wharf.x+1.45,9.8)-4.9);
    float falloff = length(vec3(max(u-1.23,0.),(k-4.46)*0.78,wharf.y-1.82));
    float lamp = pow(max(0.0,1.0-falloff/5.32),2.0);
    float end = max(0.0,1.0-length(vec2(wharf.x+23.,wharf.z*.54))/4.8);
    float arch = max(0.0,1.0-length(vec2(abs(wharf.x+.945)-18.88,wharf.z*.54))/3.85);
    float strip = max(0.0,1.0-abs(mod(wharf.x+6.,10.)-5.)/3.)*max(0.,1.-k/6.);
    vec3 glow = vec3(1.0,.62,.35)*(lamp*.46 + end*.44 + arch*.38 + strip*.16);
    vec3 fill = mix(vec3(.53,.56,.62),vec3(.23,.31,.46),night) + glow*(.56+night*.92);
    ALBEDO = ink*(1.-.13*night);
    ROUGHNESS = max(.21,rough-upper*.27*rain*wood);
    SPECULAR = .28 + rain*.13;
    METALLIC = metal;
    EMISSION = ink*fill*(OUTPUT_IS_SRGB ? .81 : .44);
}
