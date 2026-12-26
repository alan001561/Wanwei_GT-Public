shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0, 1.0);
uniform bool low_detail;
uniform vec2 focus_xz;
varying vec3 island;
varying float slope;

float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float mottling(vec2 p) {
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	vec2 cell = floor(p);
	return mix(mix(grain(cell), grain(cell + vec2(1,0)), u.x),
		mix(grain(cell + vec2(0,1)), grain(cell + vec2(1,1)), u.x), u.y);
}

void vertex() {
	// 下沉石坪的地基层，甲板和街巷面层仍按实际标高铺设。
	VERTEX.y -= .024 * (1.0 - smoothstep(6.5, 9.0, distance(VERTEX.xz, vec2(-66.0,64.0))));
	island = VERTEX;
	slope = 1.0 - max(NORMAL.y, 0.0);
}

void fragment() {
	vec2 p = island.xz;
	float wash = mottling(p * 0.29);
	float fleck = 0.5;
	if (!low_detail && distance(p, focus_xz) < 145.0) {
		fleck = mottling(p * 7.0 + island.y * 2.1);
	}
	float wet = smoothstep(-1.08, -0.02, UV2.x + 0.26 * (wash - 0.5));
	float sand = 1.0 - smoothstep(0.5, 2.45, -UV2.x + 0.35 * wash);
	vec3 turf = mix(vec3(0.067,0.178,0.121), vec3(0.246,0.358,0.175), mottling(p * 0.037));
	vec3 beach = mix(vec3(0.30,0.31,0.23), vec3(0.62,0.52,0.33), wash);
	vec3 base = mix(turf, beach, sand);

	// 潮蚀岩层沿斜交节理延伸，水线处有浅色盐壳和青苔。
	float band = fract(island.y * 2.7 + dot(p,vec2(0.17,-0.08)) + wash * 0.47);
	float mica = 1.0 - smoothstep(0.03,0.14,abs(band - 0.32));
	vec3 shale = mix(vec3(0.052,0.097,0.118), vec3(0.23,0.32,0.325), wash + mica * 0.28);
	float crust = (1.0 - smoothstep(0.03,0.18,abs(UV2.x + wash * 0.49))) * fleck;
	shale = mix(shale, vec3(0.51,0.59,0.43), crust);
	shale = mix(shale, vec3(0.075,0.215,0.15), smoothstep(0.5,0.83,wash) * sand);
	base = mix(base, shale, max(UV.y,smoothstep(0.08,0.4,slope)));

	// 石板错缝、磨圆的边角和嵌铜导向钉，低配保留沿路辨识色。
	float path = 1.0 - smoothstep(-0.06,0.12,UV.x);
	vec2 block = vec2(p.x, p.y * 1.62);
	block.x += mod(floor(block.y),2.0) * 0.5;
	vec2 edge = abs(fract(block) - 0.5);
	float grout = smoothstep(0.445,0.495,length(max(edge - 0.38, vec2(0.0))) + 0.38);
	grout *= 1.0 - smoothstep(0.07,0.5,length(fwidth(block)));
	vec3 slab = mix(vec3(0.16,0.235,0.246),vec3(0.39,0.45,0.4),grain(floor(block)));
	slab *= 1.0 - 0.48 * grout;
	float border = 1.0 - smoothstep(0.12,0.23,abs(UV.x + 0.34));
	float studs = border * smoothstep(0.64,0.78,grain(floor(block))) * (1.0 - grout);
	slab = mix(slab,vec3(0.54,0.49,0.30),border * 0.72);
	slab = mix(slab,vec3(0.93,0.48,0.115),studs);
	base = mix(base,slab,path);
	base *= (0.83 + 0.19 * wash + 0.15 * fleck);
	ALBEDO = base * mix(vec3(1.0),vec3(0.44,0.62,0.72),wet) * mix(vec3(1.0),vec3(0.53,0.71,0.88),night);
	ROUGHNESS = mix(0.89,0.26,wet) - 0.08 * studs;
	EMISSION = vec3(1.0,0.42,0.075) * studs * night * 0.65;
}
