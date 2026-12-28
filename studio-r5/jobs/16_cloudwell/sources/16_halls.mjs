import {places,add,sub,scale,mix,mid,dist,up,sampler} from './16_plan.mjs'
import {group,obstacles,at,rise,polar,pi,cos,sin,tau,details} from './16_mesh.mjs'
import {bowl,chopsticks,blade} from './16_crop.mjs'
import {trough} from './16_waterworks.mjs'
const ran=sampler(162769)
const sideZ=[0,0,1]

function lantern(m,p,S=1) {
  const rings=[[.15,0],[.225,.068],[.287,.218],[.299,.47],[.219,.64],[.139,.716]]
  m.lathe('paper',p,rings.map(a=>scale(a,S)),14)
  for(let i=0;i<7;i++){
    const pts=rings.map(([r,h])=>add(rise(p,h*S),polar(i*tau/7,r*S+.002)))
    m.rope('binding',pts,.006*S,4)
  }
  for(const h of [0,.709])m.tube('lacquer',rise(p,(h-.044)*S),rise(p,(h+.041)*S),.16*S,.17*S,11)
  for(let n=0;n<3;n++)m.tube('redsilk',at(p,(n-1)*.051,-.021),at(p,(n-1)*.068,-.281*S),.021,.035,6)
  m.tube('rope',rise(p,.75*S),rise(p,1.19*S),.017,.017,6)
}

function curtain(m,p,phase,d) {
  const top=rise(p,2.94)
  const point=(u,v)=>at(top,.041*sin(25*u+phase)+.071*sin(v*1.55+phase)*v,
    -v*(.64+.083*cos(4.8*u+phase)+.062*sin(15*u)),(u-.5)*3.65)
  for(let k=0;k<12;k++){
    const u=k/12+.003,v=(k+1)/12-.003
    for(const [a,b,mat] of [[0,.77,d%2?'indigo':'redsilk'],[.77,.84,'linen'],[.84,.925,'indigo'],[.925,1,'redsilk']]){
      m.face(mat,[point(u,a),point(v,a),point(v,b),point(u,b)],[1,0,0],.98)
    }
    const a=(u+v)*.5
    m.face('stitch',[point(a-.032,.41),point(a,.18),point(a+.032,.41),point(a,.62)].map(q=>at(q,d===5?-.022:.022)),[1,0,0])
  }
}

