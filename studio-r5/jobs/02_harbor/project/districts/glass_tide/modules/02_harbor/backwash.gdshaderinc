// 只扰动贴地水膜及水面明暗，不动水位、顶点和船。岸上、河口共用本地米制相位。
float backwash(vec2 p, float t) {
	float sweep = dot(p,vec2(0.83,-0.46));
	float tongue = sin(dot(p,vec2(0.37,1.58)) - t*0.51);
	return 0.5 + 0.5*sin(sweep + tongue*0.87 - t*1.36);
}
