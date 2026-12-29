shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 帧间不换图。局部米制纹理保证移动的轮辐、刀痕、门板不会游动。
uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform float breeze : hint_range(0.0,2.0) = 1.0;
uniform bool simple = false;
uniform float preview = 0.0;
uniform float fire = 1.0;
uniform float browning : hint_range(0.0,1.0) = 1.0;
varying vec3 world;
varying vec3 bone;
varying float kind;
varying float motion;

float hash21(vec2 p) {
    vec3 p3=fract(p.xyx*vec3(.1031,.0913,.1099));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
float grain(vec2 p) {
    vec2 a=floor(p);
    vec2 v=fract(p);
    v=v*v*(3.0-2.0*v);
    return mix(mix(hash21(a),hash21(a+vec2(1.,0.)),v.x),
               mix(hash21(a+vec2(0.,1.)),hash21(a+vec2(1.,1.)),v.x),v.y);
}
void vertex() {
    bone=VERTEX;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    kind=UV2.x;
    motion=UV2.y;
    if(motion>.0) {
        float a=world.x*.8+world.z*.315-TIME*1.97;
        float g=sin(a)+.38*sin(1.73*a+TIME*.42)+.27*cos(a*.45+world.x*.07);
        VERTEX.x+=motion*breeze*.078*g;
        VERTEX.z+=motion*breeze*.042*sin(a*.84+.34*TIME);
        VERTEX.y-=abs(g)*motion*breeze*.011;
    }
}
void fragment() {
    int k=int(floor(kind+.5));
    vec3 paint=COLOR.rgb;
    vec3 normal=FRONT_FACING?NORMAL:-NORMAL;
    float t=TIME;
    float a=grain(UV*vec2(4.2,5.1)+kind);
    float b=simple?a:grain(UV*31.7+bone.xz*.82);
    float dust=simple?b:grain(UV*97.0);
    float fade=1.;
    float sheen=.0;
    float rough=.88;
    vec3 glow=vec3(0.);
    if(k==0) {
        float veins=grain(vec2(UV.x*.94,UV.y*47.0+1.76*a));
        float curl=sin(veins*13.+UV.y*116.+a*2.);
        fade=.86+.12*veins+.095*a+.034*curl+.056*dust;
        fade-=.164*smoothstep(.82,.92,veins)*smoothstep(.43,.63,b);
        rough=.75+.14*veins;
    } else if(k==1 || k==2 || k==12) {
        float strata=sin((bone.y+.12*a+bone.x*.041)*8.26);
        fade=.838+.176*a+.109*b+.072*dust;
        if(k==2) {
            fade+=.054*strata;
            paint=mix(paint,vec3(.39,.43,.51),.158*(1.-a));
        }
        if(k==1) fade+=.064*sin(UV.y*68.+a*5.3);
        if(k==12) {
            float seam=grain(UV*.725);
            fade+=.11*seam-.085;
            fade-=.22*smoothstep(.75,.913,dust);
            paint=mix(paint,vec3(.739,.516,.288),.13*seam);
            rough=.72+.21*seam;
        }
    } else if(k==3) {
        vec2 weave=sin(UV*245.);
        fade=.923+.105*a+.072*b+.053*weave.x*weave.y;
    } else if(k==4 || k==5 || k==10) {
        sheen=(k==10)?.05:.57;
        rough=.29+.18*a;
        fade=.872+.157*b+.119*dust;
        if(k==4) paint=mix(paint,vec3(.29,.5,.456),smoothstep(.65,.93,a)*.52);
    } else if(k==6 || k==11) {
        fade=.963+.084*a+.071*b;
        glow=paint*(k==6?.107:.036)*(1.-.65*dusk);
    } else if(k==7 || k==14) {
        if(k==7 && browning<1.) {
            vec3 dough=vec3(.98,.827,.559)*(.93+.077*a);
            paint=mix(dough,paint,smoothstep(.06,.97,browning+.048*b));
            glow+=vec3(.118,.037,.008)*(1.-browning);
        }
        float blister=smoothstep(.77,.907,b);
        fade=.895+.163*a+.095*dust-.24*blister;
        paint+=vec3(.118,.093,.076)*smoothstep(.74,.887,dust);
        rough=.88-.28*blister;
    } else if(k==8) {
        float beat=.85+.111*sin(t*6.65+world.x)+.062*sin(t*13.1+world.z);
        glow=paint*(.65+.61*dusk)*beat*fire;
        paint*=.79*fire;
    } else if(k==9) {
        float ripple=sin(1.66*t+UV.y*9.+grain(UV*2.1-vec2(0.,t*.79))*3.1);
        float line=smoothstep(.884,.997,ripple);
        paint=mix(paint,vec3(.66,.877,.819),.22*line+.12*a);
        rough=.261;
        sheen=.14;
        glow=paint*.178;
    } else {
        fade=.77+.19*b+.166*a;
    }
    paint*=clamp(fade,.55,1.21);
    if(abs(preview)>.5) {
        vec3 sign_color=preview>0.?vec3(.21,.857,.69):vec3(1.,.239,.159);
        float boundary=pow(1.-clamp(dot(VIEW,normal),0.,1.),2.2);
        paint=mix(paint,sign_color,.285+.48*boundary);
        glow+=sign_color*(.089+.265*boundary);
    }
    if(!OUTPUT_IS_SRGB) {
        paint=pow(max(paint,vec3(0.)),vec3(2.2));
        glow=pow(max(glow,vec3(0.)),vec3(2.2));
    }
    NORMAL=normal;
    ALBEDO=paint;
    METALLIC=sheen;
    ROUGHNESS=rough;
    EMISSION=glow+paint*vec3(.092,.11,.162)*dusk;
}
