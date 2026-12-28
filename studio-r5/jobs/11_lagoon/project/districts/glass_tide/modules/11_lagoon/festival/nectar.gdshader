shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night;
uniform bool falling;
uniform bool close_detail = true;
varying vec3 basin;

void vertex() {
	basin = VERTEX - vec3(-495.0,1.06,9950.0);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	vec2 p = basin.xz;
	float t = TIME*0.86;
	float shine;
	float lantern = 0.0;
	if (falling) {
		float flow = UV.y*1.78 - TIME*3.85;
		float channel = UV.x*7.0 + 0.52*sin(flow*0.86+UV.x);
		float fibre = sin(channel+1.71*sin(channel*0.39+flow*0.2));
		shine = 0.5 + 0.5*sin(flow*1.86+fibre*1.84+channel*0.27);
		float caramel = 1.0-smoothstep(0.40,0.63,tint.b);
		tint = mix(tint,tint*vec3(1.0,0.81,0.51),caramel);
		tint *= 0.88 + 0.13*fibre;
		if (close_detail) {
			float thread = pow(0.5+0.5*cos(channel*2.3+0.47*sin(flow*0.69)),6.0);
			tint += vec3(0.31,0.25,0.18)*thread*(0.35+0.65*shine);
		}
	} else {
		float fold = sin(p.x*0.56 + sin(p.y*0.33-t*0.26))*0.92 + sin(p.y*0.65+t*0.34);
		float shadow = smoothstep(6.1,8.51,length(p-vec2(5.0,3.0)));
		float water = sin(p.y*4.26+0.91*sin(p.x*1.35+t)+t*1.27+fold);
		tint = mix(tint,vec3(1.0,0.885,0.662),0.50)+vec3(0.045,0.031,0.015)*fold;
		tint *= 0.75+0.25*shadow;
		shine = 0.5+0.5*water;
		if (close_detail) {
			float lace = cos(length(p-vec2(-7.0,-7.6))*5.1+fold-t*2.95);
			tint += vec3(0.044,0.037,0.026)*lace;
			shine *= 0.64+0.36*sin(p.x*3.1+t+fold);
		}
		vec2 q = (p-vec2(5.0,11.0))*vec2(0.13,0.11);
		lantern = (1.0-smoothstep(0.15,1.22,length(q)))*pow(shine,3.0);
	}
	vec3 base = mix(tint, tint*vec3(0.45,0.68,0.77),night);
	vec3 body = OUTPUT_IS_SRGB ? base : pow(max(base,vec3(0.001)),vec3(2.2));
	ALBEDO = body*mix(falling ? 0.62 : 0.51,0.79,night);
	ROUGHNESS = 0.36+0.17*shine;
	SPECULAR = 0.19;
	EMISSION = body*(0.14+0.036*night)+vec3(1.0,0.55,0.15)*lantern*(0.19+night*1.45)
			+vec3(1.0,0.91,0.75)*pow(shine,14.0)*mix(0.18,0.053,night);
}