function hall(i) {
  const p=places[i],m=group('hall_'+i),fine=group('eaves_'+i,'detail',[0,0,0],71,{focus:p})
  const first=i===0,dir=i===5?-1:1
  const span=first?3.22:i===5?3.48:3.17
  const eave=3.33+[.18,.02,.28,0,.12,.28][i]
  const high=1.16+[.07,.4,.49,.12,.23,.38][i]
  const wood=i===0||i===4?'redwood':'wood'
  for(const x of [-span,span]) for(const z of [-2.47,2.47]){
    const q=at(p,x,0,z)
    m.lathe('coping',q,[[.224,0],[.233,.121],[.192,.22],[.19,.317],[.145,.366]],9,.92)
    m.tube(wood,rise(q,.31),rise(q,eave+.04),.149,.139,10)
    for(const y of [.34,eave-.46,eave-.217])m.tube('brass',rise(q,y),rise(q,y+.071),.161,.166,10)
    obstacles(q,.179,.179,eave,0,'屋柱')
    // 穿枋、斜撑、斗口、短挑檐。
    m.beam(wood,rise(q,eave-.96),at(q,-Math.sign(x)*.97,eave-.19,0),.16,.169)
    m.beam(wood,rise(q,eave-.87),at(q,0,eave-.27,-Math.sign(z)*.82),.138,.16)
    m.beam('lacquer',at(q,-.38,eave-.19),at(q,.38,eave-.19),.265,.149)
    m.beam('wood',at(q,0,eave-.01,-.33),at(q,0,eave-.01,.33),.229,.122)
  }
  const surface=(x,t,sign,off=0)=>{
    const wing=.447*Math.pow(Math.abs(x)/4.6,4)*(.22+.78*t)
    return at(p,x,eave+high*Math.pow(1-t,1.73)+wing+off,sign*t*3.65)
  }
  for(const d of [-1,1]){
    m.beam(wood,at(p,-4.14,eave-.22,2.47*d),at(p,4.14,eave-.22,2.47*d),.184,.225)
    m.beam(wood,at(p,span*d,eave-.27,-3.02),at(p,span*d,eave-.27,3.02),.228,.203)
    m.beam('wood',at(p,d*span,eave-.19),at(p,d*span,eave+high-.033),.198,.201)
    for(let k=0;k<8;k++) for(let j=0;j<4;j++){
      const a=-4.57+9.14*k/8,b=a+9.14/8,u=j*.25,v=(j+1)*.25
      const pts=[surface(a,u,d),surface(b,u,d),surface(b,v,d),surface(a,v,d)]
      const mat=i===3?'thatch':(i===5?'roofblue':'roof')
      m.face(mat+'@solid',pts,up,ran(.85,1),[[a,u*4],[b,u*4],[b,v*4],[a,v*4]])
      if(j===3)m.beam(wood,surface(a,1,d,-.106),surface(b,1,d,-.106),.16,.17)
    }
    for(let k=0;k<23;k++){
      const x=-4.53+k*9.06/22
      const pts=Array.from({length:5},(_,j)=>surface(x,j*.25,d,.035))
      fine.rope(i===3?'straw':'ridge',pts,.046,6,ran(.77,1))
      if(k%2===0){
        for(let j=1;j<5;j++)m.beam(wood,surface(x,(j-1)*.25,d,-.13),surface(x,j*.25,d,-.13),.105,.148,.97,up,0)
        const tip=surface(x,1,d,-.067)
        fine.tube('cut',tip,at(tip,0,0,d*.125),.104,.089,7,.84)
      }
    }
    // 两侧半墙留通风间隙，南侧的座凳与北侧的工具分开。
    const z=d*2.5,L=i===2&&d<0?1.1:2.77
    if(i!==2||d>0){
      const low=at(p,0,0,z)
      m.beam(i%2?'rush':'plaster',at(low,-L,.47),at(low,L,.47),.159,.94,.9,up,0)
      m.beam('wood',at(low,-L-.11,1),at(low,L+.11,1),.225,.115)
      obstacles(low,L,.101,1.09,0,'矮墙')
      if(i%3!==2&&d===1){
        for(let k=0;k<8;k++){
          const x=-2.63+.755*k
          m.beam('wood',at(low,x,1.03),at(low,x,eave-.25),.056,.068)
          if(k<7&&k%2===0){
            fine.beam('wood',at(low,x,1.17),at(low,x+.75,eave-.28),.041,.063)
            fine.beam('wood',at(low,x+.75,1.17),at(low,x,eave-.28),.041,.063)
          }
        }
      }
    }
  }
  const ridge=Array.from({length:13},(_,k)=>surface(-4.72+9.44*k/12,0,1,.079))
  m.rope('ridge',ridge,.159,9)
  for(const d of [-1,1]){
    const q=d<0?ridge[0]:ridge.at(-1)
    m.rope('ridge',[q,at(q,.19*d,.12),at(q,.275*d,.415),at(q,.19*d,.48)],.103,8)
    m.tube('brass',at(q,0,.033),at(q,0,.23),.106,.057,8)
  }
  const entry=at(p,span*dir)
  m.beam('wood',at(entry,0,2.99,-2.54),at(entry,0,2.99,2.54),.106,.136)
  curtain(m,at(entry,.11*dir),i*1.71,i)
  lantern(fine,at(entry,.14*dir,1.99,2.056),.85)
  details.push({type:'lamp',p:at(entry,.23*dir,2.31,1.87),power:i===4?1.41:.91,radius:6})
}

