shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// 窗纸与投在内墙的格影同源。软边在墙面展开，中心保留室外视线。
uniform bool paper = false;
uniform bool floor_ray = false;
uniform float warmth_mix : hint_range(0.0, 1.0) = 0.0;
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
	vec3 daylight = vec3(0.36,0.78,0.94);
	if (floor_ray) {
		// 港湾反光只在窗投影内移动，边缘跟随竖棂方向。
		float drift = 0.014*sin(1.18*TIME+p.y*21.0);
		float x = p.x+p.y*0.18+drift;
		float mask = 1.0-smoothstep(0.31,0.39,abs(x));
		mask *= 1.0-smoothstep(0.18,0.50,abs(p.y));
		float seam = abs(abs(x)-0.17);
		float slats = smoothstep(0.007,0.028,seam);
		float ripple = sin(63.0*x+4.5*sin(13.0*p.y+TIME*0.7)+TIME*1.4);
		ALBEDO = daylight*vec3(1.25,1.0,0.91);
		ALPHA = strength*mask*(0.53+0.36*slats+0.08*ripple);
	} else if (paper) {
		float fiber = sin(cell.y*53.0+sin(cell.x*6.0))*0.014;
		float disk = 1.0-smoothstep(0.84,0.87,length(cell-vec2(1.5,2.5)));
		ALBEDO = mix(vec3(1.0,0.285,0.047),vec3(1.0,0.63,0.18),falloff)*warmth;
		ALBEDO += vec3(0.4,0.28,0.14)*disk;
		ALBEDO = mix(daylight*warmth,ALBEDO,warmth_mix);
		ALPHA = clamp(strength*(0.04+max(bar,disk)*0.94+fiber),0.0,0.95);
	} else {
		float fade = 1.0-smoothstep(0.32,0.495,max(abs(uv.x),abs(uv.y)));
		ALBEDO = mix(daylight,vec3(1.0,0.37,0.063),warmth_mix);
		ALPHA = strength*fade*mix(0.29,1.0,bar)*(0.26+0.74*falloff);
	}
}
