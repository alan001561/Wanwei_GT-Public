shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform int effect = 0;
uniform float strength = 0.;
uniform float phase = 0.;
float hash(vec2 p){
	return fract(53.165*fract(dot(p,vec2(.06711056,.00583715))));
}
float cloud(vec2 p) {
	vec2 f=fract(p);
	vec2 i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
void vertex() {
	if(effect==1) {
		float k=fract(INSTANCE_CUSTOM.r+TIME*(.917+.353*INSTANCE_CUSTOM.b));
		VERTEX.y+=(1.-k)*12.;
		VERTEX.x+=k*.816;
		VERTEX.z+=k*.523;
	}
}
void fragment() {
	vec2 q=UV*2.-1.;
	if(effect==1){
		ALBEDO=vec3(.621,.787,.80);
		ALPHA=(1.-smoothstep(.01,1.,abs(q.x)))*(1.-q.y*q.y)*strength*.627;
	} else{
		vec2 st=q*2.67+vec2(.31*sin(TIME+phase),TIME*.54);
		float fuzz=cloud(st)*.586+cloud(st*2.547+TIME*.218)*.414;
		float mass=1.-smoothstep(.192,1.,length(q)+.446*(.513-fuzz));
		ALBEDO=vec3(.933,.914,.81)*(.87+.16*fuzz);
		ALPHA=mass*strength*(.18+fuzz*.266);
	}
}
