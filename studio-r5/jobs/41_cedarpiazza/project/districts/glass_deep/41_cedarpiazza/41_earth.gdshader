shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night : hint_range(0.0,1.0) = 0.0;
uniform float damp : hint_range(0.0,1.0) = 0.0;
uniform bool economical = false;
uniform bool shower = false;
uniform vec4 roofs[12];
uniform vec3 district_origin;
uniform float feast : hint_range(0.0,1.0) = 0.0;
varying vec3 tint;
varying flat float medium;
varying vec3 site;
varying float local_y;
varying float outdoors;

float hash12(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031,0.103,0.0973));
	a += dot(a, a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float ripple(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0 - 2.0*f);
	vec2 g = floor(p);
	return mix(mix(hash12(g),hash12(g+vec2(1.0,0.0)),f.x),mix(hash12(g+vec2(0.0,1.0)),hash12(g+1.0),f.x),f.y);
}
void vertex(){
	medium = floor(COLOR.a * 32.0 + 0.5);
	tint = COLOR.rgb;
	local_y = VERTEX.y;
	site = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	outdoors = 1.0;
	if (damp > 0.01) {
		vec3 p = site - district_origin;
		if(p.y < -5.0 && ((abs(p.x+38.0)<6.0 && p.z>=-422.0 && p.z<=-254.0) ||
			(abs(p.z-45.0)<6.0 && p.x>=252.0 && p.x<=440.0))) outdoors = .1;
		if(p.y < 5.0 && p.y > -.5 && abs(p.x) < 120.0 && abs(p.z) < 112.0) {
			for (int i=0; i<12; i++) {
				if(all(lessThan(abs(p.xz-roofs[i].xy),roofs[i].zw))) outdoors=.08;
			}
		}
	}
	if (medium == 9.0) {
		float wind = sin(site.x*1.41 + site.z*0.97 + TIME*1.75) + sin(site.y*3.3 - TIME*2.18)*0.37;
		VERTEX.x += wind * min(0.049,max(0.0,local_y)*0.017);
	}
	if (medium == 18.0) {
		VERTEX.y += 0.022 * cos(TIME * 1.61 + site.z * 2.38 + site.x * 1.12);
	}
}
void fragment(){
	vec2 uv = UV;
	if(medium == 18.0){uv+=vec2(sin(TIME*0.7+uv.x*3.0)*0.043, -TIME*0.129);}
	vec2 tile = vec2(mod(medium,5.0),floor(medium/5.0));
	vec2 atlas = (tile*336.0+8.0+fract(uv)*320.0)/1680.0;
	vec2 dx=dFdx(uv);
	vec2 dy=dFdy(uv);
	vec2 ux=clamp(dx*0.19047619,vec2(-0.0044),vec2(0.0044));
	vec2 uy=clamp(dy*0.19047619,vec2(-0.0044),vec2(0.0044));
	vec3 base=textureGrad(earth,atlas,ux,uy).rgb*tint;
	vec4 detail=textureGrad(relief,atlas,ux,uy);
	vec3 n = normalize(NORMAL);
	vec3 surf_x = dFdx(VERTEX);
	vec3 surf_y = dFdy(VERTEX);
	vec3 real_n = cross(surf_x,surf_y);
	if(dot(n,real_n)<0.0){n=-n;}
	vec3 u = cross(surf_y,n)*dx.x+cross(n,surf_x)*dy.x;
	vec3 v = cross(surf_y,n)*dx.y+cross(n,surf_x)*dy.y;
	float norm_factor = inversesqrt(max(max(dot(u,u),dot(v,v)),0.0000000001));
	vec2 bump = detail.xy*2.0-1.0;
	if(!economical){n=normalize(n+norm_factor*(u*bump.x-v*bump.y)*0.76);}
	float is_stone = float(medium < 6.0 || medium == 20.0 || medium == 14.0 || medium == 16.0);
	float grime = 1.0 - smoothstep(0.01,0.815,local_y+0.063*sin(site.x*1.88+site.z*4.0));
	float strata = 0.96 + 0.077*ripple(site.xz*0.222 + site.y*0.061);
	float pools = smoothstep(0.31,0.82,ripple(site.xz*0.35)+0.081*sin(site.x*12.2));
	float wet = damp*mix(0.28,0.93,pools)*is_stone*outdoors;
	vec3 shade = mix(vec3(1.0),vec3(0.78,0.751,0.709),is_stone*grime*0.47);
	shade *= mix(vec3(1.0),vec3(0.681,0.772,0.826),wet);
	vec3 glow=vec3(0.0);
	float gloss=mix(detail.a,0.202,wet);
	if(medium==17.0){
		float flicker=0.92 + 0.071*sin(TIME*4.1+site.x)+0.038*sin(TIME*7.8+site.z*2.0);
		glow=base*(0.287+night*1.316+feast*0.231)*flicker;
	}
	if(medium==18.0){
		float edge = pow(1.0-clamp(dot(n,VIEW),0.0,1.0),3.0);
		float caustic = smoothstep(0.78,0.98,0.5+0.5*sin((uv.x+uv.y)*28.1+detail.x*13.0));
		base = mix(base,vec3(0.443,0.726,0.736),edge*.61) + vec3(.082,.137,.124)*caustic;
		glow = base*0.091;
	}
	if(medium==9.0){base *= vec3(1.0,1.06,0.95);glow=base*0.074;}
	if(shower && !economical && (wet>.21 || medium==18.0) && (INV_VIEW_MATRIX*vec4(n,0.)).y>.74) {
		vec2 drop=site.xz*1.862;
		float born=hash12(floor(drop));
		float age=fract(TIME*1.102+born);
		float dist=length(fract(drop)-.5);
		float ring=(1.0-smoothstep(.008,.039,abs(dist-age*.46)))*(1.0-age)*step(.43,born)*outdoors;
		base+=vec3(.073,.107,.12)*ring;
		gloss=mix(gloss,.18,ring);
	}
	ALBEDO = base*shade*strata;
	EMISSION = glow;
	ROUGHNESS = clamp(gloss,0.13,1.0);
	METALLIC = medium==7.0 ? 0.57 : 0.0;
	SPECULAR = medium==18.0 ? 0.57 : 0.26;
	NORMAL = n;
}
