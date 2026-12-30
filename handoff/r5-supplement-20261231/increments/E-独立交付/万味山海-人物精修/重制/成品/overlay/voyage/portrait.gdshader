shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 0 skin, 1 hair, 5 portrait paint, 6 cornea. Independent of costume material slots.
uniform int region = 0;
uniform vec3 hue_low : source_color = vec3(.67,.91,.64);
uniform vec3 hue_high : source_color = vec3(.12,.39,.37);
uniform vec2 gaze = vec2(0.0);
uniform float shut = 0.0;
uniform vec3 strand_light : source_color = vec3(.65,.77,.90);
uniform float detail = 1.0;
varying float flow;
float visible_iris(float amount) {
    return 1.0 - smoothstep(.80, .94, amount);
}
float spot(vec2 p, vec2 center, vec2 radii, float aa) {
    return 1.0 - smoothstep(1.0 - aa,1.0 + aa, length((p - center) / radii));
}
vec3 cornea(vec2 uv, vec2 lid, out float glint) {
    vec2 p = vec2((uv.x - .5) / .14,(mix(uv.y,lid.x,shut) - .5) / .23) - gaze;
    float r=length(p);
    float aa=clamp(fwidth(r)*.78,.014,.32);
    vec3 shade = vec3(.52,.35,.49);
    vec3 ivory = mix(vec3(.997,.953,.972),shade,.44*smoothstep(.58,1.,lid.y)+.33*smoothstep(1.13,2.12,abs(p.x)));
    vec3 deep = mix(hue_high*.29,vec3(.113,.053,.155),.71);
    vec3 iris = mix(hue_low,hue_high,smoothstep(-.75,.20,p.y));
    iris = mix(iris,deep,.88*smoothstep(-.015,.66,p.y));
    float ring = smoothstep(.42,.61,r)*(1.-smoothstep(.72,.91,r));
    float angle = atan(p.y,p.x+.000001);
    float petal = .076*sin(angle*11.+r*1.12)+.086*cos(angle*19.-r*1.7);
    iris *= 1.+petal*ring*(1.-smoothstep(.034,.103,aa));
    float crescent=1.-smoothstep(.057,.163,abs(length(p+vec2(.0,-.037))-.701));
    iris += (hue_low*.20+vec3(.071,.039,.026))*crescent*smoothstep(.17,.66,-p.y);
    iris=mix(iris,deep,smoothstep(.784-aa,.929+aa,r));
    float pupil=spot(p,vec2(.0,.062),vec2(.385,.521),aa*1.87);
    iris=mix(iris,deep*.81+hue_high*.17*smoothstep(-.04,.44,-p.y),pupil);
    iris+=mix(hue_high,vec3(.29,.42,.71),.53)*spot(p,vec2(.17,.324),vec2(.51,.177),aa*5.21)*.28;
    float shine=spot(p,vec2(-.361,.273),vec2(.166,.147),aa*5.57);
    shine+=.78*spot(p,vec2(-.129,.427),vec2(.061,.049),aa*11.6);
    shine+=.89*spot(p,vec2(.426,-.426),vec2(.087,.071),aa*9.16);
    glint=min(shine,1.)*visible_iris(shut);
    return mix(mix(ivory,iris,1.-smoothstep(.925-aa,.981+aa,r)),vec3(1.,.987,.986),glint);
}
void fragment(){
    if(!FRONT_FACING) { NORMAL=-NORMAL; }
    flow=0.;
    float glint=0.;
    float edge=pow(max(0.,1.-max(0.,dot(VIEW,NORMAL))),3.7);
    vec3 c=COLOR.rgb;
    if(OUTPUT_IS_SRGB){ c=max(1.055*pow(max(c,vec3(.0)),vec3(1./2.4))-.055,vec3(.0)); }
    vec3 glow=vec3(.0);
    if(region==0){
        // Limit the scene shadow term close to the face. Its own painted occlusion and wrapped key are retained.
        c=mix(COLOR.rgb,c,.83)*.78;
        float softjaw=(1.-smoothstep(-.52,.055,NORMAL.y))*.085;
        c*=1.-softjaw*vec3(.56,.96,.88);
        c*=vec3(1.014,.985,.978);
        glow=c*vec3(.282,.239,.254) + edge*.038*vec3(1.,.55,.51);
    }else if(region==1){
        float u=UV.x*6.2831853;
        float t=UV.y;
        float dark=1.-smoothstep(.23,.76,dot(c,vec3(.26,.52,.22)));
        float aa=detail*(1.-smoothstep(.008,.059,fwidth(UV.x)));
        float spun=step(2.65,UV.x);
        float groove=.51*cos(u*4.0+t*.74)+.34*sin(u*9.0-t*1.51)+.15*sin(u*13.0+t*2.72);
        float diag=t-.381-.044*sin(u*1.0+t)-.027*cos(u*3.0+t*.8);
        flow = (1.-smoothstep(.026,.082,abs(diag)))*(.38+.34*smoothstep(-.41,.55,groove))*(1.-.69*spun)*aa;
        c=mix(COLOR.rgb,c,.91)*(.712+.071*groove*aa);
        float ink=1.-smoothstep(.04,.234,dot(VIEW,NORMAL));
        c*=1.-ink*.135;
        c+=strand_light*(.154*flow+.094*edge)*(.46+.54*dark);
        glow=c*.155+strand_light*(edge*.058+.034*flow);
    }else if(region==5){
        c=mix(COLOR.rgb,c,.87)*.81;
        glow=c*vec3(.143,.111,.146);
    }else if(region==6){
        c=mix(vec3(.115,.055,.102),cornea(UV,UV2,glint),visible_iris(shut));
        c*=.803;
        glow=c*vec3(.26,.218,.245)+glint*vec3(.37,.40,.41);
    }
    ALBEDO=c;
    EMISSION=glow;
    ROUGHNESS=.97;
    METALLIC=0.;
    SPECULAR=.0;
}
void light(){
    float nl=dot(NORMAL,LIGHT);
    float a=ATTENUATION;
    vec3 response=vec3(.0);
    if(region==0){
        float wrap=.57*smoothstep(-.41,.90,nl)+.43*smoothstep(-.086,.256,nl);
        float lit=LIGHT_IS_DIRECTIONAL?mix(.972,1.,a):a;
        response=(vec3(.059,.043,.051)+vec3(.154,.166,.181)*wrap)*lit;
    }else if(region==1){
        float wrap=.39*smoothstep(-.32,1.,nl)+.61*smoothstep(.12,.38,nl);
        float lit=LIGHT_IS_DIRECTIONAL?mix(.60,1.,a):a;
        response=vec3(.12+.273*wrap+.061*flow)*lit;
    }else{
        response=vec3(.204)*smoothstep(-.53,.91,nl)*(LIGHT_IS_DIRECTIONAL?mix(.83,1.,a):a);
    }
    DIFFUSE_LIGHT+=LIGHT_COLOR*response/PI;
}
