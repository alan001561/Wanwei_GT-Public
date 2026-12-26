shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform float grain = 0.045;
uniform bool liquid = false;
uniform bool fabric = false;
uniform bool window = false;
uniform bool paving = false;
uniform float polish = 0.85;
varying vec3 place;
varying vec3 tint;

float hash21(vec2 p) {
	vec3 s = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	s += dot(s,s.yzx+33.33);
	return fract((s.x+s.y)*s.z);
}

float mottling(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
		mix(hash21(i+vec2(0,1)),hash21(i+1.0),f.x),f.y);
}

void vertex() {
	place = VERTEX;
	tint = COLOR.rgb;
	if (fabric) {
		float gust = sin(TIME*2.0+place.x*0.68+place.y*0.52);
		VERTEX.z += gust * 0.12 * smoothstep(0.0,6.0,length(place.xy));
	}
}

void fragment() {
	vec2 p = place.xz + place.y*vec2(0.38,0.95);
	float flecks = mottling(p*0.76) + 0.52*mottling(p*4.2) - 0.76;
	vec3 base = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ALBEDO = base*(1.0+grain*flecks);
	ROUGHNESS = polish;
	if (paving) {
		float wet = smoothstep(0.16,0.49,flecks);
		ROUGHNESS = mix(polish,0.13,wet);
		ALBEDO *= 1.0-0.14*wet;
	}
	if (window) {
		EMISSION = vec3(1.0,0.48,0.15)*(0.07+1.72*dusk)*(0.9+0.13*flecks);
	}
	if (liquid) {
		// 用反射方向采样天光与日轮，避免为九口盐池新增视口。
		vec2 q = vec2(dot(p,vec2(0.64,0.77)),dot(p,vec2(0.77,-0.64)));
		float ripples = mottling(q*vec2(0.78,5.4)+vec2(0.13,-0.26)*TIME)-0.5;
		vec3 n = normalize(vec3(0.042*ripples,1.0,0.023*sin(q.y*3.7+TIME)+0.036*ripples));
		vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
		vec3 sky_ray = reflect(-eye,n);
		float fresnel = pow(1.0-clamp(eye.y,0.0,1.0),3.0);
		vec3 horizon = mix(vec3(1.0,0.65,0.42),vec3(0.43,0.44,0.69),dusk);
		vec3 sky = mix(horizon,mix(vec3(0.40,0.77,0.89),vec3(0.09,0.19,0.36),dusk), smoothstep(0.05,0.65,sky_ray.y));
		float sun = max(0.0,dot(sky_ray,normalize(vec3(0.86,0.27,-0.5))));
		float glint = 0.4*pow(sun,58.0) + 1.12*pow(sun,490.0);
		NORMAL = normalize(mat3(VIEW_MATRIX)*n);
		ROUGHNESS = 0.075 + 0.045*abs(ripples);
		ALBEDO = base*(0.90-0.37*fresnel+0.07*flecks);
		EMISSION = sky*(0.11+0.47*fresnel) + glint*mix(vec3(1.0,0.62,0.24),vec3(0.42,0.57,0.81),dusk);
	}
}
