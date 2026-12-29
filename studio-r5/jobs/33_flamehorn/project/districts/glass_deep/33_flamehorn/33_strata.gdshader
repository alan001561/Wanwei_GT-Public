shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float dusk=0.;
uniform float warm=0.;
uniform bool thrift=false;
uniform int rock=0;
uniform vec3 shift=vec3(0.);
varying vec3 pos;
varying vec3 up;
varying float path;
float h(vec2 x){vec3 a=fract(vec3(x.xyx)*vec3(.1363,.1771,.1037));a+=dot(a,a.zxy+33.11);return fract((a.x+a.y)*a.z);}
float n(vec2 x){vec2 f=fract(x);f=f*f*(3.-2.*f);vec2 i=floor(x);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-shift;up=normalize(MODEL_NORMAL_MATRIX*NORMAL);path=COLOR.r;
}
void fragment(){
    vec2 plane=pos.xz;
    float cliff=1.-smoothstep(.38,.89,up.y);
    vec2 uv=mix(plane,vec2(plane.x*.61+plane.y*.67,pos.y),cliff);
    float stain=n(uv*.384);
    float strata=sin(.553*pos.y+uv.x*.094+2.*stain);
    float grit=thrift?.53:n(uv*8.6);
    float broad=n(uv*.077+stain*.22);
    vec3 clay=mix(vec3(.124,.058,.071),vec3(.357,.137,.077),broad*.698+strata*.144);
    clay=mix(clay,vec3(.063,.051,.087),cliff*.35);
    vec3 paving=mix(vec3(.149,.113,.124),vec3(.382,.235,.157),stain);
    float track=smoothstep(.12,.986,path+(.26*stain-.13));
    vec2 stone=uv*vec2(.861,1.19)+.088*stain;
    stone.x+=floor(stone.y)*.53;
    vec2 cell=abs(fract(stone)-.5)*2.;
    float side=max(cell.x,cell.y);
    float crack=smoothstep(.891,.997,side+.031*grit);
    paving*=.89+.22*h(floor(stone))-.276*crack+.081*smoothstep(.81,.898,side);
    vec3 col=mix(clay,paving,track);
    float wet=smoothstep(.76,.92,.56*stain+.51*broad)*(1.-cliff);
    float water=sin(6.32*uv.x+11.2*uv.y+TIME*1.4+stain*9.);
    col=mix(col,vec3(.062,.107,.119)*(.87+.085*water),wet*.68);
    col*=.776+.38*grit+.131*stain;
    if(rock==1){col=mix(vec3(.063,.073,.097),vec3(.157,.162,.203),stain);}
    if(rock==2){col=mix(vec3(.037,.032,.062),vec3(.18,.087,.097),.32*stain+.31*broad+.23*strata);}
    float pool=warm*max(0.,1.-length(pos-vec3(-5.,-227.56,8189.))*.221);
    ALBEDO=col;ROUGHNESS=.91-.526*wet;SPECULAR=.19+.32*wet;
    EMISSION=col*(.077+.06*track)+pool*pool*vec3(.43,.125,.023);
    if(!FRONT_FACING){NORMAL=-NORMAL;}
}
