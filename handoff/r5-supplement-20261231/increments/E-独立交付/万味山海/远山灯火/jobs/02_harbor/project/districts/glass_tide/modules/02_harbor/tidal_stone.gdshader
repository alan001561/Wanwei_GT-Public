shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://districts/glass_tide/modules/02_harbor/backwash.gdshaderinc"

#include "bay_air.gdshaderinc"
uniform sampler2D grove_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D cliff_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float porch_lights = 0.;
uniform float night : hint_range(0.0, 1.0);
uniform bool low_detail;
uniform vec2 focus_xz;
uniform sampler2D quay_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf_rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool dressed = false;
uniform vec4 stall_lamps = vec4(1.e5);
varying vec3 island;
varying vec3 land_normal;
varying float slope;

float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float mottling(vec2 p) {
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	vec2 cell = floor(p);
	return mix(mix(grain(cell), grain(cell + vec2(1,0)), u.x),
		mix(grain(cell + vec2(0,1)), grain(cell + vec2(1,1)), u.x), u.y);
}

// A broken double strand left by receding water. Relative height, not world Y,
// keeps the wet line coincident with the shared sea when the island is moved.
float strand(float h, float width, float pixel) {
	return 1.0 - smoothstep(width * 0.38, width + pixel, abs(h));
}

// Pairs of deposits in the lee of a ripple. The random offset and major axis
// are stable in island metres. No decal, texture import or extra surface.
vec2 shell_grit(vec2 p) {
	vec2 cell = floor(p);
	float seed = grain(cell);
	vec2 seed2 = vec2(grain(cell + 9.3),grain(cell - 17.8));
	vec2 q = fract(p) - 0.19 - 0.62 * seed2;
	q = mix(q, q.yx, step(0.6,seed));
	q.y += q.x * (seed2.y - 0.5) * 1.34;
	float d = length(q * vec2(0.92,1.7)) / (0.24 + 0.76 * seed2.x);
	float chip = 1.0 - smoothstep(0.083,0.156,d);
	float lip = (1.0 - smoothstep(0.018,0.045,abs(d - 0.09))) * step(q.x,0.015);
	return vec2((seed - 0.43) * chip + 0.65 * lip, chip) * smoothstep(0.1,0.33,seed);
}

// Irregular shale benches: dark wave-cut underlip, washed upper lip and
// mineral seams. Low detail retains the large contour breaks.
vec3 wave_cut(vec2 p, float y, float stain, float grain_mask, float pixel, out float height) {
	float fault = smoothstep(0.405,0.54,stain);
	float tilt = dot(p,vec2(0.115,-0.091)) + 0.56 * stain + 0.43 * fault;
	float phase = y * 1.78 + tilt + 0.055 * grain_mask;
	float bed = fract(phase + 0.118 * sin(phase * 3.7 + stain * 4.0));
	float shade = strand(bed - 0.32,0.147,pixel);
	float ledge = strand(bed - 0.54,0.092,pixel);
	float seam = strand(bed - 0.72,0.032,pixel) * fault;
	float visible = (1.0 - smoothstep(0.09,0.38,pixel)) * (0.36 + 0.64 * smoothstep(0.23,0.61,stain + 0.25 * grain_mask));
	vec3 stone = mix(vec3(0.061,0.115,0.154),vec3(0.26,0.348,0.357),stain);
	stone *= 1.0 - 0.54 * shade * visible;
	stone += (vec3(0.11,0.134,0.116) * ledge + vec3(0.196,0.155,0.092) * seam) * visible;
	height = (0.012 * ledge - 0.024 * shade + 0.003 * seam) * visible;
	return stone;
}

void vertex() {
	// 只给已铺设的 03 石坪内部预留面层厚度。边线与独立场景均保持实测地面。
	if (dressed) {
		vec2 inside = vec2(6.0,8.0) - abs(VERTEX.xz - vec2(-66.0,64.0));
		float cover = smoothstep(0.0,0.75,min(inside.x,inside.y));
		VERTEX.y -= .024 * cover * smoothstep(2.32,2.39,VERTEX.y);
	}
	island = VERTEX;
	land_normal = NORMAL;
	slope = 1.0 - max(NORMAL.y, 0.0);
}

