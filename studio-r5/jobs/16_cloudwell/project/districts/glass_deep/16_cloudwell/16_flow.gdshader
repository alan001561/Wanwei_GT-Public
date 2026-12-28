shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

uniform vec4 pigment : source_color;
uniform vec4 vein : source_color;
uniform int kind;
uniform float progress : hint_range(0.0,1.0) = 1.0;
uniform float night : hint_range(0.0,1.0);
uniform bool simple = false;
varying vec3 loc;

void vertex() {
	loc=VERTEX;
	if(kind==3) {
		VERTEX.y-=mod(TIME*1.51+VERTEX.y*1.36,.337);
		VERTEX.z-=.091*sin(TIME*9.0+loc.y*8.8);
	}
	if(kind==4) {
		VERTEX.x+=.064*UV.y*sin(TIME*2.49+UV.y*7.9+loc.x*3.0);
		VERTEX.z+=.068*UV.y*cos(TIME*1.91+UV.y*5.97);
		VERTEX.y+=.035*sin(TIME*3.2+UV.y*5.37);
	}
}
void fragment() {
	if (!FRONT_FACING) { NORMAL=-NORMAL; }
	vec2 p=loc.xz+loc.y*vec2(.14,.65);
	float t=TIME;
	float a=sin(p.x*5.71+t*1.41+sin(4.33*p.y-t*1.7));
	float b=cos(p.y*7.18-t*1.71+.35*sin(4.0*p.x+t));
	float gloss=pow(max(0.0,.52*a+.48*b),5.0);
	float fresnel=pow(clamp(1.0-abs(dot(NORMAL,VIEW)),0.0,1.0),2.0);
	float foam=.49*gloss+.34*fresnel;
	float alpha=.55+.24*fresnel;
	if (kind==1) {
		float v=UV.y*.76+UV.x*.106+.053*a+.029*b;
		alpha*=smoothstep(v-.055,v+.04,progress)*step(.001,progress);
		foam+=.21*(1.0-smoothstep(.004,.087,abs(v-progress)))*step(progress,.997);
	} else if (kind==2) {
		float crest=sin(95.0*UV.x-8.1*t+.62*b+5.0*UV.y);
		foam+=.36*max(0.0,crest)+.16*abs(UV.y*2.0-1.0);
		alpha=.87*(1.0-smoothstep(progress,progress+.035,UV.x))*step(.001,progress);
	} else if (kind==3) {
		alpha=.86;
		foam=.47+.53*fresnel;
	} else if (kind==4) {
		alpha=sin(UV.x*3.1415926)*(1.0-UV.y)*(.32+.11*sin(UV.y*18.0-t*4.65));
		foam=.68;
	} else if(kind==5) {
		alpha=.91;
	}
	vec3 surface=mix(pigment.rgb,vein.rgb,clamp(foam,0.0,1.0));
	ALBEDO=surface;
	ALPHA=clamp(alpha,0.0,1.0);
	ROUGHNESS=kind==4 ? 1.0 : .183;
	METALLIC=.07;
	if(!simple && kind!=4) {
		NORMAL=normalize(NORMAL+vec3(.054*a,.021*b,.055*b));
	}
	EMISSION=surface*(.217+foam*.51)*(1.0-night*.49);
}
