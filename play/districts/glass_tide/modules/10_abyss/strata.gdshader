shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float tide = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform bool cheap = false;
uniform int finish = 0;
varying vec3 island;
varying vec2 channel;
varying float upness;
varying float arcade;

// 外侧短拱只在顶点计算遮蔽；坐标以第二气台为原点。
float short_vault(vec2 pos, vec2 origin, vec2 span) {
	vec2 v = pos - origin;
	float along = dot(v, span) / dot(span, span);
	float center = 0.21 + 0.22 * clamp(round((along - 0.21) / 0.22), 0.0, 2.0);
	return 1.0 - smoothstep(6.0, 16.0, length(v - span * center));
}

void vertex() {
	island = VERTEX - vec3(9482.0, 0.0, 10182.0);
	channel = vec2(island.x - island.z, island.x + island.z) * 0.70710678;
	upness = NORMAL.y;
	arcade = 0.0;
	if (finish == 0 && !cheap) {
		arcade = max(short_vault(island.xz, vec2(-266.0,-134.0), vec2(88.0,38.0)),
			max(short_vault(island.xz,vec2(-178.0,-96.0),vec2(94.0,34.0)),
				short_vault(island.xz,vec2(42.0,36.0),vec2(72.0,124.0))));
	}
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = pow(pigment, vec3(2.2));
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float depth = island.y - tide;
	float x = channel.x;
	float z = channel.y;
	float cover = (1.0 - smoothstep(7.5, 16.5, abs(x + 1.4)))
		* (1.0 - smoothstep(16.0, 33.0, abs(z + 2.0)));
	float roof = max(cover, arcade * 0.82) * (1.0 - smoothstep(9.0, 16.0, island.y));
	float wave = sin(x * 0.83 + z * 1.75 + TIME * 1.16);
	float seam = depth - 0.047 * wave;
	float wet = 1.0 - smoothstep(0.0, 0.8, seam);
	if (finish == 0 && COLOR.a < 0.85) {
		// 碗灯的铜口与青釉分开收光；只在米焰附近积一圈暖光。
		float metal = 1.0 - step(0.45, COLOR.a);
		float lip = smoothstep(2.78, 3.15, island.y - 0.436 * step(0.0,z));
		ALBEDO = pigment * (0.88 + 0.12 * edge);
		METALLIC = 0.62 * metal;
		ROUGHNESS = 0.24 + 0.09 * metal;
		SPECULAR = 0.61;
		EMISSION = pigment * (0.12 + 0.12 * edge + night * 0.09)
			+ vec3(1.0,0.48,0.12) * lip * (0.23 + 0.14 * night);
	} else if (finish == 0) {
		// 断续夹层只落在岩壁，避开水平路面和拱顶。
		float face = 1.0 - smoothstep(0.44, 0.95, abs(upness));
		float basin = sin(x * 0.46 + z * 0.15) * cos(z * 0.33 - island.y * 0.37);
		float fold = island.y + 0.13 * x - 0.07 * z + 0.57 * basin;
		float grain = 0.5;
		float vein = 0.0;
		if (!cheap) {
			float detail = 1.0 - smoothstep(0.08, 0.44, fwidth(fold) + 0.3 * fwidth(z));
			grain += 0.34 * sin(5.3 * fold + x * 1.8) * cos(z * 3.2 + 4.5 * basin) * detail;
			float fracture = sin(fold * 2.6 + 1.9 * sin(0.87 * fold + x * 0.38) + 0.45 * grain);
			vein = face * smoothstep(0.82, 0.99, fracture) * smoothstep(-0.52, 0.44, basin) * detail;
		}
		float frost = (1.0 - smoothstep(0.01, 0.19, abs(island.y - 0.58 + grain * 0.15)))
			* (0.25 + grain * 0.38 + 0.15 * basin);
		float glint = 1.0 - smoothstep(0.01, 0.13, abs(seam));
		vec3 stone = pigment * (0.85 + basin * 0.11 + 0.19 * grain) * (1.0 - 0.26 * wet);
		stone = mix(stone, vec3(0.44,0.79,0.8), 0.19 * vein);
		stone = mix(stone, vec3(0.66, 0.9, 0.85), frost);
		float slot = min(abs(z + 9.6 + 0.27 * x), abs(z - 9.1 + 0.19 * x));
		float shaft = cover * (1.0 - smoothstep(0.0, 4.6, slot)) * (1.0 - smoothstep(10.0, 16.0, island.y));
		float portal = cover * smoothstep(13.0, 24.0, abs(z + 1.0));
		float caustic = 0.0;
		if (!cheap) {
			float warp = sin(z * 1.2 + 0.37 * TIME + basin * 1.84);
			float cell = sin(x * 1.8 + z * 1.03 + island.y * 2.45 + warp * 1.6 - TIME * 0.59)
				+ 0.87 * cos(z * 1.62 - x * 0.94 + island.y * 1.37 + 1.34 * basin + TIME * 0.45);
			caustic = (1.0 - smoothstep(0.015, 0.19, abs(cell))) * (0.65 + 0.35 * warp)
				* (1.0 - smoothstep(0.09, 0.7, fwidth(cell)));
		}
		float bounce = smoothstep(-11.0, -0.3, depth) * (1.0 - smoothstep(0.35, 5.5, depth));
		float wall = 1.0 - smoothstep(0.46, 0.9, upness);
		float daylight = 1.0 - 0.63 * night;
		// 干道不漂水纹；入口双灯、返港灯与晶座分别烘托暖、冷两侧。
		caustic *= max(wall, 1.0 - smoothstep(-0.18,0.38,depth));
		vec3 threshold = vec3(abs(x) - 2.15, island.y - 2.05, z + 30.0);
		vec3 home = vec3(x + 3.6, island.y - 2.2, z + 1.4);
		vec3 salt = vec3(x - 4.35, island.y - 2.3, z - 0.75);
		float amber = 1.0 - smoothstep(0.0,7.5,min(dot(threshold,threshold),dot(home,home)));
		float halo = 1.0 - smoothstep(0.0,16.0,dot(salt,salt));
		stone *= 1.0 - 0.26 * roof + 0.19 * shaft;
		ALBEDO = stone;
		ROUGHNESS = mix(0.82, 0.19, wet);
		SPECULAR = 0.33 + 0.45 * wet;
		EMISSION = stone * (0.084 + 0.058 * night)
			+ vec3(1.0,0.43,0.095) * amber * (0.11 + 0.19 * night)
			+ vec3(0.045,0.68,0.81) * halo * (0.21 + 0.08 * night)
			+ vec3(0.05,0.40,0.60) * roof * (0.10 + 0.08 * wall + 0.035 * basin)
			+ vec3(0.37,0.84,0.93) * daylight * (shaft * (0.18 + 0.1 * basin) + portal * 0.14)
			+ vec3(0.12,0.87,0.84) * (0.36 * glint + 0.065 * edge * wet + bounce *
			(0.09 * wall + caustic * (0.07 + 0.12 * daylight) + 0.075 * roof * wall));
	} else if (finish == 1) {
		float h = UV2.x;
		float tip = smoothstep(0.72, 1.02, h);
		vec3 crystal = mix(pigment * vec3(0.4,0.64,0.82), pigment, smoothstep(0.02, 0.86, h));
		// Opaque salt: refract the view into the prism's own cross section.
		// The dry face stays sharp; growth planes sit behind it, not on the screen.
		float seed = UV2.y;
		float rim = smoothstep(0.81, 0.995, length(UV)) * smoothstep(0.0, 0.18, h);
		float core = 1.0 - smoothstep(0.26, 0.91, length(UV));
		float split = 0.0;
		float fleck = 0.0;
		if (!cheap) {
			vec3 ray = refract(-VIEW, NORMAL, 0.648) * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
			vec2 q = UV + ray.xz * (0.72 - tip * 0.31);
			float layer = h + 0.075 * ray.y + dot(q, vec2(seed * 0.16 - 0.09,0.068));
			core = 1.0 - smoothstep(0.03, 0.76, length(q + vec2(0.14 - seed * 0.32,0.05)));
			float plane = abs(q.x - 0.41 * q.y + 0.9 * layer - seed);
			float aa = max(0.007, fwidth(layer));
			split = (1.0 - smoothstep(0.012, 0.064 + aa, plane)) * (1.0 - tip);
			float strata = min(abs(layer - (0.33 + seed * 0.24)),abs(layer - (0.73 - seed * 0.06)));
			fleck = (1.0 - smoothstep(0.002,0.014 + aa,strata)) * smoothstep(0.18,0.74,core)
				* (1.0 - smoothstep(0.025,0.095,aa));
			crystal = mix(crystal, vec3(0.15,0.35,0.68), 0.42 * smoothstep(0.23,0.75,plane) * (1.0 - tip));
		}
		float light = smoothstep(0.04,0.55,h) * (1.0 - 0.48 * wet);
		vec3 heart = mix(vec3(0.09,0.66,0.79),vec3(0.78,1.0,0.89),tip);
		crystal = mix(crystal,heart,0.36 * core);
		ALBEDO = crystal * (0.96 - 0.14 * wet);
		ROUGHNESS = 0.29 - 0.12 * tip - 0.035 * core;
		SPECULAR = 0.56;
		EMISSION = crystal * (0.09 + 0.08 * night + edge * 0.18) + light *
			(heart * (core * 0.21 + tip * (0.12 + 0.24 * night)) +
			vec3(0.7,0.96,1.0) * (0.24 * rim + 0.13 * split + 0.28 * fleck));
	} else if (finish == 4) {
		float scale = smoothstep(0.47, 0.82, COLOR.g);
		ALBEDO = pigment * (1.0 - 0.22 * wet);
		ROUGHNESS = mix(0.61,0.29,wet);
		EMISSION = pigment * scale * (0.17 + 0.28 * night) + vec3(0.21,0.72,0.77)
			* (1.0 - smoothstep(0.015,0.065,abs(seam))) * 0.61;
	} else if (finish == 2 && COLOR.a < 0.8) {
		float lead = step(0.5,COLOR.a);
		float wash = 1.0 - smoothstep(0.05,0.44,abs(seam));
		ALBEDO = pigment * (0.85 - 0.31 * wet);
		ROUGHNESS = 0.52 - 0.23 * wet;
		EMISSION = pigment * (0.11 + lead * 0.28 + night * 0.21 + wash * 0.63);
	} else {
		ALBEDO = pigment;
		ROUGHNESS = 0.58;
		EMISSION = pigment * (finish == 2 ? (0.8 + 0.6 * night) : 0.09);
	}
}