function table(m,p,w,d,h= .79) {
  for(const x of [-1,1])for(const z of [-1,1]){
    const b=at(p,x*(.5*w-.13),0,z*(.5*d-.112))
    m.beam('wood',b,rise(b,h-.056),.116,.116)
    m.tube('binding',rise(b,.10),rise(b,.158),.083,.083,8)
  }
  for(const z of [-1,1]){
    m.beam('wood',at(p,-w*.46,h-.173,z*(.5*d-.112)),at(p,w*.46,h-.173,z*(.5*d-.112)),.072,.181)
  }
  const n=Math.max(2,Math.round(d/.202))
  for(let i=0;i<n;i++){
    const z=(i+.5-n/2)*d/n
    m.beam('redwood',at(p,-w*.5,h-.04,z),at(p,w*.5,h-.04,z),d/n-.004,.08,ran(.75,1))
  }
  obstacles(p,w*.5,d*.5,h,0,h>.6?'木案':'板凳')
  return rise(p,h)
}
function pot(m,p,s=1,mat='clay'){
  const outline=[[.17,0],[.215,.05],[.298,.264],[.277,.408],[.179,.537],[.154,.559],[.173,.58],[.17,.628],[.128,.627],[.119,.58],[.108,.48],[.001,.41]]
  m.lathe(mat,p,outline.map(a=>scale(a,s)),16,ran(.81,1))
  m.lathe('indigo',p,[[.283,.385],[.282,.403],[.27,.424]].map(a=>scale(a,s)),16)
  for(const sign of [-1,1]){
    const pts=Array.from({length:8},(_,k)=>at(p,sign*(.224+.104*sin(k*pi/7))*s,(.502-.219*k/7)*s,0))
    m.rope(mat,pts,.026*s,5)
  }
}
function basket(m,p,s=1,depth=.49) {
  m.lathe('rush',p,[[.21,0],[.28,.026],[.33,depth*.55],[.4,depth],[.366,depth],[.32,depth*.78],[.248,.083],[.001,.061]].map(a=>scale(a,s)),17)
  for(let j=0;j<=4;j++){
    const r=(.274+.031*j)*s,h=depth*.25*j*s
    m.lathe('binding',p,[[r,h],[r+.009*s,h+.028*s]],17)
  }
  for(let k=0;k<9;k++){
    const a=k*tau/9
    m.tube('binding',add(p,polar(a,.272*s)),add(rise(p,depth*s),polar(a,.405*s)),.011*s,.011*s,5)
  }
}
function buckets(m,p,d=1) {
  for(const sign of [-1,1]){
    const b=at(p,.885*sign,0,0)
    m.lathe('wood',b,[[.218,0],[.273,.454],[.25,.454],[.198,.058],[.001,.047]],13)
    for(const h of [.084,.332,.423])m.lathe('brass',b,[[.231+.1*h,h],[.236+.1*h,h+.037]],13)
    for(const x of [-.242,.242]){
      const cord=[at(b,x,.372),at(b,x*.87,.718,.047),at(b,0,.978,.041)]
      m.rope('rope',cord,.022,6)
    }
    m.lathe('water',b,[[0,.301],[.232,.301]],15)
  }
  const pole=Array.from({length:8},(_,i)=>at(p,-1.17+2.34*i/7,.966+.119*sin(i*pi/7),.04))
  m.rope('bamboo',pole,.043,9)
  for(let i=0;i<7;i++) {
    const q=mix(pole[1],pole[6],.27+.073*i)
    m.tube('rope',at(q,-.034),at(q,.034,.005),.056,.057,9)
  }
  if(d)obstacles(p,1.19,.29,1.12,0,'扁担水桶')
}
function wheel(p) {
  const m=group('scoop','wheel',p)
  const pt=(i,r,z=0)=>[cos(i)*r,sin(i)*r,z]
  for(let i=0;i<14;i++){
    const t=i*tau/14,a=(i+1)*tau/14
    for(const z of [-.198,.198]){
      m.beam('wood',pt(t,.176,z),pt(t,1.182,z),.066,.061,ran(.76,.99),sideZ)
      m.beam('bamboo',pt(t,1.163,z),pt(a,1.163,z),.084,.068,.94,sideZ)
      m.tube('brass',pt(t,1.171,z-.048),pt(t,1.171,z+.048),.052,.048,7)
    }
    m.beam('sapwood',pt(t,1.227,-.298),pt(t,1.227,.298),.142,.231,.96,polarZ(t))
  }
  m.tube('lacquer',[0,0,-.52],[0,0,.57],.183,.171,12)
  m.tube('brass',[0,0,.571],[0,0,.601],.124,.101,10)
  obstacles(rise(p,-1.47),1.42,.394,2.97,0,'轮灌木轮')
}
function polarZ(t) {return [cos(t),sin(t),0]}
function hearth(m,p) {
  m.lathe('masonry',p,[[.65,0],[.742,.10],[.693,.25],[.62,.566],[.638,.609],[.51,.652],[.41,.65]],16)
  const a=at(p,0,.227,.671)
  m.tube('soot',a,at(a,0,0,.039),.233,.237,15)
  for(let i=0;i<5;i++) {
    const b=at(p,(i-2)*.078,.099,.675)
    m.tube('wood',b,at(b,.025,.006,.243+.072*cos(i)),.043,.049,8)
  }
  const flame=group('cinders','heat')
  for(let i=0;i<4;i++)flame.boulder('ember',at(p,(i-1.5)*.081,.145,.73),.047,.176+.055*sin(i*4),.047,1,5,.18)
  m.lathe('iron',p,[[.325,.51],[.516,.673],[.55,.702],[.555,.755],[.46,.757],[.418,.71]],19)
  for(const d of [-1,1])m.beam('iron',at(p,.452*d,.714),at(p,.737*d,.779),.128,.084)
  m.lathe('rush',p,[[.412,.725],[.437,.822],[.431,1.104],[.384,1.104],[.379,.854],[0,.84]],22)
  for(const h of [.772,.998,1.079])m.lathe('binding',p,[[.44,h],[.448,h+.033]],22)
  const lid=group('lid','lid',rise(p,1.113))
  lid.lathe('sapwood',[0,0,0],[[.46,0],[.439,.049],[.367,.089],[.11,.109],[.001,.107]],22)
  lid.rope('bamboo',Array.from({length:8},(_,i)=>[-.146*cos(i*pi/7),.1+.123*sin(i*pi/7),0]),.026,7)
  const steam=group('rice_steam','steam',rise(p,1.174),63)
  for(let j=0;j<5;j++){
    const angle=2.39*j,r=.153+.075*sin(j)
    for(let i=0;i<7;i++){
      const q=(k,d)=>[r*cos(angle)+.10*sin(k*.71+j)+d*(.037+.018*k),.078+k*.112,r*sin(angle)+.093*cos(k*.884)]
      const v=i/7,w=(i+1)/7
      steam.face('mist',[q(i,-1),q(i,1),q(i+1,1),q(i+1,-1)],sideZ,1,[[0,v],[1,v],[1,w],[0,w]])
    }
  }
  obstacles(p,.749,.834,1.37,0,'灶台')
}

