// 在局部坐标上生成连续纹理，宿主平移不会改变岩性。
float hash21(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1099,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p) {
	vec2 i=floor(p);
	vec2 a=fract(p);
	a=a*a*(3.-2.*a);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),a.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+1.),a.x),a.y);
}
float swirl(vec2 p) {
	mat2 m=mat2(vec2(1.54,1.28),vec2(-1.28,1.54));
	return .57*grain(p)+.29*grain(m*p+11.2)+.14*grain(m*m*p-5.8);
}
float soft_band(float x,float width) {
	return 1.0-smoothstep(width,width+.056,abs(fract(x)-.5));
}
vec3 pigment(vec3 c) {
	return OUTPUT_IS_SRGB ? max(c,vec3(0.0)) : pow(max(c,vec3(.001)),vec3(2.2));
}
