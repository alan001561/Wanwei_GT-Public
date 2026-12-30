shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Model-space UV follows the sweep. UV2 carries the garment chart or closed iris height.
// 0 skin, 1 hair, 2 brocade, 3 gilding, 4 glaze, 5 ink, 6 cornea, 7 leaf.
uniform int region = 0;
uniform bool chart2 = false;
uniform bool woven = false;
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 hue_low : source_color = vec3(0.61,0.85,0.68);
uniform vec3 hue_high : source_color = vec3(0.13,0.36,0.35);
uniform vec2 gaze = vec2(0.0);
uniform float shut = 0.0;
uniform vec3 strand_light : source_color = vec3(0.61,0.79,0.88);
uniform float detail = 1.0;
varying float flow;


// At the last fraction of a millimetre, anti-aliased edge samples resolve to the lash,
// never a bright iris. This also covers the very first subpixel of the reopening arc.
float visible_iris(float amount) {
    return 1.0 - smoothstep(.80, .94, amount);
}

float spot(vec2 p, vec2 center, vec2 radii, float aa) {
    return 1.0 - smoothstep(1.0 - aa,1.0 + aa, length((p - center) / radii));
}

vec3 cornea(vec2 uv, vec2 lid, out float glint) {
    vec2 point = vec2((uv.x - 0.5) / 0.14,(mix(uv.y,lid.x,shut) - 0.5) / 0.23) - gaze;
    float r = length(point);
    float aa = clamp(fwidth(r)*0.84,0.014,0.32);
    vec3 shadow = vec3(0.59,0.37,0.38);
    vec3 ivory = mix(vec3(0.957,0.941,0.929),shadow,0.42*smoothstep(0.56,1.0,lid.y)+0.38*smoothstep(1.45,2.57,abs(point.x)));
    float az = atan(point.y,point.x+0.000001);
    float edge = 1.0-smoothstep(0.925-aa,0.96+aa,r);
    vec3 deep = mix(hue_high*0.33,vec3(0.088,0.052,0.102),0.69);
    vec3 iris = mix(hue_low,hue_high,smoothstep(-0.87,0.28,point.y));
    iris = mix(iris,deep,0.83*smoothstep(0.06,0.77,point.y));
    float rings = smoothstep(0.4,0.62,r)*(1.0-smoothstep(0.77,0.98,r));
    float ray = 0.13*sin(az*23.0+r*.9) + 0.075*sin(az*37.0-r*2.12);
    iris *= 1.0 + ray * rings * (1.0-smoothstep(0.041,0.115,aa));
    iris += hue_low*0.19*(1.0-smoothstep(0.0,0.105,abs(r-0.695))) * smoothstep(0.15,0.72,-point.y);
    iris = mix(iris,deep,smoothstep(0.78-aa,0.91+aa,r));
    float pupil = spot(point,vec2(0.0,0.093),vec2(0.41,0.55),aa*1.85);
    iris = mix(iris,deep*vec3(0.72,0.61,0.84)+hue_high*0.15*smoothstep(-0.04,0.45,-point.y),pupil);
    float shine = spot(point,vec2(-0.355,0.325),vec2(0.185,0.161),aa*5.2);
    shine += .85*spot(point,vec2(-0.115,0.491),vec2(.064,.056),aa*11.0);
    shine += .81*spot(point,vec2(.438,-.403),vec2(.094,.068),aa*8.5);
    glint = min(shine,1.0)*visible_iris(shut);
    return mix(mix(ivory,iris,edge),vec3(1.0,.985,.942),glint);
}

