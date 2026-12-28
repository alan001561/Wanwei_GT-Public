shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0, 1) = 0.0;
varying vec3 island;

void vertex() {
	island = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
	           mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

void fragment() {
	int k = int(UV2.x+.5);
	vec3 c = COLOR.rgb;
	vec2 p = island.xz + island.y*vec2(.35,.91);
	float mottling = noise_at(p*4.3);
	float sugar = noise_at((island.xz+island.y*vec2(-.61,.38))*34.);
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.), 2.);
	float rough = .62;
	vec3 glow = vec3(0.);
	if (k == 13) {
		// 糖浆浇在错缝石板上。视线与上方灯市高度相交，潮痕将灯影拉开。
		vec2 tile = island.xz*vec2(1.5,.78);
		tile.y += floor(tile.x)*.5;
		vec2 seam = abs(fract(tile)-.5);
		float edge = smoothstep(.467,.5,max(seam.x,seam.y));
		float swirl = noise_at(p*.9+vec2(mottling*.29));
		float lake = smoothstep(.21,.53,swirl);
		vec3 ray = mat3(INV_VIEW_MATRIX)*VIEW;
		vec2 mirror = p-ray.xz*3.9/max(ray.y,.095);
		mirror += (mottling-.5)*vec2(.9,.5);
		vec2 uv = fract((mirror-vec2(0.,63.5))/vec2(4.9,6.6))-.5;
		float flare = exp(-dot(uv,uv*vec2(29.,135.)));
		c *= (.88+.2*hash(floor(tile)))*(1.-edge*.57);
		c = mix(c, vec3(.94,.45,.11), .34*lake);
		c *= .72+.28*swirl;
		float streak = .55+.45*noise_at(island.xz*vec2(24.,1.8));
		glow = vec3(1.,.49,.12)*(.24+night*.72)*lake*(.25+1.65*flare)*(.32+rim)*streak;
		rough = .41-.27*lake+.26*edge;
		NORMAL = normalize(NORMAL+vec3(.045*(mottling-.5),.025*(swirl-.5),0.));
	} else if (k == 10) {
		float toast = smoothstep(.23,.77,mottling*.63+noise_at(p*1.3)*.37);
		c *= mix(vec3(1.12,1.07,.94),vec3(.84,.55,.38),toast);
		c = mix(c,vec3(1.,.91,.69),smoothstep(.79,.96,sugar)*.53);
		glow = c*(.11+.17*night+.15*rim);
		rough = .22+.29*sugar;
	} else if (k == 6) {
		vec2 lattice = abs(fract(vec2(UV.x*3., UV.y*3.))-.5);
		float frame = smoothstep(.44,.49,max(lattice.x,lattice.y));
		c *= vec3(.96,.72,.5)*(1.-.81*frame);
		glow = c*vec3(1.,.78,.52)*(.42+1.76*night);
	} else if (k == 12) {
		float band = .87+.075*cos(UV.y*32.)+.05*sugar;
		float pulse = .98+.02*sin(TIME*2.1+island.x*.53);
		glow = c * band * pulse * vec3(1.,.59,.24) * (.32+night*1.62) * (1.-.87*rim);
		c *= vec3(.84,.65,.53)*band;
		rough = .38;
	} else if (k == 9 || k == 11) {
		rough = (k == 11) ? .45 : .16;
		c *= .9+.12*sugar;
		glow = c*(.16+.23*night+.16*rim);
	} else if (k == 4) {
		METALLIC = .54;
		rough = .29;
		glow = c*night*.19;
	} else if (k == 0) {
		c *= .81+.13*mottling+.06*sin(UV.y*91.+mottling*3.+sin(UV.x*2.));
		rough = .47;
		glow = (c+.038)*vec3(1.,.52,.29)*(.29+night*.31);
	} else if (k == 5) {
		c *= .94+.06*sin(UV.x*89.)*sin(UV.y*89.);
		glow = c*night*.24;
	} else {
		c *= .81+.22*mottling+.08*sugar;
		rough = .32;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	EMISSION = glow;
}
