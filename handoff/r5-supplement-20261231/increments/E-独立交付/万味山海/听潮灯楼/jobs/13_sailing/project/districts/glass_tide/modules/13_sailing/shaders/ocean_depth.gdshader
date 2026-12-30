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
uniform sampler2D opaque_view : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 sun_dir = vec3(0.,1.,0.);
uniform vec3 sun_radiance = vec3(1.,.88,.68);
uniform vec3 zenith = vec3(.15,.39,.64);
uniform float shower = 0.;
// Module 03 supplies the island-local lens and rotation. Stand-alone seas receive no glow.
uniform vec3 watch_origin=vec3(0.);
uniform vec2 watch_direction=vec2(0.,1.);
uniform float watch_power=0.;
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

// March only through the opaque depth buffer. A positive difference means
// the ray went behind the sampled surface. Depth is reversed in both backends.
float ray_gap(vec3 p, mat4 proj, mat4 inv, float clip_far, out vec2 uv) {
    vec4 clip = proj * vec4(p,1.);
    uv = .5 + .5 * clip.xy / max(.0001,clip.w);
    if (clip.w < .05 || any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) {
        return -1.e6;
    }
    float ds = textureLod(scene_depth,uv,0.).r;
    vec4 raw = inv * vec4(uv * 2. - 1.,mix(clip_far,1.,ds),1.);
    return raw.z / max(raw.w,.00001) - p.z;
}

vec4 water_mirror(vec3 start, vec3 ray, mat4 proj, mat4 inv, float clip_far) {
    float last = .025;
    float step_m = .115;
    vec2 sample_uv;
    float gap = -1.;
    for (int i=0; i<18; i++) {
        float distance_m = last + step_m;
        vec3 point = start + ray * distance_m;
        float now = ray_gap(point,proj,inv,clip_far,sample_uv);
        if (now < -9.e5) { break; }
        if (now >= 0. && gap < 0.) {
            float a=last;
            float b=distance_m;
            vec2 hit = sample_uv;
            for (int j=0; j<5; j++) {
                float mid = .5*(a+b);
                float diff = ray_gap(start+ray*mid,proj,inv,clip_far,sample_uv);
                if (diff >= 0.) {
                    b=mid;
                    now=diff;
                    hit=sample_uv;
                } else {
                    a=mid;
                }
            }
            float tol = .19 + .024 * b;
            if (now < tol && b>.065) {
                vec2 edge = min(hit,1.-hit);
                float weight = smoothstep(.003,.068,min(edge.x,edge.y));
                weight *= (1.-smoothstep(tol*.6,tol,now)) * (1.-smoothstep(49.,95.,b));
                return vec4(textureLod(opaque_view,hit,0.).rgb,weight);
            }
        }
        last=distance_m;
        gap=now;
        step_m*=1.37;
    }
    return vec4(0.);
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
    float chop = noise2d(local * vec2(1.33,4.65)+vec2(1.27*time,lace));
    vec2 ripples = vec2(band + lace - 1., lace + chop - 1.) * .066 + (micro - .5) * .055;
    vec2 tilt = slope * (.38 + .62 * near_view) + ripples * resolved * near_view * (1.+shower*.65);
    vec3 n = normalize(vec3(-tilt.x, 1., -tilt.y));
    vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
    float rim = .025+.975*pow(1. - clamp(dot(n, eye), 0., 1.), 4.5);
    float dark = smoothstep(.4,.96,night_amount);
    float sunset = smoothstep(.13,.4,night_amount)*(1.-dark)*(1.-shower);
    vec3 light = mix(vec3(1.),vec3(.22,.36,.55),dark);
    vec3 color = mix(water_tint*vec3(.86,.82,.89),vec3(.027,.137,.207),smoothstep(4.,31.,depth));
    color = mix(color,vec3(.062,.32,.34),harbor*.52);
    color = mix(color,vec3(.26,.49,.42),shoal*.67);
    color *= light*(.82+.26*broad+.11*(band-.5)*near_view) * (1.-.32*sunset-.17*shower);
    vec3 sky_ray = reflect(-eye,n);
    vec3 sky = mix(sky_tint,zenith,clamp(.16+sky_ray.y*.87,0.,1.));
    sky *= vec3(.82,.91,.97)*(.84+.16*broad);
    vec4 bounce=vec4(0.);
    if (!economy && length(VERTEX)<170. && eye.y>0.) {
        vec3 gentle=normalize(vec3(-tilt.x*.64,1.,-tilt.y*.64));
        vec3 ray=reflect(-eye,gentle);
        ray.y=max(.014,ray.y);
        bounce=water_mirror(VERTEX,mat3(VIEW_MATRIX)*normalize(ray),PROJECTION_MATRIX,INV_PROJECTION_MATRIX,CLIP_SPACE_FAR);
        bounce.a*=1.-smoothstep(105.,169.,length(VERTEX));
    }
    vec3 reflected=mix(sky,bounce.rgb*vec3(.83,.92,.95),bounce.a);
    float strength=mix(.13+.73*rim,.49+.42*rim,bounce.a);
    color=mix(color,reflected,strength);
    vec3 half_angle=normalize(eye+sun_dir);
    float alignment=max(0.,dot(n,half_angle));
    float sunpath=pow(alignment,190.)*.29 + pow(alignment,1600.)*1.24;
    color+=sun_radiance*sunpath*(1.-.96*bounce.a)*(1.-.88*shower);
    float caustic=1.-smoothstep(0.,.062,abs(lace+.27*band-.63));
    color+=vec3(.055,.092,.065)*caustic*shoal*near_view*resolved*light;
    float surf=sin(13.*depth-time*1.85+band*5.);
    float foam=smoothstep(.58,.88,lace+.16*surf+.13*micro)*coast*resolved;
    color=mix(color,vec3(.84,.87,.81)*light,foam*(.56+.28*micro));
    // Broken specular path from the lamp to the eye. No fixed texture painted on the sea.
    if (harbor>.001 && watch_power>.04 && eye.y>.0) {
        vec3 toward=watch_origin-vec3(island.x,0.,island.y);
        float distance_to_lens=length(toward);
        vec3 l=toward/max(distance_to_lens,.01);
        vec3 half_vec=normalize(eye+l);
        float face=pow(max(0.,dot(watch_direction,-l.xz)),12.);
        vec2 tangent=vec2(eye.z,-eye.x);
        float across_ray=dot(half_vec.xz-n.xz,tangent);
        float along_ray=dot(half_vec.xz-n.xz,eye.xz);
        float spec=exp(-across_ray*across_ray*136.-along_ray*along_ray*21.);
        spec*=.18+.82*smoothstep(.32,.73,band*.32+chop*.68);
        float near_lens=1.-smoothstep(54.,172.,distance_to_lens);
        color+=vec3(1.,.525,.169)*spec*near_lens*watch_power*(.21+.97*face)*(.48+.52*dark)*(1.-bounce.a*.42);
    }
    color=mix(color,sky_tint*.79,smoothstep(100.,510.,length(VERTEX)));
    ALBEDO = color;
    ALPHA = mix(.994,.52+foam*.38,shoal*(1.-rim)*(1.-bounce.a*.68));
}
