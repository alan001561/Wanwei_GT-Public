shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.28;
uniform float impact = 0.0;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    vec4 source = textureLod(screen_texture, uv, 0.0);
    float dist = distance(uv, vec2(0.5));
    float vignette = smoothstep(0.24, 0.76, dist);
    float grain = (hash21(uv * 1280.0 + TIME * 0.1) - 0.5) * 0.035 * impact;
    vec3 color = source.rgb;
    color.r = textureLod(screen_texture, uv + (uv - .5) * .004 * impact, 0.0).r;
    vec3 bloom = textureLod(screen_texture, uv, 2.0).rgb;
    color += max(bloom - .76, vec3(0.0)) * .19;
    color = mix(color, color * vec3(0.94, 0.99, 1.0), vignette * vignette_strength);
    color += vec3(grain);
    COLOR = vec4(color, source.a);
}

