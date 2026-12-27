shader_type canvas_item;
render_mode unshaded;
uniform sampler2D depths : filter_linear, repeat_disable;
uniform sampler2D shoals : filter_linear, repeat_disable;
uniform vec2 local_origin;
uniform vec2 focus;
uniform float span;
uniform bool detail;

float altitude(vec2 p) {
	vec2 uv=(p+vec2(16416.0))/32832.0;
	float broad=-texture(depths,uv).r*0.001;
	if(detail){
		vec2 st=(p-local_origin+0.5)/1281.0;
		float fine=texture(shoals,st).r;
		if(fine > -500000.0 && all(greaterThanEqual(st,vec2(0.0))) && all(lessThanEqual(st,vec2(1.0)))){
			return fine*0.001;
		}
	}
	return broad;
}

void fragment(){
	vec2 p=focus+(UV-0.5)*span;
	float h=altitude(p);
	float m=span/560.0;
	vec2 slope=vec2(altitude(p+vec2(m,0.0))-h,altitude(p+vec2(0.0,m))-h)/m;
	float light=dot(normalize(vec3(slope,1.0)),vec3(0.5,0.55,0.67));
	float water=smoothstep(-62.0,1.0,h);
	vec3 ink=mix(vec3(0.025,0.121,0.172),vec3(0.091,0.339,0.369),water);
	vec3 land=mix(vec3(0.285,0.534,0.457),vec3(0.843,0.801,0.586),smoothstep(0.0,38.0,h));
	vec3 rgb=mix(ink,land,smoothstep(-0.18,0.13,h))*(0.79+0.32*light);
	float interval=h>0.0?4.0:8.0;
	float d=abs(fract(h/interval+0.5)-0.5);
	float w=clamp(fwidth(h)/interval,0.005,0.35);
	float rings=(1.0-smoothstep(0.0,w,d))*(1.0-smoothstep(0.18,0.35,w));
	rgb+=vec3(0.058,0.118,0.105)*rings;
	float coast=1.0-smoothstep(0.01,max(0.12,fwidth(h)*1.35),abs(h));
	rgb=mix(rgb,vec3(0.92,0.83,0.56),coast*0.68);
	float grid=span>10000.0?4096.0:(span>1600.0?1024.0:(span>400.0?128.0:32.0));
	vec2 axes=abs(fract(p/grid+0.5)-0.5)*grid/m;
	rgb+=vec3(.028,.063,.062)*(1.0-smoothstep(0.0,1.0,min(axes.x,axes.y)));
	if(max(abs(p.x),abs(p.y))>16384.0){
		rgb=vec3(0.026,0.103,0.131);
	}
	COLOR=vec4(rgb,1.0);
}