void fragment() {
	vec2 p = island.xz;
	float wash = mottling(p * 0.29);
	float pixel = max(length(dFdx(island)),length(dFdy(island)));
	float level = -UV2.x;
	float water_pixel = clamp(fwidth(level),0.002,0.055);
	float shore_range = 1.0 - smoothstep(21.0,52.0,length(VERTEX));
	float path = 1.0 - smoothstep(-0.06,0.12,UV.x);
	float rock = max(UV.y,smoothstep(0.08,0.4,slope));
	float shore = (1.0 - smoothstep(1.5,2.4,abs(level))) * (1.0 - path);
	float near_wash = low_detail ? 0.0 : shore_range * shore;
	float fleck = 0.5;
	if (!low_detail && (near_wash > 0.0 || distance(p, focus_xz) < 145.0)) {
		float fine = 1.0 - smoothstep(0.035,0.13,pixel);
		fleck = mix(0.5,mottling(p * 7.0 + island.y * 2.1),fine);
	}
	float tide = level + (wash - 0.5) * 0.35 + (fleck - 0.5) * 0.085;
	float wet = 1.0 - smoothstep(0.04,1.01,tide);
	float sand = 1.0 - smoothstep(0.5, 2.45, -UV2.x + 0.35 * wash);
	vec3 turf = mix(vec3(0.067,0.178,0.121), vec3(0.246,0.358,0.175), mottling(p * 0.037));
	if (dressed) {
		vec3 patch_color = texture(turf_rock,p*.12).rgb;
		turf = mix(turf,patch_color*vec3(.65,.85,.61),.55) * (.52+.38*wash);
	}
	vec3 beach = mix(vec3(0.30,0.31,0.23), vec3(0.62,0.52,0.33), wash);
	vec3 base = mix(turf, beach, sand);

	float relief = 0.0;
	if (rock > 0.0) {
		float cut;
		float fissure = 0.0;
		float patina = wash;
		if (near_wash > 0.0) {
			vec2 fracture = p * vec2(1.65,1.13) + vec2(0.42,-0.68) * island.y;
			float vein = mottling(fracture + vec2(wash,0.23 * fleck));
			fissure = strand(vein - 0.48,0.053,0.75 * pixel) * smoothstep(0.27,0.63,fleck) * near_wash;
			patina = mix(wash,vein,0.32 * near_wash);
		}
		vec3 shale = wave_cut(p,island.y,patina,fleck,pixel * 1.78,cut);
		float wrack = strand(tide - 0.17,0.35,pixel) * smoothstep(0.2,0.69,wash + 0.19 * fleck);
		float salt = strand(tide - 0.62,0.095,pixel) * (0.28 + 0.72 * fleck);
		shale = mix(shale,vec3(0.066,0.222,0.123),wrack * 0.86);
		shale = mix(shale,vec3(0.62,0.596,0.403),salt * 0.73);
		shale *= 1.0 - 0.46 * fissure;
		base = mix(base,shale,rock);
		relief = near_wash * rock * (cut + 0.005 * salt - 0.009 * fissure);
	}
	float film = 0.0;
	float flats = shore * (1.0 - rock);
	if (flats > 0.0) {
		// 退潮线被细沙和暗砾打断；沉积纹沿半月湾转向。
		float silt = strand(tide - 0.44,0.17,pixel) * smoothstep(0.12,0.66,wash);
		float rim = strand(tide - 0.55,0.045,pixel) * (0.25 + 0.7 * fleck);
		film = flats * (1.0 - smoothstep(0.0,0.44,tide)) * smoothstep(-0.55,0.0,tide);
		base *= 1.0 - 0.34 * silt * flats;
		base += vec3(0.20,0.17,0.105) * rim * flats;
		if (near_wash > 0.0) {
			float angle = length((p + vec2(277.0,-64.0)) * vec2(0.38,1.0));
			float swirl = mottling(p * 1.79);
			float ridge = sin(angle * 23.0 + wash * 6.3 + fleck * 0.76 + swirl * 3.7);
			float striae = (ridge + 0.27 * ridge * ridge) * (1.0 - smoothstep(0.033,0.12,pixel));
			vec2 shell = shell_grit(p * 4.3 + vec2(swirl,wash)) * (1.0 - smoothstep(0.009,0.038,pixel));
			shell *= smoothstep(0.25,0.62,swirl) * smoothstep(-0.5,0.3,tide);
			float detail = near_wash * (1.0 - rock) * (1.0 - smoothstep(0.6,1.6,tide));
			float sandgrain = (grain(floor(p * 122.0)) - 0.5) * (1.0 - smoothstep(0.003,0.012,pixel));
			base *= 1.0 + detail * (0.077 * striae + 0.67 * shell.x + 0.2 * sandgrain + 0.21 * (swirl - 0.5));
			film *= mix(0.42,1.0,swirl);
			relief += detail * (0.005 * striae + 0.007 * shell.y + 0.0014 * fleck);
		}
	}
	// Match the three projections in island metres, even where the harbour is translated.
	float hillside = smoothstep(98.,215.,distance(p,vec2(-62.,64.)))*(1.-path)*smoothstep(1.4,3.5,level);
	vec3 hill_tint = vec3(0.);
	if (hillside>0.) {
		float outcrop = mottling(p*.033+vec2(island.y*.046,-island.y*.019));
		float bands = mottling(vec2(p.x*.033+p.y*.025,island.y*.21+outcrop*2.1));
		float crown = mottling(p*.013+vec2(outcrop*.61));
		float rock_face = smoothstep(.049,.252,slope+.083*(outcrop-.45)+.067*(bands-.5));
		vec3 forest = mix(vec3(.054,.156,.118),vec3(.255,.386,.158),crown);
		vec3 granite = mix(vec3(.128,.168,.198),vec3(.438,.423,.341),.58*outcrop+.42*bands);
		if (!low_detail && rock_face>.004) {
			vec3 weights = abs(land_normal);
			weights *= weights;
			weights *= weights;
			weights /= max(.0001,dot(weights,vec3(1.)));
			vec3 q=island*.066;
			q.y=-q.y*1.36+.21*outcrop+q.x*.085+q.z*.042;
			vec3 rock_map = texture(cliff_stone,q.zy).rgb*weights.x
				+texture(cliff_stone,q.xz).rgb*weights.y+texture(cliff_stone,q.xy).rgb*weights.z;
			float detail=dot(rock_map,vec3(.28,.57,.15));
			granite=mix(granite,rock_map*vec3(.92,.978,1.05),.54)*(.51+1.08*detail);
			float shelf=sin(island.y*2.65+p.x*.25-p.y*.19+bands*4.6+wash*1.3);
			float groove=smoothstep(.72,.99,shelf)*(1.-smoothstep(.25,.8,pixel));
			granite*=1.-.235*groove;
			relief+=hillside*rock_face*(.128*detail-.027*groove)*(1.-smoothstep(.26,.83,pixel));
		}
		if (dressed) {
			forest*=.62+.92*texture(turf_rock,p*.145).rgb;
		}
		hill_tint=mix(forest,granite,rock_face)*(.71+.34*bands+.24*wash);
	}
	// View-space surface gradient: small highlights without vertex displacement.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 tx = cross(dy,NORMAL);
	vec3 ty = cross(NORMAL,dx);
	float jac = dot(dx,tx);
	vec3 grad = (tx * dFdx(relief) + ty * dFdy(relief)) * sign(jac) / max(abs(jac),0.000001);
	if (!low_detail) {
		NORMAL = normalize(NORMAL - grad * min(1.0,0.36 / max(length(grad),0.0001)));
	}

	// 石板错缝、磨圆的边角和嵌铜导向钉，低配保留沿路辨识色。
	vec2 block = vec2(p.x, p.y * 1.62);
	block.x += mod(floor(block.y),2.0) * 0.5;
	vec2 edge = abs(fract(block) - 0.5);
	float grout = smoothstep(0.445,0.495,length(max(edge - 0.38, vec2(0.0))) + 0.38);
	grout *= 1.0 - smoothstep(0.07,0.5,length(fwidth(block)));
	vec3 slab = mix(vec3(0.16,0.235,0.246),vec3(0.39,0.45,0.4),grain(floor(block)));
	slab *= 1.0 - 0.48 * grout;
	float border = 1.0 - smoothstep(0.12,0.23,abs(UV.x + 0.34));
	float studs = border * smoothstep(0.64,0.78,grain(floor(block))) * (1.0 - grout);
	slab = mix(slab,vec3(0.54,0.49,0.30),border * 0.72);
	slab = mix(slab,vec3(0.93,0.48,0.115),studs);
	if (dressed) {
		float street = 1.0-smoothstep(190.,330.,length(p-vec2(46.,-16.)));
		vec3 inlay = texture(quay_stone,p*.26).rgb*vec3(.59,.66,.67);
		slab = mix(slab,inlay,street);
		studs *= 1.-street;
	}
	// 触水阶每米一踏步，立面在该阶最西侧的 25 厘米；门廊皮肤切换后仍可辨级。
	float along = -66.0 - p.x;
	float side = abs(p.y - 85.0);
	float tread = smoothstep(-0.08,0.08,along)*(1.0-smoothstep(15.9,16.1,along))
		*(1.0-smoothstep(2.87,3.04,side))*path*shore_range;
	float brass = 0.0;
	if (tread > 0.0) {
		float wear = 1.0 - smoothstep(0.05,1.77,side + 0.16*wash);
		float toe = fract(along) - 0.747 + (fleck-0.5)*0.022;
		float rolled = strand(toe,0.043,pixel)*(1.0-smoothstep(.032,.12,pixel));
		float riser = smoothstep(0.0,0.061,toe)*(1.0-smoothstep(.205,.253,toe));
		slab *= 1.0 + tread*(rolled*(0.26+0.19*wear) - 0.27*riser);
		float moss = smoothstep(1.25,2.8,side)*smoothstep(0.09,0.57,wash)
			*(1.0-smoothstep(0.24,1.15,level));
		slab = mix(slab,vec3(.046,.134,.093),moss*tread*(.32+.49*fleck));
		// 每四级一枚嵌在侧缘的断弧贝纹，正中留净，不把低水位误读为道路。
		vec2 q = vec2(mod(along+0.12,4.0)-0.59,side-2.48);
		float shell = strand(length(q*vec2(1.0,0.78))-0.132,0.016,pixel);
		shell *= smoothstep(-0.105,-0.073,q.x);
		float pearl = 1.0-smoothstep(0.029,0.048+pixel,length(q-vec2(.027,0)));
		brass = max(shell,pearl)*tread*(1.0-smoothstep(.015,.057,pixel));
		slab = mix(slab,vec3(0.77,0.423,0.119),brass);
	}
	base = mix(base,slab,path);
	// 岩、砂、阶共用真实水线。旧潮印留在高处，薄水膜只在当下水面往上爬几厘米。
	float lip_light = 0.0;
	float contact = (1.0-smoothstep(0.18,0.32,abs(level)))*shore_range;
	if (contact > 0.0) {
		float surge = low_detail ? 0.5 : backwash(p,TIME);
		float front = level - (0.024+0.116*surge)*(0.68+0.42*wash) + 0.024*(fleck-0.5);
		float sheet = contact*(1.0-smoothstep(-0.048,0.012+water_pixel,front))*smoothstep(-0.16,0.0,level);
		float broken = smoothstep(.25,.65,wash+0.19*fleck);
		lip_light = strand(front,0.012,water_pixel)*broken*contact*(1.0-smoothstep(.026,.088,pixel));
		base *= 1.0 - sheet*0.19;
		base += vec3(0.153,0.227,0.19)*lip_light;
		film = max(film,sheet*(0.5+0.38*broken));
	}
	base *= (0.83 + 0.19 * wash + 0.15 * fleck);
	ALBEDO = base * mix(vec3(1.0),vec3(0.44,0.62,0.72),wet) * mix(vec3(1.0),vec3(0.53,0.71,0.88),night);
	ALBEDO=mix(ALBEDO,hill_tint*mix(vec3(1.),vec3(.7,.85,.98),night),hillside*.91);
	vec2 canopy_uv=(island.xz+vec2(768.5,928.5))/1536.;
	vec3 footprint=texture(grove_map,canopy_uv).rgb;
	float dry=smoothstep(1.1,1.75,level)*(1.-path);
	float lane=smoothstep(.13,.69,footprint.g+(wash-.5)*.22)*dry;
	if(lane>.001){
		float sandtone=mottling(p*.94);
		vec3 gravel=mix(vec3(.214,.165,.119),vec3(.558,.467,.326),.48*wash+.52*sandtone);
		if(dressed)gravel*=vec3(.63)+texture(quay_stone,p*.177).rgb*.84;
		ALBEDO=mix(ALBEDO,gravel*mix(vec3(1.),vec3(.52,.65,.79),night),lane*.96);
	}
	ALBEDO*=1.-footprint.r*.78;
	float wet_rock = shore * rock * wet;
	ROUGHNESS = clamp(mix(0.89,0.29,wet) - 0.08 * studs - 0.13 * film + 0.17 * wet_rock - 0.11*brass,0.15,0.94);
	SPECULAR = 0.5 - 0.23 * wet_rock;
	EMISSION = vec3(1.0,0.42,0.075) * (studs * 0.65 + brass * 0.29) * night
		+ vec3(0.018,0.056,0.058) * (film + 0.5*lip_light);
	EMISSION+=vec3(.21,.09,.026)*footprint.b*porch_lights*dry*(.51+1.66*ALBEDO);
	if (dressed && night > .001) {
		vec2 world = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xz;
		vec2 a = world - stall_lamps.xy;
		vec2 b = world - stall_lamps.zw;
		float pool = max(0.,1.-.07*dot(a,a)) + max(0.,1.-.07*dot(b,b));
		EMISSION += vec3(1.,.62,.31)*night*pool*pool*(.028+.128*base);
	}

	// 低处的潮气浓，峰顶留清晰轮廓。与天气开关联动。
	float air=bay_veil(island,length(VERTEX));
	ALBEDO*=1.-air;
	EMISSION+=bay_air*air;
}
