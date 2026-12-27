shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;

uniform vec2 patch_center;
uniform float wave_time;
uniform vec3 wave_a;
uniform vec3 wave_b;
uniform vec3 wave_c;
uniform vec3 amplitude;
uniform vec2 wind_dir = vec2(1., 0.);
uniform vec2 current = vec2(0.17, -0.08);
uniform vec3 water_tint : source_color = vec3(0.047, 0.38, 0.49);
uniform vec3 sky_tint : source_color = vec3(0.64, 0.86, 0.91);
uniform float night_amount;
uniform bool economy;
uniform bool has_depth;
uniform vec4 depth_rect = vec4(0., 0., 1., 1.);
uniform sampler2D bathymetry : filter_linear, repeat_disable;
uniform sampler2D sea_controls : filter_linear, repeat_disable;
uniform bool chart_active = false;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec2 island;
varying vec2 slope;

float depth_at(vec2 p) {
    vec2 uv = (p - depth_rect.xy) / depth_rect.zw;
    if (has_depth && all(greaterThanEqual(uv, vec2(0.))) && all(lessThan(uv, vec2(1.)))) {
        float sample_mm = textureLod(bathymetry, uv, 0.).r;
        if (!chart_active) { return sample_mm; }
        if (sample_mm < 1000000.) { return -.001 * sample_mm; }
    }
    if (chart_active) {
        vec2 q = (p + 16384.) / 64.;
        vec2 t = smoothstep(vec2(1.),vec2(63.),fract(q)*64.);
        return textureLod(sea_controls,(floor(q)+t+.5)/513.,0.).r*.001;
    }
    return 1000.;
}

vec2 across(vec2 d) { return vec2(d.y, -d.x); }

void vertex() {
    // 单张连续网格。近景约每米一格，外围向岛界疏开，波相始终用岛坐标。
    vec2 v = VERTEX.xz;
    vec2 span = vec2(16384.) - sign(v) * patch_center;
    vec2 linear = min(span, vec2(56.));
    island = patch_center + sign(v) * (linear * abs(v) + (span - linear) * pow(abs(v), vec2(9.)));
    island = clamp(island, vec2(-16384.), vec2(16384.));
    vec2 q = vec2(dot(island, wind_dir), dot(island, across(wind_dir)));
    vec3 arg = vec3(q, -wave_time);
    vec3 phase = vec3(dot(wave_a, arg), dot(wave_b, arg), dot(wave_c, arg));
    float shelter = mix(0.16, 1., smoothstep(22., 142., distance(island, vec2(-96., 64.))));
    float scale = shelter * smoothstep(0., 2.5, depth_at(island));
    vec3 deriv = amplitude * cos(phase) * scale;
    vec2 grad = wave_a.xy * deriv.x + wave_b.xy * deriv.y + wave_c.xy * deriv.z;
    slope = wind_dir * grad.x + across(wind_dir) * grad.y;
    VERTEX = vec3(island.x, dot(sin(phase), amplitude) * scale, island.y);
}

float hash(vec2 p) {
    vec3 a = fract(p.xyx * vec3(.1031, .11369, .13787));
    a += dot(a, a.yzx + 19.19);
    return fract((a.x + a.y) * a.z);
}

float noise2d(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3. - 2. * f);
    return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x),
               mix(hash(i + vec2(0., 1.)), hash(i + vec2(1.)), f.x), f.y);
}

void fragment() {
    float depth = depth_at(island);
    if (depth <= 0.) { discard; }
    float z = textureLod(scene_depth, SCREEN_UV, 0.).r;
    vec4 bed = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., mix(CLIP_SPACE_FAR, 1., z), 1.);
    if (z > 0.000001 && bed.w > 0.) {
        vec3 to_floor = mat3(INV_VIEW_MATRIX) * (bed.xyz / bed.w - VERTEX);
        depth = min(depth, max(0., -to_floor.y));
    }
    float harbor = 1. - smoothstep(28., 220., distance(island, vec2(-96., 64.)));
    float shoal = 1. - smoothstep(0.2, 3.3, depth);
    float coast = 1. - smoothstep(.05, 1.25, depth);
    float time = wave_time;
    vec2 drift = current + wind_dir * .31;
    vec2 q = island - drift * time + coast * wind_dir * sin(time * 1.4 + depth * 1.75) * .34;
    vec2 local = vec2(dot(q, wind_dir), dot(q, across(wind_dir)));
    float broad = noise2d(local * vec2(.058, .033));
    float band = noise2d(local * vec2(.59, .17) + broad * 2.);
    float lace = noise2d(local * vec2(2.9, 1.22) + 2.8 * band);
    float footprint = max(length(dFdx(island)), length(dFdy(island)));
    float resolved = 1. - smoothstep(.14, .90, footprint);
    lace = mix(.5, lace, resolved);
    float micro = lace;
    if (!economy) {
        float fine = noise2d(local.yx * vec2(3.7, 9.2) + vec2(lace, time * .52));
        micro = mix(lace, fine, 1. - smoothstep(.04, .21, footprint));
    }
    float near_view = 1. - smoothstep(27., 120., length(VERTEX));
    vec2 ripples = vec2(band - .5, lace - .5) * .16 + (micro - .5) * .08;
    vec2 tilt = slope * (.35 + .65 * near_view) + ripples * near_view;
    vec3 n = normalize(vec3(-tilt.x, 1., -tilt.y));
    vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
    float rim = pow(1. - clamp(dot(n, eye), 0., 1.), 4.);
    vec3 color = mix(water_tint, vec3(.018, .118, .229), smoothstep(9., 48., depth) * .80);
    // 远处水色连续地收进外海，避免测深范围边缘出现在地平线上。
    float haze = smoothstep(92., 245., length(VERTEX));
    color = mix(color, vec3(.018, .118, .229), .80 * haze);
    color = mix(color, vec3(.029, .52, .475), harbor * .80);
    color = mix(color, vec3(.35, .85, .695), shoal);
    color *= .79 + .26 * broad + .17 * (band - .5) * near_view;
    color = mix(color, sky_tint, .05 + .46 * rim);
    float caustics = 1. - smoothstep(.0, .07, abs(lace + .32 * band - .69));
    color += vec3(.21, .32, .24) * caustics * shoal * near_view;
    float surf = sin(12. * depth - time * 2.3 + band * 4.);
    float foam = smoothstep(.48, .89, lace + .2 * surf + micro * .18) * coast;
    float glitter = smoothstep(.84, 1.06, micro * .45 + lace * .55 + 1.1 * tilt.x);
    float crest = smoothstep(.75, .91, band + .11 * lace) * smoothstep(.52, .85, lace);
    color += vec3(.48, .60, .57) * ((glitter * .45 + crest * .17) * near_view * resolved + foam);
    color = mix(color, mix(water_tint, vec3(.018, .118, .229), .80) * .75 + sky_tint * .25, haze);
    color *= mix(vec3(1.), vec3(.17, .32, .49), night_amount);
    ALBEDO = color;
    ALPHA = mix(.97, .54 + foam * .38, shoal * (1. - rim));
}