export function halls() {
  for(let i=0;i<6;i++)hall(i)
  const props=group('implements')
  const small=group('handwork','detail',[0,0,0],80)
  const [rest,gauge,mill,rack,cook,store]=places
  const top=table(props,at(rest,-.22,0,-1.55),3.65,.968)
  const palm=at(top,-.725,0,.01)
  bowl(small,palm,false,1.19)
  chopsticks(small,at(palm,-.199,.014,.267),.02,1.1)
  const served=group('second_setting','shared')
  bowl(served,at(top,.55,0,.01),true,1.24)
  chopsticks(served,at(top,.428,.015,.27),-.08,1.13)
  pot(props,at(top,1.34),.78,'china')
  buckets(props,at(rest,-.83,0,1.614))
  table(props,at(rest,1.43,0,1.614),1.84,.49,.46)
  const tray=group('rice_tray','carried')
  basket(tray,[0,0,0],.82,.144)
  bowl(tray,[0,.063,0],true,1.2)
  chopsticks(tray,[-.172,.174,.216],-.094,1.01)
  const g=at(gauge,.082,0,-1.855)
  props.lathe('clay',g,[[.41,0],[.633,.36],[.643,.711],[.554,.79],[.51,.61],[.42,.28],[0,.167]],21)
  props.tube('bamboo',at(g,0,.14),at(g,0,2.271),.068,.045,11)
  for(let i=0;i<12;i++){
    const a=at(g,0,.81+i*.108)
    props.beam(i%3===2?'redwood':'cut',at(a,-.068),at(a,i%3===2?.33:.174),.081,.037)
  }
  const float=group('float','float',rise(g,.39))
  float.lathe('water',[0,0,0],[[0,0],[.496,0]],18)
  float.lathe('lacquer',[0,0,0],[[.155,-.03],[.178,.048],[.149,.097],[.081,.109],[.074,0]],13)
  obstacles(g,.644,.644,2.3,0,'验水尺')
  pot(props,at(gauge,1.579,0,-1.8),1.44)
  obstacles(at(gauge,1.579,0,-1.8),.433,.43,.91,0,'储水坛')
  wheel(at(mill,0,1.47,-2.04))
  for(const z of [-2.59,-1.55]){
    const p=at(mill,0,0,z)
    for(const s of [-1,1])props.beam('wood',at(p,s*.86),at(p,0,1.49),.128,.143)
  }
  trough(props,at(mill,2.33,.326,-2.073),at(mill,-2.66,.203,-2.073),.193,8)
  const wheelWater=group('wheel_water','wheelstream')
  wheelWater.face('running',[at(mill,2.33,.293,-2.233),at(mill,2.33,.293,-1.913),at(mill,-2.66,.161,-1.913),at(mill,-2.66,.161,-2.233)],up)
  const q=at(rack,0,0,-1.837)
  for(const x of [-1.84,1.84])for(const d of [-1,1])props.tube('bamboo',at(q,x,0,d*.39),at(q,x,2.35,-d*.07),.063,.052,8)
  props.tube('bamboo',at(q,-2.15,2.16),at(q,2.15,2.16),.076,.071,9)
  obstacles(q,2.1,.43,2.39,0,'晾架')
  for(let i=0;i<8;i++){
    const b=at(q,(i-3.5)*.465,2.18,.022)
    props.tube('rope',b,rise(b,-.243),.026,.021,6)
    for(let k=0;k<7;k++){
      const a=k*2.399,v=add(rise(b,ran(-1.2,-.799)),polar(a,.172))
      small.tube('straw',rise(b,-.193),v,.016,.022,4,ran(.7,1),false)
      small.tube('gold',v,rise(v,-.19),.051,.023,5,ran(.76,1))
    }
    props.tube('binding',rise(b,-.329),rise(b,-.246),.078,.073,8)
  }
  hearth(props,at(cook,0,0,-1.52))
  pot(props,at(cook,-1.79,0,-1.721),1.78)
  obstacles(at(cook,-1.79,0,-1.721),.54,.51,1.16,0,'灶旁储水')
  table(props,at(cook,.534,0,1.726),3.04,.78)
  for(let i=0;i<3;i++)bowl(small,at(cook,-.211+i*.4,.79,1.76))
  const shelf=table(props,at(store,.046,0,-1.777),4.23,.867)
  for(let i=0;i<9;i++){
    const p=at(shelf,(i-4)*.431),h=.64+.19*sin(i*1.3)
    props.tube(i%2?'bamboo':'sapwood',p,rise(p,h),.152,.149,11)
    props.tube('cut',rise(p,h),rise(p,h+.056),.176,.174,11)
    props.tube('rope',rise(p,.292),rise(p,.331),.159,.161,11)
    props.face(i%2?'indigo':'redsilk',[at(p,-.074,.322,.154),at(p,.084,.331,.154),at(p,.075,.163,.165),at(p,0,.212,.174),at(p,-.07,.153,.162)],sideZ)
  }
  for(let i=0;i<3;i++)basket(props,at(store,-1.108+i*1.16,0,1.62),1.26+.12*i)
  obstacles(at(store,.045,0,1.62),1.79,.59,.77,0,'谷筐')
}
