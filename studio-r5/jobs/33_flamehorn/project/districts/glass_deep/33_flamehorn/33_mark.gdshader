shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform int design=0;
uniform vec4 tint : source_color=vec4(1.,.5,.08,1.);
uniform vec2 radii=vec2(0.,1.);
uniform float span=0.;
uniform float front=0.;
uniform float angle=3.14159265;
uniform float pulse=0.;
uniform float active=0.;
uniform float fade=1.;
varying vec2 offset;
void vertex(){offset=UV;}
void fragment(){
    vec2 q=offset;
    float a=atan(q.x,q.y+.0001);
    float danger=active;
    float edge=0.;
    if(design==1){
        float along=clamp(q.y,0.,span);
        danger*=step(along,front);
        edge=danger*(1.-smoothstep(.0,.14,abs(q.y-front)));
        q.y-=along;
    }
    float r=length(q);
    float d=max(r-radii.y,radii.x>0.?radii.x-r:-100.);
    if(design==2){d=max(d,(abs(a)-angle)*max(.01,r));}
    float line=1.-smoothstep(.038,.128,abs(d+.085));
    float inside=1.-smoothstep(-.021,.024,d);
    float knot=.5+.5*cos(a*18.+r*2.);
    float swell=1.-smoothstep(.021,.133,abs(d+(1.-pulse)*min(1.22,radii.y-radii.x)));
    float stripes=.5+.5*sin((q.x+q.y)*13.);
    float heat=.071+.06*pulse+.04*stripes+.107*danger+.25*edge;
    vec3 col=tint.rgb;
    float alpha=inside*(heat+line*(.68+.12*knot)+swell*.34);
    if(design==3){alpha=.42*pow(1.-smoothstep(.21,.972,r),1.73);}
    if(design==4){alpha=(1.-smoothstep(.068,.15,abs(r-pulse)))*max(.0,1.-pulse);}
    if(design==5){alpha=inside*line*(.71+.13*cos(a*13.));}
    if(alpha<.002){discard;}
    ALBEDO=col*(1.+.32*danger+.11*line+.39*edge);ALPHA=clamp(alpha*fade*tint.a,0.,.96);
}
