shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// 窗纸与投在内墙的格影同源。软边在墙面展开，中心保留室外视线。
uniform bool paper = false;
uniform float strength = 1.0;
uniform float mirror = 1.0;

void fragment() {
	vec2 p = UV-0.5;
	p.x *= mirror;
	vec2 uv = p;
	if (!paper) {
		uv.x += p.y*0.15;
		uv.y -= p.x*0.21;
	}
	vec2 cell = (uv+0.5)*vec2(paper ? 3.0:9.0,5.0);
	vec2 line = abs(fract(cell+0.5)-0.5);
	float lintel = min(line.x,line.y);
	float bar = smoothstep(paper ? 0.022:0.01,paper ? 0.064:0.17,lintel);
	float falloff = 1.0-smoothstep(0.09,0.53,length(uv));
	float warmth = 0.48+0.52*falloff;
	if (paper) {
		float fiber = sin(cell.y*53.0+sin(cell.x*6.0))*0.014;
		float disk = 1.0-smoothstep(0.84,0.87,length(cell-vec2(1.5,2.5)));
		ALBEDO = mix(vec3(1.0,0.285,0.047),vec3(1.0,0.63,0.18),falloff)*warmth;
		ALBEDO += vec3(0.4,0.28,0.14)*disk;
		ALPHA = strength*(0.04+max(bar,disk)*0.94+fiber);
	} else {
		float fade = 1.0-smoothstep(0.32,0.495,max(abs(uv.x),abs(uv.y)));
		ALBEDO = vec3(1.0,0.37,0.063);
		ALPHA = strength*fade*mix(0.29,1.0,bar)*(0.26+0.74*falloff);
	}
}
