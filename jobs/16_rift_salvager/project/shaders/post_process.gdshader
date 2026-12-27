shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.17;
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
    vec3 color = source.rgb * (1.0 - vignette * vignette_strength);
    // A small highlight halo without rebuilding the full screen mip chain.
    vec2 px = SCREEN_PIXEL_SIZE * 1.6;
    vec3 glow = max(texture(screen_texture, uv + px).rgb - 0.78, vec3(0.0));
    glow += max(texture(screen_texture, uv - px).rgb - 0.78, vec3(0.0));
    glow += max(texture(screen_texture, uv + vec2(px.x, -px.y)).rgb - 0.78, vec3(0.0));
    glow += max(texture(screen_texture, uv + vec2(-px.x, px.y)).rgb - 0.78, vec3(0.0));
    color += glow * 0.065;
    if (impact > 0.001) {
        float grain = (hash21(FRAGCOORD.xy + TIME) - 0.5) * 0.014;
        color += (vec3(grain) + vec3(0.07, 0.035, 0.012) * vignette) * impact;
    }
    COLOR = vec4(color, source.a);
}