void fragment() {
    if (!FRONT_FACING) { NORMAL = -NORMAL; }
    flow=0.0;
    float glint=0.0;
    vec3 c = COLOR.rgb;
    if (OUTPUT_IS_SRGB) {c = max(1.055*pow(max(c,vec3(.0)),vec3(1.0/2.4))-.055,vec3(0.0));}
    if (region==0) { c=mix(COLOR.rgb,c,.68)*.88; }
    else if (region==1) { c=mix(COLOR.rgb,c,.76)*.89; }
    else if (region==2 || region==7) { c=mix(COLOR.rgb,c,.43)*.88; }
    else if(region==3) { c=mix(COLOR.rgb,c,.34)*.83; }
    else if(region==4) { c=mix(COLOR.rgb,c,.37)*.83; }
    else { c=mix(COLOR.rgb,c,.60)*.90; }
    vec3 glow=vec3(0.0);
    float fres = pow(max(0.0,1.0-max(0.0,dot(VIEW,NORMAL))),3.5);
    float rough = .94;
    if (region==0) {
        vec3 raw_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
        if(dot(raw_normal,NORMAL)<0.) {raw_normal=-raw_normal;}
        NORMAL=normalize(mix(NORMAL,raw_normal,.19));
        c*=vec3(.963,.979,.984);
        glow=c*vec3(.099,.089,.086) + fres*.024*vec3(1.0,.53,.45);
    } else if (region==1) {
        // Decimated locks reserve a separate UV tile for a subtler continuous comb.
        float spun=step(2.65,UV.x);
        float u=(UV.x-spun*4.)*6.2831853;
        float t=UV.y;
        float softness = 1.0 - .60*smoothstep(.28,.70,dot(c,vec3(.25,.60,.15)));
        float mask = detail*softness*(1.0-.62*spun)*(1.0-smoothstep(.013,.07,fwidth(UV.x)));
        float ridge=.55*sin(9.0*u+t*2.9)+.30*sin(14.0*u-t*2.4)+.15*sin(22.0*u+t*.83);
        float band = t-.378-.055*sin(u*2.0+t)-.029*cos(u*4.0+t*1.6);
        flow=(.08+.92*exp(-133.0*band*band))*(.51+.49*cos(9.0*u+1.7*t))*softness*(1.-.41*spun);
        float comb = .48*sin(18.0*u+t*3.6)+.52*cos(13.0*u-t*2.7);
        c*=.938+.165*ridge*mask+.078*comb*mask;
        c+=strand_light*(.052*flow+.043*fres);
        glow=.089*c + strand_light*(fres*.046+.017*flow);
        rough=.91;
    } else if (region==2 || region==7) {
        vec2 st=chart2?UV2:UV;
        if(woven){c*=mix(vec3(1.0),texture(cloth,UV).rgb,.83);}
        float fade=detail*(1.0-smoothstep(.018,.09,max(fwidth(st.x),fwidth(st.y))));
        vec2 d=fract(st*2.0)-.5;
        float r=length(d);
        float a=atan(d.y,d.x+.00001);
        float motif=1.0-smoothstep(.013,.038,abs(r-.214-.094*cos(4.0*a)));
        float rib=.6*sin(st.x*151.0+sin(st.y*7.0))+.4*cos(st.y*167.0);
        if(region==7) {
            float veins=pow(0.5+.5*cos(66.0*st.x-32.0*st.y+1.34*sin(11.*st.y)),6.0);
            c=c*(.96+.041*veins*fade)+vec3(.009,.021,.01)*fade*veins;
            rough=.69;
        } else {
            c*=.956+fade*(.022*rib+.057*motif);
            c+=vec3(.021,.016,.009)*fade*motif;
            rough=.83;
        }
        glow=c*.019;
    } else if(region==3) {
        c*=vec3(.98,.91,.85);
        rough=.41;
        glow=c*vec3(.082,.051,.02);
    } else if(region==4) {
        glow=c*(.083+.097*fres);
        rough=.37;
    } else if(region==5) {
        glow=c*.045;
    } else if(region==6) {
        c=mix(vec3(.10,.045,.067),cornea(UV,UV2,glint),visible_iris(shut));
        c*=.848; glow=.087*c+glint*vec3(.42,.41,.37);
    }
    ALBEDO=c;
    EMISSION=glow;
    ROUGHNESS=rough;
    METALLIC=0.0;
    SPECULAR=.13;
}

void light() {
    float nl=dot(NORMAL,LIGHT);
    float nh=max(dot(NORMAL,normalize(LIGHT+VIEW)),0.0);
    float attenuation=ATTENUATION;
    float soft=max(nl,0.0);
    vec3 response=vec3(0.0);
    vec3 spec=vec3(0.0);
    if(region==0) {
        float wrap=smoothstep(-.36,.94,nl);
        float a=LIGHT_IS_DIRECTIONAL?mix(.42,1.0,attenuation):attenuation;
        response=vec3(.304,.294,.284)*wrap*a;
        response+=vec3(.035,.022,.023)*max(0.,1.-abs(2.3*nl))*a;
    } else if(region==1) {
        response=vec3(.54)*smoothstep(-.31,1.12,nl)*attenuation;
        spec=(.009*pow(nh,26.0)+.099*flow*pow(nh,16.0))*strand_light*attenuation;
    } else if(region==2 || region==7) {
        response=vec3(.45)*smoothstep(-.28,1.03,nl)*attenuation;
        spec=(region==2?.011:.032)*vec3(1.0,.97,.90)*pow(nh,17.0)*attenuation;
    } else if(region==3) {
        response=vec3(.51,.49,.40)*soft*attenuation;
        spec=vec3(1.,.92,.63)*(.47*pow(nh,82.)+.052*pow(nh,16.))*attenuation;
    } else if(region==4) {
        response=vec3(.45)*smoothstep(-.41,.95,nl)*attenuation;
        spec=vec3(.221)*pow(nh,48.)*attenuation;
    } else if(region==6) {
        response=vec3(.212)*smoothstep(-.44,1.,nl)*attenuation;
    } else {
        response=vec3(.36)*smoothstep(-.44,1.,nl)*attenuation;
    }
    DIFFUSE_LIGHT+=LIGHT_COLOR*response/PI;
    SPECULAR_LIGHT+=LIGHT_COLOR*spec/PI;
}


