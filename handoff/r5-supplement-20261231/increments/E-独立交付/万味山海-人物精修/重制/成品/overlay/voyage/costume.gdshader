shader_type spatial;
render_mode cull_disabled,specular_disabled;
// 0 silk, 1 bamboo, 2 gilding, 3 syrup, 4 polished stone, 5 toasted crumb, 6 dark leather or wood.
uniform int zone=0;
uniform int design=0;
uniform bool wrapped=false;
uniform bool fine=true;
uniform bool textured=false;
uniform sampler2D cloth_map:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 thread_color:source_color=vec3(.93,.71,.39);
uniform vec3 shade_color:source_color=vec3(.31,.23,.45);
varying float luster;
varying float sugar;
varying float plush;

vec3 to_display(vec3 c){
    vec3 hi=1.055*pow(max(c,vec3(.0)),vec3(1./2.4))-.055;
    return mix(c*12.92,hi,step(vec3(.0031308),c));
}
float stripe(float d,float half_width,float aa){
    return 1.-smoothstep(half_width-aa,half_width+aa,abs(d));
}
float seed(vec2 p){
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
// Narrow, directionally woven motifs. Derivatives suppress subpixel embroidery at street distance.
float jacquard(vec2 st,float aa,int cut){
    vec2 q=st*vec2(1.49,1.28);
    q.x+=.111*sin(q.y*3.19);
    q.x+=.5*mod(floor(q.y),2.);
    vec2 p=fract(q)-.5;
    float r=length(p);
    float motif=.0;
    float fx=abs(p.x);
    if(design==3 || design==4 || design==11){
        float arc=fx-.038-.184*sin((p.y+.343)*7.28);
        float leaves=stripe(arc,.014,aa)*smoothstep(-.36,-.28,p.y)*(1.-smoothstep(.018,.127,p.y));
        float sprout=stripe(fx-.047-.146*sin((p.y+.041)*8.37),.012,aa)*smoothstep(-.01,.038,p.y)*(1.-smoothstep(.3,.35,p.y));
        motif=max(leaves,sprout)+.58*stripe(p.x,.011,aa)*(1.-smoothstep(.3,.37,abs(p.y)));
    }else if(design==0 || design==2 || design==9){
        float grain=abs(fract(3.7*p.y+.51)-.5);
        motif=stripe(grain-1.88*fx,.059,aa*2.6)*(1.-smoothstep(.15,.24,fx));
        motif=max(motif,.79*stripe(fx+abs(p.y)-.471,.012,aa));
    }else if(design==1 || design==6){
        float blaze=fx-.118-.068*sin(p.y*10.7+2.9*sin(p.y*4.));
        motif=stripe(blaze,.015,aa)*(1.-smoothstep(.27,.44,abs(p.y)))+.49*stripe(r-.345,.011,aa);
    }else if(design==8 || design==10){
        float moon=stripe(length(p-vec2(.048,.0))-.248,.016,aa);
        motif=moon*(1.-smoothstep(-.13,.12,p.y))+.76*stripe(fx+.46*abs(p.y)-.16,.013,aa);
    }else{
        float a=atan(p.y,p.x+.00001);
        float petals=design==7?4.:(design==12?7.:5.);
        float blossom=.145+.06*cos(petals*a+.58);
        motif=stripe(r-blossom,.017,aa)+.71*stripe(r-.048,.014,aa);
        float stem=p.x-.28*sin(3.14*p.y);
        motif+=.73*stripe(stem,.014,aa)*smoothstep(.21,.32,r)*(1.-smoothstep(.46,.54,r));
    }
    return clamp(motif,0.,1.)*(cut==2?.72:(cut==3?.91:.63));
}
void fragment(){
    if(!FRONT_FACING){NORMAL=-NORMAL;}
    vec3 n=normalize(NORMAL);
    vec3 v=normalize(VIEW);
    float nv=clamp(dot(n,v),0.,1.);
    float edge=pow(1.-nv,3.1);
    vec3 c=OUTPUT_IS_SRGB?to_display(COLOR.rgb):COLOR.rgb;
    vec2 st=wrapped?UV2:UV;
    int cut=int(floor(COLOR.a*8.+.5));
    vec2 dd=fwidth(st);
    float footprint=max(dd.x,dd.y);
    float fade=fine?1.-smoothstep(.012,.068,footprint):.0;
    float aa=clamp(.74*footprint,.003,.047);
    float bright=dot(c,vec3(.24,.60,.16));
    luster=0.;sugar=0.;plush=0.;
    vec3 accent=vec3(.0);
    if(textured){vec3 authentic=texture(cloth_map,UV).rgb;c*=mix(vec3(1.),authentic,zone==5?.39:.27);}
    if(zone==0){
        float textile=.0;
        if(cut==4){
            plush=1.;
            float pile=sin(191.*st.x+5.5*sin(33.*st.y))+cos(167.*st.y-6.1*sin(22.*st.x));
            c*=.976+.022*pile*fade;
            accent+=vec3(1.,.94,.84)*(.055+.078*edge);
        }else if(cut==5){
            c*=.98+.064*sin(st.x*152.+st.y*14.)*fade;
        }else{
            bool brocade=cut==1||cut==2||cut==3;
            if(brocade && fine){
                textile=jacquard(st,aa,cut)*fade;
                float weight=(design==13||design==14?.47:(design==7?.27:.22));
                c=mix(c,thread_color,textile*weight);
                luster=.52*textile;
            }
            float fiber=.47*cos(st.x*107.+1.9*sin(st.y*14.))+.53*sin(st.y*134.+1.75*cos(st.x*16.));
            c*=.991+.024*fade*fiber;
            c*=1.-.083*edge;
            accent+=thread_color*(.041*textile+.019*edge);
        }
    }else if(zone==1){
        float lines=.5+.5*cos(st.x*84.+st.y*11.+1.1*sin(st.y*11.));
        float comb=.5+.5*cos(st.x*39.+st.y*23.);
        float glint=pow(lines,6.)*.54+pow(comb,9.)*.46;
        vec3 young=vec3(.43,.74,.53);
        c=mix(c,young,fade*.113*glint);
        c=mix(c,vec3(.20,.385,.324),.108);
        accent+=vec3(.49,.72,.54)*(.052*edge+.045*glint*fade);
        luster=(cut==6?.83:.32)+.12*glint*fade;
    }else if(zone==2){
        float facets=smoothstep(-.032,.092,n.y+.142*n.x);
        float arc=exp(-76.*pow(abs(n.y-.32+n.x*.24),2.));
        float base=.88+.107*facets;
        c=c*base;
        accent=vec3(1.,.86,.59)*(.073*arc+.051*edge);
        luster=.81;
    }else if(zone==3||zone==4){
        vec3 refl=reflect(-v,n);
        bool haw=(design==13||design==14)&&cut==6;
        sugar=haw?1.:(zone==3?.79:.53);
        float through=smoothstep(-.08,.83,-n.y)*(.45+.55*edge);
        float stripe1=exp(-10.7*abs(refl.x+.54+.31*refl.y))*smoothstep(.08,.36,refl.y);
        float stripe2=exp(-33.*abs(refl.x-.58+.24*refl.y))*smoothstep(-.84,-.39,-refl.y);
        float bloom=smoothstep(.947,.989,dot(normalize(vec3(-.53,.66,.48)),refl));
        if(haw){
            c=mix(c,vec3(.76,.114,.116),.34+through*.24);
            c*=mix(vec3(.66,.46,.55),vec3(1.04,.79,.82),smoothstep(-.28,.79,n.y+.11));
            float amber=pow(1.-abs(dot(v,n)),2.32);
            accent+=vec3(.15,.088,.041)*amber;
            accent+=vec3(.33,.074,.013)*(through+.27*edge);
        }else{accent+=c*through*.132;}
        accent+=sugar*(vec3(.99,.86,.77)*(.438*stripe1+.236*stripe2+.63*bloom)+vec3(.81,.84,1.)*.13*edge);
        luster=.84;
    }else if(zone==5){
        vec2 grain=st*32.;
        float a=seed(floor(grain));
        float b=length(fract(grain)-.5);
        float pore=(1.-smoothstep(.072,.29,b))*step(.67,a);
        c*=1.-fade*.153*pore;
        luster=.045;
    }else{
        float w=cos(66.*st.x+sin(st.y*3.6)*2.4);
        c*=1.+.033*w*fade;
        luster=.18;
    }
    if(design==3 && (zone==0||zone==1)){
        float green=smoothstep(.007,.093,c.g-max(c.r,c.b)*.92);
        c=mix(c,c*vec3(.755,.822,.845),green);
        c=mix(c,c*vec3(.804,.865,.916),green*(1.-smoothstep(.32,.68,bright)));
    }
    if(design==7 && zone==0){
        c*=mix(vec3(.944,.895,.874),vec3(1.013,.994,.961),smoothstep(.24,.90,n.y+.41));
    }
    // Light levels are calibrated for the harbor's Compatibility rendering path and day/night cycle.
    vec3 bounce=mix(vec3(.062,.046,.069),shade_color,.15);
    c=c*(.855-.029*edge)+bounce*(.37-.23*bright);
    ALBEDO=c;
    EMISSION=c*(vec3(.122,.112,.133)+.052*luster+.031*plush)+accent;
    METALLIC=.0;
    ROUGHNESS=.97;
    SPECULAR=.0;
}
void light(){
    float nl=dot(NORMAL,LIGHT);
    float shadow=LIGHT_IS_DIRECTIONAL?mix(.49,1.,ATTENUATION):ATTENUATION;
    float roll=smoothstep(-.33,.83,nl);
    float ramp=.47*roll+.53*smoothstep(-.065,.245,nl);
    ramp=mix(ramp,roll,plush*.86);
    vec3 shadow_tint=mix(vec3(.84,.845,.976),shade_color,.16);
    vec3 diff=mix(.11*shadow_tint,vec3(.401,.391,.398),ramp)*shadow;
    float nh=max(.0,dot(NORMAL,normalize(LIGHT+VIEW)));
    float sheen=.014*pow(nh,12.)+.066*luster*pow(nh,31.);
    float spec=zone==2?.281*pow(nh,74.):(.324*sugar*pow(nh,98.));
    vec3 highlight=mix(vec3(1.,.945,.894),vec3(1.,.839,.56),float(zone==2));
    DIFFUSE_LIGHT+=LIGHT_COLOR*diff/PI;
    SPECULAR_LIGHT+=LIGHT_COLOR*(sheen+spec)*highlight*ATTENUATION/PI;
}
