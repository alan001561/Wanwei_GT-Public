shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_sheet : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tooth = 0.48;
uniform float surface_roughness = 0.79;
uniform float metal = 0.0;
uniform float leaf = 0.0;
uniform float flower = 0.0;
uniform float syrup = 0.0;
uniform float curing = 0.0;
uniform float water = 0.0;
uniform float flame = 0.0;
uniform float dew = 0.0;
uniform float dusk = 0.0;
uniform float draft = 0.44;
uniform float porous = 0.0;
uniform vec3 tint : source_color = vec3(1.);
varying vec3 wp;
varying float flutter;

void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float breeze = sin(TIME*1.32 + wp.x*.41 + wp.z*.29);
	float gust = .5+.5*cos(TIME*.73 + wp.z*.82);
	flutter = (breeze+.33*sin(wp.x*3.5+TIME*3.1))*draft*(.4+.6*gust);
	float amount = (leaf*.042+flower*.019)*UV.y*UV.y;
	VERTEX += vec3(.71,.38,.48)*amount*flutter;
	VERTEX.y += water*.007*sin(3.3*wp.z+1.8*wp.x+TIME*1.4);
}

void fragment() {
	vec2 coord = UV;
	if (water>.0) {
		coord += vec2(.023,.089)*TIME + .029*sin(wp.zx*2.4+TIME*.76);
	}
	vec3 base = texture(albedo_sheet,coord).rgb;
	vec3 tex = texture(grain_sheet,coord).rgb*2.-1.;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 du = dFdx(coord);
	vec2 dv = dFdy(coord);
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {n=-n;}
	vec3 px = cross(dy,n);
	vec3 py = cross(n,dx);
	vec3 t = px*du.x+py*dv.x;
	vec3 b = px*du.y+py*dv.y;
	float norm = inversesqrt(max(1.e-12,max(dot(t,t),dot(b,b))));
	NORMAL = normalize(n+(t*tex.x+b*tex.y)*norm*tooth);
	float patches = sin(wp.x*1.57+sin(wp.z*2.7)*.35) * sin(wp.z*1.07+wp.x*.62);
	float soak = dew*porous*smoothstep(-.69,.82,patches+.25*tex.y);
	float sunfleck = .5+.5*sin(wp.z*1.8+sin(wp.x*1.38+TIME*.19)*2.6+sin(wp.z*.38+TIME*.35));
	vec3 dye=pow(max(vec3(0.),COLOR.rgb),vec3(1.72))*tint;
	vec3 diffuse=base*dye*(1.-soak*.25);
	diffuse*=1.-porous*.12*(1.-sunfleck);
	// 蜡粉在果肩和掠射角散射，保留果皮的点状斑。
	float rim=pow(1.-max(.0,dot(VIEW,NORMAL)),2.);
	diffuse=mix(diffuse,vec3(.78,.78,.69),syrup*(.021+.096*rim)*(.6+.4*base.g));
	// 晒屉的两份切片独用本参数。蜜色从薄边向带汁的中心收进。
	float honey=smoothstep(.0,1.,curing*1.26-.26*UV.y)*syrup*smoothstep(.08,.78,base.r+.26*tex.x);
	diffuse=mix(diffuse,diffuse*vec3(.90,.57,.38)+vec3(.052,.016,.002),honey);
	if (leaf>.0) {
		diffuse*=FRONT_FACING ? vec3(1.) : vec3(1.11,1.12,1.29);
	}
	if (water>.0) {
		float ripple=.48+.31*sin(wp.x*5.+TIME*1.31+sin(wp.z*6.+TIME*1.01));
		diffuse*=vec3(.63,.84,.91)+vec3(.16)*ripple;
		diffuse+=vec3(.10,.16,.13)*rim;
	}
	ALBEDO=diffuse;
	ROUGHNESS=clamp(surface_roughness-.33*soak-.08*dew*leaf-.22*honey,.16,1.);
	METALLIC=metal;
	EMISSION=diffuse*((leaf*.11+flower*.19)*(.76+.24*flutter)+water*.11+flame*(.47+1.87*dusk+.06*sin(TIME*3.17+wp.x)));
	SPECULAR=.29+metal*.27+water*.13;
}
