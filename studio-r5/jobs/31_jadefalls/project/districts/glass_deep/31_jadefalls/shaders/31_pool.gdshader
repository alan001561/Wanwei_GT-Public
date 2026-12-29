shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "31_grain.gdshaderinc"
uniform float night=0.;
uniform float wet=.27;
uniform bool lean=false;
varying vec2 planar;
void vertex(){
	planar=VERTEX.xz;
	VERTEX.y+=.048*sin(planar.x*1.22+TIME*1.24)+.042*cos(planar.y*.97+TIME);
}
void fragment(){
	if(!FRONT_FACING){ NORMAL=-NORMAL; }
	vec2 v=planar;
	float t=TIME*.244;
	float ridges=grain(v*.24+vec2(t*.395,-t));
	float wave=lean ? grain(v*1.04+t) : swirl(v*1.44+vec2(-t,-t*.91)+ridges*1.46);
	float d=length(UV-.5)*2.;
	float shelf=smoothstep(.64,1.,d+.069*wave);
	float froth=smoothstep(.94,1.,d+.031*sin(planar.x*1.84+2.*t)+.028*wave);
	float glint=soft_band((3.77*wave+1.49*ridges)*.81,.032);
	vec3 c=mix(vec3(.042,.278,.327),vec3(.197,.746,.708),.71*shelf+.189*ridges+.094*wet);
	float fres=pow(1.-abs(dot(VIEW,NORMAL)),3.);
	c=mix(c,vec3(.468,.809,.786),.624*fres+.13*wave);
	c+=vec3(.116,.227,.167)*glint*(.44+wave*.37);
	c=mix(c,vec3(.91,.958,.824),froth*.94);
	c*=mix(vec3(1.),vec3(.36,.68,.929),night);
	NORMAL=normalize(NORMAL+vec3((ridges-.5)*.11,(wave-.5)*.134,0.));
	ALBEDO=pigment(c*.8);
	EMISSION=pigment(c*.29);
	SPECULAR=.647;
	ROUGHNESS=.231+.16*froth;
}
