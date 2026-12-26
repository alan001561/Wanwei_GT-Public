shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform float age;
uniform float night_amount;
varying vec2 island;

void vertex() {
    island = VERTEX.xz;
}
void fragment() {
    if (any(lessThan(island, vec2(-16384.))) || any(greaterThanEqual(island, vec2(16384.)))) {
        discard;
    }
    vec2 q = island * vec2(6.1, 4.8);
    float swirls = sin(q.x + 2.1 * sin(q.y + age)) * cos(.68 * q.y - 1.8 * age);
    float bubbles = abs(sin(2.5 * q.x - q.y + swirls) + cos(1.9 * q.y + age * 3.));
    float lace = smoothstep(.26, 1.32, bubbles + .58 * swirls);
    float edge = 1. - smoothstep(.025, .51, abs(UV.x - .5 + swirls * .14));
    ALBEDO = mix(vec3(.37, .89, .83), vec3(.95, 1., .98), lace)
        * mix(vec3(1.), vec3(.24, .54, .67), night_amount);
    ALPHA = COLOR.a * edge * (.24 + .68 * lace);
}
