shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float clock43;
uniform float dusk;
uniform float wet;
uniform float flow;
uniform float burst;
uniform float weather;
uniform float detail = 1.0;
uniform vec3 origin43;
varying vec3 local_point;
void vertex() {
	if (UV2.x>0.5 && UV2.x<1.5) {
		float cycle=fract(clock43*0.72+UV2.y);
		VERTEX.y += cycle*1.28;
		VERTEX.x += 0.104*sin(clock43*2.15+UV2.y*13.5)*cycle;
	} else if (UV2.x>1.5 && UV2.x<2.5) {
		float y=fract(clock43*1.36+UV2.y);
		VERTEX.y -= 7.0*y;
		VERTEX.x += 0.94*y;
	} else if (UV2.x>3.5 && UV2.x<4.5) {
		float u = fract(3.125*clock43+UV2.y);
		VERTEX.y += 1.19*u*(1.0-u);
		VERTEX.xz += vec2(cos(87.0*UV2.y),sin(87.0*UV2.y))*u*0.49;
	} else if (UV2.x>4.5 && UV2.x<5.5) {
		VERTEX.y += 0.44*sin(clock43*.79+UV2.y*32.0);
		VERTEX.xz += vec2(cos(UV2.y*12.7+clock43*.9),sin(UV2.y*9.937+clock43*.66))*.37;
	} else if (UV2.x>5.5 && UV2.x<6.5) {
		VERTEX.y += 1.46*burst*(1.0-burst)+burst*UV2.y*.13;
		VERTEX.xz += vec2(cos(UV2.y*52.0),sin(UV2.y*52.0))*burst*.34;
	} else if (UV2.x>6.5) {
		float u = fract(clock43*.233+UV2.y);
		VERTEX.y += u*4.15;
		VERTEX.x += u*1.17 + .171*cos(clock43*1.318+UV2.y*5.72);
	}
	local_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz-origin43;
}
void fragment(){
	vec2 p=UV*2.0-1.0;
	float soft=max(0.0,1.0-dot(p,p));
	if (UV2.x<0.5) {
		ALBEDO=vec3(1.0,0.694,0.345);
		ALPHA=(0.042+0.008*sin(UV.x*31.0+clock43*0.44))*soft*(1.0-dusk)*(1.0-0.72*wet);
	} else if (UV2.x<1.5) {
		ALBEDO=vec3(0.96,0.851,0.68);
		ALPHA=soft*soft*0.31*sin(3.1415926*fract(clock43*0.72+UV2.y));
	} else if (UV2.x<2.5) {
		ALBEDO=vec3(0.48,0.67,0.78);
		bool covered=abs(local_point.x)>9.8 && abs(local_point.x)<20.5 && local_point.z<1.0 && local_point.z> -47.0;
		covered=covered || (abs(local_point.x)<6.12 && local_point.z< -114.6 && local_point.z> -126.0);
		ALPHA=covered ? 0.0 : weather*soft*0.42*step(UV2.y,detail);
	} else if (UV2.x<3.5) {
		ALBEDO=vec3(1.0,0.57,0.14);
		ALPHA=soft*soft*(0.09+0.12*dusk);
	} else if (UV2.x<4.5) {
		ALBEDO=vec3(.514,.824,.796);
		ALPHA=flow*soft*.71*step(UV2.y,detail)*sin(3.14159*fract(3.125*clock43+UV2.y));
	} else if (UV2.x<5.5) {
		ALBEDO=vec3(1.0,.787,.433);
		ALPHA=soft*(.67+.29*sin(UV2.y*31.0+clock43*2.846))*(1.0-.64*weather);
	} else if (UV2.x<6.5) {
		ALBEDO=vec3(1.0,.904,.731);
		ALPHA=soft*(1.0-burst)*.87;
	} else {
		float up=fract(clock43*.233+UV2.y);
		ALBEDO=mix(vec3(.581,.594,.548),vec3(.242,.338,.367),dusk);
		ALPHA=soft*soft*.196*sin(3.14159*up);
	}
}
