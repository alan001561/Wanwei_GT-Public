shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float dusk : hint_range(0.,1.) = 0.;
uniform float alert : hint_range(0.,1.) = 0.;
uniform float warm : hint_range(0.,1.) = 0.;
uniform float motion : hint_range(0.,1.) = 1.;
uniform bool thrift=false;
uniform vec3 shift=vec3(0.);
uniform int surface_style=0;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
varying vec3 ink;
varying flat int kind;
float hash2(vec2 p) {
    vec3 a=fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
    a+=dot(a,a.yzx+19.19);
    return fract((a.x+a.y)*a.z);
}
float dust(vec2 p){
    vec2 a=floor(p);vec2 t=fract(p); t=t*t*(3.-2.*t);
    return mix(mix(hash2(a),hash2(a+vec2(1.,0.)),t.x),mix(hash2(a+vec2(0.,1.)),hash2(a+1.),t.x),t.y);
}
void vertex(){
    kind=int(floor(COLOR.a*15.9375));ink=COLOR.rgb;lp=VERTEX;
    if(kind==9 || surface_style==3){
        float height=max(0.,VERTEX.y);
        float sway=sin(TIME*1.37+MODEL_MATRIX[3].x*0.67+MODEL_MATRIX[3].z*0.17);
        VERTEX.x+=height*(.024*sway+.013*sin(TIME*2.78+VERTEX.x*2.4))*motion;
    }
    if(surface_style==1){
        VERTEX.y*=1.+.09*sin(TIME*9.2+VERTEX.x*8.)+.12*cos(TIME*5.6+VERTEX.z*7.);
        VERTEX.x+=max(0.,VERTEX.y)*.099*sin(5.*TIME+VERTEX.z*8.);
    }
    if(surface_style==2){
        VERTEX.x+=VERTEX.y*.102*sin(TIME*2.9+VERTEX.y*4.);
        VERTEX.y*=.97+.17*sin(TIME*2.2+VERTEX.z*3.);
    }
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-shift;
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    vec3 n=normalize(wn);
    vec3 pigment=ink;
    vec3 ember=vec3(0.);
    float rough=.81;float metal=0.;
    vec2 p=lp.xz+vec2(.63,-.82)*lp.y;
    float noise=thrift?.5:dust(p*18.);
    float rim=1.-max(0.,dot(normalize(NORMAL),VIEW));
    float facing=smoothstep(.24,.91,rim);
    if(kind==4){
        vec2 strata=vec2(wp.x*.38+wp.z*.54,wp.y);
        float m=dust(strata*.45+3.);float a=fract(wp.y*.34+.21*m+wp.x*.023);
        float layer=smoothstep(.26,.29,a)-smoothstep(.67,.71,a);
        float chip=thrift?.35:dust(strata*vec2(2.7,6.2));
        float edge=smoothstep(.35,.94,n.y);
        pigment*=.72+.24*layer+.43*m+.235*chip;
        pigment=mix(pigment,vec3(.37,.217,.146),edge*(.19+.23*m));
        pigment+=vec3(.06,.018,.008)*(1.-smoothstep(.014,.049,abs(a-.12)));
        rough=.97-.27*edge;
    }else if(kind==1 || kind==10){
        float grain=sin((lp.y+.12*lp.x+.29*lp.z)*125.+noise*7.);
        if(kind==10){grain=sin((UV.x*4.+UV.y*13.)*6.283);}
        pigment*=.903+grain*.069+.162*noise;
    }else if(kind==2){
        metal=.52;rough=.277;
        pigment*=.82+.24*noise+.263*facing;
        ember+=pigment*.051;
    }else if(kind==3 || kind==12 || kind==13){
        rough=kind==13?.417:.234;
        pigment=mix(pigment,pigment*vec3(.72,.65,.83),.49*(1.-n.y));
        pigment+=.029*noise+facing*vec3(.082,.066,.039);
    }else if(kind==5){
        float fluff=sin(91.*p.x-42.*p.y+4.*noise);
        pigment*=.85+.12*noise+.036*fluff+.137*smoothstep(-.7,.91,n.y);
        pigment+=facing*vec3(.122,.073,.042);
        rough=.94;
    }else if(kind==6){
        rough=.123;metal=.077;
    }else if(kind==7 || kind==8){
        float gain=kind==7?.62+.14*sin(TIME*3.21+wp.x):.123+alert*(1.12+.34*sin(TIME*13.1));
        ember=pigment*gain*(1.+.32*dusk);rough=.325;
    }else if(kind==9){
        pigment*=.771+.3*UV.y+.154*noise;
        ember=pigment*.117;
    }else if(kind==14){
        float stream=sin(wp.y*2.81+TIME*5.7+noise*3.);
        pigment*=.76+.24*stream;
        ember=pigment*(.18+facing*.114);rough=.167;
    }else if(kind==0){
        float seam=sin(p.x*220.)*sin(p.y*225.);
        pigment*=.91+.104*noise+.047*seam;
    }else {pigment*=.846+.26*noise;}
    float firelight=warm*clamp(1.-length(wp-vec3(-5.,-227.2,8189.))/6.,0.,1.);
    ember+=vec3(.63,.142,.024)*firelight*firelight;
    ember+=pigment*mix(.106,.074,dusk)*(1.+facing*.27);
    if(!FRONT_FACING){NORMAL=-NORMAL;}
    ALBEDO=clamp(pigment,vec3(0.),vec3(1.));
    ROUGHNESS=rough; METALLIC=metal; EMISSION=ember;
    RIM=.19; RIM_TINT=.17;
}

