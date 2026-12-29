shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "31_grain.gdshaderinc"

uniform float night : hint_range(0.,1.) = 0.;
uniform float wet : hint_range(0.,1.) = .27;
uniform bool lean=false;
varying vec3 rock;
varying vec3 wn;
varying float art;

void vertex() {
	rock=VERTEX;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	art=floor(COLOR.a*255.+.5);
	if (art==15.) {
		VERTEX.x+=.025*sin(3.04*TIME+VERTEX.z*7.31+VERTEX.y*2.22)*smoothstep(.0,.54,VERTEX.y);
	}
	if (art==8. && VERTEX.y>2.4) {
		VERTEX.z+=.025*cos(VERTEX.x*2.4+TIME*2.)*(1.-smoothstep(2.7,3.2,VERTEX.y));
	}
}
void fragment() {
	if(!FRONT_FACING){ NORMAL=-NORMAL; }
	vec3 c=COLOR.rgb;
	vec3 light_add=vec3(0.);
	float gloss=.84;
	float reflectivity=.16;
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	vec2 q=rock.xz+vec2(.486,.843)*rock.y;
	float pattern=grain(q*.354);
	float fine=lean ? pattern : swirl(q*3.76);
	float aa=clamp(1.-length(fwidth(q))*.79,0.,1.);
	if(art<2.5 || art==12. || art==16.) {
		float stripe=rock.y*3.61+rock.z*.264+rock.x*.166+2.91*pattern+.33*fine;
		float sediment=soft_band(stripe,.046)*aa;
		float feldspar=smoothstep(.68,.8,fine+pattern*.14);
		float patch=grain(q*.73+vec2(1.5,2.3))+.21*(fine-.5);
		float stains=smoothstep(.65-wet*.39,.804-wet*.367,patch);
		float damp=stains*(art==12. ? .92 : .487);
		c*=.773+.269*pattern+.170*fine+.044*cos(rock.y*1.34+pattern);
		c=mix(c,c*vec3(.55,.74,.816),damp);
		c+=vec3(.094,.103,.062)*(sediment*.58+feldspar);
		if(art==2.) c+=vec3(.126,.096,.056)*sediment;
		float moss=smoothstep(.77,.84,fine*.48+pattern*.52+wn.y*.129);
		c=mix(c,c*vec3(.79,1.12,.65),moss);
		float caustic=sin(q.x*2.4+2.*pattern+TIME*.79)+cos(q.y*2.78+3.*fine-TIME*.68);
		light_add+=vec3(.071,.139,.122)*smoothstep(1.61,1.94,caustic)*damp*aa;
		gloss=.83-damp*.542;
		reflectivity=.17+.52*damp;
	} else if(art==3. || art==14.) {
		float knot=grain(UV*vec2(18.,.75));
		float fibre=sin(126.*UV.x+5.*knot+1.8*sin(UV.y*1.6+UV.x*3.8));
		float scar=soft_band(17.*UV.x+1.5*knot,.021);
		c*=.875+.173*knot+.083*fibre*aa-.086*scar*aa+.06*fine;
		gloss=art==14. ? .281 : .67-.244*wet;
	} else if(art==4. || art==8.) {
		float bias=6.283*(UV.x*6.+UV.y*8.);
		c*=.957+(.086*sin(bias)+.046*cos(UV.y*217.))*aa;
		gloss=.874;
	} else if(art==5.) {
		c*=.873+.26*fine;
		METALLIC=.63;
		reflectivity=.75;
		gloss=.294;
		light_add=c*(.057+.09*pow(1.-facing,2.));
	} else if(art==6. || art==13. || art==11.) {
		float rim=pow(1.-facing,2.);
		if(art==6.) c*=.954+.077*fine-.073*soft_band(18.*fine,.012)*aa;
		gloss=art==11. ? .423 : .251;
		reflectivity=.593;
		light_add=c*(art==13. ? .19+.4*rim : .063+.127*rim);
	} else if(art==7.) {
		float pulse=.963+.021*sin(5.1*TIME+rock.z)+.013*cos(TIME*7.39+rock.x);
		light_add=c*(.84+.284*night)*pulse;
		c*=.46;
		gloss=.912;
	} else {
		c*=.85+.249*fine;
		if(art==15.) light_add=c*.15;
	}
	// 薄暖边留在朝上面的轮廓，深部保留靛蓝层次。
	float rim=pow(1.-facing,3.)*max(0.,dot(wn,normalize(vec3(-.4,.65,-.52))));
	light_add+=vec3(.177,.186,.143)*rim*(1.-.55*night);
	light_add+=c*(.067+.039*night);
	ALBEDO=pigment(c*mix(vec3(1.),vec3(.72,.824,.987),night));
	EMISSION=pigment(light_add);
	SPECULAR=reflectivity;
	ROUGHNESS=gloss;
}
