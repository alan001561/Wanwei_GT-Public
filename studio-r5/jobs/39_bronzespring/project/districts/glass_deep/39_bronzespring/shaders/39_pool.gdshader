shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep : source_color = vec4(0.058,0.327,0.337,1.);
uniform vec4 shoal : source_color = vec4(0.384,0.721,0.645,1.);
uniform float scale_m = 1.;
uniform float wave = .006;
uniform float impact = .0;
uniform float rain = .0;
uniform float warm = .0;
uniform float night = .0;
uniform float soup = .0;
uniform vec2 source_uv = vec2(.5,.5);
varying vec2 flat_uv;

void vertex() {
	flat_uv = UV;
	vec2 q = UV * 2. - 1.;
	float falloff = clamp((1. - length(q)) * 7., 0., 1.);
	float r = length(UV - source_uv) * scale_m;
	VERTEX.y += wave * falloff * (.54 * sin(q.x * 8.7 + q.y * 3.5 + TIME * 1.7)
		+ .29 * sin(q.y*12.2 - TIME*2.2) + .32*impact*cos(26.*r-TIME*7.));
}

void fragment() {
	vec2 v = flat_uv * 2. - 1.;
	float r = length(v);
	vec2 df = flat_uv - source_uv;
	float radial = length(df) * scale_m;
	float hit = cos(radial*26. - TIME*7.) * exp(-radial*2.4) * impact;
	vec2 p = v * clamp(scale_m * 4., 5., 27.);
	float s = sin(.6*p.x+.9*p.y+TIME*1.3) + .44*cos(2.7*p.y-TIME*.93);
	float t = cos(.55*p.y-.73*p.x+TIME*1.21) + .36*sin(2.31*p.x+TIME*.884);
	float lace = smoothstep(.84,.99,1.-abs(s*t)*.75) * .119;
	float rim = smoothstep(.75,.99,r + .008*s);
	float brine = smoothstep(.921,.99,r + .012*t);
	float drops = rain * abs(sin(31.*r - TIME*6.1)) * .069;
	float facing = pow(1.-max(0.,dot(normalize(NORMAL),normalize(VIEW))),3.);
	vec3 col = mix(deep.rgb,shoal.rgb,clamp(.36+.12*s+.069*t+.25*rim+hit*.31,0.,1.));
	float ring = pow(max(0.,cos(radial*21.-TIME*6.2)),12.)*exp(-radial*1.9)*impact;
	col += (lace + .09*brine + ring*.48 + drops + .29*facing)*(1.-.75*soup);
	ALBEDO = col;
	ROUGHNESS = .215 + .099*rim + .096*soup;
	SPECULAR = .335;
	METALLIC = .055;
	NORMAL_MAP = normalize(vec3(s*.15+hit*.18,t*.14+hit*.091,1.))*.5+.5;
	NORMAL_MAP_DEPTH = .68;
	EMISSION = col * (.135 + .12*warm + .127*night);
}
