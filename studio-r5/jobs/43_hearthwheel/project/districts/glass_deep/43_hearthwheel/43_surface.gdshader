shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tones : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grip : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dusk : hint_range(0.0,1.0);
uniform float wet : hint_range(0.0,1.0);
uniform float detail = 1.0;
uniform float clock43;
uniform vec3 origin43;
varying vec3 island;
varying vec3 facing;

void vertex() {
	island = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz-origin43;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (abs(UV2.x-10.0)<0.1) {
		VERTEX.x += (0.008+0.014*wet)*sin(clock43*1.84+island.x*1.72+island.z)*clamp(VERTEX.y*2.2,0.0,1.0);
	}
}

void fragment() {
	float mid = floor(UV2.x+0.5);
	vec2 cell = vec2(mod(mid,4.0),floor(mid/4.0));
	vec2 st = (cell+0.006+fract(UV)*0.988)*0.25;
	vec2 dx = dFdx(UV)*0.247;
	vec2 dy = dFdy(UV)*0.247;
	vec3 pigment = textureGrad(tones,st,dx,dy).rgb;
	vec3 surface = textureGrad(grip,st,dx,dy).rgb;
	vec3 v1 = dFdx(VERTEX);
	vec3 v2 = dFdy(VERTEX);
	vec3 b1 = cross(v2,NORMAL);
	vec3 b2 = cross(NORMAL,v1);
	vec3 u = b1*dx.x+b2*dy.x;
	vec3 v = b1*dx.y+b2*dy.y;
	vec2 dn = surface.rg*2.0-1.0;
	float q = inversesqrt(max(max(dot(u,u),dot(v,v)),0.000000001));
	NORMAL = normalize(NORMAL+q*(dn.x*u+dn.y*v)*detail*0.78);
	float up = clamp(facing.y,0.0,1.0);
	float outside = smoothstep(0.04,0.48,0.31+sin(island.x*0.62+sin(island.z*0.37))*0.15+sin(island.z*0.18)*0.23);
	bool shelter = abs(island.x)>10.9 && abs(island.x)<19.08 && island.z<.13 && island.z> -46.15 && island.y<3.94;
	shelter = shelter || (abs(island.x)<5.09 && island.z< -115.96 && island.z> -124.08 && island.y<11.49);
	float water = (shelter ? 0.0 : wet)*up*(0.39+outside*0.61);
	float metal = float(mid==3.0 || mid==4.0);
	float natural = float(mid==0.0 || mid==12.0 || mid==6.0);
	float grain = sin(island.z*0.75+island.y*1.93)*sin(island.x*0.56+island.z*0.23);
	float clay = float(mid==7.0);
	float ground_y = island.y-(island.z< -95.8 && abs(island.x)<13.1 ? 7.36 : 0.0);
	float wall_foot = clay*(1.0-smoothstep(0.53,1.69,ground_y+0.09*grain));
	float low = 1.0-smoothstep(0.0,0.49,abs(ground_y));
	float lime = sin(island.x*1.02+island.z*0.4+0.2*sin(clock43*0.42+island.y));
	vec3 col = pigment*clamp(UV2.y,0.28,1.42);
	col *= 1.0+grain*natural*0.085-0.29*water-0.29*wall_foot;
	col *= 1.0-low*(1.0-up)*0.14;
	col = mix(col,col*vec3(0.76,0.95,1.11),dusk*0.55);
	ALBEDO = col;
	ROUGHNESS = clamp(surface.b-0.36*water,0.14,0.97);
	METALLIC = mix(0.025,0.66,metal);
	SPECULAR = 0.34+water*0.21;
	float ring = sin(island.z*1.62+sin(island.x*1.98+clock43*.74)+clock43*1.49);
	float gleam = smoothstep(1.33,1.96,lime+ring)*natural*up*(.081+.194*water);
	EMISSION = col*(0.055+0.022*natural*(lime+1.0)+gleam*detail);
	if (mid==15.0) {
		EMISSION = col*(1.34+1.22*dusk+sin(clock43*3.37+island.x)*0.11);
	}
}
