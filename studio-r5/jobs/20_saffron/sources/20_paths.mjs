// 三种成因的洞道。含水层顺沉积带削壁，风蚀斜廊循褶皱，盐脉商路借用早期开凿的拱脚。
import {M,PI,TAU,cos,sin,abs,hypot,max,min,random,around,lift,add,mul,mix,at,group,detail,feature,
 tone,tri,quad,box,turned,ring,beam,cable,rope,sag,planeDrape,rect,volume,city,tr,sub,norm,cross,Y,dice} from './20_form.mjs';
import {lamp,jar,tassel,sprig} from './20_stalls.mjs';
import {meeting,stops} from './20_caravan.mjs';
const W=[-948,-36,165], A=[-190,-17,895], B=[-375,-24,1360];
const sides={n:[0,0,-1],s:[0,0,1],e:[1,0,0],w:[-1,0,0]};
const P=(p,s,d=12)=>add(p,mul(sides[s],d));
const seam=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]];
const paths=[
 ['west_wind','望风廊',0,[[-78,0,-44],[-109,0,-44],[-181,-4,-62],[-257,-8,-50],[-407,-13,38],[-534,-16,30],[-644,-21,86],[-735,-29,187],[-822,-34,194],P(W,'e',54),P(W,'e')]],
 ['west_gate','岩鳞关',2,[P(W,'w'),P(W,'w',59),[-1147,-38,139],[-1277,-46,54],[-1368,-49,68],[-1488,-51,144],[-1624,-55,123],[-1741,-57,76],[-1820,-58,86],[-1954,-60,152],[-2008,-60,160],[-2032,-60,160],[-2038,-60,160],[-2048,-60,160]],'D19_20'],
 ['south_spring','染泉坡',1,[[0,-10,68],[0,-10,97],[28,-12,183],[-36,-14,330],[-32,-13,461],[-74,-12,529],[-159,-13,616],[-214,-17,716],P(A,'n',60),P(A,'n')]],
 ['south_cut','沉水峡',1,[P(A,'s'),P(A,'s',47),[-198,-19,1014],[-242,-24,1061],[-331,-26,1113],[-387,-26,1208],P(B,'n',55),P(B,'n')]],
 ['south_gate','盐花关',2,[P(B,'s'),P(B,'s',54),[-348,-25,1507],[-396,-28,1644],[-521,-28,1773],[-568,-26,1863],[-544,-24,1988],[-544,-24,2008],[-544,-24,2032],[-544,-24,2038],[-544,-24,2048]],'D20_25'],
 ['east_bend','回声天窗',0,[[78,0,-44],[111,0,-44],[204,4,-71],[307,11,-149],[438,19,-163],[570,25,-134],[746,31,-186],[903,35,-103],[983,31,26],[973,27,159],[1017,21,318],[949,13,452],[774,6,573],[592,-1,598],[434,-8,673],[278,-12,833],[168,-15,863],[38,-19,828],[-64,-17,881],P(A,'e',62),P(A,'e')]],
 ['salt_cut','红矾古道',2,[P(W,'s'),P(W,'s',61),[-984,-37,314],[-972,-42,511],[-895,-41,586],[-838,-39,691],[-864,-36,818],[-825,-31,958],[-698,-25,1035],[-677,-24,1176],[-612,-24,1299],[-504,-24,1360],P(B,'w',59),P(B,'w')]]
];
const distance=(p,q)=>hypot(...sub(p,q));
function curve(control){
 const points=[],last=control.length-1;
 for(let j=0;j<last;j++){
  const a=control[max(0,j-1)],b=control[j],c=control[j+1],d=control[min(last,j+2)];
  const dist=distance(b,c),n=Math.ceil(dist/11);
  for(let i=0;i<n;i++){
   let t=i/n,u=t*t,v=t*u;
   if(j===0||j===last-1||dist<=32){points.push(mix(b,c,t));continue}
   const m=mul(norm(sub(c,a)),dist),q=mul(norm(sub(d,b)),dist);
   points.push(add(add(mul(b,2*v-3*u+1),mul(m,v-2*u+t)),add(mul(c,-2*v+3*u),mul(q,v-u))));
  }
 }
 points.push(control[last]);
 return points;
}
function crystal(p,h,r,material,tilt){
 const head=add(p,[tilt*h,h,.09*h]),mid=mix(p,head,.74);
 for(let i=0;i<5;i++){
  const a=TAU*i/5,b=TAU*(i+1)/5;
  quad(around(p,r,a),around(p,r,b),around(mid,r*.78,b),around(mid,r*.78,a),tone(material,.88+.065*i));
  tri(around(mid,r*.78,a),around(mid,r*.78,b),head,tone(material,1.1));
 }
}
function profile(p,axis,dist,end,theme,i){
 const t=min(1,max(0,(min(dist,end)-20)/34));
 const water=theme===1,bright=theme===0;
 const wave=sin(dist/132+theme)*.72+sin(dist/39)*.24+sin(dist/15)*.09;
 let w=6+t*(3.55+2.77*wave+(water?1.3:0));
 let rise=10+t*(9.5+6.73*sin(dist/81)**2+6.41*wave+(bright?3:0));
 const base=(off,h=0)=>lift(add(p,mul(axis,off)),h);
 let shell=seam.map(([x,h],k)=>{
  if(k===0||k===6)return base(x*w/6);
  const q=sin(i*.41+k*1.72)*.93+cos(i*.91+k)*.44;
  return base(x*w/6+t*(q+1.84*wave+Math.sign(x)*(k===1||k===5?1.16:0)),h*rise/10+q*t);
 });
 // 让主行走线落在铺石内部。原来的纵缝恰好压在整条行走线上，单精度射线会在共边漏检。
 // 接应段 t=0，保持冻结的 [-6,-3,0,3,6] 与五点地坪。绘制、取高、物理仍共用同一组面。
 let road=[-w,-.5*w,.43*t,.5*w,w].map(off=>base(off));
 return {p,axis,w,rise,shell,road,base,t};
}
function trail(tag,title,theme,control,gate=''){
 const curvePts=curve(control),dist=[0];
 for(let i=1;i<curvePts.length;i++)dist.push(dist.at(-1)+distance(curvePts[i],curvePts[i-1]));
 const last=curvePts.length-1,total=dist[last],sections=[];
 const stone=[M.ridge,M.cool,M.cliff][theme],floorMat=[M.road,M.slate,M.dark][theme],glow=[M.flame,M.opal,M.light][theme];
 for(let i=0;i<=last;i++){
  let p=curvePts[i],d=sub(curvePts[min(i+1,last)],curvePts[max(i-1,0)]);
  let axis=norm([d[2],0,-d[0]]);
  sections.push(profile(p,axis,dist[i],total-dist[i],theme,i));
 }
 city.routes[tag]={id:`20_saffron_${tag}`,title,theme,points:curvePts,length:total,gate};
 let nlight=0,nsalt=0,station=0;
 for(let i=0;i<last;i++){
  let a=sections[i],b=sections[i+1];
  const left=total-dist[i],nearGate=!!gate&&left<=28;
  let key=`${tag}_${Math.floor(dist[i]/166)}`;
  group(key,0,'',()=>{
   const f=nearGate?M.slate:tone(floorMat,.99+.039*sin(i*.51));
   for(let j=0;j<4;j++)quad(a.road[j],b.road[j],b.road[j+1],a.road[j+1],f,'floor');
   for(let k=0;k<6;k++){
    let shade=tone(stone,.85+.154*sin(i*.33+k*1.705)+.083*sin(i+4*k));
    if(k!==0&&k!==5){
     quad(a.shell[k],a.shell[k+1],b.shell[k+1],b.shell[k],shade,'hard');
    }else{
     let idx=k===0?0:6,s=k===0?1:-1;
     let point=(x,t,r)=>add(mix(x.shell[idx],x.shell[idx+s],t),mul(x.axis,s*r*x.t));
     let bands=[[0,0],[.22,.41],[.31,.89],[.365,.79],[.62,-.26],[.73,.17],[1,0]];
     for(let j=1;j<bands.length;j++){
      let [t,r]=bands[j-1],[u,q]=bands[j];
      let h=j===3?tone(theme===1?M.blue:M.salt,.765):j===5?tone(shade,.78):shade;
      quad(point(a,t,r),point(a,u,q),point(b,u,q),point(b,t,r),h,'hard');
     }
    }
   }
   if(!nearGate){
    for(let s of [-1,1]){
     let off=theme===1&&s===1?2.13:1.23;
     let color=theme===1&&s===1?M.pool:tone(M.pale,.66);
     const q=(x,o)=>x.base((x.w-o)*s,.018);
     quad(q(a,.84),q(b,.84),q(b,off),q(a,off),color);
     if(theme===1&&s===1)quad(q(a,2.15),q(b,2.15),q(b,2.29),q(a,2.29),M.blue);
    }
   }
   if(dist[i]>nlight+46&&left>32){
    nlight=dist[i];
    let sign=station++%2?-1:1;
    let p=a.base(sign*(a.w-2.39));
    turned(p,[[.288,0],[.286,.368,M.brass],[.151,.483],[.127,1.23,M.copper],[.223,1.27],[.214,1.43],[0,1.43]],M.stone,7,'hard');
    lamp(lift(p,1.43),1.19);
    if(station%3===0){
     for(let j=0;j<4;j++){
      let q=add(a.base(-sign*(a.w-.63)),mul(sub(b.p,a.p),.087*j));
      crystal(q,random(1.41,4.26),random(.159,.47),j===2?glow:M.salt,.12*cos(i+j));
     }
    }
   }
   if(dist[i]>nsalt+124&&left>63){
    nsalt=dist[i];
    if(theme===2){
     for(let s of [-1,1]){
      const p=a.base(s*(a.w-1.041));
      turned(p,[[.56,0],[.61,.373,M.pale],[.47,.91],[.41,4.973,M.copper],[.73,5.31],[.61,5.51]],M.stone,8,'hard');
      beam(lift(p,5.36),a.base(s*.31,7.03),.283,M.cedar,6);
     }
     rope(a.base(-a.w+1.04,5.54),a.base(a.w-1.04,5.54),1.23,.043,M.reed);
     lamp(lift(a.p,3.478),1.38);
    }else if(theme===1){
     let p=a.base(a.w-1.58,.048);
     for(let j=0;j<3;j++){
      let l=mul(sub(b.p,a.p),j*.063);
      let q=add(p,l);
      quad(q,add(q,mul(sub(b.p,a.p),.054)),add(a.shell[4],mul(sub(b.p,a.p),j*.06+.054)),add(a.shell[4],l),M.pool);
      for(let k=0;k<5;k++)sprig(add(q,[.22,0,.21]),2.377*k,random(.47,1.64),k%2?M.fern:M.root,.171);
     }
    }else{
     let crown=a.shell[3];
     for(let k=-3;k<=3;k++){
      let p=add(crown,mul(a.axis,k*1.14));
      beam(p,lift(p,-random(1.46,5.31)),.99,M.ridge,6,'',.071);
     }
    }
   }
  });
 }
 stops(tag,theme,sections,dist);
 if(gate){
  const port=sections.at(-1),end=port.p;
  city.profiles[gate]={id:gate,position:end,normal:gate==='D19_20'?[-1,0,0]:[0,0,1],floor:port.road,arch:port.shell,material:'deep_slate_01',at16:sections.find((s,i)=>abs(total-dist[i]-16)<.0001).road};
  const yaw=gate==='D19_20'?-PI/2:PI;
  const mark=curvePts[last-1];
  group(`stop_${gate}`,0,gate,()=>at(mark,yaw,()=>{
   for(let i=-8;i<=8;i++){
    let x=i*.676,y=9.83-.24*abs(x)-max(0,abs(x)-4)*.74;
    beam([x,.01,0],[x,y,0],.113,M.wood,7);
    for(let h of [.664,3.74])beam([x,h-.07,0],[x,h+.07,0],.144,M.brass,8);
   }
   for(let h of [.58,3.72])box([0,h,0],[12,.26,.25],M.wood);
   for(let s of [-1,1]){
    box([s*3.48,2.146,.093],[1.626,2.844,.109],s===1?M.wine:M.turquoise);
    lamp([s*1.29,3.843,.04],1.67);
    tassel([s*1.29,3.66,.16],.843,M.sun);
   }
   // 关闭时门扇的实体碰撞和可见轮廓一起拆走。
   box([0,3.42,-.079],[12,6.84,.073],M.wood,'hard');
   feature(`end_${gate}`,'end',gate==='D19_20'?'西关 · 风灯尽处':'南关 · 盐花尽处',[0,1.71,.125],[0,0,1.68],'此处为本地旅途终点。循金纹回城，在归灯台留档。',{gate});
  }));
 }
}

