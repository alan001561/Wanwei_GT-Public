shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 不采屏幕颜色，不映出演员。水面有深度写入，岸边没有叠放的透明平面。
uniform float clock44 = 0.0;
uniform float wet = 0.0;
uniform float night = 0.0;
uniform bool economy = false;
varying vec3 relative;
void vertex() {
    relative=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz-vec3(4096.0,-228.0,-8192.0);
    VERTEX.y += 0.014*sin(relative.x*0.94+clock44*1.4+relative.z*0.46)
                 +0.009*sin(relative.z*1.1+clock44*1.2);
}
void fragment() {
    vec2 p=relative.xz;
    float t=clock44;
    float a=sin(2.1*p.x+1.63*p.y+t*1.15+0.47*sin(p.y*2.81-t));
    float b=sin(2.74*p.y-1.36*p.x+t*1.74+0.62*sin(p.x*1.73+t));
    float rain=0.0;
    if (!economy) {
        vec2 cell=floor(p*1.72);
        float phase=fract(sin(dot(cell,vec2(13.56,4.31)))*1634.0);
        float radius=fract(phase+t*1.67);
        rain=wet*(1.0-radius)*smoothstep(0.0,0.15,radius)
            *(1.0-smoothstep(0.0,0.046,abs(length(fract(p*1.72)-0.5)-radius*0.42)));
    }
    vec3 n=normalize(vec3(a*0.054+rain*0.21,1.0,b*0.058+rain*0.072));
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    float rim=pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),3.0);
    float shine=smoothstep(1.43,1.94,a+b);
    vec3 water=mix(vec3(0.086,0.259,0.263),vec3(0.229,0.468,0.453),a*0.16+b*0.15+0.47);
    vec3 hue=mix(water,vec3(0.49,0.647,0.647),rim);
    ALBEDO=OUTPUT_IS_SRGB?hue:pow(hue,vec3(2.2));
    ROUGHNESS=0.256+wet*0.163;
    METALLIC=0.18;
    EMISSION=vec3(0.59,0.81,0.75)*(shine*0.088+rain*0.13+night*rim*0.066);
}
