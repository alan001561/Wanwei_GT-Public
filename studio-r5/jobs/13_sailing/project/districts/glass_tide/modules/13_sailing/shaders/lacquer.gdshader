shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night_amount;
uniform bool economy;
varying vec3 local_p;

void vertex() {
    local_p = VERTEX;
}

void fragment() {
    vec3 ink = COLOR.rgb;
    if (!OUTPUT_IS_SRGB) {
        ink = pow(ink, vec3(2.2));
    }
    vec3 p = local_p;
    float material = UV.x;
    ROUGHNESS = .69;
    if (material > 4.5) {
        float seam = min(UV.y,1.-UV.y);
        float aa = max(.001, fwidth(UV.y)*.5);
        float line = 1.-smoothstep(.008-aa,.018+aa,seam);
        ink *= 1. - .56*line*(1.-smoothstep(.03,.18,aa));
        if (!economy) {
            float fiber = UV.y*42. + .7*sin(3.15*p.z);
            ink *= 1. + .056*sin(fiber)*(1.-smoothstep(.025,.09,aa));
        }
        float shade = smoothstep(.35,.84,p.z) * (1.-smoothstep(3.08,3.55,p.z));
        ink *= 1.-.30*shade*(1.-smoothstep(1.,1.25,abs(p.x)));
    } else if (material > .5 && material < 1.5 && !economy) {
        float rings = 57.0 * (p.x + 1.27*p.y) + 1.9*sin(2.4*p.z + 3.0*p.x);
        float grain = .62*sin(rings) + .38*sin(2.72*rings + p.z);
        ink *= 1.0 + .11*grain*(1.0-smoothstep(.45,3.8,fwidth(rings)));
    } else if (material > 1.5 && material < 2.5) {
        METALLIC = .22;
        ROUGHNESS = .34;
    } else if (material > 3.5) {
        float reeds = 85.0*atan(p.x, p.y - 1.38);
        ink *= .96 + .10*cos(reeds)*(1.-smoothstep(1.,3.7,fwidth(reeds)));
    }
    ALBEDO = ink;
    EMISSION = ink * (.12 + .045*night_amount);
    if (!economy) {
        vec3 to_lamp = vec3(abs(p.x)-1.193, p.y-1.398, p.z-3.314);
        float bounce = max(0.,1.-dot(to_lamp,to_lamp)*1.33);
        EMISSION += vec3(.98,.41,.085)*ink*bounce*bounce*(.12+.61*night_amount);
    }
    if (material > 2.5 && material < 3.5) {
        EMISSION = vec3(1., .50, .085) * (.55 + 1.8*night_amount) * ink;
    }
}