function junction(name,p,open,mat){
 group(name,0,'',()=>at(p,0,()=>{
  rect(-12,12,0,-12,12,mat);
  let axis=['n','e','s','w'];
  for(let j=0;j<4;j++)at([0,0,0],j*PI/2,()=>{
   const point=(x,y=0)=>[x,y,-12];
   const section=open.includes(axis[j])?[[-12,0],...seam,[12,0]]:[[-12,0],[0,0],[12,0]];
   for(let i=1;i<section.length;i++){
    let [a,y]=section[i-1],[b,h]=section[i];
    if(a!==b)quad(point(a,y),point(b,h),point(b,13),point(a,13),i%2?M.cliff:M.ridge,'hard');
   }
   for(let s of [-1,1]){
    let x=s*8.89;
    turned([x,0,-10.82],[[.69,0],[.72,.69,M.brass],[.48,.88],[.42,5.16,M.copper],[.64,5.63],[.66,5.82],[0,5.82]],M.rouge,8,'hard');
    lamp([x,5.82,-10.82],1.82);
    jar([x,0,-9.32],.585,1.097,M.teal,M.seed,10,true);
   }
   meeting(name,j,open.includes(axis[j]));
   quad(point(-12,13),point(12,13),[4.35,18.42,-4.35],[-4.35,18.42,-4.35],M.cool,'hard');
   tri([4.35,18.42,-4.35],[-4.35,18.42,-4.35],[0,19.71,0],M.cliff,'hard');
  });
  for(let i=0;i<16;i++){
   const a=TAU*i/16,b=TAU*(i+1)/16;
   let o=[0,.019,0];
   quad(around(o,5.01,a),around(o,5.01,b),around(o,5.29,b),around(o,5.29,a),i%2?M.brass:M.blue);
   tri(around(o,4.936,a),around(o,4.936,b),around(o,i%4===0?1.06:3.21,(a+b)/2),i%4===0?M.blue:M.pale);
  }
  beam([0,19.7,0],[0,7.31,0],.046,M.iron);
  lamp([0,6.11,0],2.0);
 }));
}
function cavern(){
 // 近城岩壳分段闭合，北侧塌落的天窗向风塔进光。三个入口沿轮廓留孔。
 const rng=dice(20409);
 const lines=[
  [[-78,-50],[-81,-62],[-70,-77],[-48,-89],[-34,-86],[-22,-91],[-1,-94],[17,-84],[38,-86],[62,-76],[72,-63],[78,-50]],
  [[78,-38],[84,-24],[82,-2],[76,20],[81,39],[71,46],[58,65],[42,71],[22,69],[6,68]],
  [[-6,68],[-20,73],[-43,76],[-55,70],[-69,61],[-78,42],[-75,21],[-81,1],[-78,-19],[-78,-38]]
 ];
 group('bowl',0,'',()=>{
  for(let l=0;l<3;l++){
   let rows=[];
   for(let i=0;i<lines[l].length;i++){
    const [x,z]=lines[l][i],j=z>60?-10:0;
    let v=[x,0,z],n=norm([x,0,z+9]),isEnd=i===0||i===lines[l].length-1;
    let variation=rng(-3,3);
    const level=[-31,-19,j,7+j,16+variation,22+variation,24+variation,39+rng(-4,4),51+rng(-3,4),63+rng(-2,4),74+rng(-4,5)];
    let offsets=[-2,4,0,0,-2,2,4,0,-7,-22,-39];
    rows.push(level.map((h,k)=>lift(add(v,mul(n,offsets[k]+(isEnd&&k<4?0:rng(-2.26,2.26)))),h)));
   }
   for(let i=1;i<rows.length;i++)for(let k=1;k<rows[i].length;k++){
    let a=rows[i-1],b=rows[i];
    let mat=[M.cool,M.cool,M.cliff,M.ridge,M.cliff,M.rouge,M.stone,M.cliff,M.cool,M.cliff,M.cool][k];
    quad(a[k-1],a[k],b[k],b[k-1],tone(mat,rng(.79,1.13)),'hard');
    if(k===6&&i%2===1){
     for(let n=0;n<5;n++){
      let p=mix(a[k],b[k],.12+n*.165);
      crystal(lift(p,-.38),rng(1.2,4.31),rng(.31,.87),n%2?M.salt:M.ridge,rng(-.46,.46));
     }
    }
    if(k===10&&i%3===1)beam(a[k],lift(a[k],-rng(4.14,12.62)),2.7,M.cool,7,'',.17);
   }
  }
  // 拱口上部补足封边，坡口下方岩壁封闭。漏光处仅是高处天窗，不接地表场景。
  for(let [p,yaw] of [[[-78,0,-44],PI/2],[[78,0,-44],-PI/2],[[0,-10,68],0]])at(p,yaw,()=>{
   const f=(a,b)=>[a,b,0];
   for(let i=2;i<=5;i++){
    let [x,a]=seam[i-1],[y,b]=seam[i];
    quad(f(x,a),f(y,b),f(y,70),f(x,70),M.cliff,'hard');
   }
   quad(f(-6,-30),f(6,-30),f(6,0),f(-6,0),M.cool,'hard');
  });
  // 贴近塌石的高低簇避免把寻址格当孤岛铺满。
  for(let n=0;n<41;n++){
   let x=rng(-66,66),z=rng(-75,-66),h=rng(7,39),r=rng(2,6.24);
   turned([x,-15,z],[[r,0],[r*1.23,h*.33],[r*.93,h*.88],[r*.68,h],[0,h*1.04]],tone(n%3?M.cliff:M.ridge,rng(.69,1.14)),5,'lens',rng(0,PI));
  }
 });
}
function walkbook(){
 // 复测路径按非重叠路段计量。两个接缝的最后十米只在开放状态复测。
 city.walks={
  west:[[0,0,0],[-19.4,0,0],[-23,0,28.74],[-52.53,0,28.74],[-52.53,0,-44],[-78,0,-44]],
  east:[[0,0,0],[19.4,0,0],[23,0,28.74],[52.53,0,28.74],[52.53,0,-44],[78,0,-44]],
  south:[[0,0,0],[-20,0,30],[-20,0,36],[-20,-10,64],[-20,-10,66],[0,-10,66],[0,-10,68]],
  high_to_low:[[-47.96,9,-26],[-48,9,-22],[-48,0,23],[-48,0,26],[-52.53,0,26],[-52.53,0,-44],[-61,0,-44],[-61,0,-40],[-61,-10,10],[-61,-10,13],[-51,-10,13],[-38,-10,15],[-32,-10,15],[-27,-10,12.36],[-14,-10,12.36],[0,-10,17]],
  roof:[[48,0,23],[48,9,-22],[48,9,-25.62],[-48,9,-25.62],[-48,9,-22],[-48,0,23]],
  trade:[[0,0,0],[0,0,-4.71],[-3.28,0,-5.91],[-10.45,0,-9.28],[-13.42,0,-9.28],[-13.42,0,-16.87],[-9.7,0,-16.87],[-3.13,0,-17.08],[.52,0,-17.08],[.52,0,-11.64],[4.51,0,-12.65],[1.21,0,-11.4],[0,0,0],[0,0,7.6]]
 };
 city.graph={
  west:['west_wind','west_gate'],south:['south_spring','south_cut','south_gate'],
  east:['east_bend','south_cut','south_gate'],salt:['west_wind','salt_cut','south_gate']
 };
 city.junctions={west:W,water:A,salt:B};
}
export function tunnels(){
 city.wayfinding=[];
 cavern();junction('gale',W,['w','e','s'],M.road);junction('whorl',A,['n','e','s'],M.slate);junction('salt',B,['n','s','w'],M.dark);
 for(let line of paths)trail(...line);
 walkbook();
}
