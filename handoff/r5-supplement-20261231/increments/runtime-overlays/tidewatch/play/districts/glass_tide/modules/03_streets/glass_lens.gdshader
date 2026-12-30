shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec2 direction=vec2(1.,0.);
uniform float power=0.;
varying vec3 local;
void vertex() { local=VERTEX; }
void fragment() {
	// The inner lens turns. The housing and the outside concentric bands stay still.
	vec3 eye=mat3(INV_VIEW_MATRIX)*VIEW;
	float head=max(0.,dot(eye.xz,direction));
	float glint=pow(head,19.);
	float zone=abs(local.y-24.18);
	float f=zone*7.5;
	float bands=(.5+.5*cos(f*6.28318))*(1.-smoothstep(.16,.81,fwidth(f)));
	float strip=pow(max(0.,dot(normalize(local.xz),direction)),9.);
	float hot=1.-smoothstep(.06,1.73,zone);
	vec3 glass=mix(vec3(.13,.29,.26),vec3(.72,.44,.17),.27+.57*hot);
	ALBEDO=glass*(.72+.32*bands);
	ROUGHNESS=.12+.21*bands;
	METALLIC=.26;
	float strength=(.17+power*2.93)*(.61+.63*hot+.33*strip+1.52*glint);
	EMISSION=mix(vec3(1.,.35,.052),vec3(1.,.83,.48),hot*(.64+.32*glint))*strength*(.81+.26*bands);
}
