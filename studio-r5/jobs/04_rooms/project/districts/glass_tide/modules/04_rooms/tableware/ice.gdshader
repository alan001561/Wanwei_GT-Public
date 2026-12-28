shader_type spatial;

// 只覆盖三格盐冰床。米制局部坐标与鱼阵列同向，接触暗部不靠多盏投影灯。
uniform vec2 first_tray;
uniform float pitch;
varying vec2 tray_xz;

float uneven(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx)*vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void vertex() {
	tray_xz = VERTEX.xz-first_tray;
}

void fragment() {
	float lane = clamp(floor(tray_xz.x/pitch+0.5),0.0,2.0);
	vec2 bed = tray_xz-vec2(lane*pitch,0.0);
	vec2 st = mat2(vec2(12.6,4.7),vec2(-6.8,15.3))*tray_xz;
	st += 0.28*sin(st.yx*1.14+sin(st*0.72));
	vec2 f = fract(st);
	float h = uneven(floor(st));
	float diagonal = mix(f.x,1.0-f.x,step(0.5,h))-f.y;
	vec2 ends = min(f,1.0-f);
	float edge = min(abs(diagonal),min(ends.x,ends.y));
	float aa = min(0.24,length(fwidth(st))*0.55);
	float frost = 1.0-smoothstep(0.01,0.06+aa,edge);
	float facet = 0.48*h+0.18*step(0.0,diagonal)+0.34*frost;
	facet = mix(facet,0.46,smoothstep(0.11,0.24,aa));
	// 细小水线压在木框内侧，接近鱼腹处减少漫反射。
	float wet = smoothstep(0.37,0.50,abs(bed.x)+0.018*sin(31.0*bed.y));
	float row = clamp(round(bed.y/0.367),-1.0,1.0);
	vec2 nearest = bed-vec2(mix(0.06,-0.074,abs(row)),row*0.367);
	float contact = smoothstep(0.48,1.25,length(nearest/vec2(0.34,0.147)));
	vec3 crystal = mix(vec3(0.19,0.48,0.53),vec3(0.90,0.99,0.95),facet);
	ALBEDO = crystal*(0.54+0.46*contact)*(1.0-0.24*wet);
	ROUGHNESS = mix(0.29+0.23*facet,0.16,wet);
	SPECULAR = 0.46;
}
