shader_type spatial;

// 压实的竹篾，窄线与回菱边织带。局部坐标按米取样，近实远虚。
uniform vec2 half_size;
uniform vec3 edge : source_color = vec3(0.1,0.35,0.32);
uniform vec3 shade[5];
varying vec2 place;
void vertex() {
	place = VERTEX.xz;
}
void fragment() {
	vec2 side = half_size - abs(place);
	float width = min(side.x,side.y);
	float u = place.x * 51.0;
	float soften = smoothstep(0.14,0.75,fwidth(u));
	float cut = abs(fract(u)-0.5);
	float strand = mix(smoothstep(0.37,0.5,cut),0.12,soften);
	float fiber = sin(17.0*u+sin(place.y*12.0)) * (1.0-soften);
	float tone = 0.88+0.08*cos(floor(u)*11.35)+0.03*fiber-0.33*strand;
	vec3 gold = vec3(0.91,0.52,0.14);
	vec3 reed = mix(vec3(0.46,0.201,0.064),vec3(0.85,0.523,0.215),tone*0.63);
	reed *= tone;
	float border = 1.0-smoothstep(0.029,0.032,width);
	float line = min(abs(width-0.005),abs(width-0.026));
	float a = (side.x<side.y?side.y:side.x)*29.0;
	float d = abs(fract(a)-0.5)+abs(width-0.0155)*57.0;
	float thread = 1.0-smoothstep(0.035,0.103+min(fwidth(a),0.22),abs(d-0.4));
	vec3 band = mix(edge, gold, max((1.0-smoothstep(0.001,0.0025,line)),thread*0.88));
	float contact = 1.0;
	for(int i=0;i<5;i++) {
		float dist = distance(place,shade[i].xy)/max(shade[i].z,0.001);
		contact *= 0.42+0.58*smoothstep(0.22,1.18,dist);
	}
	ALBEDO = mix(reed,band,border)*contact;
	ROUGHNESS = 0.63;
}
